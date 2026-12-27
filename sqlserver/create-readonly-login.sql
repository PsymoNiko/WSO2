USE [master];
GO

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'$(READONLY_LOGIN)')
BEGIN
    DECLARE @CreateLogin NVARCHAR(400) =
        N'CREATE LOGIN [' + N'$(READONLY_LOGIN)' + N'] WITH PASSWORD=' +
        QUOTENAME(N'$(READONLY_PASSWORD)', N'''') +
        N', CHECK_POLICY=ON, CHECK_EXPIRATION=OFF;';
    EXEC (@CreateLogin);
END
ELSE
BEGIN
    DECLARE @AlterLogin NVARCHAR(400) =
        N'ALTER LOGIN [' + N'$(READONLY_LOGIN)' + N'] WITH PASSWORD=' +
        QUOTENAME(N'$(READONLY_PASSWORD)', N'''') +
        N', CHECK_POLICY=ON, CHECK_EXPIRATION=OFF;';
    EXEC (@AlterLogin);
END
GO

USE [CompanyDB];
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'$(READONLY_LOGIN)')
BEGIN
    DECLARE @CreateUser NVARCHAR(400) =
        N'CREATE USER [' + N'$(READONLY_LOGIN)' + N'] FOR LOGIN [' +
        N'$(READONLY_LOGIN)' + N'];';
    EXEC (@CreateUser);
END
GO

IF IS_ROLEMEMBER(N'db_datareader', N'$(READONLY_LOGIN)') = 0
BEGIN
    ALTER ROLE db_datareader ADD MEMBER [$(READONLY_LOGIN)];
END
GO
