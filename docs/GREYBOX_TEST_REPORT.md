# Greybox Test Report

**Date:** 2026-11-29  
**Studio:** `Place1` (`PlaceId = 0`, unsaved test place)  
**Mode:** Edit geometric audit + Local Play verification (Edit → Play → Stop)

---

## Root Causes Fixed Prior to This Run

1. **`BH_Depot_Building` blocking SW corner:** Moved inside SW interior to `(-108, 10, 118)` (`22` studs clear of West road, `17` studs clear of South road); moved `BH_Depot_SpawnZone` to `(-141, 3.05, 118)` (`2` studs clear of West road).
2. **Road 3-way Z-fighting & Island/Baseplate Z-fighting:** Trimmed straight road segments to `300×1×20` (N/S) and `20×1×230` (E/W) so all 8 road parts meet flush (`gap = 0.000`, overlap = `0`). Raised `BH_Island_Ground` to `Y = 1` (`TopY = 2.0`) above `Baseplate` (`TopY = 0.0`) and adjusted `SpawnLocation` to `Y = 2.5` (`TopY = 3.0`).
3. **`BH_Destination_Marker` road encroachment & Zone trigger thickness:** Moved `BH_Destination_Marker` inward to curb `(50, 8, 143)` (`>= 4` studs off road), placed all curb markers off road, and upgraded all 8 `*_Zone` trigger volumes to `2.0` studs tall (`0.05` studs above floor) after finding `0.2`-stud thin slabs missed 4/8 `GetPartsInPart` checks.
4. **Clockwise Route Order:** Reordered waypoints strictly **Clockwise** (North `-Z` up; signed XZ area `+127,790`):
   `Depot_SpawnZone → Stop_01 (West) → Stop_02 (North-W) → Stop_03 (North-E) → Stop_04 (East-N) → Stop_05 (East-S) → Destination (South-E) → ReturnPoint (South-W) → Depot_SpawnZone`.

---

## 1. Geometric & Overlap Audit (Edit Mode)

| Check | Result | Status |
|---|---|---|
| Total 3D overlaps across all Workspace parts | `0` overlaps | ✅ PASS |
| Road corner continuity (8 junctions) | `gapX = 0.000`, `gapZ = 0.000`, `topY = 3.00` | ✅ PASS |
| Route polygon orientation (XZ signed area) | `+127,790.0` (Clockwise, North-up) | ✅ PASS |

---

## 2. Smoke Test — Route Zones, Vehicle Sweep & Continuous Walk (Play Mode)

### 2a. Route Zone Trigger & Standing Verification (`Workspace:GetPartsInPart`)

| Checkpoint Zone | Position | Character PosY | Triggered | Status |
|---|---|---|---|---|
| `BH_Depot_SpawnZone` | (-141, 3.05, 118) | 6.05 | `true` | ✅ OK |
| `BH_Stop_01_Zone` | (-155, 4.05, -15) | 6.25 | `true` | ✅ OK |
| `BH_Stop_02_Zone` | (-80, 4.05, -85) | 6.44 | `true` | ✅ OK |
| `BH_Stop_03_Zone` | (70, 4.05, -85) | 6.31 | `true` | ✅ OK |
| `BH_Stop_04_Zone` | (155, 4.05, -10) | 6.10 | `true` | ✅ OK |
| `BH_Stop_05_Zone` | (155, 4.05, 120) | 6.24 | `true` | ✅ OK |
| `BH_Destination_Zone` | (50, 4.05, 155) | 6.24 | `true` | ✅ OK |
| `BH_ReturnPoint_Zone` | (-65, 4.05, 155) | 6.07 | `true` | ✅ OK |

**Zones Result: 8/8 PASS**

### 2b. Bus-Width Bounding Sweep, Floor Continuity & Pathfinding

