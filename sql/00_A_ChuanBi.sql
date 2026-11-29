/* =====================================================================
   DEMO CHƯƠNG 17 – CẤU TRÚC CHỈ MỤC (INDEXING STRUCTURES)
   PHẦN A. CHUẨN BỊ DỮ LIỆU + CÔNG CỤ ĐO

   Chạy file này MỘT LẦN (F5 cả file). Sau đó các file phần B, C, D, E, F
   chạy độc lập, theo thứ tự nào cũng được; trong mỗi file, từng DEMO cũng
   chạy riêng được (bôi đen từ dòng "DEMO n" đến hết khối -> F5) và chạy
   lại bao nhiêu lần cũng được.

   Môi trường: SQL Server 2016 SP1 trở lên (Developer/Express) + SSMS.
   Cần khoảng 2 GB trống.

   Mỗi lần đo, thủ tục dbo.usp_Do chạy truy vấn 1 lần "nháp" (nạp dữ liệu
   vào bộ đệm, biên dịch kế hoạch) rồi chạy @SoLan lần, in ra:
     - Thời gian trung bình (ms) mỗi lần
     - Logical reads mỗi lần (số trang 8 KB phải đọc)
     - CPU (ms) mỗi lần
   Kết quả được lưu vào bảng dbo.KetQua để so sánh TRƯỚC / SAU khi có chỉ mục.
   Muốn chụp Execution Plan: bật Ctrl+M rồi chạy dòng "-- XEM PLAN" của demo.

   Chạy lại file này = xóa DB và làm lại từ đầu.
   ===================================================================== */
USE master;
GO
IF DB_ID('DemoChiMuc') IS NOT NULL
BEGIN
    ALTER DATABASE DemoChiMuc SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE DemoChiMuc;
END
GO
CREATE DATABASE DemoChiMuc;
GO
USE DemoChiMuc;
GO

/* A.1 Bảng ORDERS dạng HEAP (chưa có chỉ mục nào) */
CREATE TABLE dbo.Orders (
    Order_id     INT           NOT NULL,   -- khóa chính
    Order_code   VARCHAR(12)   NOT NULL,   -- khóa ứng viên (duy nhất)
    Customer_id  INT           NOT NULL,   -- không khóa, có trùng (~20 đơn/khách)
    Order_date   DATE          NOT NULL,
    Store_id     INT           NOT NULL,
    Status       VARCHAR(10)   NOT NULL,   -- chỉ 3 giá trị
    Total_amount DECIMAL(12,2) NOT NULL,
    Note         CHAR(200)     NULL        -- làm bản ghi "to" để thấy rõ số trang
);
GO

