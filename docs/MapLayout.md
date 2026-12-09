# Bus Horror Simulator — Top-Down Map Layout Plan (Draft)

> **Trạng thái:** `APPROVED FOR GREYBOX (`MAP-01..09`, `DEC-01` — 2026-11-30)`  
> **Quy tắc phạm vi:** Tài liệu này làm chuẩn quy hoạch để dựng `Workspace.Map` trong `GuideRealm Experience (91689446930466)` theo [DECISIONS.md](../DECISIONS.md) và [DAY03_REVIEW.md](DAY03_REVIEW.md). Các số đo greybox vẫn là cấu hình thử nghiệm (`60 studs/ô`), có thể tinh chỉnh qua playtest trước khi lock art final.  
> **Ngày khảo sát:** 2026-11-30 (Asia/Ho_Chi_Minh)  
> **Nguồn tham chiếu:**
> - Ảnh phác thảo bản đồ tay (`media_1796028294096_867c4067.jpg`)
> - Studio Place đang mở: `GuideRealm Experience` (`PlaceId: 91689446930466`, `GameId: 10779825120`, `PlaceVersion: 2`)
> - Tài liệu repo: [GREYBOX_HIERARCHY.md](GREYBOX_HIERARCHY.md), [GREYBOX_TEST_REPORT.md](GREYBOX_TEST_REPORT.md), [ASSET_MANIFEST.md](ASSET_MANIFEST.md), [EXPERIENCE_STATUS.md](EXPERIENCE_STATUS.md), [GameConfig.luau](../src/shared/Config/GameConfig.luau), `BUS_HORROR_GDD_MVP.docx`

---

## 1. Hiện trạng Test Place & Workspace / Explorer (Khảo sát Read-Only)

### 1.1. Định danh Place trong Roblox Studio
- **Connected Studio Instance:** `0ceae2a5-0c82-4f49-8644-80f2170be496` (`Mode: Edit`)
- **Place Name:** `GuideRealm Experience`
- **PlaceId / GameId / PlaceVersion:** `91689446930466` / `10779825120` / `2`
- **Creator:** `CreatorId = 11662070693` (`Enum.CreatorType.User`)
- **Workspace Streaming:** `StreamingEnabled = true`, `StreamOutBehavior = Opportunistic`
- **Ghi chú đối chiếu:** [EXPERIENCE_STATUS.md](EXPERIENCE_STATUS.md) (ngày 2026-11-29) ghi place khi đó là `Place1` chưa lưu (`PlaceId = 0`). Hiện tại Studio đã mở place cloud `GuideRealm Experience (91689446930466)` có sẵn toàn bộ cây `BH_Route`, scripts `bus_horror` và placeholders. Cần Producer xác nhận tại `DEC-01` xem đây có phải test place chính thức lâu dài hay sẽ đổi tên/tạo place riêng cho `Bus Horror Simulator`.

### 1.2. Hiện trạng `Workspace` & Services
Kiểm tra read-only qua `search_game_tree`, `inspect_instance` và `execute_luau` (`Edit` DataModel):
- **Tổng số `BasePart`-derived instances trong `Workspace`:** `28` (`Terrain` + `Baseplate` + `SpawnLocation` + `25` Parts thuộc `BH_Route`).
- **`Workspace.Terrain`:** `NonAirCells = 0` (trống hoàn toàn, chưa có voxel địa hình hay nước).
- **`Workspace.Baseplate`:** `Part`, `Size = (512, 20, 512)`, `Pos = (0, -10, 0)` (`TopY = 0.0`), `Material = Plastic`.
- **`Workspace.SpawnLocation`:** `SpawnLocation`, `Size = (12, 1, 12)`, `Pos = (0, 2.5, 0)` (`TopY = 3.0`).
- **`Workspace.BH_Route`:** `Model` (`ModelStreamingMode = Atomic`, `WorldPivot = (0, 9, 0)`, `BoundingSize = (400, 18, 400)`, `36` descendants = `11` sub-models + `25` Parts):
  - `BH_Terrain`: `BH_Island_Ground` (`400 × 2 × 400`, `Pos = (0, 1, 0)`, `TopY = 2.0`, Grass)
  - `BH_Road`: 4 đoạn thẳng + 4 góc (`TopY = 3.0`, rộng `20` studs, hình chữ nhật bao `X ∈ [-170, 170]`, `Z ∈ [-100, 170]`)
  - `BH_Depot`: `BH_Depot_Building` (`40 × 16 × 30` tại `(-108, 10, 118)`) + `BH_Depot_SpawnZone` (`14 × 2 × 26` tại `(-141, 3.05, 118)`)
  - `BH_Stops`: `BH_Stop_01`..`05` theo chiều kim đồng hồ quanh vòng chữ nhật
  - `BH_Destination`: `(50, 4.05, 155)` | `BH_ReturnPoint`: `(-65, 4.05, 155)`
- **Các Services liên quan đã đồng bộ trong place:**
  - `ReplicatedStorage`: `Packages` (`vide`), `Shared` (`Config`, `FSM`, `Network`, `Types`, `Util`), `BH_Placeholders` (`Audio` 11, `Animations` 6, `Vehicles` 3, `Traffic` 4; 41 descendants)
  - `ServerScriptService.Server`: `Services` (`RunService`, `EconomyService`), `Systems` (`VehicleService`)
  - `StarterPlayer.StarterPlayerScripts.Client`: `Controllers` (`RunController`, `BusController`), `Interaction`, `UI` (`HudStub`)
  - `SoundService`: `AG_Ambience`, `AG_Vehicle`, `AG_NPC_Voice`, `AG_Puzzle_UI`, `AG_Horror_Sting`
  - `Lighting`: `Sky`, `SunRays`, `Atmosphere` (`Density = 0.3`), `Bloom` (`Enabled = true`), `DepthOfField` (`Enabled = false`), `ClockTime = 14.5`, `LightingStyle = Soft`

