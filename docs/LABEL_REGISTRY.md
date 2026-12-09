# Label Registry — Greybox Map (D03-MAP-04)

> **Nguồn sự thật đơn nhất:** [`src/shared/Config/LabelRegistry.luau`](../src/shared/Config/LabelRegistry.luau)  
> **Quy ước kiểm tra:** Đủ 14 nhóm danh sách được duyệt (tổng 21 footprints/models cụ thể trên bản đồ greybox), không tự bịa nhãn cho ô không chữ trên ảnh JPG; mọi tên tạm, viết tắt, hoặc khác biệt giữa prompt và chữ viết tay trên JPG đều đánh dấu **`TODO`**.

## 1. Bảng đối chiếu 21 District / Landmark trên 14 nhóm

| #Nhóm | Key Model (`Districts` / `Landmarks`) | Nhóm theo yêu cầu | Vị trí | Chữ đọc từ ảnh JPG | Tên hiển thị / tạm trên map | Trạng thái | Mã TODO & Ghi chú cần Producer xác nhận |
|---|---|---|---|---|---|---|---|
| 1 | `Khu_Quan_Su` | Khu Quân Sự (Bắc) | Bắc | `KHU QUÂN SỰ` | `KHU QUÂN SỰ` | `CONFIRMED_PROVISIONAL` | — |
| 2 | `San_Van_Dong` | Sân vận động (Tây-Bắc) | Tây-Bắc | `SÂN VẬN ĐỘNG` | `SÂN VẬN ĐỘNG` | `CONFIRMED_PROVISIONAL` | — |
| 3 | `Khu_Do_Thi_The_Thao_Bac` | Khu đô thị thể thao (Bắc-trung tâm) | Bắc-trung tâm (cụm Bắc) | `KHU ĐÔ THỊ THỂ THAO` | `KHU ĐÔ THỊ THỂ THAO (Cụm Bắc) [TODO]` | `TODO_UNCLEAR_NAME` | **TODO-03A**: Ảnh JPG có 2 ô cùng ghi `KHU ĐÔ THỊ THỂ THAO` kẹp hai bên nhánh nước; xác nhận giữ 2 phân khu hay gộp 1. |
| 3 | `Khu_Same` | Khu đô thị thể thao (Bắc-trung tâm) | Bắc-trung tâm (cạnh Bảo tàng) | `SAME` | `KHU SAME [TODO]` | `TODO_UNCLEAR_NAME` | **TODO-03C**: Chữ viết tay ngắn `SAME` trên JPG chưa rõ tên chính thức hay viết tắt quy hoạch. |
| 3 | `Khu_Do_Thi_The_Thao_Nam` | Khu đô thị thể thao (Bắc-trung tâm) | Bắc-trung tâm (cụm Nam) | `KHU ĐÔ THỊ THỂ THAO` | `KĐT THỂ THAO (Cụm Nam) [TODO]` | `TODO_UNCLEAR_NAME` | **TODO-03B**: Cụm Nam nhánh nước ghi trùng nhãn `KHU ĐÔ THỊ THỂ THAO` trên JPG; xác nhận có tách cụm riêng không. |
| 4 | `Bao_Tang_Lich_Su` | Bảo tàng lịch sử (Bắc-trung tâm/Đông) | Bắc-trung tâm / Đông | `BẢO TÀNG LỊCH SỬ` | `BẢO TÀNG LỊCH SỬ` | `CONFIRMED_PROVISIONAL` | — |
| 5 | `Thap` | Đài Center (Đông-Bắc, tên tạm theo ảnh) | Đông-Bắc (tam giác Bắc) | `THÁP` | `THÁP [TODO]` | `TODO_TEMP_NAME` | **TODO-05A**: Ô tam giác ghi `THÁP` ở góc Đông-Bắc; xác nhận thuộc cụm Đài Center hay landmark độc lập. |
| 5 | `Data_Center` | Đài Center (Đông-Bắc, tên tạm theo ảnh) | Đông-Bắc (cạnh Bảo tàng) | `DATA CENTER` | `ĐÀI / DATA CENTER [TODO]` | `TODO_TEMP_NAME` | **TODO-05B**: Prompt ghi "Đài Center (tên tạm theo ảnh)", JPG ghi `DATA CENTER`; giữ tên tạm chờ Producer chốt. |
| 6 | `Khuon_Vien_Dai_Hoc` | Thư viện đại học (Đông-trung tâm) | Đông-trung tâm | `KHUÔN VIÊN ĐẠI HỌC` | `KHUÔN VIÊN ĐẠI HỌC [TODO: Thư viện ĐH]` | `TODO_UNCLEAR_NAME` | **TODO-06**: Prompt gọi "Thư viện đại học", JPG viết rõ `KHUÔN VIÊN ĐẠI HỌC`; chờ chốt tên chính thức. |
| 7 | `Khu_Cong_Nghiep` | Khu công nghiệp (Tây) | Tây | `KHU CÔNG NGHIỆP` | `KHU CÔNG NGHIỆP` | `CONFIRMED_PROVISIONAL` | — |
| 8 | `Co_Quan_Tu_Phap` | Cơ quan (Tây-trung tâm) | Tây-trung tâm | `CƠ QUAN TƯ PHÁP` | `CƠ QUAN TƯ PHÁP [TODO]` | `TODO_UNCLEAR_NAME` | **TODO-08A**: Chữ viết tay trên JPG nhỏ, đọc tạm `CƠ QUAN TƯ PHÁP` (prompt gọi chung "Cơ quan"); chờ xác nhận. |
| 8 | `Ngoai_Giao_Doan` | Cơ quan (Tây-trung tâm) | Tây-trung tâm (giáp sông) | `NGOẠI GIAO ĐOÀN` | `NGOẠI GIAO ĐOÀN [TODO]` | `TODO_UNCLEAR_NAME` | **TODO-08B**: Chữ viết tay mảnh cạnh dòng nước đọc tạm `NGOẠI GIAO ĐOÀN`; chờ xác nhận chính tả và nhóm Cơ quan. |
| 9 | `Benh_Vien_1` | Bệnh viện | Tây-trung tâm (Nam SVĐ) | `BỆNH VIỆN` | `BỆNH VIỆN 1 [TODO]` | `TODO_TEMP_NAME` | **TODO-09A**: Trên ảnh có nhiều nhãn `BỆNH VIỆN` không đánh số; giữ cụm 1 để Producer xác nhận tên riêng/số lượng cụm. |
| 9 | `Benh_Vien_2` | Bệnh viện | Trung tâm (tây Metro) | `BỆNH VIỆN` | `BỆNH VIỆN 2 [TODO]` | `TODO_TEMP_NAME` | **TODO-09B**: Nhãn `BỆNH VIỆN` thứ 2 đọc được sát cầu vượt Metropolitan; chờ xác nhận có phải cơ sở riêng biệt. |
| 10 | `Nha_Tho_Duc_Ba` | Nhà thờ Phú Bà (Nam-Tây) | Nam-Tây | `NHÀ THỜ ĐỨC BÀ` | `NHÀ THỜ ĐỨC BÀ [TODO: Phú Bà?]` | `TODO_UNCLEAR_NAME` | **TODO-10**: Prompt ghi "Nhà thờ Phú Bà", chữ trên ảnh JPG đọc là `NHÀ THỜ ĐỨC BÀ`; chờ Producer chốt tên cuối. |
| 11 | `Khuon_Vien_Cong_Vien_Bac` | Các cụm công viên/khuôn viên cây xanh (phía Đông) | Đông (Bắc) | `KHUÔN VIÊN CÔNG VIÊN` | `CÔNG VIÊN (Bắc) [TODO]` | `TODO_TEMP_NAME` | **TODO-11A**: Hai ô phía Đông đều ghi chung `KHUÔN VIÊN CÔNG VIÊN`; gắn mã Bắc/Nam tạm để phân biệt. |
| 11 | `Khuon_Vien_Cong_Vien_Nam` | Các cụm công viên/khuôn viên cây xanh (phía Đông) | Đông / Đông-Nam (Nam) | `KHUÔN VIÊN CÔNG VIÊN` | `CÔNG VIÊN (Nam) [TODO]` | `TODO_TEMP_NAME` | **TODO-11B**: Cụm Nam ghi trùng `KHUÔN VIÊN CÔNG VIÊN`; chờ Producer đặt tên riêng. |
| 11 | `Cum_Cong_Vien_Cay_Xanh_Dong` | Các cụm công viên/khuôn viên cây xanh (phía Đông) | Đông-trung tâm | `✿` (chỉ có ký hiệu, không có chữ) | `CÂY XANH ĐÔNG (✿) [TODO]` | `TODO_TEMP_NAME` | **TODO-11C**: Ô giữa Khu Metropolitan và 2 công viên chỉ có ký hiệu `✿` trên JPG, không tự bịa tên riêng. |
| 12 | `Cang` | Cảng (Tây-Nam) | Tây-Nam | `CẢNG` | `CẢNG` | `CONFIRMED_PROVISIONAL` | — |
| 13 | `Khu_Metropolitan` | Khu Metropolitan (trung tâm/Đông-Nam) | Trung tâm / Đông-Nam | `KHU METROPOLITIAN` *(lỗi chính tả tay trên JPG)* | `KHU METROPOLITAN` | `CONFIRMED_PROVISIONAL` | — |
| 14 | `San_Bay` | Sân bay (phía Nam) | Phía Nam | `SÂN BAY` | `SÂN BAY` | `CONFIRMED_PROVISIONAL` | — |

