# Setup Checklist

## 1. Missing Experience, Studio & Cloud Setup (Confirm Before Sync/Test)

- [ ] **Confirm or create the target Roblox Experience & Test Place:** Studio is currently open on an unsaved `Place1` (`PlaceId = 0`, `GameId = 0`, `persistedToCloud = false`), and `D:\roblox projects\RBLX file\` has no `bus_horror.rbxl` / `bus_horror.rbxlx`. Create/open the dedicated `bus_horror` Experience + Test Place (and optionally save a local place file or record non-secret `placeId` / `gameId` / `servePlaceIds` in `default.project.json` if desired).
- [ ] **Confirm Universe Owner & Game Title:** `game5.md` has `## Tên game: ?`; decide official experience name and whether owner is personal User or a Roblox Group.
- [ ] **Connect Rojo live sync to the confirmed place:** Run `rojo serve default.project.json` and connect via the `Rojo 7.7.1` Studio plugin once the right place is open.
- [ ] **Studio API & MCP Permissions (when gameplay/DataStores start):**
  - Enable **Studio Access to API Services** in Game Settings (required for DataStores/Analytics).
  - Configure Studio **Assistant -> Settings -> MCP Permissions** if Open Cloud, DataStore/MemoryStore `execute_luau`, or HTTP allowlist will be used.

## 2. Repo & Tooling Gaps Relative to `AGENTS.md` and `SKILLS.md`

### Already Fixed / Available Locally
- [x] Fixed duplicate `"Shared"` JSON key bug in `default.project.json` (`src/shared` -> `ReplicatedStorage.Shared`, `roblox_packages` -> `ReplicatedStorage.Packages`).
- [x] Fixed broken `selene.toml` (`std = "Roblox"` -> `std = "roblox"`) and added `tests/selene.toml` + `tests/test_globals.yml`.
- [x] Added `stylua.toml`, `.luaurc`, `Makefile`, `scripts/test_runner.luau`, `tests/`, and `src/` empty architectural directories.
- [x] Verified `rokit.toml` tools installed in `C:\Users\ADMIN\.rokit\bin\`: `rojo 7.7.1`, `lune 0.11.1`, `selene 0.32.0`, `stylua 2.6.0`, `luau-lsp`, `wally`, plus `pesde`.

### Still Missing
- [ ] **`make` binary missing on Windows PATH:** `AGENTS.md` documents `make test`, `make check`, `make serve`, `make publish`, `make mcp-start`, `make mcp-stop`, `make setup`, but `make` is not installed (`Get-Command make` fails). Until GNU Make is installed (or PowerShell wrappers are used), run `lune run scripts/test_runner`, `selene src`, `selene --config tests/selene.toml tests`, `stylua --check src tests scripts`, and `rojo serve default.project.json` directly.
- [ ] **Duplicate `SKILLS.md` content:** `SKILLS.md` in this repo currently contains an almost exact copy of `AGENTS.md` (`Pi-Coding-Agent` rules), rather than a separate skills routing guide (as in `last_shift`). Clarify or replace `SKILLS.md` if custom skill instructions are expected here.
- [ ] **Missing `docs/creator-docs/`:** Referenced by `AGENTS.md` ("Before using a new Roblox API, you must take a look at docs in `docs/creator-docs/`"). Either copy/populate `docs/creator-docs/` or rely on Studio MCP `rbx-docs-search` / `http_get` and built-in Roblox skills.
- [ ] **Missing Git pre-commit hook:** `AGENTS.md` states tests run automatically on commit via git hooks, but `.git/hooks/` currently only contains `.sample` files. Add a `.git/hooks/pre-commit` script (running `lune run scripts/test_runner`, `selene`, and `stylua --check`) if auto-gating commits is desired.
- [ ] **Missing `.pi/` extension & `src/server/MCPBridge.server.luau`:** Referenced by `AGENTS.md` for `studio_run_code` / `make mcp-start` / `make mcp-stop`. Currently using Roblox Studio's built-in MCP server (`Roblox_Studio` MCP) instead; decide whether `.pi` + `MCPBridge.server.luau` is still wanted or update `AGENTS.md`.
- [ ] **Missing `luau-lsp` type definitions & generated `sourcemap.json`:** `globalTypes.d.luau` is not downloaded yet for headless `luau-lsp analyze` checks (`sourcemap.json` is gitignored and generated on demand via `rojo sourcemap default.project.json -o sourcemap.json`).
- [ ] **Missing `.env` & publish pipeline:** Required only when publishing is approved (`make publish` / Open Cloud CI). Not created intentionally.
- [ ] **Missing `test.project.json` / `DevPackages`:** Needed only if Jest Lua (`jsdotlua/jest`) is later added alongside Lune pure-Luau tests.

## 3. Unresolved Design Decisions from `game5.md` (Before Coding Gameplay)

- [ ] Official game title (`Tên game: ?`) and single-place vs lobby-to-match teleport structure.
- [ ] How Metro train (`tàu metro`) routes, stops, and traffic/obstacle rules work compared to Bus and Tram on the open-world island.
- [ ] Exact trigger conditions, time limits, rewards/penalties, and UX for the 3 mini-puzzles (Connect The Dots, Wordle, 4x4 Sudoku at 15% / 30% / 45%).
- [ ] Buff rooms (`các phòng`): where they live, what buffs exist, and whether buffs are per-run or persistent meta-progression.
- [ ] Combat/damage/medical specs: base HP & Shield, damage sources in MVP (before the Monster future update), medical problem mechanics, and passenger question bank.
- [ ] Solo vs Duo rules, server player capacity, and exact win condition for earning the Golden Ticket (`Tấm Vé Vàng`).
- [ ] Economy & rating tuning: vehicle-exit penalty values, 0–5★ calculation weights, NPC minimum star thresholds, shift hours ("allowed" vs "after-hours" >= 90% bad NPCs), 3-reprimand reset flow, and behaviors for all 5 NPC archetypes.
- [ ] Confirm Monster features remain strictly deferred to a future update, and define 13+ horror/accessibility toggles (dizziness/red-screen intensity, reduced motion).
