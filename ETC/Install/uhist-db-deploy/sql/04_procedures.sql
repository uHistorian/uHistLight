-- uHistorian deployment: stored procedures
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 14-MARS-2019
-- Description:	<DINsert record into table TagGroupTag
-- =============================================
CREATE PROCEDURE [dbo].[CreateTagGroupTagRecord]
	-- Add the parameters for the stored procedure here
	@groupid int, 
	@tagid int
AS
BEGIN

	DECLARE @cnt int

	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    -- Insert statements for procedure here
	SELECT @cnt = count(recordid) from TagGroupTag where groupid = @groupid and tagid = @tagid 

	IF(@cnt = 0)
	BEGIN
		insert into taggrouptag (groupid, tagid, recordid) values(@groupid,@tagid,(select isnull(max(recordid),0)+1 from taggrouptag))
	END

END
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 22 APR 2019
-- Description:	Create new contact
-- =============================================
CREATE PROCEDURE [dbo].[sc_AddContact] 
AS
	SET NOCOUNT ON; 
	DECLARE @newvalues table( ContactID int )


	Insert into Contact(ContactName  )
	output inserted.ContactID into @newvalues
	values('Nouveau Contact')

	update Contact set ContactName = ContactName + ' ' + cast(ContactID as varchar(6)) where ContactID = (select max(ContactID) from @newvalues)

	select ContactID from @newvalues

RETURN
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 18 June 2019
-- Description:	Create new digital state
-- =============================================
CREATE PROCEDURE [dbo].[sc_AddDigitalState] 
	@digitalsetid int
AS

	SET NOCOUNT ON; 
	DECLARE @digitalstateid int
	 
	SELECT @digitalstateid = isnull(MAX(DigitalSetStateID), 0) + 1  FROM DigitalSetState WHERE DigitalSetID=@digitalsetid

	INSERT INTO DigitalSetState(DigitalSetID, DigitalSetStateID) VALUES (@digitalsetid, @digitalstateid)

	select @digitalstateid

RETURN
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 11 APR 2019
-- Description:	Create new condition for a Notification
-- =============================================
CREATE PROCEDURE [dbo].[sc_AddNotificationCondition] 
	@NotificationID int
AS
	SET NOCOUNT ON; 
	DECLARE @newvalues table( RecordID int )
	DECLARE @ConditionID int

	Select @ConditionID = isnull(max(ConditionID),0) + 1 from NotificationCondition where NotificationID = @NotificationID

	Insert into NotificationCondition(NotificationID, ConditionID, ConditionName  )
	output inserted.RecordID into @newvalues
	values(@NotificationID, @ConditionID, 'New Condition ' + cast(@ConditionID as varchar(6)))

	select RecordID from @newvalues

RETURN
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 11 APR 2019
-- Description:	Add a new contact to a Notification
-- =============================================
CREATE PROCEDURE [dbo].[sc_AddNotificationContact] 
	@NotificationID int,
	@ContactID int
AS
	SET NOCOUNT ON; 
	DECLARE @cnt int

	select @cnt = count(contactid) from NotificationContact where NotificationID = @NotificationID and ContactID = @ContactID

	if @cnt = 0 
	begin 
		insert into notificationcontact(notificationid, contactid) 
		values(@NotificationID,@ContactID)
	end                     

	select @cnt

RETURN
GO
-- =============================================
-- Author:      Patrice Brisson
-- Create date: 2 Mai 2019
-- Description: Create new sensor
-- Modified:    2026-12-09 - Device tables
--              2026-12-10 - SensorID unique for all the devices
-- =============================================
CREATE   PROCEDURE dbo.sc_AddSensor
    @deviceid int,
    @desc varchar(50)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @sensorid int;

    BEGIN TRANSACTION;

    -- SensorID is unique for all the devices
    SELECT @sensorid = ISNULL(MAX(SensorID), 0) + 1
    FROM dbo.DeviceSensor WITH (UPDLOCK, HOLDLOCK);

    INSERT INTO dbo.DeviceSensor (DeviceID, SensorID, SensorName, Description)
    VALUES (@deviceid, @sensorid,
            LEFT(CONCAT(@desc, ' (', @deviceid, ',', @sensorid, ')'), 50), @desc);

    COMMIT TRANSACTION;

    SELECT @sensorid;
