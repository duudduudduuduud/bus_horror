# Ngày 03 Gate Review — Scope, Rules, Acceptance & Decisions

> **Mốc áp dụng:** **Ngày 03 — Greybox island và route** + **Phụ lục Bổ trợ Ngày 03 (Dựng bản đồ Island theo ảnh JPG tham chiếu)**  
> **Nguồn đối chiếu:**
> - `D:\roblox projects\docs\Roblox_Bus_Horror_20_Ngay_AI_Prompt_Playbook_Bo_Sung_Ban_Do_Ngay_03.docx` (Mục `Ngày 03` & `Phụ lục bổ trợ Ngày 03`: `D03-MAP-01..08`, `D03-QA-01..04`, Mục `E`)
> - `docs/BUS_HORROR_GDD_MVP.docx` (Mục `08`, `11`, `12`)
> - [MapLayout.md](MapLayout.md), [DECISIONS.md](../DECISIONS.md), [GREYBOX_HIERARCHY.md](GREYBOX_HIERARCHY.md), [GREYBOX_TEST_REPORT.md](GREYBOX_TEST_REPORT.md), [GameConfig.luau](../src/shared/Config/GameConfig.luau)
> - **Ngày rà soát:** 2026-11-30 (Asia/Ho_Chi_Minh)

---

## 1. Bối cảnh Hiện trạng Repo & Studio (Reality Check Trước Khi Duyệt)

1. **Độ lệch trình tự giữa Playbook và Repo hiện tại:**
   - Ngày 29/11, một greybox tuyến chữ nhật `BH_Route` (`400 × 400`, `5` stops) đã được dựng tạm và pass smoke test trong Studio ([GREYBOX_TEST_REPORT.md](GREYBOX_TEST_REPORT.md)).
   - Ngày 30/11 sáng, phần lõi code **Ngày 04 & Ngày 05 P0** (`Bootstrap`, `RoundPhase`/`VehiclePhase`, `RemoteRegistry`, `AssetContracts`, `VehicleKinematics`, `RunService`, `EconomyService`, `VehicleService`, `RunController`, `BusController`, `HudStub`) đã được implement và pass `33/33` Lune tests ([BUS_CONTROLLER_QA_REPORT.md](BUS_CONTROLLER_QA_REPORT.md)).
   - Tuy nhiên, **Ngày 06 (`RouteStopService`) chưa được viết**, và các file `src/` **chưa hardcode tên instance trong `Workspace`** ngoài `GameConfig.DEFAULTS.MaxStopCount = 5` và quy chuẩn xe `BH_Vehicle_Bus` (`10 × 1.5 × 22`, `-Z` forward). Vì vậy việc tái dựng greybox Ngày 03 theo ảnh JPG **không gây gãy code Ngày 04–05**, miễn giữ đúng contract xe, stop count đã chốt và không đổi API.
2. **Place Studio đang mở:** `GuideRealm Experience` (`PlaceId: 91689446930466`, `GameId: 10779825120`, `StreamingEnabled = true`), có sẵn `BH_Route` và scripts synced.
3. **Blocker cần xử lý trước khi dựng geometry & QA:** Cửa sổ `RobloxStudioBeta` hiện có `MainWindowHandle = 0` nên `screen_capture` chỉ chụp ra nền trắng + `ViewSelector`. Cần mở hiển thị 3D Viewport trước khi chạy `D03-MAP-02`, `03`, `08` và `D03-QA-01..04`.
4. **Tài liệu Playbook còn thiếu trong repo:** Playbook yêu cầu đọc/cập nhật `TASKS.md`, `QA_CHECKLIST.md`, `ANTIGRAVITY_WORKFLOW.md` và `GDD.md` (hiện repo mới có `BUS_HORROR_GDD_MVP.docx`, [MapLayout.md](MapLayout.md) và [DECISIONS.md](../DECISIONS.md)).

---

## 2. Duyệt SCOPE Ngày 03 (Phạm vi Bắt buộc & Cấm Vượt Phạm vi)

