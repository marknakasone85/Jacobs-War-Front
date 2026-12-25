extends Node
## Home-network play: hosting, finding games on the Wi-Fi, joining, the lobby roster, and starting the battle.
## Same design as Cryptid Forest's net.gd (ENet + a UDP "here's a game" broadcast every second).
## The host runs the battle; friends send their controls and get snapshots (battle.gd; Hold the Line: scripts/line/wire.gd).
##
## Everything a friend sends is checked on the host (names cut short, version tag, a seat limit), and
## everything the host sends is checked on the friend (known maps and modes only).
##
## Two games share it: `side` = "war" (the vehicle battles) or "line" (Hold the Line). Each only sees its own games.
## Taken over from Goat War Front (what it learnt at home): friends ASK every address of the home network as well as listening
## (routers lose broadcasts), no join code, joining tries again with a new connection every 4 s, a computer that's busy loading
## isn't dropped, too many messages are, and scenes change in _process (go_to), never in the middle of a click.

signal roster_changed
signal status(text: String)
signal hosts_changed
signal player_left(id: int)

const GD := preload("res://scripts/data/game_data.gd")
const Levels := preload("res://scripts/line/levels.gd")
const Beasts := preload("res://scripts/line/beasts.gd")
const GAME_PORT := 24680
const DISCOVERY_PORT := 24681
const QUERY_PORT := 24682          # a host answers "any games here?" questions on this one
const TAG := "jacob-war-front"
const KITS := ["rifleman", "heavy", "sniper", "engineer", "medic"]          # the five soldiers of the fire team, each once
const CANT_REACH := "This computer can hear the game but can't get to it. On THIS computer: System Settings, Privacy & Security, Local Network: switch this game ON. Then quit the game and open it again. Switch off any VPN. (A guest Wi-Fi does this too.)"

var side := "war"          # which game is using this: "war" (vehicles) or "line" (Hold the Line)
var players := {}          # peer id -> {name}; Hold the Line: {name, kit}
var in_game := false
var battle_cfg := {}       # what the next battle is: {mode, map, difficulty, faction}
var lobby_cfg := {"mode": "wifi", "map": "valley", "difficulty": "normal"}
var found_hosts := {}      # session -> {ip, host, players, map, in_game, seen}
var end_reason := ""
var last_status := ""

var _listener: PacketPeerUDP
var _sender: PacketPeerUDP
var _bcast_t := 0.0
var _session := ""
var _connecting := 0.0
var _kick_after := {}
var _responder: PacketPeerUDP     # host: answers a friend's question straight back to it
var _scan: Array = []             # friend: the addresses still to ask in this sweep
var _scan_t := 0.0
var _join_direct := true
var _next_scene := ""
var _host_name := "Your friend"
var _epoch := randi() % 200
var scan_on := false              # ask every address only while the "play together" page is open (elsewhere: just listen)
var wire: Node = null             # Hold the Line: the level that's running (scripts/line/wire.gd)
var now := 0.0                    # seconds since this program started, counted in frames (the clock of the Wi-Fi play)


func _ready() -> void:
	status.connect(func(t: String) -> void: last_status = t)
	# a connection that doesn't say who it is within 5 s is dropped (so idle ones can't fill the seats)
	multiplayer.peer_connected.connect(func(id: int) -> void:
		if multiplayer.is_server() or id == 1:
			patience(id, true)
		if multiplayer.is_server():
			print("NET somebody is connecting (%d)" % id)
			_kick_after[id] = 5.0)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_online() -> bool:
	var p := multiplayer.multiplayer_peer
	return p != null and not (p is OfflineMultiplayerPeer) and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_connecting() -> bool:
	return _connecting > 0.0


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


## In a Wi-Fi game of Hold the Line?
func in_line() -> bool:
	return side == "line" and is_online() and str(battle_cfg.get("mode", "")) == "line"


func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


## The start screen this game goes back to.
func home() -> String:
	return "res://scenes/line_start.tscn" if side == "line" else "res://scenes/menu.tscn"


func most() -> int:
	return KITS.size() if side == "line" else GD.MAX_PLAYERS


