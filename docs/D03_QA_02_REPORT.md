# D03-QA-02 Report — Road Connectivity, Vehicle Traversal & Route Continuity (Post-Fix Re-Verification)

> **Test ID:** `D03-QA-02` (kèm bằng chứng trực quan `D03-QA-01` & kiểm thử điều khiển `BH_Vehicle_Bus`)  
> **Ngày kiểm thử:** 2026-11-30 (Asia/Ho_Chi_Minh)  
> **Build / Place:** `GuideRealm Experience` (`PlaceId = 91689446930466`, `UniverseId = 10779825120`, đã lưu `TeamCreate Version 12` qua `save_place`)  
> **Environment:** Roblox Studio `Edit` & `Play` Mode (`Server` + `Client`, character `singmetosweep` / `UserId = 11662070693`, Studio MCP)  
> **Thay đổi xác minh trong lượt kiểm thử này:** Hoàn tất [DECISIONS.md](../DECISIONS.md) (`DEC-01`, `MAP-01..09`), dựng mới `Workspace.Map` theo ảnh JPG bằng [build_jpg_greybox_map.luau](../scripts/build_jpg_greybox_map.luau) (lưu trữ `BH_Route` cũ vào `ServerStorage.BH_LegacyArchive.BH_Route_400x400`), và tích hợp auto-spawn + động cơ `VectorVelocity` / `AlignOrientation` cho `BH_Vehicle_Bus` trong [VehicleService.luau](../src/server/Systems/VehicleService.luau).

---

## 1. Kết luận Tổng quát (Verdict: `PASS — P0/P1 Resolved`)

Toàn bộ các lỗi chặn (`P0` / `P1`) từ lượt chạy trước trên `BH_Route` đã được sửa triệt để và nghiệm thu `PASS` trên bản đồ mới **`Workspace.Map`**:

1. **`BUG-QA02-01` (`P0`) ĐÃ KHẮC PHỤC:** `Depot_Apron_Main` tại `Depot_Main` được đặt phẳng đồng cao độ `TopY = 3.0` với toàn bộ hệ thống đường xung quanh. Quét `Blockcast` (`10×3.8×22`) dọc lối ra phía Bắc (`Z = 295 → 92`) và rẽ Tây ra `Highway_West` trả về **`CLEAR`**; lái bàn phím thực tế (`W`) từ `BH_Depot_SpawnZone (-495, 4.64, 295)` thoát Depot trơn tru (`189.17` studs tới `Z = 105.83`, `UpVector.Y = 1.0`).
2. **`BUG-QA02-02` (`P1`) ĐÃ KHẮC PHỤC:** Toàn bộ vành đai đường chính được mở rộng lên **`34` studs** (đường nhánh phụ `28` studs, cầu Sân Bay `34` studs), tách intersection sạch (`0` cặp overlap mặt đường).
3. **Chạy trọn vòng `5.360` studs theo chiều kim đồng hồ bằng vật lý thực (`LinearVelocity Vector + MaxAxesForce` & `AlignOrientation`) ở cả 2 tốc độ:**
   - **Lượt chậm (`15` studs/s, vào tâm cua `dist < 8`):** Hoàn tất `23/23` waypoints (`DistTotal = 5.354,41` studs trong `410,47s`), kết thúc tại `(-495.30, 4.44, 299.99)`, **`Collisions = 0`**, **`FloorMisses = 0`**, `MinUpY = 0.99992`, kích hoạt đủ `8/8` vùng theo đúng thứ tự.
   - **Lượt tốc độ gameplay bình thường (`50` studs/s, lookahead sớm `dist < 16`):** Hoàn tất `23/23` waypoints (`DistTotal = 5.408,71` studs trong `116,73s`), kết thúc tại `(-496.82, 4.43, 304.43)`, **`Collisions = 0`**, `MinUpY = 0.99776`, kích hoạt đủ `8/8` vùng theo đúng thứ tự *(ghi nhận `108` frame cắt góc nhẹ qua mép cỏ `Island_Base` khi rẽ sớm `dist < 16` ở giao lộ đường phụ; khi ôm đúng tâm cua `dist < 8`, `FloorMisses = 0`)*.