### 2.1. In-Scope (Được phép & Bắt buộc làm trong Ngày 03)
- **Mục tiêu gốc Ngày 03:** Đảo + biển bao quanh, `Depot`, `road loop`, `4–6 stop markers` (kèm boarding/alignment zone), `Destination`, và `ReturnPoint`, đạt chuẩn reachable bằng `BH_Vehicle_Bus` và không softlock.
- **Chuỗi 8 task bổ trợ bản đồ JPG (`D03-MAP-01` → `D03-MAP-08`):**
  1. `D03-MAP-01` *(đã lập bản draft)*: Khảo sát Studio + lập `MapLayout.md` / `DECISIONS.md` với hệ trục, origin, scale assumption, bảng khu vực.
  2. `D03-MAP-02`: Dựng khối đảo (`Island_Base`), biển bao quanh (`Ocean`), bờ biển theo silhouette ảnh và vùng xanh nội đảo (`GreenSpace_<Area>`). *(Cần chốt `MAP-09` về sông/hồ vàng nội đảo).*
  3. `D03-MAP-03`: Dựng mạng đường chính dạng modular (`Highway_Segment_###`, `Junction_###`) theo nét đỏ trên ảnh (mặt đường asphalt trung tính + lớp `RoadGuide_###` có thể ẩn/xóa).
  4. `D03-MAP-04`: Đặt footprint + signage đọc được cho toàn bộ các khu trên ảnh trong `Districts` & `Landmarks` (giữ `TODO` với tên chưa chốt).
  5. `D03-MAP-05`: Tùy biến nội khu `Cảng` (bến/wharf, kho/container placeholder, lối nối highway) và `Khu Metropolitan` (ô block nội khu, đường phụ, khoảng mở) nhưng **giữ nguyên footprint & tiếp giáp đường**.
  6. `D03-MAP-06`: Tích hợp `Depot`, `4–6 Stops`, `Destination`, `ReturnPoint` vào bản đồ mới, không tạo hệ thống route thứ hai.
  7. `D03-MAP-07`: Cleanup (`Guides` tách riêng/xóa), kiểm tra readability 3 góc nhìn (top-down, driver view, bờ biển), collision/seams/part count/streaming.
  8. `D03-MAP-08`: Báo cáo bàn giao Map Day 03 + cập nhật `MapLayout.md`, `DECISIONS.md`, `ASSET_MANIFEST.md` (và `TASKS.md` khi có).

### 2.2. Out-of-Scope (Bị CẤM trong Ngày 03)
- **Cấm thêm địa danh ngoài ảnh:** Không thêm đảo phụ, khu dân cư lớn hay landmark không có trên JPG (loại bỏ tên minh họa từ GDD cũ như *Khu Dân Cư Sườn Đồi*, *Ngọn Hải Đăng Mờ Sương* khỏi layout trừ khi Producer tự bổ sung vào `DECISIONS.md`).
- **Cấm làm Art/Detail sớm:** Không dựng nội thất tòa nhà, mesh nặng, texture PBR hoàn chỉnh hay phủ cây tràn lan lên lòng đường/footprint.
- **Cấm thêm Gameplay ngoài Ngày 03:** Không thêm NPC spawning, Traffic AI waypoint dày, Puzzle, Buff/Economy/Cargo/Military gameplay, kill plane hoặc teleport recovery tự chế chưa duyệt.
- **Cấm Publish / Đụng Data Live:** Không publish public hoặc sửa production DataStore.

### 2.3. Xung đột Scope Phát hiện Cần Chốt Trước `D03-MAP-02`
1. **Lệch cấu trúc Naming (`BH_Route` vs `D03-MAP`):** Studio hiện dùng `Workspace.BH_Route` (`BH_Terrain`, `BH_Road`, `BH_Depot`, `BH_Stops.BH_Stop_01..05`), còn Phụ lục Ngày 03 gợi ý `Workspace/Map/Island`, `Roads/Highway_Main`, `Districts/...`, `Landmarks/...`, `Stops/Stop_01`. Cần chốt 1 chuẩn thống nhất ở `MAP-08` để Ngày 06 `RouteStopService` bám theo.
2. **Lệch số lượng Stop (`4–6` vs `5` vs `6`):** `GameConfig.DEFAULTS.MaxStopCount = 5` và `BH_Route` dùng `5` stop; GDD Mục 08 minh họa `6` stop; Playbook cho phép `4–6`. Cần chốt dứt điểm `5` hay `6` stop ở `MAP-08`.
3. **Sông/hồ màu vàng & 3 vùng 2 tầng bôi bút chì (`bị che lấp 2 tầng`):** Phụ lục `D03-MAP-02` nhấn mạnh *"Đảo là một khối đất liên tục, biển bao quanh"*, nhưng ảnh JPG vẽ rõ mạng **sông/hồ vàng** cắt qua nội đảo và **3 vùng bôi chì 2 tầng**. Cần chốt ở `MAP-06` & `MAP-09` trước khi dựng khối đất/đường.

