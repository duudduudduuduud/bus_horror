# QA Test Report — BusController, VehicleService & Asset Placeholders

> **Date:** 2026-11-30  
> **Scope:** `BusController` (Client Input), `VehicleService` (Server State & Sanity), `EconomyService` (Exit Penalty & Reward Ledger), `VehicleKinematics`, `RemoteRegistry`, `AssetContracts` & Studio `BH_Placeholders`.

## 1. Automated Verification Summary (Lune + Selene + StyLua + Rojo)

| Check | Command | Outcome | Notes |
|---|---|---|---|
| Lune Unit/Integration Suite | `lune run scripts/test_runner` | **PASS** (33/33) | Covers Smoke, Negative, and Regression cases across all modules |
| Static Analysis (`src`) | `selene src` | **PASS** (0 errors, 0 warnings) | `--!strict` compliant |
| Static Analysis (`tests`) | `selene --config tests/selene.toml tests` | **PASS** (0 errors, 0 warnings) | Uses `tests/test_globals.yml` |
| Formatting Check | `stylua --check src tests scripts` | **PASS** | Exit code 0 |
| Rojo Build Check | `rojo build default.project.json -o bus_horror_verify.rbxlx` | **PASS** | All Server, Client, Shared, Packages pack cleanly |

## 2. QA Test Matrix (Smoke, Negative, Regression)

### A. Smoke Tests
| ID | Scenario | Verification Path | Result |
|---|---|---|---|
| **SMK-01** | Client `BusController` accelerates, brakes, steers within `±32°`, caps forward speed at `50` studs/s, and respects `2.0` studs/s reverse guard before reversing up to `-18` studs/s. | `tests/shared/VehicleKinematics.spec.luau`, `tests/client/BusController.spec.luau` | **PASS** |
| **SMK-02** | Client input (`VehicleDriveInput`) is separated from Server `VehicleState`: `RunService` routes validated inputs into `VehicleService`, transitioning `ParkedDepot -> DrivingRoute` and clamping telemetry on `StateSnapshotSync`. | `tests/server/VehicleAndPenalty.spec.luau` | **PASS** |
| **SMK-03** | Studio placeholders created under `ReplicatedStorage.BH_Placeholders` (`11` Audio, `6` Animations, `3` Vehicles, `4` Traffic), `5` `SoundService` AudioGroups (`AG_*`), and `25` tagged `Workspace.BH_Route` nodes. | Studio Edit `execute_luau` + `tests/shared/AssetContracts.spec.luau` | **PASS** |
| **SMK-04** | `BH_Vehicle_Bus` (`10×1.5×22`) placed on `BH_Depot_SpawnZone` (`TopY = 2.0`) has `0` world overlaps, `0` internal overlaps, `DriverSeat.LookVector.Z = -1`, and `33.96` studs clearance from `BH_Depot_Building`. | Studio Edit `execute_luau` OverlapParams check | **PASS** |

### B. Negative & Security Tests
| ID | Scenario / Attack Vector | Expected Defense | Result |
|---|---|---|---|
| **NEG-01** | Driver attempts `Exit` (`attemptExitDriver` / `VehicleActionIntent { action = "Exit" }`) while `ActiveShift` + `DrivingRoute`. | Free exit blocked (`allowed = false`), `VehiclePhase` transitions to `ExitPenaltyTriggered`, vehicle halts (`forwardSpeed = 0`), driver lock stays active, `EconomyService` deducts `20%` cash and drops `1–2` items from `materials`/`accessories`/`items`. | **PASS** |
| **NEG-02** | Driver spams multiple exit requests inside `1.5s` cooldown window or attempts exit with `0` cash and empty `lootBag`. | Cooldown blocks duplicate penalty deductions; empty bag deducts `0` cleanly without negative balances or runtime errors. | **PASS** |
| **NEG-03** | Client sends teleport / speedhack position (`200` studs in `0.25s`, > `50 * 0.25 * 1.25 + 1.5`) or reverse overspeed (`12` studs reverse in `0.25s`). | `VehicleService:validatePositionStep` rejects step, increments `rollbackCount`, and returns `lastValidPosition` rollback coordinate. | **PASS** |
| **NEG-04** | Client injects `NaN`/`Inf`, out-of-range `throttle = 2.5`, spoofed extra field `speedCapOverride = 999`, or tries driving as `Conductor` / pre-`ActiveShift`. | Dropped at `RemoteRegistry.validatePayload` / `VehicleService:stepInput`; `VehicleKinematics.sanitizeInput` zeroes non-finite inputs cleanly. | **PASS** |
| **NEG-05** | Driver attempts to depart `StopAligned -> DrivingRoute` while vehicle door is open (`doorClosed = false`). | `VehicleService:stepInput` blocks departure until door is closed (`setDoorClosed(userId, true)`). | **PASS** |
| **NEG-06** | Client tries to trigger `BH_SFX_Horn` in `Lobby` or `BH_BGM_Night_Horror` when `isAfterHours = false`. | Blocked by `AssetContracts.isValidForState` state rules; `0` invalid sounds emitted. | **PASS** |

### C. Regression Tests
| ID | Area Verified | Scope & Suite | Result |
|---|---|---|---|
| **REG-01** | Existing Bootstrap Init->Start, FSM transitions, RateLimiter, Validate, RunService isolation & cleanup, RunController HUD rendering. | All prior 22 tests re-run after changes (`ContractsAndConfig`, `Bootstrap`, `FSM`, `RemoteRegistry`, `RunService`, `RunController`) + idempotent `grantReward` duplicate-token rejection + `BuffRoomParked` safe `0`-penalty exit + `PlayerRemoving` cleanup. | **PASS** |

## 3. Repro Steps (Automated & Studio Play Verification)

### Repro 1 — Automated Test Suite (Deterministic)
1. Run from repository root:
   ```powershell
   lune run scripts/test_runner
   selene src
   selene --config tests/selene.toml tests
   stylua --check src tests scripts
   ```
2. Expected output: `TOTAL: 33 | PASSED: 33 | FAILED: 0`, 0 Selene errors/warnings, StyLua clean.

### Repro 2 — Active-Driving Exit Penalty (Unit & Live Play)
- **Automated Repro (`tests/server/VehicleAndPenalty.spec.luau`):**
  1. Start `Solo` / `Bus` run, advance to `ActiveShift`, grant `100` cash + `1` material + `1` accessory + `1` item.
  2. Call `vehSvc:stepInput(userId, { throttle = 1, brake = 0, steer = 0 }, 0.2)` -> `VehiclePhase == "DrivingRoute"`.
  3. Call `vehSvc:attemptExitDriver(userId)` or `runSvc:handleClientIntent(userId, "VehicleActionIntent", { action = "Exit" })`.
  4. Observe: `allowed == false`, `VehiclePhase == "ExitPenaltyTriggered"`, `onboardCash == 80`, `2` loot items removed across bag categories.
- **Studio Runtime Repro (Requires Rojo Sync + Play Restart):**
  1. Ensure `rojo serve` is connected to `bus_horror` place and press **Stop -> Play** so updated `Server` & `Client` scripts load cleanly.
  2. Confirm `ReplicatedStorage.BH_Remotes` contains `7` RemoteEvents (`VehicleDriveInput` included) and `ReplicatedStorage.BH_Placeholders` contains `Audio` (`11`), `Animations` (`6`), `Vehicles` (`3`), `Traffic` (`4`).
  3. Note: Live Play Mode human keyboard/touch driving verification awaits next Studio playtest session confirmation.
