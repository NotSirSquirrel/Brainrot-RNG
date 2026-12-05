# Brainrot RNG: Design Document

Sol's RNG–style rolling, cutscenes and UI merged with Steal a Brainrot–style
plots and stealing. Visual fidelity is the headline feature: every Brainrot,
from 1 in 2 to 1 in 999,999,999,999, must look distinct when equipped.

Status key: **Built** = in this repo; **Next** = designed here, not built yet.

---

## 0. Architecture

Rojo project (`default.project.json`):

| Path | Lives in | Purpose |
| --- | --- | --- |
| `src/shared/BrainrotData.luau` | ReplicatedStorage.Shared | Roster, tiers, biomes, formatting |
| `src/shared/RNG.luau` | ReplicatedStorage.Shared | Pure float-based roll + luck math |
| `src/server/init.server.luau` | ServerScriptService.Server | Bootstraps services |
| `src/server/Services/RollService.luau` | ServerScriptService.Server | Rolls, luck, inventory, remotes, announcements |
| `src/server/Services/BiomeService.luau` | ServerScriptService.Server | 10–15 minute biome cycle |
| `src/server/Services/DataService.luau` | ServerScriptService.Server | Saving and loading progress (DataStores) |
| `src/shared/SaveData.luau` | ReplicatedStorage.Shared | Save shape, clean-up, versions and the session lock |
| `src/server/Util/RateLimit.luau` | ServerScriptService.Server | Per-player token buckets |
| `src/client/init.client.luau` | StarterPlayerScripts.Client | Client bootstrap, roll queue |
| `src/client/UIKit.luau` | StarterPlayerScripts.Client | Tweens, shadows, strokes, gradients, camera-shake mixer |
| `src/client/RollHUD.luau` | StarterPlayerScripts.Client | Roll / Auto / Quick bar, luck pill, bonus pips, biome pill |
| `src/client/Cutscenes.luau` | StarterPlayerScripts.Client | Spin, star cutscenes, reveal, result card |
| `src/client/AuraRenderer.luau` | StarterPlayerScripts.Client | Equipped auras on every character |
| `src/client/Announcer.luau` | StarterPlayerScripts.Client | Chat announcements, global banner |

**Security model.** The server owns every roll, the inventory, luck, cash and
pacing. Clients send four requests (`RequestRoll`, `SetSetting`,
`EquipBrainrot`, `UpgradeStorage`). Each handler is rate-limited and validates
type → range → permission → plausibility. Auto-Roll runs on the server, so a
modified client cannot roll faster than the cutscene timings allow.

**Aura replication.** The server sets one attribute,
`Character:GetAttribute("Brainrot") = id`. Every client builds every
player's aura locally from it, so effects cost no bandwidth and nobody
can spoof one.

---

## 1. Core RNG (Built)

### Rolling
- Bottom-center **Roll** button; **Auto Roll** and **Quick Roll** toggles on either side.
- Quick Roll skips the name spin. Star cutscenes for 1 in 1,000 and above still play.
- The server reserves time for each roll (spin + cutscene). The next roll
  cannot start before that time ends. The HUD shows this as a draining bar
  on the Roll button.

### Luck math
```
luck = (1 + Σ additive) × Π multiplicative × (2 on every 10th roll) × (mega-potion, one roll)
```
- Additive: gauntlets (permanent, per hand slot), Easy Obby +0.3 / Hard Obby +0.5 (60 s), steal boost.
- Multiplicative: Rizz Potions, VIP (x1.2) and VIP+ (x1.25) game passes.
- Re-applying a buff from the same source refreshes its timer instead of stacking.
- Every 10th roll is a **2x Bonus Roll**. Ten pips track progress, and the button turns gold before the bonus roll.

### Float-based roll (the 32-bit fix)
`math.random(1, n)` is limited to 32-bit integers (max 2,147,483,647), and the
roster goes to 999,999,999,999. `RNG.roll` never uses integer ranges:

