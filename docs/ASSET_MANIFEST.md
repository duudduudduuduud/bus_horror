# Asset Manifest — Bus Horror

> **Status:** Greybox geometry + Placeholder contracts created in Studio & `src/shared/Config/AssetContracts.luau`.  
> Sound (`SoundId = ""`) and Animation (`AnimationId = ""`) nodes carry placeholder metadata, SoundGroups, AnimationPriority, FallbackPose, and state-validity rules until final audio/rig asset IDs are uploaded.

## AudioGroups (`SoundService`)

| Instance Name | ClassName | Default Volume | Gameplay Role & State Binding | Status |
|---|---|---|---|---|
| `AG_Ambience` | SoundGroup | `0.45` | Island wind, daytime driving / after-hours horror BGM, depot ambient | ✅ Created in Studio & Runtime |
| `AG_Vehicle` | SoundGroup | `0.65` | Engine idle/drive, horn, door open/close, brakes, collision | ✅ Created in Studio & Runtime |
| `AG_NPC_Voice` | SoundGroup | `0.80` | NPC boarding chime, footsteps, voice & medical breathing | ✅ Created in Studio & Runtime |
| `AG_Puzzle_UI` | SoundGroup | `0.70` | UI clicks, puzzle confirmation, rating/penalty audio stings | ✅ Created in Studio & Runtime |
| `AG_Horror_Sting` | SoundGroup | `0.85` | Scare cues and <= 20% HP heartbeat (with ambience ducking) | ✅ Created in Studio & Runtime |

## Greybox Geometry (In Place — `Workspace.BH_Route`)

| Instance Name | ClassName | Purpose | Future Replacement | Tags |
|---|---|---|---|---|
| `BH_Route` | Model (Atomic) | Root container for route | — | — |
| `BH_Island_Ground` | Part | Island terrain slab (400×2×400, TopY=2, Grass) | Terrain sculpting or modular terrain tiles | `BH_Terrain` |
| `BH_Road_Seg_South` | Part | South road segment (300×1×20, flush between SW/SE) | Textured road mesh | `BH_Road` |
| `BH_Road_Seg_North` | Part | North road segment (300×1×20, flush between NW/NE) | Textured road mesh | `BH_Road` |
| `BH_Road_Seg_East` | Part | East road segment (20×1×230, flush between NE/SE) | Textured road mesh | `BH_Road` |
| `BH_Road_Seg_West` | Part | West road segment (20×1×230, flush between SW/NW) | Textured road mesh | `BH_Road` |
| `BH_Road_Corner_SW` | Part | Southwest corner fill (20×1×20, zero overlap) | Curved road mesh | `BH_Road` |
| `BH_Road_Corner_SE` | Part | Southeast corner fill (20×1×20, zero overlap) | Curved road mesh | `BH_Road` |
| `BH_Road_Corner_NE` | Part | Northeast corner fill (20×1×20, zero overlap) | Curved road mesh | `BH_Road` |
| `BH_Road_Corner_NW` | Part | Northwest corner fill (20×1×20, zero overlap) | Curved road mesh | `BH_Road` |
| `BH_Depot_Building` | Part | Depot structure placeholder (40×16×30, inside SW quadrant) | Detailed depot model | `BH_Depot` |
| `BH_Depot_SpawnZone` | Part | Vehicle spawn trigger volume (14×2×26, transparent) | — (invisible trigger zone) | `BH_Depot`, `BH_SpawnZone` |
| `BH_Stop_01_Marker` | Part | Stop 1 post/sign (Neon, Lime) | Bus stop sign model | `BH_Stop` |
| `BH_Stop_01_Zone` | Part | Stop 1 boarding zone (semi-transparent) | — (invisible trigger) | `BH_Stop`, `BH_BoardingZone` |
| `BH_Stop_02_Marker` | Part | Stop 2 post/sign | Bus stop sign model | `BH_Stop` |
| `BH_Stop_02_Zone` | Part | Stop 2 boarding zone | — | `BH_Stop`, `BH_BoardingZone` |
| `BH_Stop_03_Marker` | Part | Stop 3 post/sign | Bus stop sign model | `BH_Stop` |
| `BH_Stop_03_Zone` | Part | Stop 3 boarding zone | — | `BH_Stop`, `BH_BoardingZone` |
| `BH_Stop_04_Marker` | Part | Stop 4 post/sign | Bus stop sign model | `BH_Stop` |
| `BH_Stop_04_Zone` | Part | Stop 4 boarding zone | — | `BH_Stop`, `BH_BoardingZone` |
| `BH_Stop_05_Marker` | Part | Stop 5 post/sign | Bus stop sign model | `BH_Stop` |
| `BH_Stop_05_Zone` | Part | Stop 5 boarding zone | — | `BH_Stop`, `BH_BoardingZone` |
| `BH_Destination_Marker` | Part | Destination marker (Neon, Red) | Destination structure model | `BH_Destination` |
| `BH_Destination_Zone` | Part | Destination trigger zone | — | `BH_Destination` |
| `BH_ReturnPoint_Marker` | Part | Return point marker (Neon, Orange) | Return point signage | `BH_ReturnPoint` |
| `BH_ReturnPoint_Zone` | Part | Return trigger zone | — | `BH_ReturnPoint` |

## Audio Placeholders (`ReplicatedStorage.BH_Placeholders.Audio`)

