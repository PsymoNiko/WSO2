IF DB_ID(N'CompanyDB') IS NULL
BEGIN
    CREATE DATABASE [CompanyDB];
END
GO

USE [CompanyDB];
GO

IF OBJECT_ID(N'dbo.Customers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Customers
    (
        CustomerId INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        FirstName NVARCHAR(100) NOT NULL,
        LastName NVARCHAR(100) NOT NULL,
        Email NVARCHAR(255) NOT NULL,
        CreatedAt DATETIME2 NOT NULL
            CONSTRAINT DF_Customers_CreatedAt DEFAULT (SYSDATETIME())
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Customers WHERE Email = N'john@example.com')
BEGIN
    INSERT dbo.Customers (FirstName, LastName, Email)
    VALUES (N'John', N'Doe', N'john@example.com');
END
GO