### 1.3. Hiện trạng chụp màn hình (`screen_capture`)
- Đã gọi `screen_capture` ở 4 góc (`ScreenCapture_Current`, `ScreenCapture_TopDown`, `ScreenCapture_Overview`, `ScreenCapture_Close`) trong `Edit` mode mà không sửa đổi scene.
- **Kết quả quan sát thực tế:** Cả 4 ảnh chụp đều trả về khung 3D màu trắng trơn, chỉ hiển thị khối `ViewSelector` ở góc trên bên phải (cho thấy camera có xoay theo tham số nhưng framebuffer 3D viewport không vẽ). Kiểm tra tiến trình Windows ghi nhận `RobloxStudioBeta` có `MainWindowHandle = 0` (cửa sổ Studio đang thu nhỏ/không hiển thị trực tiếp trên màn hình nên GPU viewport không render khung hình 3D).
- **Chênh lệch cần lưu ý:** Greybox `BH_Route` hiện tại (`400 × 400`, 1 vòng chữ nhật đơn giản) chỉ là mạch test kỹ thuật ban đầu; chưa phản ánh hình khối hòn đảo, sông ngòi, mạng đường đa nhánh hay các khu vực trong ảnh JPG tham chiếu.

---

## 2. Hệ trục Tọa độ Top-Down & Đề xuất Origin

### 2.1. Quy ước Hệ trục Nhất quán (Roblox World Space)
Nhất quán với chuẩn Roblox, hướng xe (`-Z` forward trong `BH_Vehicle_*`) và [GREYBOX_HIERARCHY.md](GREYBOX_HIERARCHY.md):

| Trục | Hướng trên Map Top-Down | Ý nghĩa |
|---|---|---|
| `-Z` | **Lên trên (Up)** | **Bắc (North)** — phía `Khu Quân Sự`, `Tháp` |
| `+Z` | **Xuống dưới (Down)** | **Nam (South)** — phía `Nhà thờ Đức Bà`, `Sân Bay` |
| `+X` | **Sang phải (Right)** | **Đông (East)** — phía `Data Center`, `Khuôn viên Công viên` |
| `-X` | **Sang trái (Left)** | **Tây (West)** — phía `Khu Công Nghiệp`, `Cảng` |
| `+Y` | **Cao độ (Up)** | `Y = 0` mực nước biển chuẩn (`Sea Level Datum`); `Y > 0` mặt đất đảo, mặt đường, cầu vượt / kết cấu 2 tầng |

### 2.2. Lựa chọn Origin `(0, 0, 0)` (Chờ Producer duyệt — `MAP-01`)
Vì ảnh JPG tham chiếu **không ghi nhãn ô nào là `Depot`**, Environment Lead đề xuất 2 phương án Origin để Producer chốt trước khi dựng geometry:

1. **Phương án A (Khuyến nghị) — Tâm Đảo Chính làm Origin `(0, 0, 0)`:**
   - Giữ `(0, 0, 0)` tại **tâm hình học của đảo chính** (trùng tâm `Baseplate (0, -10, 0)` và `SpawnLocation (0, 2.5, 0)` hiện tại).
   - Trên bố cục JPG, điểm `(0, _, 0)` rơi vào vùng chuyển tiếp giữa **cụm Bệnh viện Tây-trung tâm / rìa Tây-Bắc `Khu Metropolitan`**.
   - *Ưu điểm:* Tọa độ đối xứng Đông–Tây, Bắc–Nam; dễ mở rộng bounding box đảo và vùng biển mà không làm lệch toàn bộ hệ quy chiếu hiện hữu.
2. **Phương án B — Depot làm Origin `(0, 0, 0)`:**
   - Dịch gốc `(0, 0, 0)` về ngay **`BH_Depot_SpawnZone`** sau khi Producer chỉ định khu đặt Depot (ví dụ: 1 trong các ô trống cạnh `Cảng` ở Tây-Nam giống vị trí `BH_Depot` hiện tại `(-108, 10, 118)`, hoặc rìa `Khu Metropolitan` / `Khu Công Nghiệp`).
   - *Lưu ý:* Nếu chọn Phương án B, tọa độ đảo chính và biển bao quanh sẽ lệch tâm so với `Baseplate` mặc định.

---

## 3. Phân tích Ảnh Tham chiếu JPG & Sơ đồ Bố cục Tương đối