| Contract Name | ClassName | SoundGroup | Looped | Valid States (`RoundPhase` / `VehiclePhase` / After-Hours) | Status |
|---|---|---|---|---|---|
| `BH_SFX_Horn` | Sound | `AG_Vehicle` | `false` | `ActiveShift/IncidentLock` + `ParkedDepot/DrivingRoute/StopAligned/EmergencyBraked` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_DoorOpen` | Sound | `AG_Vehicle` | `false` | `ActiveShift/DepotSettlement` + `ParkedDepot/StopAligned/BuffRoomParked` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_DoorClose` | Sound | `AG_Vehicle` | `false` | `ActiveShift/DepotSettlement` + `ParkedDepot/StopAligned/BuffRoomParked` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_Engine_Idle` | Sound | `AG_Vehicle` | `true` | `ShiftBriefing/ActiveShift/IncidentLock` + `ParkedDepot/StopAligned/BuffRoomParked/EmergencyBraked` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_Engine_Drive` | Sound | `AG_Vehicle` | `true` | `ActiveShift` + `DrivingRoute` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_Brake` | Sound | `AG_Vehicle` | `false` | `ActiveShift/IncidentLock` + `DrivingRoute/StopAligned/EmergencyBraked` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_Collision` | Sound | `AG_Vehicle` | `false` | `ActiveShift/IncidentLock` + `DrivingRoute/EmergencyBraked/ExitPenaltyTriggered` | ✅ Placeholder (`SoundId = ""`) |
| `BH_SFX_NPC_Board` | Sound | `AG_NPC_Voice` | `false` | `ActiveShift` + `StopAligned` | ✅ Placeholder (`SoundId = ""`) |
| `BH_BGM_Day_Driving` | Sound | `AG_Ambience` | `true` | `ActiveShift` (`isAfterHours == false`) | ✅ Placeholder (`SoundId = ""`) |
| `BH_BGM_Night_Horror` | Sound | `AG_Ambience` | `true` | `ActiveShift/IncidentLock` (`isAfterHours == true`) | ✅ Placeholder (`SoundId = ""`) |
| `BH_BGM_Depot` | Sound | `AG_Ambience` | `true` | `Lobby/ShiftBriefing/DepotSettlement` | ✅ Placeholder (`SoundId = ""`) |

## Animation Placeholders (`ReplicatedStorage.BH_Placeholders.Animations`)

| Contract Name | ClassName | Priority | Fallback Pose | Valid States (`RoundPhase` / `VehiclePhase`) | Status |
|---|---|---|---|---|---|
| `BH_Anim_Driving` | Animation | `Action` | `SeatedDrivingFallback` | `ActiveShift/IncidentLock` + `DrivingRoute/StopAligned/EmergencyBraked` | ✅ Placeholder (`AnimationId = ""`) |
| `BH_Anim_NPC_Idle` | Animation | `Idle` | `StandIdleFallback` | `ActiveShift/IncidentLock` | ✅ Placeholder (`AnimationId = ""`) |
| `BH_Anim_NPC_Boarding` | Animation | `Movement` | `WalkStepFallback` | `ActiveShift` + `StopAligned` | ✅ Placeholder (`AnimationId = ""`) |
| `BH_Anim_NPC_Seated` | Animation | `Action` | `SeatedPassengerFallback` | `ActiveShift/IncidentLock` | ✅ Placeholder (`AnimationId = ""`) |
| `BH_Anim_NPC_Vomiting` | Animation | `Action2` | `SickHunchFallback` | `ActiveShift/IncidentLock` | ✅ Placeholder (`AnimationId = ""`) |
| `BH_Anim_NPC_Talking` | Animation | `Action2` | `CockpitGestureFallback` | `ActiveShift/IncidentLock` | ✅ Placeholder (`AnimationId = ""`) |

## Vehicle & Traffic Placeholders (`ReplicatedStorage.BH_Placeholders`)

| Contract Name | ClassName | Folder | Specs / Bounds (`-Z` Forward) | Valid States (`RoundPhase`) | Status |
|---|---|---|---|---|---|
| `BH_Vehicle_Bus` | Model | `Vehicles` | `10×1.5×22` Chassis + `DriverSeat` (`MaxSpeed=50`, `32°`) + Headlight `-Z` | `ShiftBriefing/ActiveShift/IncidentLock/DepotSettlement` | ✅ Part Placeholder |
| `BH_Vehicle_Metro` | Model | `Vehicles` | `10×1.5×22` Chassis + `DriverSeat` (`MaxSpeed=68`, `12°`) + Headlight `-Z` | `ShiftBriefing/ActiveShift/IncidentLock/DepotSettlement` | ✅ Part Placeholder |
| `BH_Vehicle_Tram` | Model | `Vehicles` | `10×1.5×22` Chassis + `DriverSeat` (`MaxSpeed=55`, `18°`) + Headlight `-Z` | `ShiftBriefing/ActiveShift/IncidentLock/DepotSettlement` | ✅ Part Placeholder |
| `BH_Traffic_Car` | Model | `Traffic` | `7×4×14` Body (`-Z` forward) | `ActiveShift/IncidentLock` | ✅ Part Placeholder |
| `BH_Traffic_Motorbike` | Model | `Traffic` | `3×4×7` Body (`-Z` forward) | `ActiveShift/IncidentLock` | ✅ Part Placeholder |
| `BH_Traffic_Scooter` | Model | `Traffic` | `2.5×3.5×5` Body (`-Z` forward) | `ActiveShift/IncidentLock` | ✅ Part Placeholder |
| `BH_Traffic_EV` | Model | `Traffic` | `7×4×14` Body (`-Z` forward) | `ActiveShift/IncidentLock` | ✅ Part Placeholder |
