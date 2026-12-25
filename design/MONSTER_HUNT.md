# Monster Hunt: eight hunts for Hold the Line

You, your fire team of four, a map you know, and something very big. About 5 to 8 minutes. All names and looks are our own.

**Every hunt goes the same way:** a short way in (under a minute) with signs of it, each one closer than the last. Then you see it, in a
moment to remember (a few seconds of film with its name, Space skips). Then three phases, each in another part of the map, each a checkpoint.
Then it's beaten, and your team stands there and watches it go. Nobody is butchered: animals give up and go home, the rock giant and the
machine fall apart, and there's no blood on any of them in either version.

**Every fight has one trick**, learnt by playing: one short sentence on the screen, and your team says it on the radio. Without the trick it
goes slowly, and a phase never ends without it. The rifle always counts at the weak spot. Attacks are announced: it winds up (you see it and
hear it), the ground goes red where it lands, then it lands. Houses shelter you, not for ever: walls break.

| | Where | First seen | Attacks | Weak spot | The trick | The end |
|---|---|---|---|---|---|---|
| **1 Scorchjaw**, the fire lizard, 14 m tall | Harbour (1): square, Main Street, quay, sea | Smoke puffs over the roofs. The "red rocks" in the square are breathing. You have to stick a beeper on his nose. An eye opens. | Fire breath (a fan: get behind a wall). Tail sweep (behind him). Fireballs (circles, far away). Stamp. | The ember spikes on his back open after he has breathed fire; his throat when he's stunned. | **He eats fuel tanks. Shoot the tank when it's in his mouth.** Every fire costs him fuel, so he has to come and eat. | No fire left, only hiccups. He slides into the sea and swims home; the spikes go out one by one. |
| **2 Thunderback**, the giant ape, 11 m | Rooftops (2): from house to house | Drumming. Tiles slide off a roof. He's sitting on the highest one, against the sun, with a tram in his lap. | Leap (his shadow grows on the ground). Throws chimneys. Two-fisted pound (a ring: jump or get off the roof). | The glowing scar on his chest, hidden by his arms. | **He hates noise. Ring a tram bell or the siren (hold E) and he covers his ears.** Each one works once, then he comes to break it. | He sits down, out of breath, takes the heavy gunner's helmet for a hat and falls asleep round the tower. |
| **3 Old Granite**, the rock giant, 13 m | Avalanche Station (3): station, slope, frozen lake | You take cover behind a big rock. The rock stands up. | Rolls boulders down the slope (lanes). Quake (a ring that runs outwards). Slam with a slab of roof. | The blue crystal in his chest. Bullets bounce off everything else. | **He's heavy and the ice isn't. Get him onto it, then blow it.** Ice shelves over the station work the same way. He's stuck to the chest: the crystal is right in front of you. | He falls apart into ordinary rocks. The light goes out; a marmot sits down on top. |
| **4 The Burrower**, the sand worm, 45 m long | Canyon Road (6), on sand; rock is safe | A truck drives past. The sand opens. No truck. | Bursts up under you (the ground trembles first). Slams down full length (a lane). Spits rocks. | Its glowing mouth, only when it's up. | **It hunts by ear. Stand still and it loses you. Leave it a bomb pack: the pack beeps, it swallows it, press B.** Drums and grenades call it too. | A burp of smoke, a sulk, and a ripple in the sand going off to the horizon. |
| **5 Riverlong**, the giant anaconda, 45 m long | Sloth Border (7): huts on stilts and the river | You walk along a fallen trunk to cross the mud. The trunk moves. | Strike (a lane straight at you). Ring: it lies down round your hut and squeezes. Out of the river with a wave. | The pale throat, only when its teeth are stuck. | **Stand in front of a thick tree, wait for the strike, jump aside.** Teeth in the wood, five seconds. | Flash the sloth, very slowly, gives it the slap of its life. It floats away down the river; two parrots think it's a log. |
| **6 Duskwing**, the moth, 24 m wide | Lights Out (12): the lamps of the lab in the polar night | The northern lights go dark in one place, and the place has wings. | Dive (a lane). Gust (knocks you over, puts lamps out). Glittering dust (you get slow and sleepy: get out of it). | Its glowing head, only on the ground. | **It comes to the light. Switch on the lamp beside the high-voltage mast.** It flies into the wires and drops. Lamps off = it can't find you. | You fire one flare over the ice. It follows it up to the biggest lamp there is, the moon. |
| **7 The Stacker**, Scorn's harbour crane gone wild, 18 m on four legs | Container Port (9) | "PLEASE STAND CLEAR." A crane picks up your car, puts it neatly in a stack, and turns round to look for more cargo. | Drops containers (a square shadow). A claw on a cable that chases you. Hot steam round its feet. | Its four lamp eyes blind it; its core once a leg is off. | **Every machine has a red button. This one has four, one on each leg.** Shoot out its lamps, run underneath, hold E. | "THANK YOU FOR YOUR PATIENCE." It folds up like a deckchair and puts the last box down gently. |
| **8 The Ember Queen**, the dragon, 30 m wide | The Fortress (13) and its volcano: beach, walls, keep | The smoke over the volcano opens two eyes. | A line of fire along a wall. Dive and grab. On the ground: tail, wings, and fire like Scorchjaw's, only bigger. | The bright cracks in her chest, only when her fire is out. | **Put her fire out: the fort's water tanks, when she's under one.** (Lotus the elephant brings the last bucket.) And then the real trick: Scorn stole her egg. It's in the keep. Carry it out. | She stops. She takes the egg, looks at every one of you, and flies up to the crater. The mountain goes quiet. |

**Why they're here** (Home Plate knows a little more each time): Scorn's people dug, drilled and drained where they shouldn't have, and woke
things up. Nobody blames the monsters. The Stacker is the only one that Scorn built, and the only one nobody is sorry for.

## How it's built

- `scripts/line/beasts.gd`: the table, one row per hunt: map, size, health, attacks, words. Balance starts here. A row with `attacks` and a
  `hunt_<id>.gd` counts as ready (`Beasts.ready(n)`).
- `scripts/line/beast.gd`: one brain and body for all of them. A unit like a fighter (`take_hit`, `chest()` = where to aim now), hit shapes
  that follow the model's `Hit_` nodes, phases, attacks (wind-up, red on the ground, hit, rest), stun, weak spots, a tail that comes round
  corners the way the body went, legs that push people aside without ever pushing them through a wall. What's special is in `beast_<id>.gd`.
- `scripts/line/beast_ways.gd`: where something that wide can walk: a coarse grid of the map, made when the hunt starts.
- `scripts/line/mission_hunt.gd`: films, dangers (who's in one, and which way is out), checkpoints, the bar on the screen, the end, coins.
  A hunt's own story is in `hunt_<id>.gd`.
- Red on the ground: `circle`, `fan`, `ring` (a hole in the middle), `lane`. Your team runs out of it, and shouts what's coming.
- Everybody down: this phase again. It leaves you alone for six seconds, and part of what you'd done to it still counts.
- A phase never ends before the trick has worked once (`tricked`): the last tenth of it waits.
- `Settings.blood` changes nothing here: monsters don't bleed in either version.
- `scripts/line/trophies.gd`: a little one of everything you've beaten on the shelf in the team room.
- Tests: `scripts/dev/hunt_show.gd` (pictures; `--perf` what it costs), `scripts/dev/hunt_check.gd` (the real keys and the corner cases),
  whole hunts with `--line-mode=hunt --hunt=N --line-auto --probe` (`--auto-skill=6`: aims like a beginner; `--line-step=2..4 --hunt-stop=3..5`:
  one phase only).
