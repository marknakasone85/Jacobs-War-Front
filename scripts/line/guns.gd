extends RefCounted
## Every number about guns, soldiers and difficulty in Hold the Line. Balance starts here.

## dmg per bullet at the muzzle, `far` = share left at 120 m; rpm; auto; mag; spare magazines; reload seconds;
## hip / aim = spread in degrees; kick = [up, side] degrees a shot; loud = how far enemies hear it (m);
## snd = recording; third = the gun the soldier model holds; pellets, bolt, belt, projectile where they apply.
const GUNS := {
	"rifle": {"name": "Assault Rifle", "dmg": 36.0, "far": 0.75, "rpm": 680.0, "auto": true, "mag": 30, "spare": 7, "reload": 2.3,
		"hip": 2.4, "aim": 0.18, "kick": [0.62, 0.32], "loud": 46.0, "snd": "rifle", "third": "rifle",
		"how": "Good at any distance. Short bursts hit more than long ones."},
	"smg": {"name": "Submachine Gun", "dmg": 25.0, "far": 0.4, "rpm": 850.0, "auto": true, "mag": 32, "spare": 7, "reload": 2.0,
		"hip": 1.9, "aim": 0.45, "kick": [0.42, 0.34], "loud": 38.0, "snd": "smg", "third": "smg",
		"how": "Fast and light. Best inside houses and round corners."},
	"mg": {"name": "Machine Gun", "dmg": 38.0, "far": 0.8, "rpm": 620.0, "auto": true, "mag": 100, "spare": 3, "reload": 5.2,
		"hip": 3.6, "aim": 0.4, "kick": [0.55, 0.45], "loud": 55.0, "snd": "mg", "third": "lmg",
		"how": "100 bullets. Crouch or stay still and it shoots much straighter. It makes enemies keep their heads down."},
	"sniper": {"name": "Sniper Rifle", "dmg": 135.0, "far": 1.0, "rpm": 45.0, "auto": false, "mag": 5, "spare": 7, "reload": 3.0,
		"hip": 5.0, "aim": 0.02, "kick": [2.6, 0.5], "loud": 58.0, "snd": "sniper", "third": "sniper",
		"how": "One bullet, one enemy. Press Q for the scope and wait until it's steady."},
	"shotgun": {"name": "Shotgun", "dmg": 17.0, "far": 0.1, "rpm": 72.0, "auto": false, "mag": 7, "spare": 5, "reload": 3.4,
		"hip": 3.2, "aim": 2.4, "kick": [2.4, 0.7], "pellets": 9, "loud": 48.0, "snd": "shotgun", "third": "carbine",
		"how": "Terrifying in a small room, useless down a street."},
	"pistol": {"name": "P9 pistol, 9 mm", "dmg": 30.0, "far": 0.45, "rpm": 320.0, "auto": false, "mag": 15, "spare": 4, "reload": 1.5,
		"hip": 1.6, "aim": 0.35, "kick": [1.0, 0.4], "loud": 32.0, "snd": "pistol", "third": "pistol",
		"how": "Quicker to pull out than reloading."},
	# the other pistols from the armoury (arms.gd): real calibres, our own names
	"p45": {"name": "Old Faithful, .45", "dmg": 46.0, "far": 0.4, "rpm": 260.0, "auto": false, "mag": 8, "spare": 5, "reload": 1.6,
		"hip": 1.6, "aim": 0.28, "kick": [1.5, 0.4], "loud": 33.0, "snd": "p45", "third": "pistol",
		"how": "Slow and heavy bullets: two of them are enough. Eight in the magazine."},
	"p57": {"name": "Needle, 5.7 mm", "dmg": 34.0, "far": 0.7, "rpm": 380.0, "auto": false, "mag": 20, "spare": 3, "reload": 1.5,
		"hip": 1.4, "aim": 0.25, "kick": [0.6, 0.3], "loud": 36.0, "snd": "p57", "third": "pistol", "pierce": 0.7,
		"how": "Small, very fast bullets: armour hardly stops them. Twenty in the magazine."},
	"wheel": {"name": "Big Iron, .500 revolver", "dmg": 140.0, "far": 0.6, "rpm": 105.0, "auto": false, "mag": 5, "spare": 5, "reload": 2.9,
		"hip": 2.4, "aim": 0.22, "kick": [4.6, 1.1], "loud": 52.0, "snd": "wheel", "third": "pistol",
		"how": "Five shots, and every one of them settles it. Reloading takes a while."},
	"gl40": {"name": "40 mm launcher", "dmg": 165.0, "far": 1.0, "rpm": 40.0, "auto": false, "mag": 1, "spare": 2, "reload": 2.4,
		"hip": 1.6, "aim": 0.3, "kick": [2.2, 0.5], "projectile": "shell40", "blast": 5.2, "speed": 62.0, "loud": 40.0, "snd": "gl40", "third": "rifle",
		"how": "It flies in an arc: aim a bit above what's far away. Opens walls and brings down towers."},
	"hmg": {"name": "Heavy Machine Gun", "dmg": 62.0, "far": 0.9, "rpm": 520.0, "auto": true, "mag": 999, "spare": 0, "reload": 1.0,
		"hip": 0.5, "aim": 0.35, "kick": [0.3, 0.3], "loud": 60.0, "snd": "mg", "third": "lmg", "how": "Never empty, but it gets hot: short bursts."},
	"aa": {"name": "Anti-Air Gun", "dmg": 70.0, "far": 1.0, "rpm": 640.0, "auto": true, "mag": 999, "spare": 0, "reload": 1.0,
		"hip": 0.4, "aim": 0.3, "kick": [0.3, 0.3], "loud": 60.0, "snd": "mg", "third": "lmg", "how": "Aim ahead of what flies. Short bursts, or it gets too hot."},
	"launcher": {"name": "Rocket Launcher", "dmg": 260.0, "far": 1.0, "rpm": 40.0, "auto": false, "mag": 1, "spare": 4, "reload": 3.2,
		"hip": 2.0, "aim": 0.2, "kick": [3.0, 0.8], "projectile": "rocket", "blast": 5.5, "loud": 65.0, "snd": "", "third": "at_rocket",
		"how": "Blows holes in walls, and people behind them. Stand well back from what you hit."},
}
const GRENADE := {"dmg": 190.0, "blast": 6.5, "fuse": 3.2, "speed": 17.0}
const SATCHEL := {"dmg": 600.0, "blast": 9.0}
## From behind, or somebody who hasn't noticed you: one stab. In a fight it takes two.
const KNIFE := {"dmg": 70.0, "reach": 2.3, "every": 0.75, "hit_at": 0.17}
const DRUM := {"dmg": 240.0, "blast": 6.5}