| Check | Result | Status |
|---|---|---|
| `Workspace:Blockcast` `12×8` box sweep (1140-stud road loop + Depot entry/exit) | `0` collisions (`blockHits = 0`) | ✅ PASS |
| Downward floor raycast every 2 studs along road loop | `579` samples, `0` gaps (`Y = 3.00` on `BH_Road_*`) | ✅ PASS |
| `PathfindingService:CreatePath` across all 8 Clockwise legs (`AgentCanJump = false`) | `8/8 Success` (24–39 waypoints/leg) | ✅ PASS |
| Physical `Humanoid:MoveTo` walk (`ReturnPoint → SW Corner → Depot_Spawn → West Road`) | `3/3` reached smoothly, 0 snags | ✅ PASS |

---

## 3. Negative Tests (Play Mode)

| Test | Position | Actual Y | Status |
|---|---|---|---|
| Island interior reference | (0, 6, -150) | `5.09` | ✅ PASS (stands on Island `TopY = 2.0`) |
| Beyond Island East edge | (220, 6, 0) | `3.10` | ✅ PASS (drops 2 studs off Island onto Baseplate `TopY = 0.0`) |
| Beyond Island North edge | (0, 6, -220) | `3.10` | ✅ PASS (drops 2 studs off Island onto Baseplate `TopY = 0.0`) |
| Far off Baseplate into void | (300, 6, 300) | `-44.62` (falling) | ✅ PASS (falls into void as expected) |

---

## 4. Regression & Console Check

| Check | Expected | Actual | Status |
|---|---|---|---|
| `SpawnLocation` exists & spawn Y | `PosY ≈ 6.1` (`TopY = 3.0`) | `Pos = (0.0, 6.1, 0.0)` | ✅ PASS |
| `Baseplate` exists & intact | `true` | `true` | ✅ PASS |
| `BH_Route` streaming mode | `Atomic` | `Atomic` | ✅ PASS |
| User script errors in console | `0` | `0` (only internal avatar ContentId asset messages) | ✅ PASS |

---

## Summary

> **Verdict: ALL CHECKS PASS (0 Workspace overlaps, 0 Blockcast hits across 1140 studs, 0 floor gaps across 579 samples, 8/8 Zones triggered, 8/8 Pathfinding legs, 3/3 SW Corner physical walks, 4/4 Negative, 4/4 Regression)** ✅

---

## Repro Steps

### 1. Re-run Workspace overlap & continuity check (Edit mode)
Run the bounding-box overlap check across `workspace:GetDescendants()` and verify `overlaps == 0` and all 8 road junctions have `gapX == 0, gapZ == 0`.

### 2. Re-run Play mode vehicle sweep, pathfinding & zone trigger checks
1. Start Play (`F5`) in Studio.
2. In the Server command bar / `execute_luau` (`Server`), run a `12×8` `workspace:Blockcast` along the Clockwise loop corners `(-160, 160) -> (-160, -90) -> (160, -90) -> (160, 160) -> (-160, 160)` + Depot entry/exit, verifying `0` hits.
3. Run `PathfindingService:CreatePath` across `Depot_SpawnZone -> Stop_01 -> Stop_02 -> Stop_03 -> Stop_04 -> Stop_05 -> Destination -> ReturnPoint -> Depot_SpawnZone`, verifying `8/8 Success`.
4. Place the character inside each of the 8 `*_Zone` parts and verify `workspace:GetPartsInPart(zone)` returns character parts (`8/8`).

### 3. Re-run Negative test
1. Teleport character to `(220, 6, 0)` and `(0, 6, -220)`; wait `0.6s`; confirm `Y ≈ 3.10` (clean 2-stud drop off island onto Baseplate).
2. Teleport character to `(300, 6, 300)`; wait `0.9s`; confirm falling into void (`Y < -10`).

### Known Limitations
- `Place1` is still **unsaved to disk/cloud** (`PlaceId = 0`) — Studio must be saved (`File -> Save As`) to persist `BH_Route`.
- `ChangeHistoryService:TryBeginRecording` returns `nil` inside headless MCP `execute_luau` calls, so undo history for MCP builds is unavailable unless executed in interactive Studio script mode.