### 3.1. Chú giải đọc từ Ảnh JPG (`Note:` góc trên phải)
- **Chấm xanh đậm — `tên địa điểm`:** Nhãn/đánh dấu điểm hoặc ranh giới nhấn (thấy vạch xanh đậm dọc cạnh Tây-Bắc `Khu Công Nghiệp`).
- **Chấm đỏ/hồng — `đường đi được`:** Vành đường cao tốc / mạng đường chính chạy vòng quanh đảo, chia nhánh kết nối các khu và đâm thẳng ra `Sân Bay` ở mép Nam.
- **Chấm vàng — `nước`:** Dòng sông/kênh nối từ **cửa biển Tây-Bắc** → uốn quanh **Sân Vận Động** → tách nhánh giữa 2 khối **Khu Đô Thị Thể Thao** (vùng `SAME`) → hợp lưu tại **hồ tròn Tây-trung tâm** → chảy qua giữa **Cảng** và **Nhà thờ Đức Bà** ra **biển phía Nam** (ngay phía Tây `Sân Bay`).
- **Chấm cam — `tuyến đi dự kiến`:** Có trong bảng `Note:` nhưng **chưa vẽ nét cam trên bản đồ giấy** → cần Producer chốt tuyến chính cho Bus / Metro / Tram (`DEC-03`, `MAP-05`).
- **Ghi chú viết tay bên dưới `Note:`:** **`(chỗ đc bôi bút chì là bị che lấp 2 tầng)`** — các khu vực có gạch chéo bút chì thể hiện cấu trúc **2 tầng / che lấp theo cao độ Y** (xuất hiện tại **góc Tây-Bắc `Khu Metropolitan`**, **góc Đông-Nam `Khu Metropolitan`**, và **mép Tây-Nam ngoài `Cảng` / cửa sông Nam**).

### 3.2. Sơ đồ Top-Down Tương đối (Bắc `-Z` ở trên, Đông `+X` bên phải — KHÔNG THEO TỶ LỆ CHUẨN)

> **Lưu ý quan trọng:** Mọi vị trí dưới đây chỉ là **ước lượng tương đối** chuyển thể trung thực từ ảnh JPG. **Không tự thêm đảo phụ, khu dân cư lớn hay landmark không có trong ảnh.**

```text
                                 BẮC (-Z)
                     ~ ~ ~ BIỂN BAO QUANH (SEA) ~ ~ ~
          \  (cửa nước vàng Tây-Bắc)
           \~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
            | [               KHU QUÂN SỰ                  ] | THÁP |
            |================================================|======|
       ~~~~ |   /\     ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~     |      |
      (Biển)|  /  \   (nước)   (SÂN VẬN   )   [KHU ĐÔ THỊ]   | BẢO  | (DATA
       Tây  | /KHU \   |     (   ĐỘNG     )   [ THỂ THAO ]   | TÀNG | CENTER)
            |/ CÔNG \  |      ~~~~~~~~~~~~    ~nước~ [SAME]  | LỊCH |   (o)
            |\ NGHIỆP| |=====[CƠ QUAN]~[BỆNH]~[KHU ĐÔ THỊ]   |  SỬ  |
            | \     /  |     [TƯ PHÁP]~[VIỆN]~[ THỂ THAO ]   |======|=========
            |  \___/   |=====[✿]~[NGOẠI]~(HỒ)~[✿][BỆNH]      |KHUÔN |✿|[KHUÔN]
            |==========|     [✿]~[GIAO ]~(NƯỚC)  [VIỆN]      | VIÊN |✿|[VIÊN ]
            |  [ô] [ô] |     [ ]~[ĐOÀN ]~ ||                 | ĐẠI  |✿|[CÔNG ]
       (Cầu)|  CẢNG    |     [ô] [ô]      ||   /============\| HỌC  |✿|[VIÊN ]
       (tàu)|  (bến)   |=====[ô] [ô]======||==/  [// 2 tầng] \======|✿|=======
       Tây- |  [bến]   |  (gạch chì)      || /     KHU        |     |✿|[KHUÔN]
       Nam  |__________|_________________ ||/[  METROPOLITAN ]|     |✿|[VIÊN ]
                       |                  ||  [  (lớn nhất)  ]|     |✿|[CÔNG ]
                       |  [NHÀ THỜ ĐỨC BÀ]||  [   // 2 tầng ] |     |✿|[VIÊN ]
                       |==================||==================|=====|=|=======
                                    (nước)||     || (đường đỏ nối Sân Bay)
                                 ~~~~~~~~~||~~~~~||~~~~~~~~~~~~~~~~~~~~~~~~~~~
                                          ||  [         SÂN BAY            ]
                                 ~ ~ ~ BIỂN PHÍA NAM (+Z) ~ ~ ~
```

*Ghi chú ký hiệu sơ đồ:* `===` / `||` là mạng đường đỏ (`đường đi được`), `~~~` là nước vàng (`nước`), `[✿]` là cụm cây xanh/hoa nhỏ, `[// 2 tầng]` là vị trí bôi chì trên ảnh, `[ô]` là các ô nhỏ chưa ghi nhãn dọc rìa Đông của `Cảng`.

---

## 4. Bảng Quy hoạch Khu vực (District / Approximate Region / Road Access / Landmark / Uncertainty)

> Toàn bộ vị trí dưới đây là **ước lượng tương đối** theo bố cục 2D của ảnh JPG, dùng để thống nhất ngữ nghĩa trước khi dựng greybox.