1. Each Brainrot gets weight `1 / max(2, rarity / (luck × nativeMultiplier))`.
2. Draw one uniform float `u ∈ [0, 1)` (`Random:NextNumber()`, the seeded
   equivalent of `math.random()`) and compute `target = u × totalWeight`.
3. Walk the cumulative sum **rarest first** and return the first item whose
   cumulative weight exceeds `target`.

Precision: the rarest slice is 1e-12 of ~3.14 total weight, about
3.2e-13 relative. A double resolves about 1.1e-16, so the slice is
roughly 2,900× wider than the float's resolution. Summing rarest first keeps
the tiny weights next to zero, where absolute error is smallest.

Luck divides rarity but never below 1 in 2. That moves probability toward
rare items without letting commons "overflow".

> **Odds labels vs true odds.** In one weighted pool, an item's true chance is
> `weight / totalWeight`. With this roster the total weight is about 3.14 at
> luck 1, because the commons' labels add up to more than 100%. So "1 in 1,000"
> actually lands about 1 in 3,141. `RNG.chanceOf` returns the exact value for a
> "true odds" tooltip. Sol's RNG avoids this by checking items one at a time
> from rarest to most common (`u < luck / rarity`, also float-based). That
> makes rare labels essentially exact. Switching is a small change inside
> `RNG.roll` if you want labels to be literal.

### Inventory
- Duplicates stack (needed for crafting). Storage counts **distinct** Brainrots.
- Storage starts at 30 slots, +10 per upgrade, with 25 upgrades. Each costs `250 × 1.6^level` cash.
- Storage+ adds 50 slots. Slot maths, sell values and number text live in `src/shared/Storage.luau`.
- **Selling**: deleting a Brainrot pays `max(1, floor(sqrt(N) / 2))` cash per copy (N is its "1 in N"). Deleting your last equipped copy unequips it.
  Selling is how you earn cash for more slots.
- **Auto-delete below N** (Settings tab): rolls under 1 in N are sold straight away and rolling carries on.
- **Auto-Equip above N**: a new roll of at least N that is rarer than the current one is equipped (0 turns this off).
- A new Brainrot that doesn't fit in a full storage is sold too.
- Outcomes shown on the result card: `EQUIPPED!`, `AUTO-DELETED +$x`, `STORAGE FULL - SOLD $x`, `BONUS ROLL`, `NATIVE BIOME`.
- Window (`src/client/InventoryUI.luau`, INVENTORY button by the roll button):
  - **Inventory** tab: storage bar with Buy Slots, a grid of 3D pictures (rarest first), and a detail panel with Equip, Delete 1 and Delete All (asks to confirm).
  - **Settings** tab: auto-delete and auto-equip choices, plus a custom auto-delete number.

### Server API for other systems
`RollService.addBuff`, `setGear`, `queueSingleRollPotion`, `addCash`,
`addIncome` (use this for base income so 2x Cash applies),
`consumeBrainrot`, `getProfile`, `getDisplayLuck`.

---

## 2. Cutscenes & star screens (Built)

| Rarity | Server reserves | Sequence |
| --- | --- | --- |
| < 1,000 | 2.4 s spin | Name spin slows down (names weighted like real rolls) → result card pops with a Back-eased scale. |
| 1,000–99,999 | +4.6 s | Spin ends on "? ? ?" glowing in the star colour → screen fades to black with a vignette → 4-point star scales in, spins faster and faster, pulses → "inhale" → bass drop: white flash, shards, two shockwave rings → big reveal (tier, name with flowing gradient, odds). |
| 100,000–9,999,999 | +7.4 s | Same, longer: 8-point star with a counter-rotating back star, growing UI + camera shake, screen particles themed by native biome, 3D particle burst at your character, server-wide chat message. |
| 10,000,000+ | +14 s | Stage 1: letterbox, world desaturated and tinted, three scripted camera shots (low hero angle → side sweep → push-in) with 3D bursts. Stage 2: glitching star with RGB-split ghost copies, jitter and scanlines. Stage 3: double shatter, long reveal, theme music. Every server gets a global chat line and a sliding banner. |

