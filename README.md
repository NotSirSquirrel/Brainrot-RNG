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