| District / Feature | Approximate Region | Road Access | Landmark | Uncertainty |
|---|---|---|---|---|
| **Biển bao quanh & Kênh sông (`Biển` + `Nước` vàng)** | Bao quanh 4 mặt đảo chính (nét sóng biển phía Tây); dòng nước vàng chảy từ cửa biển **Tây-Bắc** → vòng quanh `Sân vận động` → kẹp giữa 2 khối `Khu đô thị thể thao` → qua hồ tròn **Tây-trung tâm** → đổ ra cửa biển **Nam** (giữa `Cảng` và `Nhà thờ Đức Bà`). | Mạng đường đỏ vượt qua dòng nước tại ~5–6 điểm giao (Tây/Đông `Sân vận động`, Bắc/Nam hồ nước Tây-trung tâm, đoạn ven biển Nam). | Cửa sông Tây-Bắc; vòng nước quanh `Sân vận động`; hồ nước tròn Tây-trung tâm; cửa sông Nam phía Tây `Sân bay`. | Chưa chốt độ rộng kênh, cao độ mặt nước so với bờ đảo, và kiểu giao cắt (cầu vượt nổi hay hầm chui) tại các điểm đường đỏ cắt qua nước. |
| **Vành đường cao tốc / Mạng đường chính (`Đường đi được` màu đỏ)** | Chạy vòng bao quanh toàn bộ chu vi đảo chính (Bắc–Đông–Nam–Tây) kết hợp các nhánh trục dọc/ngang phân tách từng khu và 1 nhánh nối thẳng xuống `Sân bay`. | Trục xương sống kết nối tất cả các khu trên đảo và thông ra `Sân bay` phía Nam. | Vòng đường tròn quanh `Sân vận động`; vòng đường ôm `Data Center` (có cung phụ phía Đông); lưới ô vuông phía Đông `Cảng`; nhánh nối vuông góc tới `Sân bay`. | Chưa chốt số làn, chiều rộng đường (`32–36` studs theo GDD hay nhỏ hơn), vị trí dải phân cách (`Median Barriers`), và tuyến cam (`tuyến đi dự kiến` trong `Note`) chưa được vẽ lên bản đồ. |
| **Khu Quân Sự** (`KHU QUÂN SỰ`) | Dải dài chạy dọc toàn bộ mép **Bắc** (`-Z`), từ Tây-Bắc sang Đông-Bắc. | Giáp trục đường đỏ vành Bắc dọc theo toàn bộ cạnh Nam của khu (vòng qua mũi Đông tới `Tháp`). | Dải ranh giới dài nhất phía Bắc (chưa vẽ chi tiết công trình bên trong). | Chưa rõ cổng chính ra/vào, phạm vi cho phép xe buýt/tram đi vào bên trong hay chỉ đi dọc vành đai ngoài. |
| **Tháp** (`THÁP`) | Góc tam giác ở cực **Đông-Bắc** (`+X, -Z`), ngay bên phải (phía Đông) `Khu Quân Sự` và phía Bắc `Data Center`. | Đường đỏ vòng cong ôm phía Nam và phía Đông-Nam chân khu vực `Tháp`. | Ô tam giác có biểu tượng tháp/mắt ở đỉnh và chữ `THÁP`. | **Cần Producer làm rõ (`MAP-03`):** Prompt nhắc `"Đài Center ở phía Đông-Bắc"`, còn ảnh vẽ tách 2 ô sát nhau là `THÁP` (trên) và `DATA CENTER` (dưới). Chưa rõ `"Đài Center"` là tên gộp hay chỉ riêng một khối. |
| **Data Center** (`DATA CENTER`) | Phía **Đông-Bắc** (`+X, -Z`), ngay phía Nam `Tháp` và phía Đông `Bảo tàng lịch sử`. | Được bao trọn bởi vòng đường đỏ khép kín, kèm 1 vòng cung phụ nhô ra ở phía Đông. | Khối bo góc ghi `DATA CENTER` và nhánh đường vòng cung phía Đông. | Chưa rõ chức năng gameplay (landmark nền, điểm dừng hay liên quan cốt truyện A.I.) và mục đích nhánh đường vòng cung phụ phía Đông (bến đỗ/quay đầu). |
| **Sân Vận Động** (`SÂN VẬN ĐỘNG`) | Phía **Tây-Bắc** (`-X, -Z`), nằm phía Nam đoạn Tây `Khu Quân Sự` và phía Đông `Khu công nghiệp`. | Vòng đường đỏ khép kín bao quanh toàn bộ khối oval, nối với các trục Bắc, Tây, Đông và Nam. | Khối oval lớn ghi `SÂN VẬN ĐỘNG`, bao ngoài bởi vòng đường đỏ và lớp kênh nước vàng. | Chưa rõ hướng khán đài/cổng đón khách chính và cao độ cầu vượt đường đỏ cắt qua vòng nước quanh Sân vận động. |
| **Khu Đô Thị Thể Thao** (`KHU ĐÔ THỊ THỂ THAO` + `SAME`) | Phía **Bắc-trung tâm** (hơi lệch Tây), giữa `Sân vận động` (Tây) và `Bảo tàng lịch sử` / `Khuôn viên đại học` (Đông). | Khối trên giáp trục đường đỏ Bắc và nhánh Đông/Tây; khối dưới giáp trục đường đỏ Nam (ngay trên `Khu Metropolitan` & `Bệnh viện`). | Gồm **2 khối** trên–dưới kẹp hai bên nhánh sông vàng, kèm 2 mảnh nhỏ ghi `SAME` ở giữa. | Chưa rõ 2 mảnh `SAME` là phần nối tiếp của `Khu đô thị thể thao` hay tiểu khu cây xanh/tiện ích phụ; chưa rõ có cầu nối trực tiếp hai nửa qua dải nước hay không. |
| **Bảo Tàng Lịch Sử** (`BẢO TÀNG LỊCH SỬ`) | Phía **Bắc-trung tâm** (`-Z`), ngay phía Nam đoạn Đông `Khu Quân Sự`, phía Đông `Khu đô thị thể thao` (trên), phía Tây `Data Center`, phía Bắc `Khuôn viên đại học`. | Đường đỏ bao quanh trọn 4 mặt (Bắc, Nam, Tây, Đông). | Khối chữ nhật ngang rộng ghi `BẢO TÀNG LỊCH SỬ`. | Chưa rõ hướng mặt tiền chính (quay Bắc về `Khu Quân Sự` hay quay Nam về `Khuôn viên đại học`) và điểm đỗ bus. |
| **Khu Công Nghiệp** (`KHU CÔNG NGHIỆP`) | Rìa phía **Tây** (`-X`), phía Nam cửa sông Tây-Bắc, phía Tây `Sân vận động` & `Cơ quan tư pháp`, phía Bắc `Cảng`. | Giáp trục đường đỏ dọc phía Đông và nhánh đường đỏ phía Nam (ngăn với `Cảng`). | Khối ngũ giác dọc bờ Tây có nét tô xanh đậm (`tên địa điểm`) dọc cạnh vát Tây-Bắc. | Ý nghĩa vạch xanh đậm trên cạnh Tây-Bắc (biển tên/cổng hay ranh giới đặc biệt); chưa rõ có đường xe nội bộ bên trong khối ngũ giác hay chỉ chạy ven rìa. |
| **Cơ Quan Tư Pháp** (`CƠ QUAN TƯ PHÁP`) | Vùng **Tây-trung tâm** (`-X`), phía Nam vòng đường `Sân vận động`, phía Đông `Khu công nghiệp`, phía Bắc `Ngoại giao đoàn`. | Đường đỏ bao quanh 4 cạnh; tiếp giáp ô cây xanh nhỏ (`✿`) ở cạnh Tây-Nam. | Khối đa giác ghi `CƠ QUAN TƯ PHÁP` (1 trong 2 cụm "Cơ quan" ở Tây-trung tâm). | Trong prompt gộp chung `"Cơ quan và các Bệnh viện ở Tây-trung tâm"`; cần chốt tên hiển thị Stop/biển chỉ dẫn và chiều cao khối tòa nhà. |
| **Ngoại Giao Đoàn** (`NGOẠI GIAO ĐOÀN`) | Vùng **Tây-trung tâm** (`-X`), phía Nam `Cơ quan tư pháp`, phía Tây hồ nước vàng, phía Bắc lưới đường `Cảng` / cửa sông Nam. | Đường đỏ bao quanh 4 mặt, kẹp giữa dải cây xanh nhỏ phía Tây và vòng đường quanh hồ nước vàng phía Đông. | Khối tứ giác ghi `NGOẠI GIAO ĐOÀN` (cụm "Cơ quan" thứ 2 ở Tây-trung tâm). | Chưa rõ vai trò trạm dừng hay lối vào chính (hướng Tây nối cảng hay hướng Đông ra hồ nước). |
| **Bệnh Viện (2 cụm)** (`BỆNH VIỆN` Bắc & `BỆNH VIỆN` Đông) | Vùng **Tây-trung tâm**, gồm 2 khối tách biệt cùng ghi `BỆNH VIỆN`: **(1)** khối ngang ngay dưới `Sân vận động` & phía Bắc hồ nước vàng; **(2)** khối dọc phía Đông dòng nước vàng, sát cạnh Tây-Bắc `Khu Metropolitan`. | Cả 2 khối đều tiếp giáp trực tiếp đường đỏ bao quanh và kết nối vào nút giao vòng hồ nước Tây-trung tâm. | Hai khối riêng biệt mang nhãn `BỆNH VIỆN` (có ô cây xanh `✿` kẹp giữa dòng nước và Bệnh viện 2). | Chưa rõ đây là **1 tổ hợp bệnh viện 2 phân khu** hay **2 bệnh viện độc lập**, và khối nào sẽ gắn Stop/sự kiện `Medical Problem` trong GDD. |
| **Cảng** (`CẢNG`) | Góc **Tây-Nam** (`-X, +Z`), phía Nam `Khu công nghiệp`, phía Tây dòng nước/cửa sông Nam và `Nhà thờ Đức Bà`. | Hệ đường đỏ dạng lưới ô vuông ở nửa Đông của khu, đâm nhánh ra sát mép bến tàu Tây-Nam và nối lên đường dọc Tây. | Chữ `CẢNG`, ~3 cầu tàu/bến vươn ra biển Tây-Nam, và 3 ô khối nhỏ không nhãn ở lưới đường phía Đông. | 3 ô khối vuông nhỏ giữa lưới đường đỏ phía Đông `Cảng` chưa có nhãn (kho cảng, nhà ga hay có thể là **Depot**?); nét gạch chì mờ ở rìa Tây-Nam có thể biểu thị bến 2 cao độ/cầu tàu thấp. |
| **Nhà Thờ Đức Bà** (`NHÀ THỜ ĐỨC BÀ` / prompt: `Nhà thờ Phú Bà`) | Phía **Nam-Tây** (`-X, +Z`), ngay phía Đông cửa sông Nam, đối diện `Cảng` qua dòng nước vàng, phía Tây-Nam `Khu Metropolitan`. | Giáp đường đỏ chạy chéo phía Đông-Bắc (ngăn với `Khu Metropolitan`) và đường đỏ vành Nam ven bờ. | Khối tam giác bo cạnh ghi `NHÀ THỜ ĐỨC BÀ` sát cửa sông Nam. | **Sai khác tên gọi cần Producer chốt (`MAP-03`):** Ảnh viết rõ **`NHÀ THỜ ĐỨC BÀ`**, còn prompt ghi **`Nhà thờ Phú Bà`**. Chưa rõ hướng mặt tiền nhà thờ quay ra đường Nam hay đường chéo Đông-Bắc. |
| **Khu Metropolitan** (`KHU METROPOLITAN`) | Vùng **Trung tâm / Đông-Nam** (khối lớn nhất trên đảo), phía Nam `Khu đô thị thể thao` & `Khuôn viên đại học`, phía Đông `Bệnh viện 2` & `Nhà thờ Đức Bà`, phía Tây cụm `Công viên` Đông. | Đường đỏ bao kín toàn bộ chu vi + đường nội bộ dạng đại lộ chia ô vẽ bằng bút chì bên trong + trục đường đỏ nối thẳng xuống `Sân bay`. | Khối đa giác lớn nhất ghi `KHU METROPOLITAN`; có **2 vùng gạch chéo bút chì** (góc Tây-Bắc và góc Đông-Nam) theo ghi chú **`bị che lấp 2 tầng`**. | Chưa rõ kết cấu **2 tầng** ở góc Tây-Bắc và Đông-Nam là cầu vượt đường bộ, hầm ngầm Metro/xe buýt, hay khối kiến trúc 2 tầng; các nét chì chia ô bên trong là đường lái xe hay chỉ chia lô tòa nhà. |
| **Khuôn Viên Đại Học** (`KHUÔN VIÊN ĐẠI HỌC` / prompt: `Thư viện đại học`) | Phía **Đông / Bắc-trung tâm** (`+X`), ngay phía Nam `Bảo tàng lịch sử`, phía Bắc `Khu Metropolitan`, phía Đông `SAME`, phía Tây dải cây xanh & `Khuôn viên công viên` trên. | Đường đỏ bao trọn 4 mặt (Bắc, Nam, Tây, Đông). | Khối hình thang lớn ghi `KHUÔN VIÊN ĐẠI HỌC`. | **Sai khác tên gọi cần Producer chốt (`MAP-03`):** Ảnh ghi **`KHUÔN VIÊN ĐẠI HỌC`**, còn prompt ghi **`Thư viện đại học`**. Cần xác nhận dùng tên `Khuôn viên đại học` (đặt Thư viện làm landmark chính bên trong) hay đổi tên khu. |
| **Khuôn Viên Công Viên & Cụm Cây Xanh** (`KHUÔN VIÊN CÔNG VIÊN` ×2 + dải `✿`) | Dọc rìa **Đông** (`+X`) có **2 khối lớn** ghi `KHUÔN VIÊN CÔNG VIÊN` (một cụm Đông-Bắc dưới `Data Center`, một cụm Đông-Nam ngang `Khu Metropolitan`), kẹp phía Tây bởi **dải công viên cây/hoa (`✿`)** chạy Bắc–Nam; cộng thêm các **tiểu khu `✿`** rải ở Tây-trung tâm quanh `Cơ quan tư pháp` / `Ngoại giao đoàn` / `Bệnh viện 2`. | Cả 2 khối `Khuôn viên công viên` Đông và dải `✿` giữa đều được bao/chia bởi trục đường đỏ rẽ ra rìa Đông. | Hai cụm lớn `KHUÔN VIÊN CÔNG VIÊN` phía Đông, hành lang cây hoa dài kẹp giữa Đại học/Metropolitan với Công viên Đông, và các cụm hoa nhỏ ở Tây-trung tâm. | Chưa rõ 2 khối `KHUÔN VIÊN CÔNG VIÊN` phía Đông là 1 công viên chia đôi bởi đường ngang hay 2 phân khu chức năng khác nhau; dải `✿` có lối đi bộ/bến đỗ hay chỉ là dải phân cách xanh. |
| **Sân Bay** (`SÂN BAY`) | Nằm **ngoài / giáp mép phía Nam** (`+Z`) của đảo chính, thẳng phía Nam `Khu Metropolitan` và phía Đông cửa sông vàng. | Nối vào đường vành đai Nam của đảo chính bằng **1 nhánh đường đỏ thẳng duy nhất**. | Khối chữ nhật dài nằm ngang ghi `SÂN BAY` ở mép dưới cùng khung ảnh. | Chưa rõ `Sân bay` là đảo nhân tạo tách biệt nối bằng cầu đường đỏ hay mũi đất nối liền đảo chính; chưa rõ hướng đường băng, vị trí nhà ga (`Terminal`) và vòng quay đầu xe buýt. |

