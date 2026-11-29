/* =====================================================================
   PHẦN C. CHỈ MỤC NHIỀU CẤP VÀ B+-TREE (báo cáo mục III, IV) – Demo 5–7
   Cần chạy PHẦN A trước. Mỗi demo chạy riêng được, chạy lại được.
   ===================================================================== */

/* ---------------- DEMO 5. SỐ MỨC CHỈ MỤC THEO KÍCH THƯỚC DỮ LIỆU ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1;          -- Orders có PK_Orders
EXEC dbo.usp_XoaKetQua 'D5';
DROP TABLE IF EXISTS dbo.T_20, dbo.T_10000;
GO
SELECT TOP (20)    * INTO dbo.T_20       FROM dbo.Orders ORDER BY Order_id;
SELECT TOP (10000) * INTO dbo.T_10000  FROM dbo.Orders ORDER BY Order_id;
ALTER TABLE dbo.T_20    ADD CONSTRAINT PK_T_20    PRIMARY KEY CLUSTERED (Order_id);
ALTER TABLE dbo.T_10000 ADD CONSTRAINT PK_T_10000 PRIMARY KEY CLUSTERED (Order_id);
GO
SELECT t.Bang, t.SoDong,
       INDEXPROPERTY(OBJECT_ID(t.Bang), t.ChiMuc, 'IndexDepth') AS SoMuc,
       (SELECT SUM(used_page_count) FROM sys.dm_db_partition_stats
        WHERE object_id = OBJECT_ID(t.Bang) AND index_id = 1)   AS SoTrang
FROM (VALUES ('dbo.T_20',    'PK_T_20',    20),
             ('dbo.T_10000', 'PK_T_10000', 10000),
             ('dbo.Orders',  'PK_Orders',  1000000)) AS t(Bang, ChiMuc, SoDong);
GO
DELETE dbo.CauTruyVan WHERE Ma IN ('D5a', 'D5b', 'D5c');
INSERT dbo.CauTruyVan VALUES
('D5a', N'D5 Số mức chỉ mục', N'DECLARE @a DECIMAL(12,2); SELECT @a = Total_amount FROM dbo.T_20    WHERE Order_id = 15;'),
('D5b', N'D5 Số mức chỉ mục', N'DECLARE @a DECIMAL(12,2); SELECT @a = Total_amount FROM dbo.T_10000 WHERE Order_id = 15;'),
('D5c', N'D5 Số mức chỉ mục', N'DECLARE @a DECIMAL(12,2); SELECT @a = Total_amount FROM dbo.Orders  WHERE Order_id = 15;');
GO
EXEC dbo.usp_Do 'D5a', N'20 dòng (1 mức)', 200;
EXEC dbo.usp_Do 'D5b', N'10.000 dòng (2 mức)', 200;
EXEC dbo.usp_Do 'D5c', N'1.000.000 dòng (3 mức)', 200;
-- Logical reads mỗi lần = số mức của cây
GO

/* ---------------- DEMO 6. CẤU TRÚC B+-TREE: DÀY / THƯA / FAN-OUT ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_DatLaiOrders @PK = 1, @Customer = 1;   -- PK_Orders + IX_Orders_Customer
GO
SELECT i.name AS ChiMuc, s.index_level, s.page_count, s.record_count,
       CAST(s.avg_page_space_used_in_percent AS DECIMAL(5,1)) AS pct_day_trang
FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID('dbo.Orders'), NULL, NULL, 'DETAILED') s
JOIN sys.indexes i ON i.object_id = s.object_id AND i.index_id = s.index_id
WHERE i.type IN (1, 2)
ORDER BY i.index_id, s.index_level DESC;
-- PK_Orders mức 1: record_count = số trang lá  -> chỉ mục THƯA (mỗi khối 1 mục)
-- IX_Orders_Customer mức 0: record_count = 1.000.000 -> chỉ mục DÀY (mỗi bản ghi 1 mục)
-- fan-out ≈ record_count / page_count của mức 1
GO

/* ---------------- DEMO 7. CHÈN VÀO B+-TREE: TÁCH NÚT VÀ FILL FACTOR ---------------- */
USE DemoChiMuc;
GO
EXEC dbo.usp_XoaKetQua 'D7';
DROP TABLE IF EXISTS dbo.T_FF100, dbo.T_FF70;
GO
CREATE TABLE dbo.T_FF100 (K INT NOT NULL, Pad CHAR(200) NOT NULL);
INSERT dbo.T_FF100 (K, Pad)
SELECT 2 * n, 'x'
FROM (SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
      FROM sys.all_objects a CROSS JOIN sys.all_objects b) AS t;          -- khóa chẵn 2..200000
