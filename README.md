# Brainrot RNG

A Roblox RNG game: Sol's RNG–style rolling and cutscenes with Steal a
Brainrot–style plots. 197 Brainrots from 1 in 2 to 1 in 999,999,999,999.

- Design document: [docs/DESIGN.md](docs/DESIGN.md)
- Roster: `src/shared/BrainrotData.luau`
- Float-based roll math: `src/shared/RNG.luau`
- Game passes: `src/shared/Gamepasses.luau`
- Server: `src/server/` (RollService, BiomeService, GamepassService)
- Client VFX / UI: `src/client/` (RollHUD, Cutscenes, AuraRenderer, Announcer, Store, Tags)

## Running

This is a [Rojo](https://rojo.space) project:

```bash
rojo serve
```

Then connect from the Rojo plugin in Roblox Studio and press Play.
Global announcements use MessagingService, which only works in a published place.

## Game passes

| Pass | Robux | Perk |
| --- | --- | --- |
| VIP | 199 | x1.2 luck, VIP chat tag and nameplate |
| VIP+ | 499 | x1.25 luck (x1.5 with VIP), gold VIP+ tag |
| Quick Roll | 99 | Unlocks the Quick Roll toggle (short cutscenes) |
| Speed Roll | 149 | Faster spin and shorter wait between rolls |
| Storage+ | 79 | +50 inventory slots |
| 2x Cash | 249 | Doubles income from your base |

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
| GitHub Actions (every push) | Logic tests (roster, roll maths, timings, colours), selene lint, luau-lsp strict type check | Automatic; see the Actions tab |
| Your machine | Same logic tests | `aftman install`, then `lune run scripts/run-tests.luau` |
| Studio, server | Remote handlers vs. hostile input, roll pacing, rate limits, inventory, auto-skip/equip, buffs, potions, every game pass perk and its gating | Automatic on Play; results in Output |
| Studio, client | HUD layout and phone scaling, store layout and text fit, Quick Roll lock, name fit and contrast, star construction, every aura tier's layers, god-tier post FX, cleanup | Automatic on Play; **Run all checks** in the DEV panel also plays a real cutscene |

The DEV panel (left edge, Studio only) also previews every cutscene tier and
steps through every Brainrot's aura on your character. Turn the automatic
run or the panel off in `src/shared/DevConfig.luau`. None of it runs in live
servers.
