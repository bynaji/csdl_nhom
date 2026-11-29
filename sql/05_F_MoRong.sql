/* =====================================================================
   PHẦN F. MỞ RỘNG (báo cáo mục VII, VIII) – Demo 12–16
   Cần chạy PHẦN A trước. Mỗi demo chạy riêng được, chạy lại được.
   ===================================================================== */

/* ---------------- DEMO 12. CHỈ MỤC TRÊN CHUỖI – NÉN TIỀN TỐ ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1, @Code = 1;      -- PK_Orders + UX_Orders_Code
ALTER INDEX UX_Orders_Code ON dbo.Orders REBUILD WITH (DATA_COMPRESSION = NONE);   -- bắt đầu từ bản không nén
EXEC dbo.usp_XoaKetQua 'D12';
DELETE dbo.CauTruyVan WHERE Ma = 'D12';
INSERT dbo.CauTruyVan VALUES
('D12', N'D12 Chuỗi – nén tiền tố',
 N'DECLARE @c INT; SELECT @c = COUNT(*) FROM dbo.Orders WHERE Order_code LIKE ''DH00005%'';');
GO
SELECT ChiMuc, SoTrang, MB FROM dbo.v_KichThuocChiMuc WHERE ChiMuc = 'UX_Orders_Code';
EXEC dbo.usp_Do 'D12', N'UX_Orders_Code không nén';
GO
ALTER INDEX UX_Orders_Code ON dbo.Orders REBUILD WITH (DATA_COMPRESSION = PAGE);  -- PAGE = prefix + dictionary
GO
SELECT ChiMuc, SoTrang, MB FROM dbo.v_KichThuocChiMuc WHERE ChiMuc = 'UX_Orders_Code';
EXEC dbo.usp_Do 'D12', N'UX_Orders_Code nén PAGE (prefix)';
GO

/* ---------------- DEMO 13. INDEXING HINTS ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1, @Customer = 1;  -- PK_Orders + IX_Orders_Customer (covering)
EXEC dbo.usp_XoaKetQua 'D13';
DELETE dbo.CauTruyVan WHERE Ma IN ('D13a', 'D13b');
INSERT dbo.CauTruyVan VALUES
('D13a', N'D13 Indexing hint',
 N'DECLARE @d DATE, @a DECIMAL(12,2);
   SELECT @d = Order_date, @a = Total_amount FROM dbo.Orders WHERE Customer_id = 12345;'),
('D13b', N'D13 Indexing hint',
 N'DECLARE @d DATE, @a DECIMAL(12,2);
   SELECT @d = Order_date, @a = Total_amount FROM dbo.Orders WITH (INDEX(PK_Orders)) WHERE Customer_id = 12345;');
GO
EXEC dbo.usp_Do 'D13a', N'Optimizer tự chọn (IX_Orders_Customer)';
EXEC dbo.usp_Do 'D13b', N'Hint ép dùng PK_Orders (hint sai)', 20;
GO

/* ---------------- DEMO 14. COLUMNSTORE – LƯU TRỮ THEO CỘT ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;                 -- chỉ có PK_Orders, chưa có columnstore
EXEC dbo.usp_XoaKetQua 'D14';
DELETE dbo.CauTruyVan WHERE Ma = 'D14';
INSERT dbo.CauTruyVan VALUES
('D14', N'D14 Columnstore',
 N'DECLARE @s INT, @t DECIMAL(18,2);
   SELECT @s = Store_id, @t = SUM(Total_amount) FROM dbo.Orders GROUP BY Store_id;');
GO
EXEC dbo.usp_Do 'D14', N'Row store (chưa có columnstore)', 20;
GO
CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_Orders ON dbo.Orders (Store_id, Order_date, Total_amount);
GO
EXEC dbo.usp_Do 'D14', N'Nonclustered columnstore (batch mode)';
GO

/* ---------------- DEMO 15. CHI PHÍ CẬP NHẬT KHI CÓ NHIỀU CHỈ MỤC ---------------- */
USE DemoChiMuc;
GO
-- Orders: PK + 6 chỉ mục phụ; Orders_Ins0: chỉ có PK. Thủ tục cũng xóa 20.000 dòng của lần chạy trước.
EXEC dbo.usp_DatLaiOrders @PK = 1, @Code = 1, @Customer = 1, @StoreDate = 1,
                          @Pending = 1, @Month = 1, @Columnstore = 1;