## 2. Chi tiết trên ảnh JPG không gắn nhãn District (không tự bịa tên)

| Mã | Vị trí trên JPG | Quan sát trên ảnh | Cách xử lý trong Greybox |
|---|---|---|---|
| `UNL-01` | Phía Đông Cảng / Nam Ngoại giao đoàn | Nhiều ô chia lô nhỏ kẹp giữa nhánh đường đỏ có vài ký hiệu `✿` nhỏ nhưng không có chữ | Không tạo District/nhãn giả; giữ mặt đường thông suốt và nền đất trống chờ giai đoạn Block/Zone |
| `UNL-02` | Rìa Tây-Nam & Đông-Nam trong khối Metropolitan | Vùng gạch chéo bút chì, bảng `Note` chú thích: *"(chỗ đi bôi bút chì là bị che lấp 2 tầng)"* | Thể hiện bằng phân tầng đường/cầu vượt 2 tầng trên trục cao tốc, không đặt district riêng |
| `UNL-03` | Góc phải trên ảnh (`Note`) | Chú giải màu nét vẽ tay: xanh dương (tên địa điểm), đỏ (đường đi ôtô), vàng (nước), cam (tuyến dự kiến) | Dùng làm tài liệu tham chiếu khi dựng map, không đưa vào scene |