END
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 24 September 2019
-- Description:	Create a new display for Dataview
-- =============================================
CREATE PROCEDURE [dbo].[sc_CreateDisplay] 
@strUserName varchar(50)
AS

	SET NOCOUNT ON;

	DECLARE @NewDisplayID int

	insert into DataView(Name, IsPublic, IsReadOnly, OwnerName, CreatedDT) values('Nouveau', 1, 0, @strUserName, GetDate())


	select @NewDisplayID = @@IDENTITY

	update DataView set	Name = Name + ' ' + cast(@@IDENTITY as varchar) where DataViewID = @NewDisplayID

	select @NewDisplayID
RETURN
GO
-- =============================================
-- Author:      Michel Daigle
-- Create date: 16 NOV 2019
-- Description: Insert a new device (replaces sc_getModule)
-- Modified:    2026-12-09 - Device tables, any manufacturer
-- Returns:     DeviceID of the new or existing device
-- =============================================
CREATE   PROCEDURE dbo.sc_getDevice
    @strDeviceName   varchar(50),
    @strDeviceDesc   varchar(50),
    @strDeviceType   varchar(30),
    @strIPAddress    varchar(15),
    @strManufacturer varchar(100) = NULL,
    @strMacAddress   varchar(17)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @intDeviceID int;

    BEGIN TRANSACTION;

    SELECT @intDeviceID = DeviceID
    FROM dbo.Device WITH (UPDLOCK, HOLDLOCK)
    WHERE DeviceName = @strDeviceName;

    IF @intDeviceID IS NULL
    BEGIN
        SELECT @intDeviceID = ISNULL(MAX(DeviceID), 0) + 1
        FROM dbo.Device WITH (UPDLOCK, HOLDLOCK);

        -- ApprovedBy / ApprovedDT stay NULL until a user approves the device
        INSERT INTO dbo.Device
            (DeviceID, Active, Description, DeviceName, DeviceType, DeviceManufacturer,
             IPAddress, MacAddress, LastAlive)
        VALUES
            (@intDeviceID, 1, @strDeviceDesc, @strDeviceName, @strDeviceType, @strManufacturer,
             @strIPAddress, @strMacAddress, GETDATE());
    END

    COMMIT TRANSACTION;

    RETURN @intDeviceID;
END
GO
/* ---------------------------------------------------------------------------
   3. Procedures that create tags: no SensorName anymore
--------------------------------------------------------------------------- */