/* A.2 Sinh 1.000.000 đơn hàng */
;WITH N AS (
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO dbo.Orders WITH (TABLOCK)
       (Order_id, Order_code, Customer_id, Order_date, Store_id, Status, Total_amount, Note)
SELECT n,
       'DH' + RIGHT('0000000000' + CAST(n AS VARCHAR(10)), 10),
       1 + ABS(CHECKSUM(NEWID())) % 50000,                          -- 50.000 khách
       DATEADD(DAY, ABS(CHECKSUM(NEWID())) % 1095, '2023-01-01'),   -- 3 năm
       1 + n % 20,                                                  -- 20 cửa hàng
       CASE WHEN n % 100 = 0 THEN 'PENDING'                         -- 1%
            WHEN n % 10  = 0 THEN 'CANCELLED'                       -- 9%
            ELSE 'DONE' END,                                        -- 90%
       CAST(ABS(CHECKSUM(NEWID())) % 1000000 / 100.0 AS DECIMAL(12,2)),
       'x'
FROM N;
GO

/* A.3 Bản sao: Orders_KH (Demo 2 – clustering), Orders_Ins0 (Demo 15, 16) */
SELECT * INTO dbo.Orders_KH   FROM dbo.Orders;
SELECT * INTO dbo.Orders_Ins0 FROM dbo.Orders;
ALTER TABLE dbo.Orders_Ins0 ADD CONSTRAINT PK_Orders_Ins0 PRIMARY KEY CLUSTERED (Order_id);
GO

/* A.4 Công cụ đo */
CREATE TABLE dbo.KetQua (
    id          INT IDENTITY PRIMARY KEY,
    Demo        NVARCHAR(80)   NOT NULL,
    TruongHop   NVARCHAR(100)  NOT NULL,
    SoLan       INT            NOT NULL,
    TbMs        DECIMAL(14,3)  NOT NULL,   -- thời gian trung bình mỗi lần (ms)
    ReadsMoiLan BIGINT         NOT NULL,   -- logical reads mỗi lần
    CpuMsMoiLan DECIMAL(14,3)  NOT NULL,
    GhiChu      NVARCHAR(200)  NULL,
    ThoiDiem    DATETIME2(0)   NOT NULL DEFAULT SYSDATETIME()
);
CREATE TABLE dbo.CauTruyVan (
    Ma   VARCHAR(10)   NOT NULL PRIMARY KEY,
    Demo NVARCHAR(80)  NOT NULL,
    Sql  NVARCHAR(MAX) NOT NULL
);
GO
CREATE OR ALTER PROCEDURE dbo.usp_Do
    @Ma        VARCHAR(10),
    @TruongHop NVARCHAR(100),
    @SoLan     INT = 50,
    @KhoiDong  BIT = 1          -- 1: chạy nháp 1 lần trước khi đo
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Demo NVARCHAR(80), @Sql NVARCHAR(MAX),
            @i INT = 0, @t0 DATETIME2(7), @us BIGINT,
            @r0 BIGINT, @r1 BIGINT, @c0 INT, @c1 INT;
    SELECT @Demo = Demo, @Sql = Sql FROM dbo.CauTruyVan WHERE Ma = @Ma;
    IF @Sql IS NULL BEGIN RAISERROR(N'Không tìm thấy mã truy vấn %s', 16, 1, @Ma); RETURN; END

    IF @KhoiDong = 1 EXEC sp_executesql @Sql;

    SELECT @r0 = logical_reads, @c0 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;
    SET @t0 = SYSDATETIME();
    WHILE @i < @SoLan
    BEGIN
        EXEC sp_executesql @Sql;
        SET @i += 1;
    END
    SET @us = DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME());
    SELECT @r1 = logical_reads, @c1 = cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID;

    INSERT dbo.KetQua (Demo, TruongHop, SoLan, TbMs, ReadsMoiLan, CpuMsMoiLan)
    VALUES (@Demo, @TruongHop, @SoLan, @us / 1000.0 / @SoLan,
            (@r1 - @r0) / @SoLan, (@c1 - @c0) * 1.0 / @SoLan);

    SELECT Demo, TruongHop AS [Trường hợp],
           TbMs        AS [Thời gian TB (ms)],
           ReadsMoiLan AS [Logical reads/lần],
           CpuMsMoiLan AS [CPU (ms)/lần]
    FROM dbo.KetQua WHERE id = SCOPE_IDENTITY();
END
GO

/* A.5 Xóa kết quả cũ của một demo (để chạy lại demo đó không bị lẫn số cũ).
   Ví dụ: EXEC dbo.usp_XoaKetQua 'D1';  -> xóa các dòng có Demo bắt đầu bằng "D1 " */
CREATE OR ALTER PROCEDURE dbo.usp_XoaKetQua @MaDemo VARCHAR(5)
AS
BEGIN
    SET NOCOUNT ON;
    DELETE dbo.KetQua WHERE Demo LIKE @MaDemo + ' %';
END
GO

