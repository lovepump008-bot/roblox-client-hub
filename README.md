# Client Hub -- Roblox player ESP + recon (Xeno)

## What this is

- **Player ESP** (box/name/health/distance/team-color): fully implemented, uses only
  standard Roblox client APIs (`game.Players`, `Character`, `Humanoid`, `Camera:WorldToViewportPoint`,
  `Drawing` library). This works on any experience without needing to know anything
  game-specific first -- Roblox replicates player Character/Humanoid/Team data to every
  client automatically.
- **Recon tab**: dumps every `RemoteEvent`/`RemoteFunction`/`Bindable*` full path under
  `ReplicatedStorage`, `ReplicatedFirst`, `Workspace`, plus the `Teams` list and top-level
  `Workspace` model names, to both the console and the clipboard (`setclipboard`).
- **Not built yet, on purpose**: ESP for non-player targets (NPCs, loot, objectives
  specific to this experience). That needs real instance names/paths from the actual
  game, which I don't have -- the Roblox share link you gave resolves to a login wall
  I can't get past without signing in (which I won't do). Run the Recon scan in-game and
  paste the console/clipboard output back; I'll wire real hooks from that instead of
  guessing names.

## Deploy

Host `main.lua`'s contents wherever you're already hosting scripts (same pastefy-style
host as in your screenshot), then run in Xeno exactly like your existing pattern:

```lua
loadstring(game:HttpGet("https://pastefy.app/<your-id>/raw"))()
```

## GUI

Uses [Rayfield Interface Suite](https://github.com/SiriusSoftwareltd/Rayfield) (open
source, actively maintained, minimal dark theme, built-in tabs/toggles/sliders/config
saving) loaded via its own `loadstring(game:HttpGet(...))`. If you'd rather not pull a
third-party UI lib at runtime, say so and I'll hand-roll the GUI directly with
`Drawing`/`ScreenGui` instead -- more code, zero external dependency.

## Status report

1. **Files**: `main.lua` (single-file, matches your one-`loadstring` deployment style).
2. **Build**: N/A -- Lua, no compile step. Checked by eye for syntax (balanced
   do/end/function blocks, no stray commas) but not run through a Luau linter/parser
   yet -- I can add that check if you want extra confidence before you run it live.
3. **Isolated checks**: none run. The ESP math (`WorldToViewportPoint` box/text
   placement) follows the standard Roblox camera API contract, not something I can unit
   test outside a running client.
4. **In-game**: **not verified.** I have no way to launch Roblox or your target
   experience from here. First real test is on your end: enable ESP, confirm boxes
   track other players correctly at various distances/angles, then run the Recon scan
   and send me the output so I can build whatever non-player ESP/hooks you actually need.

## Next step

Run it, toggle ESP on with at least one other player in the server, and tell me:
- Does the box/name/health/distance track correctly?
- Paste the Recon tab's dump (console or clipboard) so I can wire real remote hooks
  instead of leaving that part blank.
