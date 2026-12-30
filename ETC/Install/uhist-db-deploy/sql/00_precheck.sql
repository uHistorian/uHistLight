:on error exit
SET NOCOUNT ON;
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) < 16
    THROW 50000, 'SQL Server 2022 or later is required.', 1;
IF DB_ID(N'UHIST') IS NOT NULL
    THROW 50001, 'Database UHIST already exists. This script only does new installations.', 1;
IF IS_SRVROLEMEMBER('sysadmin') <> 1
    THROW 50002, 'Run the deployment with a sysadmin account.', 1;
IF EXISTS (SELECT 1 FROM sys.server_principals
           WHERE name IN (N'uhdb_admin', N'uhdb_web', N'uhdb_rest', N'uhdb_service'))
    THROW 50003, 'A uhdb_ login already exists. This script only does new installations.', 1;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'SC_Database_Maintenance')
    THROW 50004, 'SQL Agent job SC_Database_Maintenance already exists. This script only does new installations.', 1;
GO
