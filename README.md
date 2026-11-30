# Demo Chương 17 – Cấu trúc chỉ mục (Indexing Structures) trên SQL Server

Bộ script demo cho báo cáo Chương 17. Mỗi demo đo **thời gian trung bình (ms)**, **logical reads** và **CPU** của cùng một truy vấn **trước** và **sau** khi tạo chỉ mục, rồi lưu vào bảng `dbo.KetQua` để so sánh.

## Slide thuyết trình

[`slide/Chuong17_CauTrucChiMuc.pptx`](slide/Chuong17_CauTrucChiMuc.pptx) – 25 slide: lý thuyết Chương 17 (mục I–VIII), 16 demo kèm biểu đồ trước/sau và bảng tổng hợp kết quả đo. Các ô `[__]` điền từ `SELECT … FROM dbo.v_BaoCao` sau khi chạy các file `.sql`.

## Yêu cầu

- SQL Server 2016 SP1 trở lên (Developer hoặc Express) và SSMS
- Khoảng 2 GB ổ đĩa trống

## Cách chạy

1. Mở `sql/00_A_ChuanBi.sql` và chạy cả file (F5). Bước này tạo DB `DemoChiMuc`, bảng `Orders` 1.000.000 dòng và các thủ tục đo. Chỉ cần chạy một lần.
2. Sau đó mở file của phần muốn demo (B, C, D, E hoặc F) và chạy:
   - cả file, hoặc
   - **một demo riêng lẻ**: bôi đen từ dòng `DEMO n` đến hết khối đó rồi F5.

   Các phần và các demo **không phụ thuộc nhau**, chạy theo thứ tự nào cũng được và chạy lại bao nhiêu lần cũng được. Đầu mỗi demo, thủ tục `dbo.usp_DatLaiOrders` đưa bảng `Orders` về đúng trạng thái demo đó cần (bỏ chỉ mục thừa, tạo chỉ mục cần có, xóa dòng thêm vào từ lần trước), và `dbo.usp_XoaKetQua` xóa số đo cũ của demo.
3. Chạy `sql/06_G_TongHop.sql` để xem bảng tổng hợp của mọi demo đã chạy (cột "Nhanh gấp", "Ít reads gấp" so với trường hợp đầu tiên của từng demo).
4. Xong thì chạy `sql/99_DonDep.sql` để xóa DB.

Muốn chụp Execution Plan: bật **Include Actual Execution Plan** (Ctrl+M) rồi chạy dòng `-- XEM PLAN:` trong demo.

## Danh sách file và demo

| File | Phần | Mục báo cáo | Demo |
|---|---|---|---|
| `00_A_ChuanBi.sql` | A. Chuẩn bị dữ liệu và công cụ đo | – | – |
| `01_B_ChiMucMotCap.sql` | B. Chỉ mục có thứ tự một cấp | II | 1 Primary index · 2 Clustering index · 3 Secondary index trên khóa · 4 Secondary index trên không khóa / covering |
| `02_C_ChiMucNhieuCap.sql` | C. Chỉ mục nhiều cấp, B+-tree | III, IV | 5 Số mức chỉ mục · 6 Chỉ mục dày / thưa, fan-out · 7 Chèn, tách nút, FILLFACTOR |
| `03_D_ChiMucNhieuKhoa.sql` | D. Chỉ mục trên nhiều khóa | V | 8 Chỉ mục ghép so với chỉ mục đơn |
| `04_E_ChiMucKhac.sql` | E. Các loại chỉ mục khác | VI | 9 Hash index · 10 Thuộc tính ít giá trị (filtered index thay bitmap) · 11 Function-based index |
| `05_F_MoRong.sql` | F. Mở rộng | VII, VIII | 12 Nén tiền tố · 13 Indexing hint · 14 Columnstore · 15 Chi phí INSERT khi nhiều chỉ mục · 16 Tuning theo gợi ý |
| `06_G_TongHop.sql` | G. Bảng tổng hợp kết quả | – | – |
| `99_DonDep.sql` | Xóa DB | – | – |

## Công cụ đo (tạo ở phần A)

| Đối tượng | Công dụng |
|---|---|
| `dbo.usp_Do @Ma, @TruongHop, @SoLan, @KhoiDong` | Chạy truy vấn mã `@Ma` 1 lần nháp rồi `@SoLan` lần, ghi thời gian TB, logical reads, CPU vào `dbo.KetQua` |
| `dbo.CauTruyVan` | Lưu câu truy vấn của từng demo theo mã (`D1a`, `D1b`, …) |
| `dbo.usp_DatLaiOrders` | Đưa `Orders` về trạng thái chỉ mục mà demo cần |
| `dbo.usp_XoaKetQua 'Dn'` | Xóa số đo cũ của demo n |
| `dbo.v_BaoCao` | Kết quả kèm tỉ lệ nhanh hơn / ít reads hơn |
| `dbo.v_KichThuocChiMuc` | Số trang, dung lượng (MB), số dòng của từng chỉ mục |

Lưu ý: bảng memory-optimized ở Demo 9 không tính logical reads (luôn bằng 0), nên chỉ so thời gian.
