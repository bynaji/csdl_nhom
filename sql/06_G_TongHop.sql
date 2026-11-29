/* =====================================================================
   PHẦN G. BẢNG TỔNG HỢP KẾT QUẢ ĐO
   Chạy lúc nào cũng được: hiện kết quả của mọi demo đã chạy.
   "Nhanh gấp" và "Ít reads gấp" so với trường hợp ĐẦU TIÊN của cùng demo.
   ===================================================================== */
USE DemoChiMuc;
GO
SELECT Demo, TruongHop AS [Trường hợp], SoLan AS [Số lần],
       TbMs        AS [Thời gian TB (ms)],
       ReadsMoiLan AS [Logical reads/lần],
       CpuMsMoiLan AS [CPU (ms)/lần],
       NhanhGapLan AS [Nhanh gấp (lần)],
       ItReadsGapLan AS [Ít reads gấp (lần)],
       GhiChu AS [Ghi chú]
FROM dbo.v_BaoCao
ORDER BY id;
GO