-- =============================================
-- Author:      Michel Daigle
-- Create date: 16 NOV 2019
-- Description: Insert a new Sensor
-- Modified:    2026-12-09 - Device tables
--              2026-12-10 - Tag linked to the sensor by SensorID (Tags.SensorName dropped)
-- Returns:     1 = created, 0 = no matching entry in SensorType
-- =============================================
CREATE   PROCEDURE dbo.sc_insertNewSensor
    @deviceid int,
    @sensorid int,
    @sensorprefix varchar(30),
    @propsuffix varchar(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @valuename varchar(30);
    DECLARE @devicetype varchar(10);
    DECLARE @sensortype varchar(30);
    DECLARE @sensorname varchar(50);
    DECLARE @unit varchar(30);
    DECLARE @strTagName varchar(50);
    DECLARE @strTagPrefix varchar(5);
    DECLARE @propsuffixbuff varchar(20);
    DECLARE @devicedesc varchar(50);
    DECLARE @sensordesc varchar(50);

    SELECT @strTagPrefix = ClientTagPrefix FROM dbo.ConfigMain;
    SELECT @devicedesc = Description FROM dbo.Device WHERE DeviceID = @deviceid;

    -- the sensor catalog is searched with the first 5 characters of the prefix
    SET @devicetype = LEFT(@sensorprefix, 5);

    -- Yoctopuce special cases
    IF @devicetype IN ('RX420', 'RX010')
        SET @propsuffixbuff = 'genericSensor';
    ELSE IF @devicetype IN ('MXPWR', 'YMXCO', 'RELAY')
        SET @propsuffixbuff = 'relay';
    ELSE
        SET @propsuffixbuff = @propsuffix;

    SELECT @sensortype = SensorType,
           @valuename  = ValueName,
           @unit       = Unit
    FROM dbo.SensorType
    WHERE LEFT(DeviceType, 5) = @devicetype AND PropertySuffix = @propsuffixbuff;

    -- only the registered sensor types
    IF @sensortype IS NULL
    BEGIN
        PRINT('**** NO ENTRY IN SENSORTYPE');
        RETURN 0;
    END

    IF @devicetype IN ('RX420', 'RX010')
        SET @valuename = CONCAT('current', RIGHT(@propsuffix, 1));

    IF @devicetype IN ('MXPWR', 'YMXCO')
    BEGIN
        SET @valuename = CONCAT('status', RIGHT(@propsuffix, 1));
        -- relay number taken from the property, no longer from the SensorID
        SET @sensordesc = CONCAT(@devicedesc, '-relayStatus', RIGHT(@propsuffix, 1));
        SET @strTagName = CONCAT(@strTagPrefix, ':', @sensorprefix, ':relayStatus', RIGHT(@propsuffix, 1), '.pv');
    END
    ELSE
    BEGIN
        SET @sensordesc = CONCAT(@devicedesc, '-', @valuename);
        SET @strTagName = CONCAT(@strTagPrefix, ':', @sensorprefix, ':', @valuename, '.pv');
    END

    SET @sensorname = CONCAT(@sensorprefix, '.', @propsuffix);

    BEGIN TRANSACTION;

    INSERT INTO dbo.DeviceSensor
        (DeviceID, SensorID, SensorName, UnitOfMeasure, Description, SensorType)
    VALUES
        (@deviceid, @sensorid, @sensorname, LEFT(@unit, 20), @sensordesc, @sensortype);

    -- the tag may remain from a previously deleted sensor
    IF NOT EXISTS (SELECT 1 FROM dbo.Tags WHERE TagName = @strTagName)
        INSERT INTO dbo.Tags (TagName, Description, EngUnit, DataType, PushPull, SensorID, TagType)
        VALUES (@strTagName, 'CHANGE TAG DESCRIPTION', @unit, 'FLOAT32', 1, @sensorid, 1);

    COMMIT TRANSACTION;

    RETURN 1;
END
GO
-- =============================================
-- Author:      Michel Daigle
-- Create date: 16 NOV 2019
-- Description: get the sensor
-- Modified:    2026-12-09 - Device tables, removed the MXPWR (Yoctopuce) numbering
--              2026-12-10 - SensorID unique for all the devices
-- Returns:     SensorID, or -999 if the sensor could not be created
-- =============================================
CREATE   PROCEDURE dbo.sc_getSensor
    @intDeviceID int,
    @strSensorPrefix varchar(30),
    @strValuename varchar(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @strSensorName varchar(50) = LEFT(CONCAT(@strSensorPrefix, '.', @strValuename), 50);
    DECLARE @intSensorID int;
    DECLARE @intNewSensorID int;
    DECLARE @retVal int;

    SELECT @intSensorID = SensorID FROM dbo.DeviceSensor WHERE SensorName = @strSensorName;

    -- the sensor doesn't exist... create it
    IF @intSensorID IS NULL
    BEGIN
        BEGIN TRANSACTION;

        -- SensorID is unique for all the devices; the locks are kept until the insert
        SELECT @intNewSensorID = ISNULL(MAX(SensorID), 0) + 1
        FROM dbo.DeviceSensor WITH (UPDLOCK, HOLDLOCK);

        EXEC @retVal = dbo.sc_insertNewSensor @intDeviceID, @intNewSensorID, @strSensorPrefix, @strValuename;

        COMMIT TRANSACTION;

        SET @intSensorID = IIF(@retVal = 0, -999, @intNewSensorID);
    END

    RETURN @intSensorID;
END
GO
-- =============================================
-- Author:      Michel Daigle
-- Create date: 28 MAR 2020
-- Description: get the Maxi-IO sensor
-- Modified:    2026-12-09 - Device tables
--              2026-12-10 - SensorID unique for all the devices
--              2026-12-10 - Tag linked to the sensor by SensorID (Tags.SensorName dropped)
-- Note:        specific to the Yoctopuce Maxi-IO card
-- =============================================
CREATE   PROCEDURE dbo.sc_getSensorMaxiIO
    @deviceid int,
    @sensorprefix varchar(30)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @strTagPrefix varchar(5);
    DECLARE @cnt int = 1;
    DECLARE @strSensorName varchar(50);
    DECLARE @intNewSensorID int;
    DECLARE @devicedesc varchar(50);
    DECLARE @sensortype varchar(30);
    DECLARE @unit varchar(30);
    DECLARE @valuename varchar(30);
    DECLARE @strTagName varchar(50);

    SELECT @strTagPrefix = ClientTagPrefix FROM dbo.ConfigMain;
    SELECT @devicedesc = Description FROM dbo.Device WHERE DeviceID = @deviceid;
    SELECT @sensortype = SensorType, @unit = Unit, @valuename = ValueName
    FROM dbo.SensorType
    WHERE DeviceType = 'MAXIIO02';

    SET XACT_ABORT ON;
    BEGIN TRANSACTION;

    -- each Maxi IO card has 8 dry contacts
    WHILE @cnt <= 8
    BEGIN
        SET @strSensorName = CONCAT(@sensorprefix, '.digitalIO', @cnt);

        IF NOT EXISTS (SELECT 1 FROM dbo.DeviceSensor WHERE SensorName = @strSensorName)
        BEGIN
            -- SensorID is unique for all the devices
            SELECT @intNewSensorID = ISNULL(MAX(SensorID), 0) + 1
            FROM dbo.DeviceSensor WITH (UPDLOCK, HOLDLOCK);

            INSERT INTO dbo.DeviceSensor
                (DeviceID, SensorID, SensorName, UnitOfMeasure, Description, SensorType)
            VALUES
                (@deviceid, @intNewSensorID, @strSensorName, LEFT(@unit, 20),
                 LEFT(CONCAT(@devicedesc, '-', @valuename, @cnt), 50), @sensortype);

            SET @strTagName = CONCAT(@strTagPrefix, ':', @strSensorName, ':', @valuename, '.pv');

            -- the tag may remain from a previously deleted sensor
            IF NOT EXISTS (SELECT 1 FROM dbo.Tags WHERE TagName = @strTagName)
                INSERT INTO dbo.Tags (TagName, Description, EngUnit, DataType, PushPull, SensorID, TagType)
                VALUES (@strTagName, CONCAT('Contact #', @cnt, ' status'), @unit, 'FLOAT32', 0, @intNewSensorID, 1);
        END

        SET @cnt = @cnt + 1;
    END

    COMMIT TRANSACTION;

    RETURN 1;
END
GO
-- =============================================
-- Author:		Patrice Brisson
-- Create date: 31 Oct 2019
-- Description:	Return Tag Data as CSV
-- =============================================
CREATE PROCEDURE [dbo].[sc_GetTagsCSV] 
@dtFrom datetime,
@dtTo datetime,
@tagID1 int = null,
@tagID2 int = null,
@tagID3 int = null,
@tagID4 int = null,
@tagID5 int = null,
@tagID6 int = null,
@tagID7 int = null,
@tagID8 int = null

AS

	DECLARE @tagName nvarchar(MAX)
	DECLARE @strColumns nvarchar(MAX)
	DECLARE @strPvtColumns nvarchar(MAX)
	DECLARE @strPvtCriteria nvarchar(MAX)
	DECLARE @strSubCriteria nvarchar(MAX)
	DECLARE @digit int

	DECLARE @strSQL nvarchar(MAX)
	DECLARE @SQLString nvarchar(MAX)
	DECLARE @ParmDefinition nvarchar(500);  

	SET NOCOUNT ON;

	SET @tagName = 'TIMESTAMP'
	SET @strColumns = 'Timestamp '
	SET @strPvtColumns = ''
	SET @strPvtCriteria = ''
	SET @strSubCriteria = ''
	select @tagName = @tagName + ',' +  isnull(TagName, ''), 
			@strColumns = @strColumns + ' , ' + ' isnull(convert(varchar, round(tblpvt.tag'+ convert(varchar,TagID) +', ' + convert(varchar, DisplayDigits) + ')),'''') as ''' +  isnull(TagName, '') + ''''  ,
			@strPvtColumns = @strPvtColumns + ', ['+ convert(varchar,TagID) +'] as tag'+ convert(varchar,TagID),
			@strPvtCriteria = @strPvtCriteria + ', ['+ convert(varchar,TagID) +']',
			@strSubCriteria = @strSubCriteria + ','+ convert(varchar,TagID) +''
	from Tags where TagID in(@tagID1, @tagID2, @tagID3, @tagID4, @tagID5, @tagID6, @tagID7, @tagID8)

	select  @strPvtColumns = right(@strPvtColumns, len(@strPvtColumns)-1),  @strPvtCriteria = right(@strPvtCriteria, len(@strPvtCriteria)-1),  @strSubCriteria = right(@strSubCriteria, len(@strSubCriteria)-1)

	--select @strColumns, @tagName, @strPvtColumns, @strPvtCriteria, @strSubCriteria

	select @strSQL = 'select convert(varchar, tblpvt.TimeStamp, 120) ' + @strColumns  + ' 
						from
						(
	select timestamp, ' + @strPvtColumns + '
							from ( select timestamp, tagid, value from tagdata where TimeStamp between @dtFromIN and @dtToIN and tagid in (' + @strSubCriteria + ')) as tbl
							pivot( sum(value) 
							for tagid in ('+ @strPvtCriteria + ')
							) as pvt 
						) as tblpvt  order by timestamp'

	SET @ParmDefinition = N'@dtFromIN datetime, @dtToIN datetime, @sOUT varchar(MAX) OUTPUT';  

	EXECUTE sp_executesql @strSQL, @ParmDefinition, @dtFromIN = @dtFrom, @dtToIN = @dtTo, @sOUT=@strSQL OUTPUT; 


RETURN
GO
-- =============================================
-- Author:		Michel Daigle
-- Create date: 12 DEC 2019
-- Description:	Database daily backup
-- =============================================
CREATE PROCEDURE [dbo].[YY_DB_BACKUP]
AS
BEGIN
	DECLARE @BkFileName varchar(100)
	DECLARE @BkDesc varchar(100)

	--SELECT @BkFileName = (SELECT '/mnt/uHistBck/UHIST_' + convert(varchar(500),GetDate(),112) + '.bak') 
	SELECT @BkFileName = (SELECT '/UHist/DATA/SQLBackup/UHIST_' + convert(varchar(500),GetDate(),112) + '.bak') 
	SELECT @BkDesc = CONCAT('uHistorian-Full Backup for ',convert(varchar(500),GetDate(),112))
	
	BACKUP DATABASE [UHIST] TO  DISK = @BkFileName WITH NOFORMAT, INIT, NAME = @BkDesc, SKIP, NOREWIND, NOUNLOAD,  STATS = 10

END
GO
-- =============================================
-- Author:		M. Daigle
-- Create date: 08APR2020
-- Description:	Purge jobs history
-- =============================================
CREATE PROCEDURE [dbo].[YY_PURGE_HISTORY] 
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

DECLARE @PurgeDate DATE
SET @PurgeDate = (SELECT CONVERT(DATE, (GETDATE()-30), 101) )
EXEC msdb.dbo.sp_delete_backuphistory @PurgeDate;
EXEC msdb.dbo.sp_purge_jobhistory   @oldest_date = @PurgeDate;


END
GO
-- =============================================
-- Author:		M. Daigle
-- Create date: 08APR2020
-- Description:	Reorganize tables index
--
-- =============================================
CREATE PROCEDURE [dbo].[YY_REBUILT_INDEX]
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

DECLARE @Database NVARCHAR(255) = 'UHIST'
DECLARE @Table NVARCHAR(255)  
DECLARE @cmd NVARCHAR(1000)  

SET @cmd = 'DECLARE TableCursor CURSOR READ_ONLY FOR SELECT ''['' + table_catalog + ''].['' + table_schema + ''].['' +  
table_name + '']'' as tableName FROM [' + @Database + '].INFORMATION_SCHEMA.TABLES WHERE table_type = ''BASE TABLE'''   

-- create table cursor  
EXEC (@cmd)  
OPEN TableCursor   

FETCH NEXT FROM TableCursor INTO @Table   
WHILE @@FETCH_STATUS = 0   
BEGIN
    BEGIN TRY   
        SET @cmd = 'ALTER INDEX ALL ON ' + @Table + ' REBUILD' 
        PRINT @cmd -- uncomment if you want to see commands
        EXEC (@cmd) 
    END TRY
    BEGIN CATCH
        PRINT '---'
        PRINT @cmd
        PRINT ERROR_MESSAGE() 
        PRINT '---'
    END CATCH

    FETCH NEXT FROM TableCursor INTO @Table   
END   

CLOSE TableCursor   
DEALLOCATE TableCursor  

END
GO
-- =============================================
-- Author:		M. Daigle
-- Create date: 08APR2020
-- Description:	Reorganize tables index
--
-- =============================================
CREATE PROCEDURE [dbo].[YY_REORGANIZE_INDEX]
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

DECLARE @Database NVARCHAR(255) = 'UHIST'
DECLARE @Table NVARCHAR(255)  
DECLARE @cmd NVARCHAR(1000)  

SET @cmd = 'DECLARE TableCursor CURSOR READ_ONLY FOR SELECT ''['' + table_catalog + ''].['' + table_schema + ''].['' +  
table_name + '']'' as tableName FROM [' + @Database + '].INFORMATION_SCHEMA.TABLES WHERE table_type = ''BASE TABLE'''   

-- create table cursor  
EXEC (@cmd)  
OPEN TableCursor   

FETCH NEXT FROM TableCursor INTO @Table   
WHILE @@FETCH_STATUS = 0   
BEGIN
    BEGIN TRY   
        SET @cmd = 'ALTER INDEX ALL ON ' + @Table + ' REORGANIZE  WITH ( LOB_COMPACTION = ON )' 
        PRINT @cmd -- uncomment if you want to see commands
        EXEC (@cmd) 
    END TRY
    BEGIN CATCH
        PRINT '---'
        PRINT @cmd
        PRINT ERROR_MESSAGE() 
        PRINT '---'
    END CATCH

    FETCH NEXT FROM TableCursor INTO @Table   
END   

CLOSE TableCursor   
DEALLOCATE TableCursor  

END
GO
-- =============================================
-- Author:		Michel Daigle
-- Create date: 01APR2019
-- Description:	Update DB Statistics
-- =============================================
CREATE PROCEDURE [dbo].[YY_UPDATE_STATISTICS] 
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

DECLARE @Database NVARCHAR(255) = 'UHIST'
DECLARE @Table NVARCHAR(255)  
DECLARE @cmd NVARCHAR(1000)  

SET @cmd = 'DECLARE TableCursor CURSOR READ_ONLY FOR SELECT ''['' + table_catalog + ''].['' + table_schema + ''].['' +  
table_name + '']'' as tableName FROM [' + @Database + '].INFORMATION_SCHEMA.TABLES WHERE table_type = ''BASE TABLE'''   

-- create table cursor  
EXEC (@cmd)  
OPEN TableCursor   

FETCH NEXT FROM TableCursor INTO @Table   
WHILE @@FETCH_STATUS = 0   
BEGIN
    BEGIN TRY   
        SET @cmd = 'UPDATE STATISTICS ' + @Table + ' WITH FULLSCAN' 
        PRINT @cmd -- uncomment if you want to see commands
        EXEC (@cmd) 
    END TRY
    BEGIN CATCH
        PRINT '---'
        PRINT @cmd
        PRINT ERROR_MESSAGE() 
        PRINT '---'
    END CATCH

    FETCH NEXT FROM TableCursor INTO @Table   
END   

CLOSE TableCursor   
DEALLOCATE TableCursor  

END
GO