## Armour takes this share of a bullet or a blast until it's used up. It doesn't grow back: green boxes have more.
const SOAK := {"bullet": 0.7, "blast": 0.45}
const SOAK_PLATES := {"bullet": 0.9, "blast": 0.5}        # the armoured soldier: aim for the head

## Who carries what. `body` = the soldier model's class (scripts/data/game_data.gd CLASSES).
const KIT := {
	"rifleman": {"name": "Rifleman", "guns": ["rifle", "pistol"], "armor": 60.0, "grenades": 4, "hp": 100.0, "speed": 1.0, "body": "assault",
		"desc": "The all-rounder. Assault rifle, pistol, four grenades."},
	"heavy": {"name": "Heavy Gunner", "guns": ["mg", "launcher", "pistol"], "armor": 120.0, "grenades": 2, "hp": 135.0, "speed": 0.88, "body": "heavy",
		"desc": "Slow and tough. Machine gun, rocket launcher, pistol."},
	"sniper": {"name": "Sniper", "guns": ["sniper", "smg", "pistol"], "armor": 30.0, "grenades": 2, "hp": 85.0, "speed": 1.06, "body": "scout",
		"desc": "Quick and quiet. Sniper rifle, submachine gun for close up, pistol."},
	"engineer": {"name": "Engineer", "guns": ["shotgun", "pistol"], "armor": 70.0, "grenades": 3, "hp": 100.0, "speed": 1.0, "body": "engineer", "satchels": 3,
		"desc": "Opens doors that aren't there. Shotgun, pistol, bomb packs."},
	"medic": {"name": "Medic", "guns": ["smg", "pistol"], "armor": 50.0, "grenades": 2, "hp": 100.0, "speed": 1.04, "body": "assault",
		"desc": "Gets people back up twice as fast. Submachine gun, pistol."},
	# Scorn's army
	"e_rifle": {"name": "Rifleman", "guns": ["rifle"], "grenades": 1, "hp": 80.0, "speed": 0.95, "body": "assault"},
	"e_mg": {"name": "Machine gunner", "guns": ["mg"], "grenades": 0, "hp": 115.0, "speed": 0.8, "body": "heavy"},
	"e_sniper": {"name": "Sniper", "guns": ["sniper"], "grenades": 0, "hp": 65.0, "speed": 0.95, "body": "scout"},
	"e_rocket": {"name": "Rocket soldier", "guns": ["launcher", "smg"], "grenades": 0, "hp": 85.0, "speed": 0.9, "body": "heavy"},
	"e_car": {"name": "Armoured car", "guns": ["mg"], "hp": 620.0, "speed": 1.0, "body": "heavy"},
	"e_heli": {"name": "Helicopter", "guns": ["mg"], "hp": 900.0, "speed": 1.0, "body": "heavy"},
	"e_drone": {"name": "Drone", "guns": ["smg"], "hp": 46.0, "speed": 1.0, "body": "assault"},
	"e_truck": {"name": "Troop truck", "guns": [], "hp": 430.0, "speed": 1.0, "body": "heavy"},
	"e_armor": {"name": "Armoured soldier", "guns": ["rifle"], "grenades": 1, "hp": 100.0, "armor": 260.0, "plates": true, "speed": 0.78, "body": "heavy"},
	"e_storm": {"name": "Raider", "guns": ["smg"], "grenades": 2, "hp": 85.0, "speed": 1.08, "body": "engineer"},
}