---

## 3. Duyệt RULES Ngày 03 (Kỷ luật Thực thi Bắt buộc)

| Nhóm Rule | Quy tắc khóa | Ghi chú áp dụng thực tế |
|---|---|---|
| **1. Gate Sequence** | Không chuyển sang `D03-MAP-02` (tạo/xóa/di chuyển geometry) khi `D03-MAP-01` và các quyết định `MAP-01..09` liên quan chưa được Producer duyệt. Không mở Ngày 04+/Art pass khi còn **P0 blocker**. | Hiện đang dừng đúng cổng sau `D03-MAP-01`. |
| **2. Single-Writer & Phân vai** | Chỉ **1 agent ghi trên 1 tài nguyên/file tại 1 thời điểm**. Antigravity phụ trách Studio scene/playtest/QA (`D03-MAP-01..08`, `D03-QA-01..04`); Codex chỉ sửa Luau/config/validator khi có task riêng (VD: `D03-MAP-06` nếu cần chỉnh `GameConfig.MaxStopCount`). | Không giao cả hai sửa cùng file. |
| **3. Source of Truth & Anti-Hallucination** | Ảnh JPG chỉ là tham chiếu bố cục tương đối, **không phải bản vẽ kỹ thuật có tỷ lệ**. Mọi nhãn mơ hồ/khác biệt giữ `TODO` hỏi Producer, không tự bịa địa danh. Không biến màu ký hiệu (đỏ đường, xanh dương chữ) thành vật liệu bắt buộc trong game. | Đã ghi đủ sai khác vào `MAP-03`. |
| **4. Backup Trước Khi Thay Thế** | Không xóa hoặc ghi đè `Workspace.BH_Route` hiện tại khi chưa tạo backup (save `.rbxl` / nhân bản archive / Version History) và chưa được Producer duyệt (`MAP-07`). | Bảo toàn toàn bộ test greybox ngày 29/11. |
| **5. Rojo, Streaming & Place Safety** | Chỉ thao tác trên test place được xác nhận (`DEC-01`). Không sửa script synced qua Studio `multi_edit` (sửa trên filesystem để Rojo sync); sau mọi thay đổi `.luau` phải **Stop → Play** lại. Mọi cụm model map thiết kế tương thích `Workspace.StreamingEnabled = true` (`Atomic` cho route/markers nếu client cần đọc đủ). | `GameConfig` & `AssetContracts` giữ pure-Luau tương thích Lune. |
| **6. Reporting & Commit Hygiene** | Mỗi prompt trả báo cáo: `Changed / Objects or files / Tests run / Not tested / Risks / Next step` + screenshot/Explorer. Commit đúng file bằng `git add <file>`, chạy `lune run scripts/test_runner`, `selene`, `stylua --check`. | Không dùng `git add .` bừa bãi; không báo Pass nếu chưa chạy thật. |

---

## 4. Duyệt ACCEPTANCE CRITERIA Ngày 03 (Tiêu chuẩn Nghiệm thu Đo được)

