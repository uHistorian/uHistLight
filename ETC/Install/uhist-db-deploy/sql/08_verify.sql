-- uHistorian deployment: verification
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
SET NOCOUNT ON;
SELECT type_desc, COUNT(*) AS nbr FROM sys.objects
WHERE type IN ('U','V','P','TR') AND is_ms_shipped = 0 GROUP BY type_desc;
SELECT u.name AS user_name, r.name AS role_name
FROM sys.database_role_members m
JOIN sys.database_principals u ON u.principal_id = m.member_principal_id
JOIN sys.database_principals r ON r.principal_id = m.role_principal_id
WHERE u.name LIKE 'uhdb[_]%' ORDER BY 1, 2;
DECLARE @err int = 0;
IF (SELECT COUNT(*) FROM sys.objects WHERE type = 'U' AND is_ms_shipped = 0) <> 44 SET @err += 1;
IF (SELECT COUNT(*) FROM sys.objects WHERE type = 'V' AND is_ms_shipped = 0) <> 7 SET @err += 1;
IF (SELECT COUNT(*) FROM sys.objects WHERE type = 'P' AND is_ms_shipped = 0) <> 17 SET @err += 1;
IF (SELECT COUNT(*) FROM sys.objects WHERE type = 'TR' AND is_ms_shipped = 0) <> 28 SET @err += 1;
-- Row counts: rows inserted by 07_base_data.sql (TagSnapshot and TagGroupTag are filled by trigger insertTags)
IF (SELECT COUNT(*) FROM dbo.[ConfigEmail]) <> 1 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[ConfigMain]) <> 1 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[ContactSMSProvider]) <> 2 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[DataSource]) <> 6 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[DataType]) <> 3 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[DeviceType]) <> 4 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[DigitalSet]) <> 3 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[DigitalSetState]) <> 8 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[EventStatus]) <> 5 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[EventType]) <> 3 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[MessageProgram]) <> 7 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[MessageType]) <> 3 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[NotificationPriority]) <> 3 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[ParameterType]) <> 8 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[SensorType]) <> 29 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[TagGroup]) <> 1 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[TagPythonMathFunction]) <> 8 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[Tags]) <> 2 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.[TextLib]) <> 6 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.TagSnapshot) <> 2 SET @err += 1;
IF (SELECT COUNT(*) FROM dbo.TagGroupTag WHERE GroupID = 1) <> 2 SET @err += 1;
IF @err > 0 THROW 50010, 'Verification FAILED.', 1;
PRINT 'Verification OK.';
GO