func my_name() -> String:
	return clean_name(str(Profile.data.get("line_sign", ""))) if side == "line" else Profile.player_name()


## What people type: no line breaks or odd signs, not too long.
static func clean_name(s: String) -> String:
	var out := ""
	for c in s.strip_edges().substr(0, 40):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.substr(0, 18).strip_edges()


## Every change of scene in a Wi-Fi game goes through here. change_scene_to_file() takes the old scene out of the tree at once but
## frees it at the end of the frame; from a button press, network messages are read in between, and one that reached a scene out of
## the tree closed the game ("NEXT LEVEL kicked us out"). _process runs after the messages and right before the old scene is freed.
func go_to(scene: String) -> void:
	_next_scene = scene


func game_port() -> int:
	return int(Settings.arg("port", str(GAME_PORT)))


# ---------------------------------------------------------------- host / join / leave
func host_game() -> String:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(game_port(), most() - 1)
	if err != OK:
		return "Couldn't host: port %d is busy. Is the game already open in another window?" % game_port()
	multiplayer.multiplayer_peer = peer
	_session = str(randi())
	print("NET hosting a game")
	players = {1: {"name": my_name()}}
	if side == "line":
		players[1] = {"name": my_name() if my_name() != "" else "Player 1", "kit": _free_kit(str(Profile.data.get("line_kit", "rifleman")))}
	stop_listening()
	_start_broadcast()
	roster_changed.emit()
	return ""


func join_game(ip: String, port: int = 0) -> String:
	leave(false)
	ip = ip.strip_edges()
	if ip == "" or not ip.is_valid_ip_address():
		return "Type the host's address, like 192.168.1.20 (it's shown on the host's screen)."
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, port if port > 0 else game_port()) != OK:
		return "Couldn't start connecting to %s." % ip
	multiplayer.multiplayer_peer = peer
	_connecting = JOIN_SECS          # (a host in the middle of loading a battle answers late)
	_try_ip = ip
	_try_port = port if port > 0 else game_port()
	_try_n = 1
	_try_t = Time.get_ticks_msec()
	_join_direct = true
	for sid in found_hosts:
		if found_hosts[sid]["ip"] == ip:
			_join_direct = found_hosts[sid].get("direct", true)
	print("NET joining a game (it answers this computer directly: %s)" % str(_join_direct))
	status.emit("Connecting...")
	return ""


## Joining tries again with a NEW connection every RETRY_MS. One connection alone sends its "let me in" at 0, 0.5, 1.5, 3.5, 7.5
## and 15.5 s: a few lost ones and a whole 20 s went by with nothing.
const JOIN_SECS := 24.0
const RETRY_MS := 4000
var _try_ip := ""
var _try_port := 0
var _try_n := 0
var _try_t := 0


func _try_again() -> void:
	_try_n += 1
	_try_t = Time.get_ticks_msec()
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(_try_ip, _try_port)
	print("NET no answer yet, trying again (try %d%s)" % [_try_n, "" if err == OK else ", error %d" % err])
	if err != OK:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()          # (the next try comes in 4 s)
		return
	multiplayer.multiplayer_peer = peer
	status.emit("Connecting... (try %d)" % _try_n)


func leave(go_to_menu: bool = true) -> void:
	_stop_broadcast()
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	in_game = false
	_connecting = 0.0
	roster_changed.emit()
	if go_to_menu:
		last_status = "You left the game."
		go_to(home())


## The window is closed in the middle of a game: the others hear it at once, not after 20 seconds of silence.
func _exit_tree() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()


func player_name(id: int) -> String:
	return str(players.get(id, {}).get("name", "Soldier"))


## How long this computer waits for a silent one before dropping it. A computer says nothing at all while it builds a level, and the
## network library's own limit is about 5 s: a slow laptop was dropped while loading. So: very patient while anyone loads.
const PATIENCE_LOADING := 90000
const PATIENCE_PLAYING := 20000


func patience_all(loading: bool) -> void:
	if not is_online():
		return
	if multiplayer.is_server():
		for id in multiplayer.get_peers():
			patience(int(id), loading)
	else:
		patience(1, loading)


