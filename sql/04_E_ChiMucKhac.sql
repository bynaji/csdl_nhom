/* =====================================================================
   PHẦN E. CÁC LOẠI CHỈ MỤC KHÁC (báo cáo mục VI) – Demo 9–11
   Cần chạy PHẦN A trước. Mỗi demo chạy riêng được, chạy lại được.
   ===================================================================== */

/* ---------------- DEMO 9. HASH INDEX ---------------- */
-- SQL Server chỉ có hash index trên bảng memory-optimized (In-Memory OLTP)
USE DemoChiMuc;
GO
IF NOT EXISTS (SELECT 1 FROM sys.filegroups WHERE type = 'FX')
    ALTER DATABASE DemoChiMuc ADD FILEGROUP DemoChiMuc_MO CONTAINS MEMORY_OPTIMIZED_DATA;
GO
IF NOT EXISTS (SELECT 1 FROM sys.database_files WHERE type = 2)
BEGIN
    DECLARE @p NVARCHAR(400) = CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS NVARCHAR(400)) + N'DemoChiMuc_MO';
    EXEC (N'ALTER DATABASE DemoChiMuc ADD FILE (NAME = ''DemoChiMuc_MO'', FILENAME = ''' + @p + N''') TO FILEGROUP DemoChiMuc_MO;');
END
GO
ALTER DATABASE DemoChiMuc SET MEMORY_OPTIMIZED_ELEVATE_TO_SNAPSHOT = ON;
GO
EXEC dbo.usp_XoaKetQua 'D9';
DROP TABLE IF EXISTS dbo.Cust_Heap, dbo.Cust_BTree, dbo.Cust_Hash, dbo.Cust_HashIt;
GO
CREATE TABLE dbo.Cust_Heap (                       -- không chỉ mục
    Customer_id INT NOT NULL, Customer_name NVARCHAR(50) NOT NULL, City NVARCHAR(30) NOT NULL);
CREATE TABLE dbo.Cust_BTree (                      -- B+-tree trên đĩa
    Customer_id INT NOT NULL PRIMARY KEY CLUSTERED,
    Customer_name NVARCHAR(50) NOT NULL, City NVARCHAR(30) NOT NULL);
CREATE TABLE dbo.Cust_Hash (                       -- hash, đủ bucket
    Customer_id INT NOT NULL PRIMARY KEY NONCLUSTERED HASH WITH (BUCKET_COUNT = 262144),
    Customer_name NVARCHAR(50) NOT NULL, City NVARCHAR(30) NOT NULL
) WITH (MEMORY_OPTIMIZED = ON, DURABILITY = SCHEMA_ONLY);
CREATE TABLE dbo.Cust_HashIt (                     -- hash, quá ít bucket -> chuỗi va chạm dài
    Customer_id INT NOT NULL PRIMARY KEY NONCLUSTERED HASH WITH (BUCKET_COUNT = 1024),
    Customer_name NVARCHAR(50) NOT NULL, City NVARCHAR(30) NOT NULL
) WITH (MEMORY_OPTIMIZED = ON, DURABILITY = SCHEMA_ONLY);
GO
INSERT dbo.Cust_Heap (Customer_id, Customer_name, City)
SELECT n, N'Khách ' + CAST(n AS NVARCHAR(10)), N'TP' + CAST(n % 63 AS NVARCHAR(5))
FROM (SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
      FROM sys.all_objects a CROSS JOIN sys.all_objects b) AS t;
INSERT dbo.Cust_BTree  SELECT * FROM dbo.Cust_Heap;
INSERT dbo.Cust_Hash   SELECT * FROM dbo.Cust_Heap;
INSERT dbo.Cust_HashIt SELECT * FROM dbo.Cust_Heap;
GO
DELETE dbo.CauTruyVan WHERE Ma IN ('D9a', 'D9b', 'D9c', 'D9d', 'D9e', 'D9f');
INSERT dbo.CauTruyVan VALUES
('D9a', N'D9 Hash – tìm bằng', N'DECLARE @n NVARCHAR(50); SELECT @n = Customer_name FROM dbo.Cust_Heap   WHERE Customer_id = 123456;'),
('D9b', N'D9 Hash – tìm bằng', N'DECLARE @n NVARCHAR(50); SELECT @n = Customer_name FROM dbo.Cust_BTree  WHERE Customer_id = 123456;'),
('D9c', N'D9 Hash – tìm bằng', N'DECLARE @n NVARCHAR(50); SELECT @n = Customer_name FROM dbo.Cust_Hash   WHERE Customer_id = 123456;'),
('D9d', N'D9 Hash – tìm bằng', N'DECLARE @n NVARCHAR(50); SELECT @n = Customer_name FROM dbo.Cust_HashIt WHERE Customer_id = 123456;'),
('D9e', N'D9 Hash – tìm khoảng', N'DECLARE @c INT; SELECT @c = COUNT(*) FROM dbo.Cust_BTree WHERE Customer_id BETWEEN 1000 AND 1100;'),
('D9f', N'D9 Hash – tìm khoảng', N'DECLARE @c INT; SELECT @c = COUNT(*) FROM dbo.Cust_Hash  WHERE Customer_id BETWEEN 1000 AND 1100;');
GO
EXEC dbo.usp_Do 'D9a', N'Heap – không chỉ mục', 50;
EXEC dbo.usp_Do 'D9b', N'B+-tree (clustered, trên đĩa)', 500;
EXEC dbo.usp_Do 'D9c', N'Hash index – 262.144 bucket', 500;
EXEC dbo.usp_Do 'D9d', N'Hash index – chỉ 1.024 bucket', 500;
EXEC dbo.usp_Do 'D9e', N'B+-tree – truy vấn khoảng', 200;
EXEC dbo.usp_Do 'D9f', N'Hash – truy vấn khoảng (phải quét)', 50;
-- Ghi chú: bảng memory-optimized không tính logical reads (luôn = 0), chỉ so thời gian.
GO
SELECT OBJECT_NAME(h.object_id) AS Bang, h.total_bucket_count, h.empty_bucket_count,
       h.avg_chain_length, h.max_chain_length
FROM sys.dm_db_xtp_hash_index_stats h;
GO

/* ---------------- DEMO 10. THUỘC TÍNH ÍT GIÁ TRỊ (thay cho BITMAP INDEX) ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;          -- chỉ có PK_Orders
EXEC dbo.usp_XoaKetQua 'D10';
GO
SELECT Status, COUNT(*) AS SoDong FROM dbo.Orders GROUP BY Status;
GO
DELETE dbo.CauTruyVan WHERE Ma = 'D10';
INSERT dbo.CauTruyVan VALUES
('D10', N'D10 Ít giá trị – Status = PENDING',
 N'DECLARE @i INT, @d DATE;
   SELECT @i = Order_id, @d = Order_date FROM dbo.Orders
   WHERE Status = ''PENDING'' AND Order_date >= ''2025-06-01'';');
GO
-- XEM PLAN: SELECT Order_id, Order_date FROM dbo.Orders WHERE Status = 'PENDING' AND Order_date >= '2025-06-01';
EXEC dbo.usp_Do 'D10', N'Chưa có chỉ mục', 20;
GO
CREATE NONCLUSTERED INDEX IX_Orders_Status ON dbo.Orders (Status, Order_date);
GO
EXEC dbo.usp_Do 'D10', N'Chỉ mục thường trên (Status, Order_date)';
GO
CREATE NONCLUSTERED INDEX IX_Orders_Pending ON dbo.Orders (Order_date) WHERE Status = 'PENDING';
GO
SELECT ChiMuc, SoTrang, MB, SoDong FROM dbo.v_KichThuocChiMuc
WHERE Bang = 'Orders' AND ChiMuc IN ('IX_Orders_Status', 'IX_Orders_Pending');
GO
DROP INDEX IX_Orders_Status ON dbo.Orders;
GO
EXEC dbo.usp_Do 'D10', N'Filtered index (chỉ dòng PENDING)';
GO

/* ---------------- DEMO 11. FUNCTION-BASED INDEX ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;          -- chỉ có PK_Orders, chưa có cột Order_month
EXEC dbo.usp_XoaKetQua 'D11';
DELETE dbo.CauTruyVan WHERE Ma = 'D11';
INSERT dbo.CauTruyVan VALUES
('D11', N'D11 Function-based index',
 N'DECLARE @c INT;
   SELECT @c = COUNT(*) FROM dbo.Orders WHERE CONVERT(CHAR(7), Order_date, 120) = ''2024-05'';');
GO
-- XEM PLAN: SELECT COUNT(*) FROM dbo.Orders WHERE CONVERT(CHAR(7), Order_date, 120) = '2024-05';
EXEC dbo.usp_Do 'D11', N'Hàm bọc cột – chưa có chỉ mục phù hợp', 20;
GO
ALTER TABLE dbo.Orders ADD Order_month AS CONVERT(CHAR(7), Order_date, 120) PERSISTED;
GO
CREATE NONCLUSTERED INDEX IX_Orders_Month ON dbo.Orders (Order_month);
GO
EXEC dbo.usp_Do 'D11', N'Chỉ mục trên cột tính toán Order_month';
GO