**While a panel is open** (Inventory, Store or Forge, e.g. checking settings
during auto roll), results don't cover it: a small result card shows at the
top of the screen instead, and the star cutscenes are skipped. Only Global
rolls (1 in 10 million and rarer) still play in full.

The stars are made only from UI frames (rays tapered with gradients, layered
glow discs, a stroked core), so no image uploads are needed. Sounds are optional: set asset ids in
`SOUNDS` at the top of `Cutscenes.luau` (Tick, Reveal, RareReveal, Riser,
BassDrop, Shatter, Glitch, GlobalTheme).

Announcements wait until the roller's own reveal has finished, so nobody spoils it.

---

## 3. Auras (Built)

Each tier keeps every layer of the tiers below it:

| Tier | Adds |
| --- | --- |
| Common | Sparkle ParticleEmitter from the torso volume (3-stop ColorSequence, swelling SizeSequence), PointLight |
| Uncommon | Trail |
| Epic | Highlight (pulsing outline), smoke wisps at the feet, 2 orbiting neon motes |
| Legendary | Twisting helix Beams (animated attachments + curve), rising light-pillar particles, 3 motes |
| Mythic | 5 motes with their own trails, denser emission |
| Transcendent | 4-mote ring + 4-mote crown; **localized** ColorCorrection + Bloom and a gentle camera rumble that fade in as your camera gets within 80 studs |

Native-biome themes: **Rave** hue-cycles every layer, **Glitch** flickers the
light and outline and jitters the motes, **Ohio Fog** adds heavy smoke, **Grimace Storm**
adds fast sparks, and **Sigma Eclipse** adds a dark core.

Highlights are capped at 24 per client (the engine limit is 31).

**Companion and pictures.** The equipped Brainrot floats behind its owner.
It follows with a little lag, bobs, turns to face the camera, and has its name
above it. When you roll one, a spinning 3D picture of it appears above the
result card, and a bigger one appears in the star reveal.

Every Brainrot has a built 3D figure (`src/client/BrainrotFigure/`). They all
share one smooth style from `Kit.luau`: rounded boxes, capsules, stretched
spheres, big glossy eyes and round mitten hands, so the roster looks like one
family.
`src/shared/BrainrotLooks.luau` reads its name and picks what it is:

- **Italian crew**, built to follow the original memes: blue shark on three
  legs in sneakers, wide-eyed wooden log with a baseball bat, crocodile bomber
  plane with propellers and bombs, leafy monkey-faced creature with huge feet,
  coffee-cup ninja with two katanas, ballerina with a cappuccino head,
  elephant-headed cactus in sandals holding a clock, chimp in a peeled banana.
- **Mascots** (`Mascots.luau`, slang words and famous people): a round chibi
  body acting out its name. Fanum Tax steals fries with a fork, Touch Grass
  stands on grass, L Ratio and W Mans hold up an L and a W, Yap is all mouth
  with speech bubbles, Simp has heart eyes and flowers, Locked In wears a
  headset and holds a padlock, Ohio ones have a third eye and corn, Kobe has a
  basketball and the number 24, Jenny holds up 8675309. Each one is listed in
  `BrainrotLooks.MASCOTS`, and a test checks none is missing.
- **Legends** (`Legends.luau`, everything rarer than 1 in a million): one-off
  showpieces on a glowing pedestal, such as a black hole with an accretion
  disc, a towering slot machine spilling coins, a matrix figure in code rain,
  a crashed monitor surrounded by error windows, a six-winged Omega, a stone
  chad statue cracked with light. Listed in `BrainrotLooks.LEGENDS`.
- **People** not in the mascot list: chiselled chad, grey NPC (yellow noob).
- **Creatures**: toilet with a head, purple blob (with a shake), ogre, frog,
  pig in a suit, rat, dog, cat in a floppy hat, bear, dabbing gorilla, wolf.