### 4.1. Cổng Nghiệm thu Theo Từng Bước Dựng (`D03-MAP-01` .. `D03-MAP-08`)
- **`D03-MAP-01` (Layout Plan):** Có sơ đồ top-down, hệ trục `X/Z/Y` + Bắc `-Z`, origin đề xuất, bounding box + scale gắn nhãn assumption, danh sách đủ khu vực kèm vùng tương đối/road access/uncertainty. **Đã lập xong bản thảo; chờ Producer sign-off.**
- **`D03-MAP-02` (Island & Water):** Landmass liên tục khớp silhouette ảnh, biển bao quanh rõ ràng, vùng xanh nội đảo không đè đường/nhà, bờ biển có độ cao/collision chống rơi xe; có screenshot top-down + Explorer hierarchy.
- **`D03-MAP-03` (Road Network):** Đường modular nối khít (`gap = 0`), không Z-fighting, không xuyên district, đủ rộng cho `BH_Vehicle_Bus` (`10×22`, cua `32°`), nút giao/cầu không kẹt, lớp `RoadGuide` phân biệt và ẩn/tách được; có screenshot top-down bật guide.
- **`D03-MAP-04` (Districts & Landmarks):** Đủ các khu theo ảnh trong `Districts` & `Landmarks`, có tên tạm/`TODO`, footprint, pivot và đường tiếp cận; signage không ngược chữ, đọc được từ mặt đường và top-down không bị che.
- **`D03-MAP-05` (`Cảng` & `Metropolitan`):** Nhìn rõ đặc trưng cảng và khu đô thị lớn; nội khu không chặn highway/nhánh nối; giữ đúng vị trí tương đối và footprint ngoài; không thêm gameplay mới.
- **`D03-MAP-06` (Route Integration):** `Depot`, `4–6 Stops`, `Destination`, `ReturnPoint` có ID duy nhất, đúng thứ tự khép kín, nằm trên mặt đường/zone hợp lệ (không chìm đất/nước/tòa nhà), reachable bằng bus; không còn marker mồ côi.
- **`D03-MAP-07` (Cleanup & Performance):** Xóa/cô lập toàn bộ guide/debug parts khỏi runtime, không lỗi collision ẩn/lỗ terrain/road seam, đọc được từ 3 góc nhìn (top-down, driver, bờ biển), báo số `BasePart`/`Model` và đảm bảo `StreamingEnabled` không làm mất reference route/marker.
- **`D03-MAP-08` (Handover):** Báo cáo đầy đủ Hierarchy, Registry, Road Graph, Assumptions, Deviations, Known Issues + screenshots top-down & driver view + cập nhật `MapLayout.md`, `DECISIONS.md`, `ASSET_MANIFEST.md` (và `TASKS.md`).

### 4.2. Bộ Kiểm thử Nghiệm thu Bắt buộc (`D03-QA-01` .. `D03-QA-04`) — Mẫu Báo cáo Chuẩn
Mỗi case phải ghi đủ `Test ID / Environment / Steps / Expected / Actual / Evidence / Status-Severity / Owner-NextAction`, **cấm báo Pass bằng suy đoán**:
1. **`D03-QA-01` — Visual Comparison với JPG:** Chụp top-down vuông góc toàn đảo + cận cảnh các vùng; đối chiếu bảng Expected/Actual từng khu, đường đỏ, biển, sông vàng, `Cảng`, `Metropolitan`, `Sân bay`. *(Yêu cầu khắc phục viewport trắng `MainWindowHandle = 0` trước khi chạy).*
2. **`D03-QA-02` — Road Connectivity & Bus Traversal:** Chạy Play Test điều khiển `BH_Vehicle_Bus` từ `Depot` qua đủ `Stops` → `Destination` → `ReturnPoint` → `Depot` ở **2 mức tốc độ** (chậm & tốc độ gameplay `50` studs/s): không gap/lật/kẹt, mọi cua/dốc/cầu đi mượt, stop reachable.
3. **`D03-QA-03` — Collision, Boundary, Spawn & Softlock:** Kiểm tra đi bộ + lái xe dọc toàn bờ biển, mép nước, gầm cầu/2 tầng, bến cảng, lề đường/signage/cây xanh, spawn/respawn và tình huống lệch đường quay đầu. Phân loại rõ `P0` / `P1` / `P2`.
4. **`D03-QA-04` — Performance, Streaming & Cross-Device:** Test trên **Desktop** + ít nhất **1 Mobile/Emulator**; ghi rõ cấu hình, thời lượng, FPS/frametime (`Developer Console` / `MicroProfiler`), part/instance count, hành vi `StreamingEnabled` khi qua ranh giới district, và kiểm tra camera/UI không bị che.

### 4.3. Chính sách Đóng cổng Ngày 03 (`NO-GO Gate`)
- **Bắt buộc `P0 = 0`:** Bất kỳ lỗi không đi hết route, stop unreachable, softlock, rơi khỏi map, hoặc spawn lỗi trong geometry → **KHÔNG ĐƯỢC đóng Ngày 03**, không chuyển sang art pass hay Ngày 04/06.
- **Điều kiện đóng cổng:** `D03-QA-01..04` có bằng chứng thật (screenshot + log + số liệu), repo checks pass (`lune run scripts/test_runner`, `selene`, `stylua --check`), và **Producer ký duyệt** trong `DECISIONS.md`.