func patience(id: int, loading: bool) -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p == null or p.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	var e := p.get_peer(id)
	if e:
		var ms := PATIENCE_LOADING if loading else PATIENCE_PLAYING
		e.set_timeout(32, ms, ms + 10000)


## Host: has this computer sent too many messages this second? A player sends about 30 to 50. Past FLOOD_MAX the rest of that second
## is dropped; three such seconds in a row and it's out. Every any_peer function starts with this.
const FLOOD_MAX := 150
var _flood := {}          # peer id -> [second, messages in it, seconds over the limit in a row]


func flood(id: int) -> bool:
	if not multiplayer.is_server() or id <= 1:
		return false
	var sec := int(now) if Settings.has_arg("lockstep") else Time.get_ticks_msec() / 1000
	var f: Array = _flood.get(id, [sec, 0, 0])
	if int(f[0]) != sec:
		f = [sec, 0, int(f[2]) if int(f[1]) > FLOOD_MAX and sec - int(f[0]) == 1 else 0]
	f[1] = int(f[1]) + 1
	if int(f[1]) == FLOOD_MAX + 1:
		f[2] = int(f[2]) + 1
		if int(f[2]) >= 3:
			print("NET too many messages from %d: dropped from the game" % id)
			_reject(id, "The host dropped you: your computer sent far too many messages.")
	_flood[id] = f
	return int(f[1]) > FLOOD_MAX


# ---------------------------------------------------------------- connection events
func _on_connected() -> void:
	print("NET connected, registering")
	_connecting = 0.0
	status.emit("Connected. Joining...")
	_register.rpc_id(1, my_name(), TAG, GD.NET_VERSION, side, str(Profile.data.get("line_kit", "rifleman")))


func _on_connection_failed() -> void:
	if _connecting > 2.0:
		return          # (this try failed early: the next one comes by itself)
	print("NET connection failed after %d tries (it answers this computer directly: %s)" % [_try_n, str(_join_direct)])
	_connecting = 0.0
	leave(false)
	if not _join_direct:
		for sid in found_hosts:
			found_hosts[sid]["warned"] = true
		hosts_changed.emit()
	status.emit("Couldn't get into that game. Are both computers on the same Wi-Fi?" if _join_direct else CANT_REACH)


func _on_server_disconnected() -> void:
	var who := _host_name          # (he's out of the list already)
	print("NET the host went away (%s)" % end_reason)
	var reason := end_reason if end_reason != "" else ("The host closed the game." if side != "line" else "%s has stopped the game. You did well! Your coins and medals are safe." % who)
	if end_reason == "" and is_instance_valid(wire) and now - float(wire._heard) > 4.0:
		reason = "The Wi-Fi lost %s's game. Go a bit closer to the Wi-Fi box and press the green button: you get straight back in." % who
	end_reason = ""
	var was := in_game
	leave(false)
	status.emit(reason)
	if was or side == "line":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		go_to(home())


func _on_peer_disconnected(id: int) -> void:
	_flood.erase(id)
	if players.has(id):
		players.erase(id)
		roster_changed.emit()
	player_left.emit(id)
	if multiplayer.is_server():
		_send_roster()


@rpc("any_peer", "call_remote", "reliable")
func _register(nm: String, tag: String, version: String, what: String, kit: String) -> void:
	if flood(multiplayer.get_remote_sender_id()):
		return
	if not multiplayer.is_server() or nm.length() > 64 or tag.length() > 64 or version.length() > 32 or what.length() > 16 or kit.length() > 16:
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return       # already in
	_kick_after.erase(id)
	if typeof(nm) != TYPE_STRING or typeof(tag) != TYPE_STRING or typeof(version) != TYPE_STRING:
		_reject(id, "That isn't this game.")
		return
	if tag == TAG and version == GD.NET_VERSION and what != side:
		_reject(id, "They're playing the other game: Hold the Line and the vehicle battles are two games.")
		return
	if tag != TAG or version != GD.NET_VERSION:
		_reject(id, "That game is a different version (this one is %s). Put the newest version on both computers." % GD.GAME_VERSION)
		return
	if players.size() >= most():
		_reject(id, "That game is full (%d players)." % most())
		return
	if side == "line":
		players[id] = {"name": _own_name(clean_name(nm)), "kit": _free_kit(kit)}
	else:
		var clean := nm.strip_edges().substr(0, 16)
		if clean == "":
			clean = "Soldier"
		players[id] = {"name": clean}
	_send_roster()
	_set_lobby.rpc_id(id, lobby_cfg)
	print("NET registered %d (in_game=%s)" % [id, str(in_game)])
	if in_game:
		_load_battle.rpc_id(id, battle_cfg)     # late joiners drop straight into the battle