- **Things**: camera / speaker / TV / computer heads on suits, calculator,
  slot machine, giant eyeball, living flame, ringed planet, a creature
  holding up its glowing number (67, 9001, 404, π...), backrooms ghost.

Names also add accessories (sunglasses, chef hat, headset, horns, gold chain,
cap, top hat, mic, money). Colours come from the Brainrot's star colour.
Every Brainrot is the same height (3.2 studs), except the extremely rare ones:
from 1 in a million they grow, 2.5x at 1 in 10 million, up to 6x for the
rarest. Their companion floats further out so it never swallows you.
Rarer tiers also get extras from `src/shared/FigureStyle.luau` (Legends keep
their own look and only get the glow):

| Tier | Extras |
| --- | --- |
| Epic | Sparkles round the head |
| Legendary | Crown, glow |
| Mythic | Crown, glow, wings |
| Transcendent | Halo, glow, wings, shimmering shell |

For real art, put a Model named after the Id, for example `skibidi_toilet.rbxm`,
in `assets/BrainrotModels`. It replaces the built figure everywhere.
Author these with PBR `SurfaceAppearance` for realistic memes, or with Neon / ForceField
materials for the stylized god tiers.

**Animations.** `BrainrotData.TierAnimations` holds idle/walk ids per tier. On
equip, the local player's `Animate` script values are swapped, and the defaults
come back when unequipped.

---

## 4. Map (Hub built; bases and spawns next)

### Main Hub (Built)
A terrain island with a sandy beach and the ocean all round, rolling hills, a
pond with a dock and lily pads, round and pine trees, and hundreds of flowers,
bushes, rocks and mushrooms. In the middle is a round stone plaza with the
spawn, lamp posts hung with bunting, benches, flower planters, stone arches
over each path, and a spinning roll crystal. The island has rounded corners,
short grass, and stone or earth under paths and buildings so grass doesn't poke through. Future lighting with bloom, sun
rays, soft clouds and warm colour grading (`src/server/Services/Landscape.luau`).

`src/shared/MapLayout.luau` holds the layout as data, and `MapService` builds it
when the server starts. Because it is built by script, the map shows up when you
press Play, not in edit mode.

- **Easy Obby** (north): 12 jumps that zigzag and climb, with two narrow planks and two small pads.
  Touching the grass under the course ends your run. The reward is +0.35 luck for 90 s.
- **Hard Obby** (east): 29 near-max jumps on tiny pillars and thin beams, climbing about
  30 studs over lava in three switchbacks. Lava sends you back to the start. The reward is +1 luck for 180 s.
- Walk through the start pad (or land on the first jumps) and you get a "GO!" message. Then touch the CLAIM LUCK button at the end.
  - The server pays only if you started the obby and took at least the minimum time a real run needs (7 s easy, 13 s hard).
  - You must also land on the jumps in order (skipping one at a time is allowed) up to the last one or the one before it.
  - Then it teleports you back to the hub.
- Every jump is checked against the default jump height and walk speed (`MapLayout.maxGap`), so each one can be made.

### Areas (Built)
Three spots to explore, each with a sign (`MapLayout.AREAS`, built by `Landscape.buildAreas`):
- **Crystal Grove** (north-east): a ring of standing stones with glowing runes round a cluster of neon crystals and drifting sparkles.
- **Lighthouse Point** (west): a striped lighthouse with a turning beam, and a pier out to sea with a rowboat.
- **Blossom Garden** (south-east): pink blossom trees dropping petals round a gazebo, with stepping stones and lanterns.

### Secrets (Built)
Each secret's orb gives +0.2 luck for 120 s. Your first find of each is announced, for example "SECRET FOUND! (2/3)".
- **Hidden Cave** (west): a rock with a room inside. Glowing mushrooms mark the one
  wall panel you can walk through.
- **Sky Perch** (north-west): faint glass steps spiral up a rock pillar to a tiny island.
- **Wishing Well** (south-east): jump in and you drop into a room under the map,
  with a pad to get back up.

