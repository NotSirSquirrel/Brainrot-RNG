# Brainrot RNG

A Roblox RNG game: Sol's RNG–style rolling and cutscenes with Steal a
Brainrot–style plots. 197 Brainrots from 1 in 2 to 1 in 999,999,999,999.

- Design document: [docs/DESIGN.md](docs/DESIGN.md)
- Roster: `src/shared/BrainrotData.luau`
- Float-based roll math: `src/shared/RNG.luau`
- Game passes: `src/shared/Gamepasses.luau`
- Map layout: `src/shared/MapLayout.luau`
- Creature looks: `src/shared/BrainrotLooks.luau`; forge gauntlets: `src/shared/Forge.luau` and `GauntletModel.luau`
- Storage slots and sell values: `src/shared/Storage.luau`
- Server: `src/server/` (RollService, BiomeService, GamepassService, MapService, Landscape, ForgeService)
- Client VFX / UI: `src/client/` (RollHUD, Cutscenes, AuraRenderer, BrainrotFigure, Portrait, MapClient, ForgeUI, InventoryUI, Announcer, Store, Tags)

## Running

### Quickest: open the built place file
Every push builds `BrainrotRNG.rbxlx` on GitHub Actions. Open the latest
**Checks** run and download the **BrainrotRNG-place** artifact under
Artifacts. Unzip it and double-click the file to open it in Studio.
This is a one-off snapshot: later code changes don't reach that copy.

### Live sync with Rojo (macOS)
This keeps Studio in sync with the code, so every saved change appears in Studio straight away.

1. Install Rokit, the toolchain manager, from Terminal:
   ```bash
   curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
   ```
   Close Terminal and open it again afterwards. Check that `rokit --version` prints a version.
2. Get the code and install the tools:
   ```bash
   git clone https://github.com/NotSirSquirrel/Brainrot-RNG.git
   cd Brainrot-RNG
   git checkout claude/friendly-brahmagupta-6j92jb
   rokit install
   ```
3. Install the Rojo plugin into Studio (do this with Studio closed):
   ```bash
   rojo plugin install
   ```
4. Start the sync server, and leave this Terminal window open:
   ```bash
   rojo serve
   ```
5. In Studio, open a new **Baseplate**. Go to the **Plugins** tab, click **Rojo**, then **Connect**.
   The scripts appear in ReplicatedStorage, ServerScriptService, ServerStorage and
   StarterPlayerScripts. Press **Play**.
6. **File > Publish to Roblox** saves the place to your account. Do this before testing
   announcements (MessagingService) or buying game passes, which only work in a published place.

Next time, just double-click **Start Brainrot RNG.command** in the `Brainrot-RNG`
folder (in Finder). It gets the latest code, opens Studio and starts Rojo; then
click **Plugins > Rojo > Connect**. Drag it to your Dock to keep it handy.

If you see `rojo: command not found`, you're either outside the `Brainrot-RNG` folder or on a branch
without `aftman.toml`. Run `git checkout claude/friendly-brahmagupta-6j92jb`, then `rokit install`.

### Auto-publish to Roblox
Every push to the game branch that passes all checks is published straight to the live game.
One-time setup:

1. **Get the two ids.** On create.roblox.com → Creations, hover over the game and click **⋯**.
   Click **Copy Universe ID** and save it somewhere. Then click **Copy Start Place ID** and save that too.
2. **Make an API key.** Go to create.roblox.com → Open Cloud → API Keys and click **Create API Key**.
   - Name it `GitHub publish`.
   - Under Access Permissions, add **universe-places**, pick this game and tick **Write**.
   - Under Security, set Accepted IP Addresses to `0.0.0.0/0`. GitHub's servers change IP.
   - Click **Save & Generate Key**, then copy the key. Roblox shows it only once.
3. **Give them to GitHub.** On the repo, go to Settings → Secrets and variables → Actions and click
   **New repository secret** three times:
   - `ROBLOX_API_KEY`: the key
   - `ROBLOX_UNIVERSE_ID`: the Universe ID
   - `ROBLOX_PLACE_ID`: the Start Place ID

Until all three are set, the publish step does nothing. **Note:** each publish replaces the whole place,
so anything built by hand in Studio gets overwritten. Add map pieces to the project instead.

## Game passes

| Pass | Robux | Perk |
| --- | --- | --- |
| VIP | 199 | x1.2 luck, VIP chat tag and nameplate |
| VIP+ | 499 | x1.25 luck (x1.5 with VIP), gold VIP+ tag |
| Quick Roll | 99 | Unlocks the Quick Roll toggle (short cutscenes) |
| Speed Roll | 149 | Faster spin and shorter wait between rolls |
| Storage+ | 79 | +50 inventory slots |
| 2x Cash | 249 | Doubles cash from selling Brainrots |

Before launch:

1. Create the six passes on the Creator Dashboard (Monetization, then Passes).
2. Paste each pass's id into `Id` in `src/shared/Gamepasses.luau`. Passes with id 0 show "COMING SOON" in the store.
3. Prices in the store come from Roblox, so the numbers above are only fallbacks.

To try perks in Studio without buying, set them in `DevConfig.SimulateGamepasses`,
for example `{ VIP = true, QuickRoll = true }`. That only works in Studio.

Ownership is checked on the server only. The server checks it on join, and again when a purchase finishes.

## Checks

| Where | What | How to run |
| --- | --- | --- |
| GitHub Actions (every push) | Logic tests (roster, roll maths, timings, colours, map jumps and decorations, creature looks, forge prices, storage slots and sell values, island areas), selene lint, luau-lsp strict type check | Automatic; see the Actions tab |
| Your machine | Same logic tests | `rokit install`, then `lune run scripts/run-tests.luau` |
| Studio, server | Remote handlers vs. hostile input, roll pacing, rate limits, inventory, deleting and selling, auto-delete/equip, buffs, potions, every game pass perk and its gating, map built, obby rewards only for real runs, secrets, forging and wearing gauntlets | Automatic on Play; results in Output |
| Studio, client | HUD layout and phone scaling, store layout and text fit, Quick Roll lock, name fit and contrast, star construction, every aura tier's layers, every creature faces you, companion behind you facing the camera, roll pictures framed on screen, map toasts, forge window fits with gauntlet pictures, inventory window (pictures, buttons, settings) fits, god-tier post FX, cleanup | Automatic on Play; **Run all checks** in the DEV panel also plays a real cutscene |

The DEV panel (left edge, Studio only) also previews every cutscene tier and
steps through every Brainrot's aura on your character. Turn the automatic
run or the panel off in `src/shared/DevConfig.luau`. None of it runs in live
servers.