## Two friends with the same name, or none: "Player 3", "Ben 2".
func _own_name(nm: String) -> String:
	var base := nm if nm != "" else "Player"
	var n := base if nm != "" else "Player %d" % (players.size() + 1)
	var k := 2
	while players.values().any(func(p): return str(p["name"]) == n):
		n = "%s %d" % [base.substr(0, 15), k]
		k += 1
	return n


## The soldier somebody wants, or the first one nobody has.
func _free_kit(want: String, but := 0) -> String:
	for k in [want] + KITS:
		if k in KITS and not players.keys().any(func(id): return id != but and str(players[id].get("kit", "")) == k):
			return k
	return KITS[0]


## I want to be this soldier. The host says yes if nobody else is it.
func pick_kit(kit: String) -> void:
	if side != "line" or not kit in KITS:
		return
	if is_host():
		_give_kit(1, kit)
	elif is_online():
		_pick.rpc_id(1, kit)


func _give_kit(id: int, kit: String) -> void:
	if not players.has(id) or not kit in KITS or _free_kit(kit, id) != kit:
		return
	players[id]["kit"] = kit
	_send_roster()


@rpc("any_peer", "call_remote", "reliable")
func _pick(kit: String) -> void:
	if flood(multiplayer.get_remote_sender_id()):
		return
	if multiplayer.is_server() and side == "line" and kit.length() < 16:
		_give_kit(multiplayer.get_remote_sender_id(), kit)


func _reject(id: int, reason: String) -> void:
	_rejected.rpc_id(id, reason)
	_kick_after[id] = 0.5


@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	end_reason = str(reason).substr(0, 160)


func _send_roster() -> void:
	_set_roster.rpc(players)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _set_roster(r: Dictionary) -> void:
	var clean := {}
	for k in r:
		if typeof(k) == TYPE_INT and typeof(r[k]) == TYPE_DICTIONARY and clean.size() < most():
			if side == "line":
				var kit := str(r[k].get("kit", ""))
				clean[k] = {"name": clean_name(str(r[k].get("name", "Soldier"))), "kit": kit if kit in KITS else KITS[0]}
			else:
				clean[k] = {"name": str(r[k].get("name", "Soldier")).substr(0, 16)}
	players = clean
	_host_name = player_name(1)
	roster_changed.emit()


## Host: the map and difficulty for the next Wi-Fi battle (everyone in the lobby sees it).
func set_lobby(cfg: Dictionary) -> void:
	if not is_host():
		return
	lobby_cfg = cfg
	_set_lobby.rpc(cfg)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _set_lobby(cfg: Dictionary) -> void:
	var c := _clean_cfg(cfg)
	if not c.is_empty():
		lobby_cfg = c
	roster_changed.emit()