const WALK := 4.2
const RUN := 6.3
const CROUCH := 2.1
const JUMP := 4.3
const HEAD := 3.0                # a hit to the head does this many times the damage
const BLEED := 40.0              # a wounded soldier has this long (s)
const REVIVE := 3.4              # holding E this long gets somebody back up (a medic: half)

## hurt = how much of an enemy's damage people take; aim = enemies' aiming error (x); react = seconds before they shoot;
## heal = seconds without a hit before your health comes back; squad = damage your squad takes; many = how many enemies come;
## at_once = how many of them may shoot at you at the same time.
const LEVELS := {
	"easy": {"hurt": 0.24, "aim": 2.7, "react": 1.3, "heal": 3.0, "squad": 0.1, "many": 0.6, "at_once": 1},
	"normal": {"hurt": 0.38, "aim": 1.9, "react": 1.0, "heal": 4.0, "squad": 0.16, "many": 0.72, "at_once": 2},
	"hard": {"hurt": 0.75, "aim": 1.15, "react": 0.55, "heal": 6.5, "squad": 0.36, "many": 1.0, "at_once": 4},
}

const CALL_SIGNS := ["Smokey", "Death Stalker", "Iron Duck", "Night Owl", "Thunder Toad", "Red Badger", "Sandman", "Ghost Pepper",
	"Lucky", "Hammerhead", "Wild Card", "Frostbite", "Big Tuna", "Rattler", "Stonewall", "Mad Moose", "Silver Fox", "Boomer",
	"Quicksand", "Midnight"]


static func call_signs(n: int, rng: RandomNumberGenerator) -> Array:
	var pool := CALL_SIGNS.duplicate()
	var out := []
	for i in n:
		var k := rng.randi() % pool.size()
		out.append("%s %d" % [pool[k], rng.randi_range(1, 999)])
		pool.remove_at(k)
	return out


## Damage left after `d` metres.
static func falloff(g: Dictionary, d: float) -> float:
	return lerpf(1.0, float(g["far"]), clampf((d - 12.0) / 108.0, 0.0, 1.0))


static func state(id: String) -> Dictionary:
	var g: Dictionary = GUNS[id]
	return {"id": id, "g": g, "ammo": int(g["mag"]), "spare": int(g["mag"]) * int(g["spare"]), "cool": 0.0, "reload": 0.0, "heat": 0.0}