### The Forge (Built)
A small blacksmith's hut that faces the spawn, with its own path to the door: stone floor, timber walls, a
smoking chimney, glowing hearth, anvil and rack. **Smith Gronk** hammers
away at the anvil (sparks fly). Talk to him (E) to open the Forge window.

Melt down Brainrots you rolled, plus **materials** you find around the map,
to forge gauntlets of permanent luck. Paying spends your commonest Brainrots
of each tier first, and never your last copy of the one you have equipped.
You keep every gauntlet; wear one at a time. The window scrolls, shows your
materials along the top, and each recipe line goes green or red. Pressing
Forge when you're short tells you what's missing and where to find it.

**Wearing it.** The worn gauntlet fits your arm: a glove wraps the hand
(fingers, knuckle plate, thumb, gem on the back) and a bracer wraps the
forearm, each sized from your real body parts and welded to them (R15 hand
and lower arm; on R6 the bottom of the arm). Better ones add knuckle spikes,
fins, sparkles, a crown of gems on the cuff and orbiting rings; Lava burns,
Sky has little wings, Blossom has a flower. The same model
(`src/shared/GauntletModel.luau`) is used for the Forge window pictures and
the two-shelf rack in the hut.

| Gauntlet | Luck | Brainrots | Materials |
| --- | --- | --- | --- |
| Iron | +0.15 | 15 Common | |
| Gold | +0.3 | 30 Common + 5 Uncommon | 5 Scrap |
| Blossom | +0.45 | 12 Uncommon | 6 Petal, 4 Scrap |
| Sigma | +0.6 | 20 Uncommon + 3 Epic | 10 Scrap, 4 Corn |
| Crystal | +0.8 | 5 Epic | 8 Crystal, 3 Sea Glass |
| Rizz | +1.0 | 8 Epic + 1 Legendary | 10 Petal, 2 Star |
| Ohio | +1.25 | 10 Epic + 2 Legendary | 15 Corn, 2 Cave Gem |
| Lava | +1.5 | 3 Legendary | 6 Ember, 20 Scrap |
| Skibidi | +2.0 | 3 Legendary + 1 Mythic | 4 Ember, 4 Star, 6 Sea Glass |
| Sky | +2.5 | 5 Legendary + 1 Mythic | 6 Feather, 15 Crystal |
| Wishing | +3.0 | 2 Mythic | 6 Wish Coin, 5 Cave Gem, 15 Petal |
| Cosmic | +4.0 | 8 Legendary + 3 Mythic | 10 Feather, 10 Wish Coin, 10 Ember, 8 Cave Gem, 6 Star, 20 Crystal |

**Materials** (`src/shared/Materials.luau`, server `MaterialService`, client
`MaterialClient`). Glowing pickups that bob and turn; walk into one to take
it. It then vanishes for you only and grows back after its respawn time.
You get a "+1" pop, and materials are saved.

| Material | Where | Respawn |
| --- | --- | --- |
| Scrap Metal | West meadow, paths, quiet corners | 60 s |
| Blossom Petal | Blossom Garden | 90 s |
| Ohio Corn | Round the pond | 90 s |
| Crystal Shard | Crystal Grove | 120 s |
| Sea Glass | Lighthouse Point | 120 s |
| Obby Star | End of the Easy Obby | 180 s |
| Lava Ember | Hard Obby (two platforms over the lava, and the finish) | 180 s |
| Cave Gem | Inside the Hidden Cave | 240 s |
| Sky Feather | Top of the Sky Perch | 240 s |
| Wish Coin | The room under the Wishing Well | 300 s |

Data in `src/shared/Forge.luau`, server in `ForgeService`, window in `src/client/ForgeUI.luau`.

### Checks
- `tests/specs/Forge.spec.luau` checks prices and which Brainrots get spent.
- `tests/specs/Materials.spec.luau` checks every spot is on the island and every recipe uses real materials.
- `tests/studio/ForgeService.spec.luau` checks forging (including materials), wearing and bad requests in Studio.
- `tests/specs/MapLayout.spec.luau` checks every jump against the default character's jump.
  It uses a 20% safety margin, so no jump is impossible.
  It also checks that everything is on the island, that the spawn and paths are clear, and that the rewards match this section.
