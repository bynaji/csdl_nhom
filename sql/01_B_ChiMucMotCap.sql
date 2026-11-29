/* =====================================================================
   PHẦN B. CHỈ MỤC CÓ THỨ TỰ MỘT CẤP (báo cáo mục II) – Demo 1–4
   Cần chạy PHẦN A trước. Mỗi demo chạy riêng được, chạy lại được.
   ===================================================================== */

/* ---------------- DEMO 1. PRIMARY INDEX ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 0;          -- Orders về dạng heap, không chỉ mục
EXEC dbo.usp_XoaKetQua 'D1';
DELETE dbo.CauTruyVan WHERE Ma IN ('D1a', 'D1b');
INSERT dbo.CauTruyVan VALUES
('D1a', N'D1 Primary index – tìm bằng',
 N'DECLARE @a DECIMAL(12,2), @n CHAR(200);
   SELECT @a = Total_amount, @n = Note FROM dbo.Orders WHERE Order_id = 777777;'),
('D1b', N'D1 Primary index – tìm khoảng',
 N'DECLARE @a DECIMAL(12,2), @n CHAR(200);
   SELECT @a = Total_amount, @n = Note FROM dbo.Orders WHERE Order_id BETWEEN 500000 AND 501000;');
GO
-- XEM PLAN: SELECT * FROM dbo.Orders WHERE Order_id = 777777;
EXEC dbo.usp_Do 'D1a', N'Chưa có chỉ mục (heap)', 20;
EXEC dbo.usp_Do 'D1b', N'Chưa có chỉ mục (heap)', 20;
GO
ALTER TABLE dbo.Orders ADD CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED (Order_id);
GO
EXEC dbo.usp_Do 'D1a', N'Có PK_Orders (clustered)';
EXEC dbo.usp_Do 'D1b', N'Có PK_Orders (clustered)';
GO

/* ---------------- DEMO 2. CLUSTERING INDEX (trường không khóa) ---------------- */
USE DemoChiMuc;
GO
DROP INDEX IF EXISTS CX_OrdersKH_Customer ON dbo.Orders_KH;   -- Orders_KH về dạng heap
EXEC dbo.usp_XoaKetQua 'D2';
DELETE dbo.CauTruyVan WHERE Ma = 'D2';
INSERT dbo.CauTruyVan VALUES
('D2', N'D2 Clustering index',
 N'DECLARE @a DECIMAL(12,2), @n CHAR(200);
   SELECT @a = Total_amount, @n = Note FROM dbo.Orders_KH WHERE Customer_id BETWEEN 12000 AND 12010;');
GO
-- XEM PLAN: SELECT * FROM dbo.Orders_KH WHERE Customer_id BETWEEN 12000 AND 12010;
EXEC dbo.usp_Do 'D2', N'Chưa có chỉ mục (heap)', 20;
GO
CREATE CLUSTERED INDEX CX_OrdersKH_Customer ON dbo.Orders_KH (Customer_id);
GO
EXEC dbo.usp_Do 'D2', N'Có clustering index trên Customer_id';
GO

/* ---------------- DEMO 3. SECONDARY INDEX TRÊN TRƯỜNG KHÓA ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;          -- chỉ có PK_Orders
EXEC dbo.usp_XoaKetQua 'D3';
DELETE dbo.CauTruyVan WHERE Ma = 'D3';
INSERT dbo.CauTruyVan VALUES
('D3', N'D3 Secondary index trên khóa',
 N'DECLARE @i INT, @a DECIMAL(12,2);
   SELECT @i = Order_id, @a = Total_amount FROM dbo.Orders WHERE Order_code = ''DH0000543210'';');
GO
-- XEM PLAN: SELECT Order_id, Total_amount FROM dbo.Orders WHERE Order_code = 'DH0000543210';
EXEC dbo.usp_Do 'D3', N'Chưa có chỉ mục trên Order_code', 20;
GO
CREATE UNIQUE NONCLUSTERED INDEX UX_Orders_Code ON dbo.Orders (Order_code);
GO
EXEC dbo.usp_Do 'D3', N'Có UX_Orders_Code (unique)';
GO
-- Chỉ mục duy nhất kiểm tra ràng buộc khi chèn:
BEGIN TRY
    INSERT INTO dbo.Orders (Order_id, Order_code, Customer_id, Order_date, Store_id, Status, Total_amount)
    VALUES (3000001, 'DH0000543210', 1, '2025-01-01', 1, 'DONE', 10);
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS MaLoi, ERROR_MESSAGE() AS ThongBao;   -- 2601: duplicate key
END CATCH
GO

/* ---------------- DEMO 4. SECONDARY INDEX TRÊN TRƯỜNG KHÔNG KHÓA ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;          -- chỉ có PK_Orders
EXEC dbo.usp_XoaKetQua 'D4';
DELETE dbo.CauTruyVan WHERE Ma = 'D4';
INSERT dbo.CauTruyVan VALUES
('D4', N'D4 Secondary index trên không khóa',
 N'DECLARE @i INT, @d DATE, @a DECIMAL(12,2);
   SELECT @i = Order_id, @d = Order_date, @a = Total_amount FROM dbo.Orders WHERE Customer_id = 12345;');
GO
-- XEM PLAN: SELECT Order_id, Order_date, Total_amount FROM dbo.Orders WHERE Customer_id = 12345;
EXEC dbo.usp_Do 'D4', N'Chưa có chỉ mục trên Customer_id', 20;
GO
CREATE NONCLUSTERED INDEX IX_Orders_Customer ON dbo.Orders (Customer_id);
GO
EXEC dbo.usp_Do 'D4', N'Có IX_Orders_Customer (Seek + Key Lookup)';
GO
CREATE NONCLUSTERED INDEX IX_Orders_Customer ON dbo.Orders (Customer_id)
INCLUDE (Order_date, Total_amount) WITH (DROP_EXISTING = ON);
GO
EXEC dbo.usp_Do 'D4', N'Covering index (INCLUDE)';
GO