4. **Cầu vượt 2 tầng `13.7°` (`Overpasses_2Tier`, `TopY = 20.0`):** Xe vượt mượt cả `Overpass_Metro_NW` (`50` studs/s: `maxY = 22.12`, `minUpY = 0.9636`, `reachedTarget = true`) và `Overpass_Metro_SE` (`15` & `50` studs/s: `maxY = 21.47–21.53`, `minUpY = 0.9687–0.9704`, `reachedTarget = true`).
5. **Điều khiển thực tế trong Play Mode & Console:** `StartShiftRequest (Solo, Bus)` tự spawn `Workspace.BH_ActiveVehicles.BH_Vehicle_Bus_11662070693` (`SERVER_NIL`, `AssemblyMass = 340.66`, `MaxAxesForce = [181500, 0, 181500]`), đặt người chơi vào `DriverSeat`, nhận đầy đủ phím `W / A / S / LeftShift / H`, khóa thoát xe khi đang chạy (`Space` giữ `JumpPower = 0` và giữ tài xế trên `DriverSeat`), và không có lỗi script dự án trong Output.

---

## 2. Kết quả Kiểm tra Địa phương Trước Khi Sync & QA Live

| Kiểm tra | Lệnh thực thi | Kết quả thực tế | Trạng thái |
|---|---|---|---|
| **Map Builder Dry-Run & 2D Audit** | `lune run scripts/build_jpg_greybox_map` | `Generated 316 parts (5 stops)`, `AUDIT PASS: 0 road overlaps, 0 road-district collisions` | **PASS** |
| **Lune Unit & Contract Suite** | `lune run scripts/test_runner` | `TOTAL: 35 | PASSED: 35 | FAILED: 0` | **PASS** |
| **Selene Static Analysis** | `selene src scripts/build_jpg_greybox_map.luau` & `selene --config tests/selene.toml tests` | `0 errors, 0 warnings, 0 parse errors` ở cả 2 lần kiểm | **PASS** |
| **StyLua Format Check** | `stylua --check src tests scripts` | Exit code `0` (sạch format) | **PASS** |
| **Rojo Place Build Check** | `rojo build default.project.json -o bus_horror_verify.rbxlx` | Build thành công (đã dọn file tạm) | **PASS** |

---

## 3. Bảng Kết quả Chi tiết Theo Mẫu QA (`D03-QA-02`)