- `tests/studio/MapService.spec.luau` checks that rewards go only to real runs.

### Base Zone (tycoon)
- 8 plots around the hub. A player claims one on join, and it is released when they leave.
- Pedestals unlock with cash. Placing a Brainrot (from inventory, not consumed)
  generates passive cash per second, scaled by `log10(rarity)`.
- **Steal**: walk into another player's plot, hold E for 3 s on a pedestal. You
  get a *temporary copy* with a timed buff (cash per second + `StealBoost` additive luck,
  about 90 s). The owner loses nothing and sees an alert. Steals have a per-player cooldown
  and a per-pedestal cooldown, and are checked server-side with distance + plot ownership.

### Spawns
Server-spawned pickups at random hub points, claimed on the server when touched (with a distance check):
- **Prime Bottle**: +25% WalkSpeed for 30 s.
- **Rizz Potion**: `Multiplicative 1.5` luck for 120 s.
- **Coins**: cash.

---

## 5. Crafting: The Rizzler's Workshop (Next; gauntlets now come from the Forge)

An NPC with a ProximityPrompt that opens a recipe UI. Recipes consume duplicates
through `RollService.consumeBrainrot` and cash.

| Item | Slot | Example recipe | Effect |
| --- | --- | --- | --- |
| Skibidi Gauntlet | Left hand | 25× Skibidi, 10× Skibidi Toilet, 1× Cursed Skibidi | +0.5 luck |
| Sigma Device | Right hand | 50× Sigma, 5× Gigachad, 1× Make a Wish Sigma | +0.8 luck |
| Ohio Reactor Glove | Right hand | 3× Earth-616 Ohio, 1× King of Ohio | +2 luck, x1.5 in Ohio Fog |
| Mega Rizz Potion | Next roll | 100× Rizz, 10× Rizzler | x10 luck for one roll |
| Singularity Potion | Next roll | 5× Locked In, 1× Reverse Singularity | x100 luck for one roll |

Gauntlets use `setGear`, and mega-potions use `queueSingleRollPotion`.

---

## 6. Biomes (Built)

Every 10–15 minutes the server switches to a different biome. The current
biome and its end time are replicated as attributes on ReplicatedStorage.

| Biome | Native boost | Pick weight | Look |
| --- | --- | --- | --- |
| Normal | — | 40 | Clear sky |
| Ohio Fog | 5x | 14 | Dense green-grey fog, drifting mist |
| Sigma Eclipse | 8x | 10 | Dark golden evening sky, rising embers |
| Grimace Storm | 6x | 12 | Purple rain, lightning flashes |
| brainrot.exe Glitch | 10x | 8 | Washed-out colours, RGB flickers, floating pixels |
| Brainrot Rave | 7x | 16 | Night time, colour-cycling light, confetti |

**BiomeVisuals** (client) fades the sky, light, fog and colour grade into the
new biome over 4 s and starts its weather in two invisible boxes that follow
the camera (rain/confetti/pixels above, mist/embers around). It is purely
local. **AmbientLife** (client) adds butterflies over the meadows and the
Blossom Garden, glowing wisps in the Crystal Grove and dragonflies at the
pond; they only move when the camera is near. Companions blink, and every few
seconds do a hop with a spin.

---

## 6d. Rewards and friends (Built)

Reasons to come back, stay longer and bring friends. Data in
`src/shared/Rewards.luau`, handed out by **RewardsService**, shown by
**RewardsUI** (INVITE, DAILY and GIFTS buttons on the left, one Rewards window).

- **Daily streak**: claim once per UTC day. Coming back the next day grows
  the streak, missing a day resets it to Day 1. Seven reward cards repeat;
  Day 7 is the big one ($5000, rare materials, x2 luck for 15 min). The
  streak and last claim day are saved (`Daily` in the save).
