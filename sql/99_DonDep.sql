/* Dọn dẹp khi xong: xóa hẳn database DemoChiMuc */
USE master;
GO
IF DB_ID('DemoChiMuc') IS NOT NULL
BEGIN
    ALTER DATABASE DemoChiMuc SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE DemoChiMuc;
END
GO