DROP INDEX IF EXISTS IX_Ins0_Customer ON dbo.Orders_Ins0;
EXEC dbo.usp_XoaKetQua 'D15';
GO
SELECT Bang, COUNT(*) AS SoChiMuc FROM dbo.v_KichThuocChiMuc
WHERE Bang IN ('Orders', 'Orders_Ins0') GROUP BY Bang;
GO
DELETE dbo.CauTruyVan WHERE Ma IN ('D15a', 'D15b');
INSERT dbo.CauTruyVan VALUES
('D15a', N'D15 Chi phí INSERT 20.000 dòng',
 N'INSERT dbo.Orders_Ins0 (Order_id, Order_code, Customer_id, Order_date, Store_id, Status, Total_amount, Note)
   SELECT 2000000 + n, ''DH'' + RIGHT(''0000000000'' + CAST(2000000 + n AS VARCHAR(10)), 10),
          1 + n % 50000, ''2025-12-31'', 1 + n % 20, ''DONE'', 100, ''x''
   FROM (SELECT TOP (20000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
         FROM sys.all_objects a CROSS JOIN sys.all_objects b) AS t;'),
('D15b', N'D15 Chi phí INSERT 20.000 dòng',
 N'INSERT dbo.Orders (Order_id, Order_code, Customer_id, Order_date, Store_id, Status, Total_amount, Note)
   SELECT 2000000 + n, ''DH'' + RIGHT(''0000000000'' + CAST(2000000 + n AS VARCHAR(10)), 10),
          1 + n % 50000, ''2025-12-31'', 1 + n % 20, ''DONE'', 100, ''x''
   FROM (SELECT TOP (20000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
         FROM sys.all_objects a CROSS JOIN sys.all_objects b) AS t;');
GO
EXEC dbo.usp_Do 'D15a', N'Orders_Ins0 – chỉ có PK', 1, 0;     -- chạy đúng 1 lần, không chạy nháp
EXEC dbo.usp_Do 'D15b', N'Orders – PK + 6 chỉ mục khác', 1, 0;
GO

/* ---------------- DEMO 16. TUNING – GỢI Ý CHỈ MỤC THIẾU, CHỈ MỤC KHÔNG DÙNG ---------------- */
USE DemoChiMuc;
GO
DROP INDEX IF EXISTS IX_Ins0_Customer ON dbo.Orders_Ins0;
DELETE dbo.Orders_Ins0 WHERE Order_id > 1000000;   -- bỏ dòng do Demo 15 thêm
EXEC dbo.usp_XoaKetQua 'D16';
DELETE dbo.CauTruyVan WHERE Ma = 'D16';
INSERT dbo.CauTruyVan VALUES
('D16', N'D16 Tuning theo gợi ý',
 N'DECLARE @d DATE, @a DECIMAL(12,2);
   SELECT @d = Order_date, @a = Total_amount FROM dbo.Orders_Ins0 WHERE Customer_id = 777;');
GO
EXEC dbo.usp_Do 'D16', N'Trước khi tuning', 20;
GO
-- SQL Server tự ghi nhận chỉ mục còn thiếu cho truy vấn vừa chạy:
SELECT d.statement, d.equality_columns, d.inequality_columns, d.included_columns,
       s.user_seeks, CAST(s.avg_user_impact AS DECIMAL(5,1)) AS pct_cai_thien_uoc_tinh
FROM sys.dm_db_missing_index_details d
JOIN sys.dm_db_missing_index_groups g      ON g.index_handle = d.index_handle
JOIN sys.dm_db_missing_index_group_stats s ON s.group_handle = g.index_group_handle
WHERE d.database_id = DB_ID();
GO
CREATE NONCLUSTERED INDEX IX_Ins0_Customer ON dbo.Orders_Ins0 (Customer_id)
INCLUDE (Order_date, Total_amount);           -- tạo theo gợi ý ở trên
GO
EXEC dbo.usp_Do 'D16', N'Sau khi tạo chỉ mục theo gợi ý';
GO
-- Chỉ mục được đọc bao nhiêu lần, bị cập nhật bao nhiêu lần
SELECT OBJECT_NAME(i.object_id) AS Bang, i.name AS ChiMuc,
       ISNULL(u.user_seeks, 0) AS seeks, ISNULL(u.user_scans, 0) AS scans,
       ISNULL(u.user_lookups, 0) AS lookups, ISNULL(u.user_updates, 0) AS updates
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats u
       ON u.object_id = i.object_id AND u.index_id = i.index_id AND u.database_id = DB_ID()
WHERE i.object_id = OBJECT_ID('dbo.Orders')
ORDER BY updates DESC;
-- updates cao mà seeks + scans + lookups ≈ 0  -> ứng viên để xóa
GO