### 4.1. Điểm cần Đối chiếu với Tài liệu Cũ (`BUS_HORROR_GDD_MVP.docx` & `BH_Route` hiện tại)
1. **Vị trí `Depot` chưa có trên JPG (`MAP-02`):** `BH_Route` hiện tại đặt Depot tại góc Tây-Nam `(-108, 10, 118)`, nhưng ảnh JPG không ghi chữ `Depot` ở bất kỳ ô nào. Gợi ý ứng viên tự nhiên nhất theo JPG: (a) cụm 3 ô trống phía Đông `Cảng` ở Tây-Nam, (b) góc rìa `Khu Công Nghiệp` / `Khu Metropolitan`, hoặc (c) cạnh `Sân bay`. **Chờ Producer chốt.**
2. **Các tên Stop minh họa trong GDD không có trên ảnh JPG:** GDD Mục 08 từng đề xuất tên tạm như `Khu Dân Cư Sườn Đồi` hay `Ngọn Hải Đăng Mờ Sương`. Tuân thủ ràng buộc **"Không tự thêm đảo phụ, khu dân cư lớn hoặc landmark không có trong ảnh"**, các tên không có trên JPG **bị loại khỏi layout plan này** cho tới khi Producer map lại `Stop_01..06` (hoặc `05`) vào đúng các khu có thật trên ảnh.

