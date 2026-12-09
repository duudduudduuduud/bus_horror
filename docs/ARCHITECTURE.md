# Planned Architecture — Bus Horror

This document defines the **skeleton layout contract** for `bus_horror` based on `AGENTS.md`, `SKILLS.md`, `PROJECT_BRIEF.md` (`game5.md`), and Roblox Studio skill guidelines (`roblox-architecture`, `roblox-tooling`, `roblox-luau`, `roblox-security`, `roblox-testing`, `roblox-ui`).

> **Current status:** Day 4 & Day 5 P0 core modules implemented (`Bootstrap`, `RoundPhase`/`VehiclePhase` FSMs, `RemoteRegistry`, `AssetContracts`, `VehicleKinematics`, `RunService`, `EconomyService`, `VehicleService`, `RunController`, `BusController`, `HudStub`). Route stops, NPC behavior, traffic waypoints, puzzles, and DataStore persistence remain upcoming phases.

## Repository & Rojo Mapping

`default.project.json` maps the filesystem into the Roblox DataModel as follows:

| Filesystem Path | DataModel Target | Role |
| --- | --- | --- |
| `src/server/` (`init.server.luau`) | `ServerScriptService.Server` | Single server entry script + server modules |
| `src/client/` (`init.client.luau`) | `StarterPlayer.StarterPlayerScripts.Client` | Single client entry LocalScript + client modules |
| `src/shared/` | `ReplicatedStorage.Shared` | Shared config, types, network definitions, pure utils |
| `roblox_packages/` | `ReplicatedStorage.Packages` | Pesde-managed dependencies (currently `vide`) |
| `tests/` | Lune test runner (`scripts/test_runner.luau`) | Pure Luau unit tests using `AGENTS.md` test globals |

`default.project.json` retains static world setup (`Workspace.Baseplate`, `Lighting`, `SoundService`) only. Live 3D maps, routes, vehicles, and props belong in Studio / `.rbxm` assets synced carefully rather than gameplay code.

## Planned Source Directory Layout

```text
src/
├── client/
│   ├── init.client.luau              # Client bootstrap entry (Controllers + UI)
│   ├── Controllers/
│   │   ├── BusController.luau        # Client driving inputs, speed/steer shaping, reverse guard, local jump/exit block
│   │   └── RunController.luau        # Read-only snapshot subscriber & validated intent dispatcher
│   ├── UI/
│   │   └── HudStub.luau              # Vide-based HUD status banner
│   └── Interaction/                  # Future cockpit & hold-to-inspect input adapters
├── server/
│   ├── init.server.luau              # Server bootstrap (Services + Systems) & BH_Placeholders setup
│   ├── Services/
│   │   ├── RunService.luau           # Per-player RunState, Round/Vehicle FSMs, intent gate, rate limiting
│   │   └── EconomyService.luau       # Idempotent reward ledger & active-driving exit penalty executor
│   └── Systems/
│       └── VehicleService.luau       # Server vehicle state, speed/displacement sanity checks, seat/exit lock
└── shared/
    ├── Config/
    │   ├── AssetContracts.luau       # Studio/runtime placeholder contracts & state-validity rules
    │   └── GameConfig.luau           # Deep-frozen vehicle specs, physics caps, penalty ratios, rate limits
    ├── FSM/
    │   ├── StateMachine.luau         # Generic whitelist FSM engine
    │   ├── RoundPhase.luau           # Lobby -> ShiftBriefing -> ActiveShift <-> IncidentLock -> DepotSettlement
    │   └── VehiclePhase.luau         # ParkedDepot <-> DrivingRoute <-> StopAligned / BuffRoomParked / Penalties
    ├── Network/
    │   └── RemoteRegistry.luau       # 7 centralized remotes & strict payload validators
    ├── Types/
    │   └── RunTypes.luau             # Strict Luau types for RunState, Snapshots, Payloads, Assets, VehicleSpecs
    └── Util/
        ├── Bootstrap.luau            # Deterministic synchronous Init -> async Start orchestrator
        ├── RateLimiter.luau          # Per-UserId token bucket limiter
        ├── Validate.luau             # Finite number, integer, bounded UTF-8, nested payload sanitizers
        └── VehicleKinematics.luau    # Deterministic accelerate, brake, steering, reverse guard & displacement math
```

## Architectural Boundaries (for Future Implementation)

1. **Server Authority (`src/server/`):**
   - Server owns currency, inventory/materials/accessories/items, star ratings (0–5 across 4 criteria), shift clock & after-hours checks, depot reprimands (3-strike firing), puzzle generation/verification, traffic/collision income penalties (-10%), HP/Shield damage, and Golden Ticket win state.
   - All client inputs (driving requests, cockpit NPC queries, puzzle submissions, horn/barrier activation, exit-vehicle attempts) must be validated server-side for range, cooldown, ownership, and type (`never trust the client`).
2. **Client Presentation & Input (`src/client/`):**
   - Client renders Meta/Spatial HUD (Vide), fading HP/Shield indicators, <= 20% HP dizziness/red vignette, bottom equipment bar with PC/Mobile press-and-hold inspection, local audio/scares, and vehicle/camera controls.
   - Client code must be streaming-safe (`Workspace.StreamingEnabled = true`), using `WaitForChild` with timeouts / nil checks on streamed workspace objects and atomic streaming models where needed.
3. **Shared Contracts (`src/shared/`):**
   - Contains `--!strict` types, static config constants, network contracts, and pure deterministic domain rules only.
   - Never place secrets, admin lists, or mutable server state in `ReplicatedStorage.Shared`.
4. **Dependency Rules:**
   - One entry script on Server (`init.server.luau`) and one on Client (`init.client.luau`) bootstrapping `ModuleScript`s cleanly without circular `require()` or top-level yields.
   - Clean up all `RBXScriptConnection`s, instances, and player-keyed tables on `PlayerRemoving` / teardown.

## Testing & Quality Tooling

- **Lune unit tests:** `lune run scripts/test_runner` runs `tests/**/*.spec.luau` with `AGENTS.md` globals (`describe`, `it`, `assertEqual`, `assertTrue`, `assertFalse`, `assertNil`, `assertNotNil`) and relative string `require("./...")` paths.
- **Lint & Format:** `selene src`, `selene --config tests/selene.toml tests`, and `stylua --check src tests scripts`.
- **Type mode:** `.luaurc` sets `languageMode = "strict"` (`--!strict` on Luau files).