SELECT * INTO dbo.T_FF70 FROM dbo.T_FF100;
ALTER TABLE dbo.T_FF100 ADD CONSTRAINT PK_T_FF100 PRIMARY KEY CLUSTERED (K) WITH (FILLFACTOR = 100);
ALTER TABLE dbo.T_FF70  ADD CONSTRAINT PK_T_FF70  PRIMARY KEY CLUSTERED (K) WITH (FILLFACTOR = 70);
GO
CREATE OR ALTER PROCEDURE dbo.usp_DoChen @Bang SYSNAME, @TruongHop NVARCHAR(100), @SoDong INT = 5000
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @oid INT = OBJECT_ID(N'dbo.' + @Bang),
            @p0 BIGINT, @p1 BIGINT, @s0 BIGINT, @s1 BIGINT,
            @t0 DATETIME2(7), @us BIGINT, @r0 BIGINT, @r1 BIGINT, @c0 INT, @c1 INT;
    SELECT @p0 = SUM(used_page_count) FROM sys.dm_db_partition_stats WHERE object_id = @oid AND index_id = 1;
    SELECT @s0 = leaf_allocation_count FROM sys.dm_db_index_operational_stats(DB_ID(), @oid, 1, NULL);
    DECLARE @sql NVARCHAR(MAX) = N'
        DECLARE @i INT = 1;
        BEGIN TRAN;
        WHILE @i <= @n
        BEGIN   -- khóa lẻ, rải ngẫu nhiên khắp cây (7919 nguyên tố cùng nhau với 100000 nên không trùng)
            INSERT dbo.' + QUOTENAME(@Bang) + N' (K, Pad) VALUES (2 * ((@i * 7919) % 100000) + 1, ''x'');
            SET @i += 1;
        END
        COMMIT;';
    SELECT @r0 = logical_reads, @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
    SET @t0 = SYSDATETIME();
    EXEC sp_executesql @sql, N'@n INT', @n = @SoDong;
    SET @us = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME());
    SELECT @r1 = logical_reads, @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
    SELECT @p1 = SUM(used_page_count) FROM sys.dm_db_partition_stats WHERE object_id = @oid AND index_id = 1;
    SELECT @s1 = leaf_allocation_count FROM sys.dm_db_index_operational_stats(DB_ID(), @oid, 1, NULL);
    INSERT dbo.KetQua (Demo, TruongHop, SoLan, TbMs, ReadsMoiLan, CpuMsMoiLan, GhiChu)
    VALUES (N'D7 Chèn vào B+-tree', @TruongHop, @SoDong, @us / 1000.0 / @SoDong,
            (@r1 - @r0) / @SoDong, (@c1 - @c0) * 1.0 / @SoDong,
            CONCAT(N'Tổng ', @us / 1000, N' ms; tách trang lá: ', @s1 - @s0,
                   N'; số trang: ', @p0, N' -> ', @p1));
    SELECT * FROM dbo.KetQua WHERE id = SCOPE_IDENTITY();
END
GO
EXEC dbo.usp_DoChen 'T_FF100', N'FILLFACTOR = 100 (trang đầy)';
EXEC dbo.usp_DoChen 'T_FF70',  N'FILLFACTOR = 70 (chừa 30% trống)';
GO