---

## 5. Đề xuất Scale Greybox & Bounding Box (KHÔNG PHẢI KÍCH THƯỚC CHUẨN)

> **CẢNH BÁO:** Tất cả kích thước và tọa độ dưới đây chỉ là **đề xuất kỹ thuật tạm thời (Draft Greybox Estimate)** để hình dung tỷ lệ trước khi dựng khối thô. **Tuyệt đối không coi là kích thước chuẩn cuối cùng** khi chưa có Producer sign-off.

### 5.1. Cơ sở Ước lượng Tỷ lệ từ Ô Lưới Vở & Thông số Xe Hiện có
- **Tỷ lệ khung từ ô lưới trên ảnh JPG:**
  - Chiều ngang đảo chính (gồm mũi `Cảng` bên Tây tới rìa Đông `Công viên`): **~30 ô lưới**.
  - Chiều dọc đảo chính (cạnh Bắc `Khu Quân Sự` tới vành đường Nam): **~19 ô lưới**.
  - Nếu tính cả eo nối + `Sân bay` phía Nam: **~30 × 23 ô lưới** (tỷ lệ khung đảo chính `~1.58 : 1`, khung tổng `~1.30 : 1`).
- **Thông số xe & đường hiện hữu trong repo:**
  - `BH_Vehicle_Bus` ([AssetContracts.luau](../src/shared/Config/AssetContracts.luau)): `10 × 1.5 × 22` studs; `maxSpeed = 50` studs/s ([GameConfig.luau](../src/shared/Config/GameConfig.luau)).
  - Đề xuất GDD Section 08: chiều rộng lòng đường mục tiêu `32–36` studs (2 làn rộng + lề đón khách); 1 tuyến vòng ca làm `~2,400–3,200` studs (`~8–12` phút tính cả dừng trạm & puzzle).
  - So sánh với greybox hiện tại (`BH_Route`): `400 × 400` studs là **quá nhỏ** so với 15+ khu vực của ảnh JPG (nếu nhồi vào `400 × 400`, mỗi khu chỉ còn `~35–60` studs, bằng ~2–3 thân xe buýt).