/* A.6 Đưa bảng dbo.Orders về đúng trạng thái một demo cần.
   Mỗi demo gọi thủ tục này ở đầu khối, nên không phụ thuộc demo nào chạy trước:
     - bỏ mọi chỉ mục phụ KHÔNG được yêu cầu, tạo chỉ mục được yêu cầu nếu chưa có
     - @PK = 0: Orders là heap; @PK = 1: có PK_Orders (clustered)
     - xóa các dòng thêm vào bởi demo trước (Order_id > 1.000.000)
   Chỉ mục phụ có thể yêu cầu:
     @Code        UX_Orders_Code       (Order_code) UNIQUE
     @Customer    IX_Orders_Customer   (Customer_id) INCLUDE (Order_date, Total_amount)
     @StoreDate   IX_Orders_Store_Date (Store_id, Order_date)
     @Pending     IX_Orders_Pending    (Order_date) WHERE Status = 'PENDING'
     @Month       cột tính toán Order_month + IX_Orders_Month
     @Columnstore NCCI_Orders          (Store_id, Order_date, Total_amount) */
CREATE OR ALTER PROCEDURE dbo.usp_DatLaiOrders
    @PK          BIT = 1,
    @Code        BIT = 0,
    @Customer    BIT = 0,
    @StoreDate   BIT = 0,
    @Pending     BIT = 0,
    @Month       BIT = 0,
    @Columnstore BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @oid INT = OBJECT_ID('dbo.Orders'), @sql NVARCHAR(MAX) = N'';
    DECLARE @giu TABLE (ten SYSNAME PRIMARY KEY);
    IF @Code = 1        INSERT @giu VALUES ('UX_Orders_Code');
    IF @Customer = 1    INSERT @giu VALUES ('IX_Orders_Customer');
    IF @StoreDate = 1   INSERT @giu VALUES ('IX_Orders_Store_Date');
    IF @Pending = 1     INSERT @giu VALUES ('IX_Orders_Pending');
    IF @Month = 1       INSERT @giu VALUES ('IX_Orders_Month');
    IF @Columnstore = 1 INSERT @giu VALUES ('NCCI_Orders');

    DECLARE @coPK BIT = CASE WHEN INDEXPROPERTY(@oid, 'PK_Orders', 'IndexID') IS NULL THEN 0 ELSE 1 END;
    -- Sắp thêm/bỏ PK clustered thì bỏ hết chỉ mục phụ trước, khỏi bị xây lại hai lần
    IF @coPK <> @PK DELETE @giu;
    -- IX_Orders_Customer bản không có INCLUDE (demo 4 dở dang) thì bỏ để tạo lại bản covering
    IF NOT EXISTS (SELECT 1 FROM sys.indexes i
                   JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
                   WHERE i.object_id = @oid AND i.name = 'IX_Orders_Customer' AND ic.is_included_column = 1)
        DELETE @giu WHERE ten = 'IX_Orders_Customer';

    -- 1) Bỏ các chỉ mục phụ không cần
    SELECT @sql += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON dbo.Orders;'
    FROM sys.indexes i
    WHERE i.object_id = @oid AND i.type IN (2, 6)
      AND i.name NOT IN (SELECT ten FROM @giu);
    EXEC (@sql);
    IF @Month = 0 AND COL_LENGTH('dbo.Orders', 'Order_month') IS NOT NULL
    BEGIN
        SET @sql = N'';   -- thống kê tự tạo trên cột cũng phải bỏ trước khi xóa cột
        SELECT @sql += N'DROP STATISTICS dbo.Orders.' + QUOTENAME(s.name) + N';'
        FROM sys.stats s
        JOIN sys.stats_columns sc ON sc.object_id = s.object_id AND sc.stats_id = s.stats_id
        WHERE s.object_id = @oid AND (s.auto_created = 1 OR s.user_created = 1)
          AND sc.column_id = COLUMNPROPERTY(@oid, 'Order_month', 'ColumnId');
        EXEC (@sql);
        EXEC (N'ALTER TABLE dbo.Orders DROP COLUMN Order_month;');
    END

    -- 2) Trả dữ liệu về 1.000.000 dòng ban đầu
    DELETE dbo.Orders      WHERE Order_id > 1000000;
    DELETE dbo.Orders_Ins0 WHERE Order_id > 1000000;

    -- 3) PK
    IF @PK = 0 AND @coPK = 1 EXEC (N'ALTER TABLE dbo.Orders DROP CONSTRAINT PK_Orders;');
    IF @PK = 1 AND @coPK = 0 EXEC (N'ALTER TABLE dbo.Orders ADD CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED (Order_id);');

    -- 4) Tạo các chỉ mục phụ được yêu cầu mà chưa có
    IF @Code = 1 AND INDEXPROPERTY(@oid, 'UX_Orders_Code', 'IndexID') IS NULL
        EXEC (N'CREATE UNIQUE NONCLUSTERED INDEX UX_Orders_Code ON dbo.Orders (Order_code);');
    IF @Customer = 1 AND INDEXPROPERTY(@oid, 'IX_Orders_Customer', 'IndexID') IS NULL
        EXEC (N'CREATE NONCLUSTERED INDEX IX_Orders_Customer ON dbo.Orders (Customer_id) INCLUDE (Order_date, Total_amount);');
    IF @StoreDate = 1 AND INDEXPROPERTY(@oid, 'IX_Orders_Store_Date', 'IndexID') IS NULL
        EXEC (N'CREATE NONCLUSTERED INDEX IX_Orders_Store_Date ON dbo.Orders (Store_id, Order_date);');
    IF @Pending = 1 AND INDEXPROPERTY(@oid, 'IX_Orders_Pending', 'IndexID') IS NULL
        EXEC (N'CREATE NONCLUSTERED INDEX IX_Orders_Pending ON dbo.Orders (Order_date) WHERE Status = ''PENDING'';');
    IF @Month = 1 AND COL_LENGTH('dbo.Orders', 'Order_month') IS NULL
        EXEC (N'ALTER TABLE dbo.Orders ADD Order_month AS CONVERT(CHAR(7), Order_date, 120) PERSISTED;');
    IF @Month = 1 AND INDEXPROPERTY(@oid, 'IX_Orders_Month', 'IndexID') IS NULL
        EXEC (N'CREATE NONCLUSTERED INDEX IX_Orders_Month ON dbo.Orders (Order_month);');
    IF @Columnstore = 1 AND INDEXPROPERTY(@oid, 'NCCI_Orders', 'IndexID') IS NULL
        EXEC (N'CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_Orders ON dbo.Orders (Store_id, Order_date, Total_amount);');

    -- In ra các chỉ mục hiện có trên Orders
    SELECT name AS [Chỉ mục đang có trên Orders], type_desc AS Loai
    FROM sys.indexes WHERE object_id = @oid ORDER BY index_id;