| Case ID | Hạng mục kiểm tra | Steps | Expected | Actual | Evidence | Status / Severity | Owner / Next Action |
|---|---|---|---|---|---|---|---|
| **D03-QA-02A** | **Scene `Workspace.Map` & Auto-Spawn Bus (`Solo Bus`)** | Kiểm tra `Workspace.Map` ở `Edit`; vào `Play`, gửi `StartShiftRequest ({mode="Solo", vehicleId="Bus"})` trên `Client` và kiểm tra `Server`. | `Workspace.Map` dựng đúng bố cục JPG; `BH_Vehicle_Bus` tự spawn tại `BH_Depot_SpawnZone`, `DriverSeat` có tài xế, `LinearVelocity` ở mode `Vector` (`SERVER_NIL`). | `Workspace.Map` gồm `316` BaseParts (`395` descendants). Sau `StartShiftRequest`, `BH_Vehicle_Bus_11662070693` spawn tại `(-495, 4.64, 295)`, `forwardVec = [0, 0, -1]`, `assemblyMass = 340.66`, `owner = SERVER_NIL`, `DriveVelocity.Mode = Vector / World / PerAxis`, `MaxAxesForce = [181500, 0, 181500]`, `seatOcc = singmetosweep`, HUD chuyển `ActiveShift \| ParkedDepot`. | `execute_luau` (`Edit`/`Server`/`Client`), `script_read` trên `Server.Systems.VehicleService`. | **PASS** | Không cần sửa thêm; `save_place` đã lưu `Version 12`. |
| **D03-QA-02B** | **1) Độ nối liền road segments, gap, barrier & Depot Exit** | Chạy `Blockcast` lối ra Depot; quét Raycast dọc `22` chặng (`5.360` studs) ở tâm & 2 vệt bánh (`±4.2` studs); kiểm tra `OverlapParams` trên mặt đường. | `0` khe hở/thiếu sàn đường, `0` bậc kẹt xe tại Depot, `0` vật cản chặn tuyến. | `depotNorthBlocked = "CLEAR"`, `depotWestBlocked = "CLEAR"`. Quét `22` chặng: `missingFloorCount = 0`, `missingRoadOnlyCount = 0` (`minRoadY = 3.08`, `maxRoadY = 3.08`), `blockedLegCount = 0`, `roadSurfaceOverlapPairs = 0`. | `execute_luau` (`Server`) Route Geometry & Blockcast Audit. | **PASS** | Giữ chuẩn cao độ `TopY = 3.0` khi mở rộng prop ở Phase 2. |
| **D03-QA-02C** | **2) Bus qua cua, dốc, giao lộ; không lật / kẹt (`15` & `50` studs/s + Keyboard Live)** | (a) Lái `BH_QA_Bus` hết vòng `5.360` studs ở `15` studs/s (`Slow_15`) & `50` studs/s (`Normal_50`); (b) Test riêng `Overpass_Metro_NW` (`50`) & `SE` (`15`, `50`); (c) Lái `singmetosweep` bằng phím `W`, `W+A`, `LeftShift`, `S`, `H`. | Xe đi hết vòng, leo/xuống dốc `13.7°` (`TopY = 20.0`) mượt, không đụng công trình, không lật. | **Full Route `Slow_15`:** `DistTotal = 5354.41`, `Elapsed = 410.47s`, `Collisions = 0`, `FloorMisses = 0`, `MinUpY = 0.99992`. **Full Route `Normal_50`:** `DistTotal = 5408.71`, `Elapsed = 116.73s`, `Collisions = 0`, `MinUpY = 0.99776` (`FloorMisses = 108` do vào cua sớm `dist < 16`). **Overpass `NW/SE`:** đạt `maxY = 21.47–22.12`, xuống lại `3.0` sạch (`reachedTarget = true`). **Phím thật:** `W` ra Depot (`Z = 295 → 105.83`), `W+A` rẽ trái (`[-512.02, 78.52]`), `LeftShift` phanh dừng (`vel ≈ 0`), `S` lùi (`29.75` studs), HUD hiển thị tốc độ trực tiếp (`Speed: 5`, `Speed: 50 studs/s`). *Lưu ý `INFO / Low`:* Xe bẻ lái xuống kênh nước nội đảo (`Y = 0.148`) nếu chạy off-road vì greybox chưa gắn hộ lan/lan can. | `Slow_15` (`DONE`), `Normal_50` (`DONE`), `nw50`/`se15`/`se50` telemetry, `user_keyboard_input` + `Playtest_Bus_PostDrive`. | **PASS** *(lưu ý `INFO / Low` hộ lan kênh nước ở Phase 2)* | Đánh dấu thêm guardrail dọc kênh/bờ vực trong Phase 2 art pass. |
| **D03-QA-02D** | **3) Stop markers reachable, đúng bên đường & đủ vùng dừng** | Kiểm tra `Workspace.Map.Route.Stops` (`Stop_01..05`), tọa độ lề phải, `Zone` vs chiều xe (`Clockwise`), và kiểm chứng kích hoạt thực tế khi lái qua `Slow_15` & `Normal_50`. | Đủ `5` trạm `Stop_01..05`, nằm đúng bên phải chiều xe chạy, đủ kích thước (`16×28` / `28×16`), chạm zone sạch trên cả 2 lượt chạy. | Cả `Stop_01..05` (`DwellTimeSeconds = 8`, `StopIndex = 1..5`) đều nằm lề phải đường `34` studs và kích hoạt tuần tự khi xe chạy bám tuyến ở cả `15` và `50` studs/s. | `Workspace.Map.Route` inspection & `VisitedOrder` ở `Slow_15` + `Normal_50`. | **PASS** | Khi nối `RouteStopService` server, đọc trực tiếp `Tag: BH_BoardingZone` + `Attribute: StopIndex`. |
| **D03-QA-02E** | **4) Destination & ReturnPoint tiếp cận được, không cần nhảy khỏi xe hay reset** | Tiếp tục qua `Stop_05` → cầu Sân Bay → `Destination_Main (Sân Bay loop)` → `ReturnPoint_Depot (Nhà Thờ Đức Bà)` → `Depot_Main`; kiểm tra khóa `Space` khi lái (`BH_Vehicle_Bus_11662070693`). | Tới được `Destination_Zone` và `ReturnPoint_Zone` rồi về lại `Depot`; không cần nhảy khỏi xe; phím `Space` bị khóa thoát khi xe đang lăn bánh. | Vòng `Sân Bay` (`34`-stud road + cầu) thông suốt cả 2 tốc độ; `Destination_Zone` & `ReturnPoint_Zone` kích hoạt trước khi về `Depot_Main (-495, 295)`. Bấm `Space` trong khi giữ `W` (`DrivingRoute`): `JumpPower = 0`, tài xế vẫn ngồi trên `DriverSeat`. | `Slow_15` & `Normal_50` `VisitedOrder`, `user_keyboard_input` (`W` + `Space`) trên `Client`/`Server`. | **PASS** | Giữ nguyên luật khóa thoát xe khi đang chạy (`ExitPenaltyTriggered` cho các trường hợp rời ghế cưỡng bức). |
| **D03-QA-02F** | **5) Thứ tự route node, duplicate ID & bỏ sót stop** | Quét toàn bộ descendants trong `Workspace.Map.Route` (`17` BaseParts); đối chiếu tên, `StopIndex`, và chuỗi kích hoạt ở 2 lượt chạy. | `0` duplicate ID, đủ `5` stops (`1..5`), không bỏ sót stop nào, thứ tự đúng `Depot → Stop_01..05 → Destination → ReturnPoint`. | `dupes = []`, `5/5` Stops có `StopIndex = 1..5`, thứ tự kích hoạt trùng khớp 100% ở cả `Slow_15` và `Normal_50`: `BH_Depot_SpawnZone → Stop_01_Zone(#1) → Stop_02_Zone(#2) → Stop_03_Zone(#3) → Stop_04_Zone(#4) → Stop_05_Zone(#5) → Destination_Zone → ReturnPoint_Zone`. | `Route` scan (`dupes = []`) & telemetry `VisitedOrder`. | **PASS** | Sẵn sàng nối tuyến vào gameplay loop. |
| **D03-QA-02G** | **Output Console & Visual Capture Evidence** | Thu thập `get_console_output` và chụp hình `screen_capture` với `camera_position` / `look_at_position` tường minh trong `Edit` và `Play`. | `0` lỗi script dự án; có ảnh kiểm chứng bố cục map mới, khu Depot, và Bus đang chạy cùng HUD. | **Console (`Play`):** `0` lỗi Luau từ code dự án (`[ServerBootstrap] Initialized 3 service(s), started 3`, `[ClientBootstrap] Initialized 3 client module(s), started 3`; chỉ có 5 dòng cảnh báo asset avatar Roblox `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type`; ở phiên chuyển `TeamCreate` trước đó ghi nhận 1 cảnh báo `Sit : param is not a Humanoid or humanoid is dead` khi dừng Playtest). **Visual:** Đã chụp `MapJPG_TopDown_Edit`, `MapJPG_Iso34_Edit`, `MapJPG_Depot_Edit` (Edit Mode) và `Playtest_Bus_PostDrive` (Play Mode thấy rõ xe Bus vàng + tài xế + đường `34` studs + `Stop_01` + `HudStub`). | `get_console_output`, `screen_capture` (`MapJPG_TopDown_Edit`, `MapJPG_Iso34_Edit`, `MapJPG_Depot_Edit`, `Playtest_Bus_PostDrive`). | **PASS** | — |

