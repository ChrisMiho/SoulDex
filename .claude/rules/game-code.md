---
paths:
  - "src/Capture.lua"
  - "src/Net.lua"
  - "src/Tooltip.lua"
  - "src/Toast.lua"
  - "src/UI.lua"
  - "src/UIList.lua"
  - "src/UIDetail.lua"
  - "src/Options.lua"
  - "src/DebugLog.lua"
  - "src/MinimapButton.lua"
  - "src/Init.lua"
---

# Game-facing code

- Read the matching section of `docs/technical.md` first (client restrictions, claiming,
  Friends); it holds the reasons the code no longer carries in comments.
- An unreadable (secret) value always takes the safe side: no name, window still open,
  chat locked. Never compare, index, concatenate or save one.
- The game can refuse a send without an error. Check AceComm's per-piece result
  (`Net.sendOutcome`) and keep queued work until it is known to have gone out.
- Register each event on its own, protected; write to the chat box's state only when
  SoulDex itself changed it (taint).
- Logic that needs no WoW API belongs in a pure module with a busted test.
- A player-visible change needs a check in `docs/in-game-checks.md`.
