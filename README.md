# Brainrot RNG

A Roblox RNG game: Sol's RNG–style rolling and cutscenes with Steal a
Brainrot–style plots. 197 Brainrots from 1 in 2 to 1 in 999,999,999,999.

- Design document: [docs/DESIGN.md](docs/DESIGN.md)
- Roster: `src/shared/BrainrotData.luau`
- Float-based roll math: `src/shared/RNG.luau`
- Server: `src/server/` (RollService, BiomeService)
- Client VFX / UI: `src/client/` (RollHUD, Cutscenes, AuraRenderer, Announcer)

## Running

This is a [Rojo](https://rojo.space) project:

```bash
rojo serve
```

Then connect from the Rojo plugin in Roblox Studio and press Play.
Global announcements use MessagingService, which only works in a published place.

## Checks

| Where | What | How to run |
| --- | --- | --- |
| GitHub Actions (every push) | Logic tests (roster, roll maths, timings, colours), selene lint, luau-lsp strict type check | Automatic; see the Actions tab |
| Your machine | Same logic tests | `aftman install`, then `lune run scripts/run-tests.luau` |
| Studio, server | Remote handlers vs. hostile input, roll pacing, rate limits, inventory, auto-skip/equip, buffs, potions | Automatic on Play; results in Output |
| Studio, client | HUD layout and phone scaling, name fit and contrast, star construction, every aura tier's layers, god-tier post FX, cleanup | Automatic on Play; **Run all checks** in the DEV panel also plays a real cutscene |

The DEV panel (left edge, Studio only) also previews every cutscene tier and
steps through every Brainrot's aura on your character. Turn the automatic
run or the panel off in `src/shared/DevConfig.luau`. None of it runs in live
servers.