static func _clean_cfg(cfg) -> Dictionary:
	if typeof(cfg) != TYPE_DICTIONARY:
		return {}
	var mode := str(cfg.get("mode", "wifi"))
	if mode == "line":          # Hold the Line: a level of the campaign and how hard it is
		var n := clampi(int(cfg.get("level", 1)) if typeof(cfg.get("level", 1)) in [TYPE_INT, TYPE_FLOAT] else 1, 1, Levels.ROWS.size())
		var hard := str(cfg.get("difficulty", "easy"))
		var fight := str(cfg.get("fight", "story"))
		var army := str(cfg.get("army", "rifles"))
		return {"mode": "line", "fight": fight if fight in ["story", "force", "flags", "hunt"] else "story", "hunt": Beasts.together(cfg.get("hunt", 1), cfg.get("test", false) == true), "army": army if army in ["rifles", "storm", "iron", "all"] else "rifles", "level": n if Levels.with_friends(n, cfg.get("test", false) == true) else 1, "difficulty": hard if hard in ["easy", "normal", "hard"] else "easy", "test": cfg.get("test", false) == true,
			"epoch": clampi(int(cfg.get("epoch", 0)) if typeof(cfg.get("epoch", 0)) in [TYPE_INT, TYPE_FLOAT] else 0, 0, 255)}
	if not mode in ["wifi", "quick", "campaign", "monster"]:
		return {}
	var m := str(cfg.get("map", "valley"))
	var known := false
	for mp in GD.MAPS + GD.TOWNS:
		if mp["id"] == m:
			known = true
	if not known:
		m = "valley"
	var d := str(cfg.get("difficulty", "normal"))
	if not d in ["easy", "normal", "hard"]:
		d = "normal"
	var f := clampi(int(cfg.get("faction", -1)) if typeof(cfg.get("faction", -1)) in [TYPE_INT, TYPE_FLOAT] else -1, -1, GD.FACTIONS.size() - 1)
	var fight := str(cfg.get("fight", "flags"))
	if not fight in ["force", "flags", "assault"]:
		fight = "flags"
	var stage := clampi(int(cfg.get("stage", 0)) if typeof(cfg.get("stage", 0)) in [TYPE_INT, TYPE_FLOAT] else 0, 0, GD.MONSTER_STAGES.size() - 1)
	return {"mode": mode, "map": m, "difficulty": d, "faction": f, "together": cfg.get("together", false) == true, "fight": fight, "stage": stage}


# ---------------------------------------------------------------- starting and ending battles
## On your own (no Wi-Fi): just load the battle.
func start_offline(cfg: Dictionary) -> void:
	leave(false)
	battle_cfg = _clean_cfg(cfg)
	in_game = true
	go_to("res://scenes/battle.tscn")


## Host: everyone in the lobby goes into the battle.
func start_battle() -> void:
	if not is_host():
		return
	battle_cfg = _clean_cfg(lobby_cfg)
	if str(battle_cfg["mode"]) == "line":          # a number for this level: a late message from the one before is thrown away
		_epoch = _epoch % 250 + 1
		battle_cfg["epoch"] = _epoch
	_load_battle.rpc(battle_cfg)


@rpc("authority", "call_local", "reliable")
func _load_battle(cfg: Dictionary) -> void:
	var c := _clean_cfg(cfg)
	if c.is_empty():
		return
	battle_cfg = c
	in_game = true
	patience_all(true)          # everyone loads now (the host's side: every friend; a friend's: the host)
	go_to("res://scenes/line.tscn" if str(c["mode"]) == "line" else "res://scenes/battle.tscn")


## Host: straight into another level with everyone; nobody goes back through the menu.
func play_next(cfg: Dictionary) -> void:
	if is_host():
		lobby_cfg = _clean_cfg(cfg)
		start_battle()


func return_to_lobby() -> void:
	if is_host():
		_to_lobby.rpc()


@rpc("authority", "call_local", "reliable")
func _to_lobby() -> void:
	in_game = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	go_to(home())


# ---------------------------------------------------------------- Hold the Line: what goes to and fro in a level (scripts/line/wire.gd)
# These live here and not in the level, because this node is always there: a message that comes while a level is being built or taken
# away finds nobody at home and is dropped, instead of an error.

## Host -> friends: where everybody is, 20 times a second. A lost one doesn't matter.
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _line_snap(data: PackedByteArray) -> void:
	if not _rough(false, _line_snap, [data]) and is_instance_valid(wire):
		wire.got_snap(data)


## Host -> friends: shots, all of a moment in one packet.
@rpc("authority", "call_remote", "unreliable", 3)
func _line_shots(data: PackedByteArray) -> void:
	if not _rough(false, _line_shots, [data]) and is_instance_valid(wire):
		wire.got_shots(data)