### 5.2. Ba Phương án Scale Greybox để Producer Lựa chọn (`MAP-04`)

| Thông số | Phương án Compact (`40 studs / ô`) | Phương án Khuyến nghị (`60 studs / ô`) | Phương án Rộng (`80 studs / ô`) |
|---|---|---|---|
| **Đảo chính (`~30 × 19 ô`)** | `~1,200 × 760` studs | **`~1,800 × 1,140` studs** | `~2,400 × 1,520` studs |
| **Tổng vùng đất + `Sân bay` (`~30 × 23 ô`)** | `~1,200 × 920` studs | **`~1,800 × 1,380` studs** | `~2,400 × 1,840` studs |
| **Khung Biển bao quanh (Water Frame)** | `~1,800 × 1,500` studs | **`~2,400 × 2,000` studs** | `~3,200 × 2,600` studs |
| **Độ rộng đường đỏ chính / nhánh** | `28–32` / `20–24` studs | **`32–36` / `24–28` studs** | `36–40` / `28–32` studs |
| **Độ cao tầng 2 (vùng bôi chì)** | `~20–24` studs | **`~24–28` studs** | `~28–32` studs |
| **Đánh giá Gameplay & Streaming** | Gọn nhẹ nhưng các ô Tây-trung tâm (`Bệnh viện`, `Cơ quan`) hơi chật (`~80–120` studs). | **Cân bằng tốt nhất:** vừa chuẩn GDD (`32–36` studs đường), mỗi khối khu đủ `150–660` studs, chu vi vành đai ~`4,800` studs (chia tuyến ~`2,600–3,200` studs/ca), thân thiện `StreamingEnabled`. | Không gian rất rộng rãi giống city sim, nhưng tăng chi phí dựng khối và thời gian lái giữa các điểm. |

### 5.3. Bảng Ước lượng Bounding Box Tạm thời theo Phương án Khuyến nghị (`60 studs / ô`, Origin tại Tâm Đảo `(0, 0, 0)`)

> **Nhắc lại:** Số liệu dưới đây là **ước lượng tương đối phi chuẩn (non-canonical)** để kiểm tra độ vừa vặn không gian, **chưa phải kích thước khóa**.

