:on error exit
USE [UHIST];
GO
CREATE ROLE [db_config];
GO
CREATE LOGIN [uhdb_admin] WITH PASSWORD = N'$(UHDB_ADMIN_PWD)', DEFAULT_DATABASE = [UHIST], CHECK_POLICY = ON;
GO
CREATE USER [uhdb_admin] FOR LOGIN [uhdb_admin] WITH DEFAULT_SCHEMA = [dbo];
GO
ALTER ROLE [db_config] ADD MEMBER [uhdb_admin];
ALTER ROLE [db_datareader] ADD MEMBER [uhdb_admin];
ALTER ROLE [db_datawriter] ADD MEMBER [uhdb_admin];
GO
CREATE LOGIN [uhdb_web] WITH PASSWORD = N'$(UHDB_WEB_PWD)', DEFAULT_DATABASE = [UHIST], CHECK_POLICY = ON;
GO
CREATE USER [uhdb_web] FOR LOGIN [uhdb_web] WITH DEFAULT_SCHEMA = [dbo];
GO
ALTER ROLE [db_datareader] ADD MEMBER [uhdb_web];
ALTER ROLE [db_datawriter] ADD MEMBER [uhdb_web];
GO
CREATE LOGIN [uhdb_rest] WITH PASSWORD = N'$(UHDB_REST_PWD)', DEFAULT_DATABASE = [UHIST], CHECK_POLICY = ON;
GO
CREATE USER [uhdb_rest] FOR LOGIN [uhdb_rest] WITH DEFAULT_SCHEMA = [dbo];
GO
ALTER ROLE [db_datareader] ADD MEMBER [uhdb_rest];
GO
CREATE LOGIN [uhdb_service] WITH PASSWORD = N'$(UHDB_SERVICE_PWD)', DEFAULT_DATABASE = [UHIST], CHECK_POLICY = ON;
GO
CREATE USER [uhdb_service] FOR LOGIN [uhdb_service] WITH DEFAULT_SCHEMA = [dbo];
GO
ALTER ROLE [db_datareader] ADD MEMBER [uhdb_service];
ALTER ROLE [db_datawriter] ADD MEMBER [uhdb_service];
GO
