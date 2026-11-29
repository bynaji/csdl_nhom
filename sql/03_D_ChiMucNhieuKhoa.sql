/* =====================================================================
   PHẦN D. CHỈ MỤC TRÊN NHIỀU KHÓA (báo cáo mục V) – Demo 8
   Cần chạy PHẦN A trước. Chạy riêng được, chạy lại được.
   ===================================================================== */

/* ---------------- DEMO 8. CHỈ MỤC GHÉP SO VỚI CHỈ MỤC ĐƠN ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;          -- chỉ có PK_Orders
EXEC dbo.usp_XoaKetQua 'D8';
DELETE dbo.CauTruyVan WHERE Ma IN ('D8a', 'D8b');
INSERT dbo.CauTruyVan VALUES
('D8a', N'D8 Nhiều khóa – Store_id + Order_date',
 N'DECLARE @a DECIMAL(12,2);
   SELECT @a = Total_amount FROM dbo.Orders WHERE Store_id = 7 AND Order_date = ''2024-05-01'';'),
('D8b', N'D8 Nhiều khóa – chỉ Order_date',
 N'DECLARE @a DECIMAL(12,2);
   SELECT @a = Total_amount FROM dbo.Orders WHERE Order_date = ''2024-05-01'';');
GO
-- XEM PLAN: SELECT Total_amount FROM dbo.Orders WHERE Store_id = 7 AND Order_date = '2024-05-01';
EXEC dbo.usp_Do 'D8a', N'Chưa có chỉ mục', 20;
GO
CREATE NONCLUSTERED INDEX IX_Orders_Store ON dbo.Orders (Store_id);
CREATE NONCLUSTERED INDEX IX_Orders_Date  ON dbo.Orders (Order_date);
GO
EXEC dbo.usp_Do 'D8a', N'Hai chỉ mục đơn (Store_id), (Order_date)';
EXEC dbo.usp_Do 'D8b', N'Có chỉ mục đơn trên Order_date';
GO
DROP INDEX IX_Orders_Store ON dbo.Orders;
DROP INDEX IX_Orders_Date  ON dbo.Orders;
CREATE NONCLUSTERED INDEX IX_Orders_Store_Date ON dbo.Orders (Store_id, Order_date);
GO
EXEC dbo.usp_Do 'D8a', N'Chỉ mục ghép (Store_id, Order_date)';
EXEC dbo.usp_Do 'D8b', N'Chỉ có chỉ mục ghép – thiếu cột đầu', 20;
GO