END
GO

/* A.7 Bảng tổng hợp: so với trường hợp ĐẦU TIÊN (thường là "chưa có chỉ mục") của cùng demo */
CREATE OR ALTER VIEW dbo.v_BaoCao AS
SELECT id, Demo, TruongHop, SoLan, TbMs, ReadsMoiLan, CpuMsMoiLan, GhiChu,
       CAST(FIRST_VALUE(TbMs) OVER (PARTITION BY Demo ORDER BY id)
            / NULLIF(TbMs, 0) AS DECIMAL(12,1))                     AS NhanhGapLan,
       CAST(FIRST_VALUE(ReadsMoiLan) OVER (PARTITION BY Demo ORDER BY id) * 1.0
            / NULLIF(ReadsMoiLan, 0) AS DECIMAL(12,1))              AS ItReadsGapLan
FROM dbo.KetQua;
GO
/* A.8 View xem số trang / dung lượng của từng chỉ mục */
CREATE OR ALTER VIEW dbo.v_KichThuocChiMuc AS
SELECT OBJECT_NAME(i.object_id) AS Bang, i.name AS ChiMuc, i.type_desc AS Loai,
       SUM(ps.used_page_count) AS SoTrang,
       SUM(ps.used_page_count) * 8 / 1024.0 AS MB,
       SUM(ps.row_count) AS SoDong
FROM sys.indexes i
JOIN sys.dm_db_partition_stats ps ON ps.object_id = i.object_id AND ps.index_id = i.index_id
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
GROUP BY i.object_id, i.name, i.type_desc;
GO

SELECT N'Phần A xong: Orders có ' + CAST(COUNT(*) AS NVARCHAR(10)) + N' dòng' AS TrangThai FROM dbo.Orders;
GO