| Thành phần / Vùng | Tâm ước lượng `(X, Z)` (studs) | Bounding Box ước lượng `Size (X × Z)` (studs) | Cao độ mặt đề xuất `TopY` (studs) |
|---|---|---|---|
| **Khung Biển bao quanh (`Sea_Frame`)** | `(0, +100)` | `2,400 × 2,000` | `Y = 0.0` (mặt nước) |
| **Đảo chính (`Main_Island` tổng thể)** | `(0, -70)` | `1,800 × 1,140` | `Y = 2.0` (đất cơ sở) |
| **Khu Quân Sự** (Bắc) | `(-60, -560)` | `960 × 120` | `Y = 2.0–4.0` |
| **Tháp** (cực Đông-Bắc) | `(+500, -560)` | `140 × 120` | `Y = 2.0` (+ khối tháp) |
| **Data Center** (Đông-Bắc) | `(+520, -400)` | `180 × 150` | `Y = 2.0` |
| **Sân Vận Động** (Tây-Bắc) | `(-360, -350)` | `320 × 220` | `Y = 2.0` |
| **Khu Đô Thị Thể Thao** (2 khối + `SAME`) | `(-60, -330)` | `260 × 240` | `Y = 2.0` |
| **Bảo Tàng Lịch Sử** (Bắc-trung tâm) | `(+240, -410)` | `320 × 130` | `Y = 2.0` |
| **Khu Công Nghiệp** (Tây) | `(-700, -200)` | `240 × 340` | `Y = 2.0` |
| **Cơ Quan Tư Pháp** (Tây-trung tâm trên) | `(-460, -140)` | `170 × 130` | `Y = 2.0` |
| **Ngoại Giao Đoàn** (Tây-trung tâm dưới) | `(-380, +30)` | `160 × 130` | `Y = 2.0` |
| **Bệnh Viện 1 & 2** (Tây-trung tâm) | `(-240, -130)` & `(-130, +40)` | `180 × 90` & `110 × 200` | `Y = 2.0` |
| **Cảng** (Tây-Nam + bến + 3 ô phụ) | `(-650, +230)` | `420 × 360` | `Y = 1.0–2.0` |
| **Nhà Thờ Đức Bà** (Nam-Tây) | `(-280, +360)` | `220 × 140` | `Y = 2.0` |
| **Khu Metropolitan** (Trung tâm / Đông-Nam) | `(+190, +160)` | `620 × 440` | `Y = 2.0` (góc chì 2 tầng `Y = 26–30`) |
| **Khuôn Viên Đại Học** (Đông-trung tâm) | `(+250, -210)` | `280 × 180` | `Y = 2.0` |
| **Khuôn Viên Công Viên** (Đông: Bắc & Nam + dải `✿`) | `(+640, -150)` & `(+640, +200)` | `240 × 240` & `220 × 340` | `Y = 2.0` |
| **Sân Bay** (ngoài mép Nam) | `(+190, +680)` | `660 × 150` | `Y = 2.0` |
| **Mạng Đường Đỏ Chính & Nhánh** | Toàn đảo + cầu dẫn Nam | Rộng `32–36` (chính) / `24–28` (nhánh) | `TopY = 3.0` (tầng 2 `~28.0`) |

---

## 6. Cổng Phê duyệt Trước Khi Chuyển sang Dựng Geometry (Producer Sign-Off Gate)

Xem chi tiết rà soát Scope, Rules và Acceptance cho Ngày 03 tại [DAY03_REVIEW.md](DAY03_REVIEW.md). Không chuyển sang prompt tạo/di chuyển/xóa geometry trong Studio (`D03-MAP-02`..`08`) cho tới khi Producer xác nhận các mục sau trong [DECISIONS.md](../DECISIONS.md):
1. **`DEC-01`:** Xác nhận place `GuideRealm Experience (91689446930466)` có phải test place chính thức hay đổi tên/tách place.
2. **`MAP-01`:** Chốt Origin `(0, 0, 0)` tại **Tâm đảo chính** (Phương án A) hay **Depot** (Phương án B).
3. **`MAP-02`:** Chỉ định vị trí đặt **Depot chính** trên bản đồ JPG (không có nhãn sẵn trên ảnh).
4. **`MAP-03`:** Chốt các tên khác biệt giữa prompt và ảnh (`THÁP` + `DATA CENTER` vs `Đài Center`; `NHÀ THỜ ĐỨC BÀ` vs `Nhà thờ Phú Bà`; `KHUÔN VIÊN ĐẠI HỌC` vs `Thư viện đại học`; `CƠ QUAN TƯ PHÁP` & `NGOẠI GIAO ĐOÀN` vs `Cơ quan`; vai trò 2 khối `BỆNH VIỆN` và 2 ô `SAME`).
5. **`MAP-04`:** Chọn phương án scale greybox (`40` / `60` / `80` studs/ô lưới) để làm cơ sở dựng khối thô.
6. **`MAP-05`:** Xác nhận tuyến vận hành chính (Bus / Metro / Tram, tương ứng ký hiệu cam `tuyến đi dự kiến` bị bỏ trống trên giấy) và phạm vi MVP (dựng cả đảo hay cô lập khu ưu tiên trước).
7. **`MAP-06`:** Xác nhận cách xử lý 3 vị trí bôi bút chì **`bị che lấp 2 tầng`** (cầu vượt, đường ngầm, hay khối 2 lớp) và kiểu kết nối `Sân bay`.
8. **`MAP-07`:** Xác nhận backup/archive rồi thay thế `Workspace.BH_Route` (`400×400`) hiện tại bằng greybox mới.
9. **`MAP-08` & `MAP-09`:** Thống nhất Explorer Naming Contract (`Workspace.Map` chuẩn Playbook vs `Workspace.BH_Route`), số lượng Stop (`5` theo `GameConfig` vs `6` theo GDD), và việc đưa mạng kênh sông màu vàng nội đảo vào ngay `D03-MAP-02`.
