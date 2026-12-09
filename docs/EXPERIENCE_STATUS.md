# Experience and Place Status

Checked on **2026-11-29 (Asia/Ho_Chi_Minh)**.

| Check Target | Observed Value |
| --- | --- |
| Active workspace | `d:\roblox projects\repo\bus_horror` |
| Git remote (`origin`) | `https://github.com/duudduudduuduud/bus_horror.git` |
| Connected Roblox Studio instance (`list_roblox_studios`) | `Place1` (ID: `6d2dd014-5d34-4d68-8990-251f959b87bf`), Mode: `Edit` |
| Cloud persistence (`persistedToCloud`) | `false` |
| `game.PlaceId` / `game.GameId` | `0` / `0` |
| `game.CreatorId` / `game.CreatorType` | `0` / `Enum.CreatorType.User` |
| Studio `Workspace.StreamingEnabled` | `true` |
| Studio `HttpService.HttpEnabled` | `false` |
| Local `.rbxl`/`.rbxlx` files in `D:\roblox projects\RBLX file` | `idk.rbxl`, `Last_Shift.rbxl`, `learn.rbxl`, `null_protocol.rbxl` (**no `bus_horror` place file**) |
| Rojo `default.project.json` `placeId` / `gameId` | Not configured |
| Existing instances in Studio `Place1` | Default template only (`Workspace` = 4 children: Camera, Baseplate, Terrain, SpawnLocation; `ReplicatedStorage`, `ServerScriptService`, `StarterPlayerScripts` = 0 children) |

## Phase 2 Update (2026-11-29)

| Check | Status |
|---|---|
| `BH_Route` greybox geometry in Workspace | ✅ 37 instances (12 Models, 25 Parts), 0 Workspace 3D overlaps |
| Island ground (`BH_Island_Ground`) | ✅ `400×2×400` at `Y=1` (`TopY=2`), clear above Baseplate (`TopY=0`), 0 Z-fighting |
| Road loop (4 trimmed segments + 4 corners) | ✅ Flush Clockwise loop (`gap = 0.000`, `TopY = 3`), 0 corner Z-fighting |
| Bus stops (5 stops, Clockwise order) | ✅ `Stop_01..05` curbs (`>= 4` studs off road) + `2.0`-tall inner-lane zones |
| Depot (building + spawn zone) | ✅ Inside SW interior (`>= 17` studs road clearance), zero road blockage |
| Destination & Return Point | ✅ South-East (`Destination`) & South-West (`ReturnPoint`) after `Stop_05`, curbs off road |
| Bus-width Blockcast + floor continuity | ✅ `1140` studs swept (`0` hits), `579` floor samples (`0` gaps) |
| Zones + Pathfinding + Physical SW walk | ✅ `8/8` Zones triggered, `8/8` Pathfinding legs, `3/3` continuous SW corner walks |
| Negative + Regression checks | ✅ `4/4` Negative, `4/4` Regression (`SpawnLocation` updated to `Y=2.5`, 0 user errors) |
| Docs updated | ✅ `docs/ASSET_MANIFEST.md`, `docs/GREYBOX_HIERARCHY.md`, `docs/GREYBOX_TEST_REPORT.md` |

## Verification Conclusion

- **The currently open Studio document (`Place1`) is NOT a dedicated, saved, or cloud-linked `bus_horror` experience or test place.** It is an unsaved default Studio template (`PlaceId = 0`, `GameId = 0`, `persistedToCloud = false`).
- **Rojo is installed in Studio (`PluginGuiService.Rojo 7.7.1`)**, but `bus_horror` has not yet been synced into a saved `bus_horror` place.
- **No cloud experience, place, or version was created, modified, or published.**
- **Greybox route geometry is built in Studio but NOT saved to disk.** Save the `.rbxl` file to persist.