- **Playtime gifts**: 8 presents unlock at 2, 5, 10, 15, 25, 40, 60 and 90
  minutes of one session. Cash, materials and timed luck. Per visit.
- **Friend boost**: every Roblox friend in your server gives +10% luck, up
  to +50%. Counted on the server (`IsFriendsWithAsync`, cached) and added as
  a "Friends" gear slot, so it shows in the luck pill.
- **Invite**: the INVITE button opens Roblox's invite prompt. When a friend
  joins from your invite (`GetJoinData().ReferredByPlayerId`) while you're in
  the server, you get $500 and +50% luck for 10 minutes.

---

## 6b. Game passes (Built)

These follow Sol's RNG: luck passes, quality-of-life passes for rolling, and storage. Cash is doubled instead of a second luck tier.
The catalog lives in `src/shared/Gamepasses.luau` and the README has the price table.

- **GamepassService** (server) is the only source of truth. It checks
  `UserOwnsGamePassAsync` on join, with retries, and grants a pass on
  `PromptGamePassPurchaseFinished`. It mirrors ownership to `Pass_<Key>`
  player attributes so other clients can draw tags.
- **Gating** happens on the server.
  - Quick Roll can't be switched on without the pass. It is also ignored at roll time, and switches off if the pass is lost.
  - Speed Roll shortens the spin and the reserved wait. It is never shorter than the cutscene, and a check covers that.
- **Store** (client) is a modal with one card per pass. Each card shows its live price and an OWNED state.
  - The HUD's gold STORE button opens it.
  - So does clicking the locked Quick Roll toggle, which shows a PASS badge.
- **Tags** (client): VIP and VIP+ chat prefixes, plus a nameplate showing the badge and the equipped Brainrot.

---

## 6c. Saving (Built)

- **What's saved**: Rolls, Brainrots (with copies), equipped Brainrot, cash,
  storage level, settings, forged gauntlets, materials and the daily streak. Luck buffs and secrets are
  per-visit and aren't saved.
- **DataService** (server) is the only code that touches DataStores. Other
  services call `DataService.load(player)` on join and register a provider that
  copies their live state into the save.
- **When**: autosave about every 60 s (spread across players), on leave, and
  for everyone on shutdown (`BindToClose`).
- **Session lock**: the save holds the JobId of the server that owns it. Other
  servers wait for it to be released; a lock not refreshed for 5 minutes is
  from a crashed server and is taken over. This stops rejoin duplication.
- **Failures**: every call retries with backoff. If a save can't be loaded the
  player is kicked with "please rejoin" rather than playing on an empty
  profile that would overwrite their real one.
- **Versions**: saves carry `Version`. `SaveData.fromStored` runs migrations
  and drops Brainrots or gauntlets that no longer exist.
- **Studio**: nothing is saved unless `DevConfig.SaveInStudio` is on.

---

## 7. Roster

`BrainrotData.List` holds **197** entries, sorted by rarity. That is every
entry in the brief (38 Common, 44 Uncommon, 42 Epic, 30 Legendary, 26 Mythic,
17 Transcendent). The brief says 200, but three are missing from its list.
Each entry has `Id`, `Name`, `Rarity`, `StarColor`, `NativeBiome`, `Tier`,
`Cutscene` and `Index`.

Ids are slugs of the names and are used as save keys, so **don't rename a
Brainrot after launch** without a save migration.

---

## 8. Checks (Built)

See the README's Checks table. The specs live in `tests/specs` (pure logic,
run by Lune on CI and by Studio), `tests/studio` (server integration, Studio
only) and `src/client/Dev/VisualChecks.luau` (client visuals, Studio only).
Pacing and cutscene timings come from one module (`src/shared/Presentation.luau`),
so the check "every cutscene fits in the time the server reserves" covers
both sides.

## Next up
1. Inventory filters and search.
2. Daily quests (roll N times, collect N materials) on the Rewards window.
3. Plots, steal system, pickups.
4. Workshop UI and recipes.
5. Asset pass: sound ids, animations, meme models.