---

## 5. Ma trận Quyết định Liên quan Ngày 03 (Tổng hợp Cổng Khóa)

> Chi tiết phương án và ô ghi quyết định nằm tại [DECISIONS.md](../DECISIONS.md). Toàn bộ mục dưới đây cần trạng thái `APPROVED` (hoặc chốt phạm vi tạm) trước khi dựng geometry tương ứng:

| Mã | Mức ưu tiên khóa | Nội dung quyết định | Tác động trực tiếp trong Ngày 03 |
|---|---|---|---|
| **DEC-01** | **Khóa ngay** | Xác nhận `GuideRealm Experience (91689446930466)` là test place chính thức (hay tạo/đổi tên place khác). | Chọn đúng nơi dựng `D03-MAP-02..08` & tránh sai place khi Playtest. |
| **MAP-01** | **Khóa ngay** | Chốt Origin `(0, 0, 0)` tại **Tâm đảo chính** hay **`Depot_Main`**. | Định chuẩn toàn bộ tọa độ `MapLayout.md` và `D03-MAP-02`. |
| **MAP-02** | **Khóa trước `MAP-06`** | Chỉ định vị trí đặt **Depot chính** trên bố cục ảnh JPG (3 ô trống cạnh `Cảng` hay rìa `Metropolitan`...). | Quyết định điểm xuất phát và `ReturnPoint` ở `D03-MAP-06`. |
| **MAP-03** | **Khóa trước `MAP-04`** | Chốt tên chuẩn cho các cặp lệch (`THÁP`+`DATA CENTER` vs `Đài Center`; `NHÀ THỜ ĐỨC BÀ` vs `Nhà thờ Phú Bà`; `KHUÔN VIÊN ĐẠI HỌC` vs `Thư viện đại học`; `CƠ QUAN TƯ PHÁP`+`NGOẠI GIAO ĐOÀN`; 2× `BỆNH VIỆN`; 2× `SAME`; 3 ô cạnh `Cảng`). | Quyết định tên folder/signage hợp lệ ở `D03-MAP-04`. |
| **MAP-04** | **Khóa ngay** | Chọn scale greybox (`60` studs/ô khuyến nghị vs `40` hoặc `80`) và chiều rộng đường (`32–36` studs). | Quyết định kích thước `Island_Base` & `Highway_Main` ở `D03-MAP-02..03`. |
| **MAP-05** | **Khóa trước `MAP-06`** | Chọn danh sách `4–6` điểm dừng (`Stops`), `Destination`, `ReturnPoint` và tuyến cam dự kiến (`Note:`). | Quyết định route traversal test `D03-QA-02`. |
| **MAP-06** | **Khóa trước `MAP-03`** | Cách dựng 3 vị trí bôi chì **`bị che lấp 2 tầng`** (cầu vượt `TopY ~28` hay tầng ngầm) và kiểu cầu nối `Sân bay`. | Quyết định cao độ đường, độ dốc bus và kiểm thử gầm cầu `D03-QA-03`. |
| **MAP-07** | **Khóa ngay** | Phê duyệt backup/archive rồi thay thế `Workspace.BH_Route` (`400×400`) bằng greybox mới. | Cho phép thao tác chỉnh `Workspace` từ `D03-MAP-02`. |
| **MAP-08** | **Khóa ngay** | Thống nhất **Naming Contract** (`Workspace/Map/...` chuẩn Playbook vs `Workspace.BH_Route/...` hiện tại) và **số Stop (`5` theo `GameConfig` vs `6` theo GDD)**. | Ngăn xung đột giữa scene Ngày 03 với `RouteStopService` Ngày 06. |
| **MAP-09** | **Khóa ngay** | Xác nhận đưa **sông/hồ vàng nội đảo** vào `D03-MAP-02` (có cầu đường đỏ bắc qua) hay giữ đảo phẳng trước. | Quyết định `Island_Base` liền 1 khối hay cắt rãnh sông + cầu nối ngay từ `D03-MAP-02`. |
| **DEC-03 / DEC-04** | **Tham khảo trước `MAP-06`** | Có chừa sẵn hành lang ray Metro/Tram & 1–2 vị trí `Buff Room` (`Depot` + `Stop`) trong greybox Ngày 03 không? | Tránh phải đục lại đường/khu đất khi sang Ngày 04–12. |