## Host -> friends: something happened. Always arrives, in order.
@rpc("authority", "call_remote", "reliable", 4)
func _line_tell(epoch: int, what: String, args: Array) -> void:
	if not _rough(true, _line_tell, [epoch, what, args]) and is_instance_valid(wire):
		wire.got_tell(epoch, what, args)


## Friend -> host: where I am and what I'm doing, 30 times a second.
@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _line_me(data: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not flood(id) and multiplayer.is_server() and players.has(id) and is_instance_valid(wire):
		wire.got_me(id, data)


## Friend -> host: I fired, I'd like to... Always arrives, in order.
@rpc("any_peer", "call_remote", "reliable", 5)
func _line_ask(epoch: int, what: String, args: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not flood(id) and multiplayer.is_server() and players.has(id) and is_instance_valid(wire):
		wire.got_ask(id, epoch, what, args)


## Tests with --lockstep: "I'm one frame further".
var ticks := {}
@rpc("any_peer", "call_remote", "unreliable", 6)
func _line_tick(t: float) -> void:
	if not Settings.has_arg("lockstep") or not is_finite(t):
		return
	var p := multiplayer.get_remote_sender_id()
	if not ticks.has(p):
		ticks[p] = [now - t, t]          # [how far our clocks are apart, how far they are]
	ticks[p][1] = maxf(t, float(ticks[p][1]))


func send_me(data: PackedByteArray) -> void:
	if not _rough(false, send_me, [data]):
		_line_me.rpc_id(1, data)


func send_ask(epoch: int, what: String, args: Array) -> void:
	if not _rough(true, send_ask, [epoch, what, args]):
		_line_ask.rpc_id(1, epoch, what, args)


## --bad-wifi=JITTER_MS,LOSS_PERCENT[,STALL_AT_S,STALL_S] (a friend, tests): everything arrives up to JITTER late, LOSS % of the
## unimportant packets never do and as many of the important ones come 0.15 to 0.4 s later (sent again), and from STALL_AT nothing
## gets through for STALL seconds. Like a laptop at the far end of the house. Both ways.
var _late := {}                # one queue a kind of message: [[due, function, arguments]...]
var _late_in := false


func _rough(sure: bool, f: Callable, args: Array) -> bool:
	if _late_in or not Settings.has_arg("bad-wifi") or not in_game:
		return false
	var a := Settings.arg("bad-wifi").split(",")
	var stall := a.size() >= 4 and now > float(a[2]) and now < float(a[2]) + float(a[3])
	var due := now + randf() * float(a[0]) / 1000.0
	if randf() * 100.0 < float(a[1]) or stall:
		if not sure:
			return true
		due += randf_range(0.15, 0.4)
	if stall:
		due = maxf(due, float(a[2]) + float(a[3]) + randf() * 0.2)
	var key := f.get_method()
	var q: Array = _late.get(key, [])
	if not q.is_empty() and key != "_line_shots":
		due = maxf(due, float(q[-1][0]))          # in order, as the real thing
	q.append([due, f, args])
	_late[key] = q
	return true


func _send_late() -> void:
	_late_in = true
	for key in _late:
		var q: Array = _late[key]
		while not q.is_empty() and float(q[0][0]) <= now:
			var e: Array = q.pop_front()
			if is_online():
				(e[1] as Callable).callv(e[2])
	_late_in = false


# ---------------------------------------------------------------- finding games on the Wi-Fi
func local_addresses() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		var s: String = a
		if s.begins_with("192.168.") or s.begins_with("10.") or _is_172_private(s):
			out.append(s)
	return out


func _is_172_private(s: String) -> bool:
	if not s.begins_with("172."):
		return false
	var parts := s.split(".")
	return parts.size() == 4 and int(parts[1]) >= 16 and int(parts[1]) <= 31


func start_listening() -> bool:
	if _listener:
		return true
	_listener = PacketPeerUDP.new()
	if _listener.bind(disc_port()) != OK:
		_listener = null
		return false
	_listener.set_broadcast_enabled(true)
	_scan.clear()
	_scan_t = 0.0
	print("NET looking for games on port %d (asking on %d)" % [disc_port(), query_port()])
	return true


func disc_port() -> int:
	return int(Settings.arg("disc-port", str(DISCOVERY_PORT)))          # (tests use their own pair of ports)


func query_port() -> int:
	return int(Settings.arg("disc-port", str(DISCOVERY_PORT))) + 1 if Settings.has_arg("disc-port") else QUERY_PORT


## Games on this Wi-Fi I could join, and games of another version.
func games(same := true) -> Array:
	return found_hosts.values().filter(func(h): return (str(h.get("v", "")) == GD.NET_VERSION) == same)


func stop_listening() -> void:
	if _listener:
		_listener.close()
		_listener = null
	found_hosts.clear()


func _start_broadcast() -> void:
	if Settings.has_arg("port") and not Settings.has_arg("disc-port"):
		return          # a game on its own port can't be joined from the list (tests: never show up in a real game's list)
	_sender = PacketPeerUDP.new()
	_sender.set_broadcast_enabled(true)
	_bcast_t = 0.0
	_responder = PacketPeerUDP.new()
	if _responder.bind(query_port()) != OK:
		_responder = null


func _stop_broadcast() -> void:
	if _sender:
		_sender.close()
		_sender = null
	if _responder:
		_responder.close()
		_responder = null


func _broadcast_targets() -> Array:
	var t: Array = ["255.255.255.255", "127.0.0.1"]
	for a in local_addresses():
		var p: PackedStringArray = a.split(".")
		t.append("%s.%s.%s.255" % [p[0], p[1], p[2]])
	return t


## "Here's a game": what a host tells the network.
func _game_info(direct := false) -> PackedByteArray:
	return JSON.stringify({"tag": TAG, "g": side, "u": direct, "v": GD.NET_VERSION, "s": _session, "host": player_name(1), "port": game_port(),
		"players": players.size(), "max": most(), "map": str(lobby_cfg.get("map", lobby_cfg.get("level", "valley"))), "in_game": in_game}).to_utf8_buffer()


## Every address a friend asks "any games here?": the whole home network (its 254 addresses), one by one. Shouted messages
## (broadcasts) are the first thing Wi-Fi routers lose or block; a question sent straight to an address and its answer straight back
## get through like any other traffic. Home addresses only.
func _scan_targets() -> Array:
	var t: Array = _broadcast_targets()
	t.erase("127.0.0.1")
	t.append("u:127.0.0.1")
	var nets := 0
	for a in local_addresses():
		if nets >= 2:
			break
		nets += 1
		var p: PackedStringArray = a.split(".")
		for n in range(1, 255):
			var ip := "%s.%s.%s.%d" % [p[0], p[1], p[2], n]
			if ip != a:
				t.append("u:" + ip)          # asked straight ("?u"): the host's answer says so
	return t


func _process(delta: float) -> void:
	now += delta
	if _next_scene != "":
		var to := _next_scene
		_next_scene = ""
		get_tree().paused = false
		get_tree().change_scene_to_file(to)
	if not _late.is_empty():
		_send_late()
	if Settings.has_arg("lockstep") and not (is_instance_valid(wire) and wire.live and wire.started):          # tests at many times real speed: not while somebody loads
		OS.delay_msec(15)
	for id in _kick_after.keys():
		_kick_after[id] -= delta
		if _kick_after[id] <= 0.0:
			_kick_after.erase(id)
			if multiplayer.multiplayer_peer:
				multiplayer.multiplayer_peer.disconnect_peer(id)
	if _connecting > 0.0:
		_connecting -= delta
		if _connecting > 2.0 and not is_online() and Time.get_ticks_msec() - _try_t >= RETRY_MS:
			_try_again()
		if _connecting <= 0.0 and not is_online():
			_on_connection_failed()
	if _sender and is_host():
		_bcast_t -= delta
		if _bcast_t <= 0.0:
			_bcast_t = 0.5
			if not Settings.has_arg("no-bcast"):          # (a test of the question-and-answer way alone)
				var bytes := _game_info()
				for target in _broadcast_targets():
					_sender.set_dest_address(target, disc_port())
					_sender.put_packet(bytes)
	if _responder and is_host():
		var n_q := 0
		while _responder.get_available_packet_count() > 0 and n_q < 32:
			n_q += 1
			var q := _responder.get_packet()
			var q_ip := _responder.get_packet_ip()
			var q_port := _responder.get_packet_port()
			var qs := q.get_string_from_utf8() if q.size() <= 128 else ""
			if qs != TAG + "?u" or not q_ip.is_valid_ip_address():
				continue
			_responder.set_dest_address(q_ip, q_port)
			_responder.put_packet(_game_info(true))
	if _listener and scan_on and not is_online() and _connecting <= 0.0 and not Settings.has_arg("no-ask") \
			and (Settings.has_arg("disc-port") or not Settings.has_arg("port")):          # (tests never ask a real game)
		# ask round: a few addresses a frame (a whole home network in about a second), again 2 s later
		if _scan.is_empty():
			_scan_t -= delta
			if _scan_t <= 0.0:
				_scan = _scan_targets()
				_scan_t = 2.0
		for _i in mini(6, _scan.size()):
			var to := str(_scan.pop_back())
			_listener.set_dest_address(to.trim_prefix("u:"), query_port())
			_listener.put_packet((TAG + "?u").to_utf8_buffer())
	if _listener:
		var changed := false
		var n_pkts := 0
		while _listener.get_available_packet_count() > 0 and n_pkts < 32:    # a flood can't freeze the frame
			n_pkts += 1
			var pkt := _listener.get_packet()
			var ip := _listener.get_packet_ip()
			if pkt.size() > 1024:
				continue
			var d = JSON.parse_string(pkt.get_string_from_utf8())
			if typeof(d) != TYPE_DICTIONARY or d.get("tag") != TAG or str(d.get("g", "war")) != side:
				continue
			var sid := str(d.get("s", ip)).substr(0, 24)
			var prev: Dictionary = found_hosts.get(sid, {})
			var best_ip := ip
			if prev.has("ip") and ip == "127.0.0.1":
				best_ip = prev["ip"]
			var e := {"ip": best_ip, "host": clean_name(str(d.get("host", "?"))), "players": int(d.get("players", 0)) if typeof(d.get("players")) == TYPE_FLOAT else 0,
				"max": int(d.get("max", 0)) if typeof(d.get("max")) == TYPE_FLOAT else 0,
				"map": str(d.get("map", "")).substr(0, 20), "in_game": d.get("in_game") == true, "v": str(d.get("v", "")).substr(0, 12), "seen": Time.get_ticks_msec(),
				# "direct" = the host answered a question this computer sent STRAIGHT to it. A game that is only heard but never answers
				# can't be joined: something on this computer or the router stops it (the Mac's Local Network switch, a VPN, a guest Wi-Fi)
				"direct": prev.get("direct", false) or d.get("u") == true, "first": int(prev.get("first", Time.get_ticks_msec())), "warned": prev.get("warned", false),
				"port": clampi(int(d.get("port", GAME_PORT)), 1024, 65535) if typeof(d.get("port")) == TYPE_FLOAT else GAME_PORT}
			if prev.is_empty():
				if found_hosts.size() >= 16:
					continue          # at most 16 games in the list
				changed = true
				print("NET found a game: %s's, version %s" % [e["host"], e["v"]])
			elif prev.get("direct") != e["direct"] or prev.get("players") != e["players"] or prev.get("in_game") != e["in_game"] or prev.get("map") != e["map"] or prev.get("ip") != e["ip"]:
				changed = true
			found_hosts[sid] = e
		var ms := Time.get_ticks_msec()
		for sid in found_hosts.keys():
			var fh: Dictionary = found_hosts[sid]
			if scan_on and not fh["direct"] and not fh["warned"] and ms - int(fh["first"]) > 6000:
				fh["warned"] = true
				changed = true
				print("NET can hear %s's game but it doesn't answer questions sent straight to it" % fh["host"])
			if ms - int(fh["seen"]) > 8000:          # (three lost messages in a row, and the game blinked out of the list)
				found_hosts.erase(sid)
				changed = true
		if changed:
			hosts_changed.emit()