---

## 4. Tọa độ & Điểm Kích hoạt Đã Kiểm chứng Trên `Workspace.Map`

| Node / Checkpoint ID | Tọa độ Zone `(X, Y, Z)` | Tọa độ Marker / Landmarks `(X, Y, Z)` | Kích hoạt `Slow_15` (`DistTotal` cuối: `5.354,41`) | Kích hoạt `Normal_50` (`DistTotal` cuối: `5.408,71`) | Lề đường (`Clockwise`) |
|---|---|---|---|---|---|
| `BH_Depot_SpawnZone` | `(-495, 5.05, 295)` | `BH_Depot_Building (-425, 11, 245)` | `(-495, 295)` | Kích hoạt đầu ca | Khởi hành hướng `-Z` |
| `Stop_01` (`Khu Công Nghiệp`, `#1`) | `(-550, 5.05, -180)` | `(-536, 7.5, -180)` | `(-560, -155)` | Kích hoạt #2 | Lề phải (`+X` trên hướng `-Z`) |
| `Stop_02` (`Sân Vận Động`, `#2`) | `(-340, 5.05, -446)` | `(-340, 7.5, -432)` | `(-365, -456)` | Kích hoạt #3 | Lề phải (`+Z` trên hướng `+X`) |
| `Stop_03` (`Bảo Tàng Lịch Sử`, `#3`) | `(230, 5.05, -446)` | `(230, 7.5, -432)` | `(205, -455)` | Kích hoạt #4 | Lề phải (`+Z` trên hướng `+X`) |
| `Stop_04` (`Khuôn Viên Công Viên`, `#4`) | `(836, 5.05, 50)` | `(821, 7.5, 50)` | `(845, 25)` | Kích hoạt #5 | Lề phải (`-X` trên hướng `+Z`) |
| `Stop_05` (`Khu Metropolitan`, `#5`) | `(310, 5.05, 386)` | `(310, 7.5, 372)` | `(335, 395)` | Kích hoạt #6 | Lề phải (`-Z` trên hướng `-X`) |
| `Destination_Main` (`Sân Bay`) | `(183, 5.05, 640)` | `(166, 9, 640)` | `(189, 615)` | Kích hoạt #7 | Lề phải lối vào cầu Sân Bay |
| `ReturnPoint_Depot` (`Nhà Thờ Đức Bà`) | `(-150, 5.05, 386)` | `(-150, 8, 372)` | `(-125, 395)` | Kích hoạt #8 | Lề phải (`-Z` trên hướng `-X`) |

---

## 5. Bước Tiếp theo Đề xuất (Phase Gameplay Loop)

1. Nối logic nghiệp vụ dừng trạm (`BH_BoardingZone` + `StopIndex` + `DwellTimeSeconds`), đếm hành khách / sự kiện kinh dị dọc tuyến `Workspace.Map.Route` vào server service (`RouteStopService`).
2. Ở phase dựng asset chi tiết (Phase 2), bổ sung hộ lan / bó vỉa thấp tại các đoạn đường ven kênh nước nội đảo và dốc cầu Sân Bay để chặn người chơi bẻ lái off-road xuống nước.
