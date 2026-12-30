-- uHistorian deployment: triggers
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE   TRIGGER [dbo].[trg_ConfigEmail_AppUser]
ON [dbo].[ConfigEmail] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[ConfigEmail] t
    JOIN inserted i ON t.[ID] = i.[ID];
END
GO
ALTER TABLE [dbo].[ConfigEmail] ENABLE TRIGGER [trg_ConfigEmail_AppUser]
GO
CREATE   TRIGGER [dbo].[trg_ConfigMain_AppUser]
ON [dbo].[ConfigMain] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[ConfigMain] t
    JOIN inserted i ON t.[ID] = i.[ID];
END
GO
ALTER TABLE [dbo].[ConfigMain] ENABLE TRIGGER [trg_ConfigMain_AppUser]
GO
CREATE   TRIGGER [dbo].[trg_Contact_AppUser]
ON [dbo].[Contact] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[Contact] t
    JOIN inserted i ON t.[ContactID] = i.[ContactID];
END
GO
ALTER TABLE [dbo].[Contact] ENABLE TRIGGER [trg_Contact_AppUser]
GO
CREATE TRIGGER [dbo].[DeleteDataView] 
   ON  [dbo].[DataView]
   AFTER DELETE
AS 
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    DECLARE @DataViewID INT
    SELECT @DataViewID = DELETED.DataViewID FROM DELETED
	-- delete the corresponding Devices
	DELETE FROM DataViewTag WHERE DataViewID=@DataViewID

END
GO
ALTER TABLE [dbo].[DataView] ENABLE TRIGGER [DeleteDataView]
GO
CREATE   TRIGGER [dbo].[trg_DataView_AppUser]
ON [dbo].[DataView] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[DataView] t
    JOIN inserted i ON t.[DataViewID] = i.[DataViewID];
END
GO
ALTER TABLE [dbo].[DataView] ENABLE TRIGGER [trg_DataView_AppUser]
GO
CREATE   TRIGGER [dbo].[trg_DataViewTag_AppUser]
ON [dbo].[DataViewTag] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[DataViewTag] t
    JOIN inserted i ON t.[DataViewID] = i.[DataViewID] AND t.[TagID] = i.[TagID];
END
GO
ALTER TABLE [dbo].[DataViewTag] ENABLE TRIGGER [trg_DataViewTag_AppUser]
GO
-- =============================================
-- Description: Start / stop the scan of the device's tags when the device
--              is activated / deactivated (was updateActiveModule)
-- Modified:    2026-12-10 - tags found by SensorID
-- =============================================
CREATE   TRIGGER dbo.trg_Device_Active
ON dbo.Device
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(Active)
        UPDATE t
        SET ScanState = IIF(i.Active = 1, 1, 0)
        FROM dbo.Tags AS t
        JOIN dbo.DeviceSensor AS s ON s.SensorID = t.SensorID
        JOIN inserted AS i ON i.DeviceID = s.DeviceID
        JOIN deleted AS d ON d.DeviceID = i.DeviceID
        -- only when the value changes: saving the form must not restart a tag stopped by hand
        WHERE ISNULL(i.Active, 0) <> ISNULL(d.Active, 0);
END
GO
ALTER TABLE [dbo].[Device] ENABLE TRIGGER [trg_Device_Active]
GO
-- =============================================
-- Description: Traceability of the changes (was trg_Module_AppUser)
-- =============================================
CREATE   TRIGGER [dbo].[trg_Device_AppUser]
ON [dbo].[Device]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()), '');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM dbo.Device AS t
    JOIN inserted AS i ON t.DeviceID = i.DeviceID;
END
GO
ALTER TABLE [dbo].[Device] ENABLE TRIGGER [trg_Device_AppUser]
GO
-- =============================================
-- Description: Delete the sensors of the deleted devices (was DeleteModule)
-- =============================================
CREATE   TRIGGER dbo.trg_Device_Delete
ON dbo.Device
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DELETE s
    FROM dbo.DeviceSensor AS s
    JOIN deleted AS d ON d.DeviceID = s.DeviceID;
END
GO
ALTER TABLE [dbo].[Device] ENABLE TRIGGER [trg_Device_Delete]
GO
-- =============================================
-- Description: Maximum number of devices of the licence (was insertModule)
-- =============================================
CREATE   TRIGGER dbo.trg_Device_Insert
ON dbo.Device
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaxDevice int = (SELECT TOP (1) MaxModule FROM dbo.ConfigMain);

    IF @MaxDevice IS NOT NULL AND (SELECT COUNT(*) FROM dbo.Device) > @MaxDevice
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50010, 'You have reached the maximum of devices.', 1;
    END
END
GO
ALTER TABLE [dbo].[Device] ENABLE TRIGGER [trg_Device_Insert]
GO
-- =============================================
-- Description: Traceability of the changes (was trg_ModuleSensor_AppUser)
-- =============================================
CREATE   TRIGGER [dbo].[trg_DeviceSensor_AppUser]
ON [dbo].[DeviceSensor]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()), '');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM dbo.DeviceSensor AS t
    JOIN inserted AS i ON t.DeviceID = i.DeviceID AND t.SensorID = i.SensorID;
END
GO
ALTER TABLE [dbo].[DeviceSensor] ENABLE TRIGGER [trg_DeviceSensor_AppUser]
GO
-- =============================================
-- Description: Delete sensors: stop and unlink their tags first (was Trg_DeleteModuleSensor)
-- Modified:    2026-12-10 - INSTEAD OF: the foreign key of Tags.SensorID refuses the
--              delete while a tag still points to the sensor
-- =============================================
CREATE   TRIGGER dbo.trg_DeviceSensor_Delete
ON dbo.DeviceSensor
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    -- SensorID NULL with ScanState=0 marks a tag unlinked on purpose:
    -- the MQTT interface does not link it again
    UPDATE t
    SET ScanState = 0, SensorID = NULL
    FROM dbo.Tags AS t
    JOIN deleted AS d ON d.SensorID = t.SensorID;

    DELETE s
    FROM dbo.DeviceSensor AS s
    JOIN deleted AS d ON d.DeviceID = s.DeviceID AND d.SensorID = s.SensorID;
END
GO
ALTER TABLE [dbo].[DeviceSensor] ENABLE TRIGGER [trg_DeviceSensor_Delete]
GO
CREATE   TRIGGER [dbo].[trg_EventViewer_AppUser]
ON [dbo].[EventViewer] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[EventViewer] t
    JOIN inserted i ON t.[EventID] = i.[EventID];
END
GO
ALTER TABLE [dbo].[EventViewer] ENABLE TRIGGER [trg_EventViewer_AppUser]
GO
-- =============================================
-- Author:		Michel Daigle
-- Create date: 20AUG2021
-- Description:	Event
-- =============================================
CREATE TRIGGER [dbo].[updateEventViewer] 
   ON  [dbo].[EventViewer]
   AFTER INSERT,UPDATE
AS 
BEGIN

	DECLARE @duration int=0
	DECLARE @stime datetime
	DECLARE @etime datetime
	DECLARE @durationstr varchar(10)

	-- if the EndTime has been updated, compute the duration
	IF UPDATE(EndTime)
	BEGIN
		SELECT @stime=(SELECT StartTime FROM inserted)
		SELECT @etime=(SELECT EndTime FROM inserted)
		SELECT @duration=DATEDIFF(minute, @stime, @etime)
		SELECT @durationstr=ISNULL(CAST(@duration/60 AS VARCHAR(8)) + ':' + FORMAT(@duration % 60,'D2'),'0:00')
		UPDATE dbo.EventViewer 
		SET UpdatedBy=stuff(suser_sname(), 1, charindex('\', suser_sname()), ''), 
		UpdatedDT=GETDATE(),
		Duration=@duration,
		DurationStr=@durationstr
		WHERE EventID IN (SELECT EventID FROM inserted)	    
	END
	-- comment these lines which are covered in [trg_EventViewer_AppUser]
	--ELSE
	--BEGIN
	--	-- update the record tracebility
	--	UPDATE dbo.EventViewer 
	--	SET UpdatedBy=stuff(suser_sname(), 1, charindex('\', suser_sname()), ''), 
	--	UpdatedDT=GETDATE() 
	--	WHERE EventID IN (SELECT EventID FROM inserted)
	--END 

END
GO
ALTER TABLE [dbo].[EventViewer] ENABLE TRIGGER [updateEventViewer]
GO
CREATE TRIGGER [dbo].[DeleteNotification]
   ON  [dbo].[Notification]
   AFTER DELETE
AS 
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    DECLARE @NotificationID INT
    SELECT @NotificationID = DELETED.NotificationID FROM DELETED
	-- delete the corresponding Devices
	DELETE FROM NotificationCondition WHERE NotificationID=@NotificationID
	DELETE FROM NotificationContact WHERE NotificationID=@NotificationID

END
GO
ALTER TABLE [dbo].[Notification] ENABLE TRIGGER [DeleteNotification]
GO
CREATE   TRIGGER [dbo].[trg_Notification_AppUser]
ON [dbo].[Notification] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[Notification] t
    JOIN inserted i ON t.[NotificationID] = i.[NotificationID];
END
GO
ALTER TABLE [dbo].[Notification] ENABLE TRIGGER [trg_Notification_AppUser]
GO
CREATE   TRIGGER [dbo].[trg_NotificationCondition_AppUser]
ON [dbo].[NotificationCondition] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[NotificationCondition] t
    JOIN inserted i ON t.[NotificationID] = i.[NotificationID] AND t.[ConditionID] = i.[ConditionID];
END
GO
ALTER TABLE [dbo].[NotificationCondition] ENABLE TRIGGER [trg_NotificationCondition_AppUser]
GO
CREATE   TRIGGER [dbo].[trg_NotificationContact_AppUser]
ON [dbo].[NotificationContact] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[NotificationContact] t
    JOIN inserted i ON t.[NotificationID] = i.[NotificationID] AND t.[ContactID] = i.[ContactID];
END
GO
ALTER TABLE [dbo].[NotificationContact] ENABLE TRIGGER [trg_NotificationContact_AppUser]
GO
CREATE   TRIGGER [dbo].[trg_SensorType_AppUser]
ON [dbo].[SensorType] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[SensorType] t
    JOIN inserted i ON t.[SensorType] = i.[SensorType] AND t.[DeviceType] = i.[DeviceType];
END
GO
ALTER TABLE [dbo].[SensorType] ENABLE TRIGGER [trg_SensorType_AppUser]
GO
CREATE TRIGGER [dbo].[DeleteTagGroup]
   ON  [dbo].[TagGroup] 
   AFTER DELETE
AS 
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    DECLARE @groupid INT
    SELECT @groupid = DELETED.GroupID FROM DELETED
	-- delete the corresponding Devices
	DELETE FROM TagGroupTag WHERE GroupID=@groupid
	
END
GO
ALTER TABLE [dbo].[TagGroup] ENABLE TRIGGER [DeleteTagGroup]
GO
-- 1) The default group cannot be deleted
CREATE   TRIGGER dbo.protectDefaultTagGroup
ON dbo.TagGroup
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM deleted WHERE GroupID = 1)
        THROW 50020, 'The default tag group (All Tags) cannot be deleted.', 1;
END
GO
ALTER TABLE [dbo].[TagGroup] ENABLE TRIGGER [protectDefaultTagGroup]
GO
-- 2) No tag can be removed (or moved) out of the default group
CREATE   TRIGGER dbo.protectDefaultTagGroupTag
ON dbo.TagGroupTag
AFTER DELETE, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Cleanup done while the tag itself is being deleted is allowed
    IF TRIGGER_NESTLEVEL(OBJECT_ID(N'dbo.deleteTags')) > 0
        RETURN;

    -- Reject if an existing tag is no longer a member of group 1
    IF EXISTS (SELECT 1
               FROM deleted AS d
               INNER JOIN dbo.Tags AS t ON t.TagID = d.TagID
               WHERE d.GroupID = 1
                 AND NOT EXISTS (SELECT 1
                                 FROM dbo.TagGroupTag AS g
                                 WHERE g.GroupID = 1
                                   AND g.TagID = d.TagID))
        THROW 50021, 'Tags cannot be removed from the default tag group (All Tags).', 1;
END
GO
ALTER TABLE [dbo].[TagGroupTag] ENABLE TRIGGER [protectDefaultTagGroupTag]
GO
CREATE TRIGGER [dbo].[deleteTags]
   ON  [dbo].[Tags]
   AFTER DELETE
AS 
BEGIN

	SET NOCOUNT ON;
	DECLARE @tagid int
	SELECT @tagid = (SELECT TagID FROM deleted)
	DELETE FROM TagGroupTag WHERE TagID = @tagid
	DELETE FROM TagSnapshot WHERE TagID = @tagid
END
GO
ALTER TABLE [dbo].[Tags] ENABLE TRIGGER [deleteTags]
GO
CREATE TRIGGER [dbo].[insertTags]
   ON  [dbo].[Tags] 
   AFTER INSERT 
AS 
BEGIN
	SET NOCOUNT ON;
	DECLARE @tagid int
	DECLARE @MaxTag int
	DECLARE @TagCount int
	DECLARE @ArchRate int
	DECLARE @Deadband real

	SELECT @MaxTag=MaxTag FROM ConfigMain
	SELECT @TagCount=Count(TagID) FROM Tags
	SELECT @ArchRate=ArchiveRate FROM Tags 
	SELECT @Deadband=DeadBand FROM Tags 

	IF @TagCount > @MaxTag 
	BEGIN
		ROLLBACK TRANSACTION
		RAISERROR ('You have reached the maximum number of Tags.', 16, 1)
	END
	ELSE
	BEGIN
		SELECT @tagid = (SELECT TagID FROM inserted)
		INSERT INTO TagGroupTag (GroupID,TagID) VALUES (1, @tagid)
		INSERT INTO TagSnapshot (TagID,ArchiveRate,DeadBand) VALUES (@tagid,@ArchRate,@Deadband)
	END

END
GO
ALTER TABLE [dbo].[Tags] ENABLE TRIGGER [insertTags]
GO
CREATE TRIGGER [dbo].[trg_Tags_AppUser]
ON [dbo].[Tags] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop

    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[Tags] t
    JOIN inserted i ON t.[TagID] = i.[TagID];
END
GO
ALTER TABLE [dbo].[Tags] ENABLE TRIGGER [trg_Tags_AppUser]
GO
CREATE TRIGGER [dbo].[updateTags]
ON [dbo].[Tags] 
AFTER UPDATE,INSERT 
AS 
BEGIN
	-- declare variables
	DECLARE @archrate int
	DECLARE @deadband numeric(10,2)
	DECLARE @stepchange	bit
	DECLARE @pctdeadband real
	DECLARE @bitpctdb bit
	DECLARE @span real
	DECLARE @zero real

	-- SELECT @archrate=ArchiveRate FROM Tags WHERE TagID IN (SELECT TagID FROM inserted)
	SELECT @archrate=ArchiveRate FROM inserted
	SELECT @deadband=Deadband FROM inserted
	SELECT @stepchange=StepChange FROM inserted
	SELECT @pctdeadband=DeadBandPct FROM inserted
	SELECT @bitpctdb = DeadbandPctSwitch FROM inserted
	SELECT @span = Span FROM inserted
	SELECT @zero = Zero FROM inserted

	-- recompute the deadband if this is a pourcentage
	IF @bitpctdb = 1 AND (@pctdeadband > 0 AND @pctdeadband <= 100)
	BEGIN 
		SELECT @deadband = CONVERT(NUMERIC(10,2),(@pctdeadband * (@span - @zero) /100))
		UPDATE dbo.Tags SET DeadBand=@deadband WHERE TagID IN (SELECT TagID FROM inserted) 
	END 

	-- comment these lines which are covered in trg_Tags_AppUser
	-- on update, update UpdatedBy and UpdatedDT
	--IF stuff(suser_sname(), 1, charindex('\', suser_sname()), '') <> 'sa'
	--BEGIN
	--	UPDATE dbo.Tags SET UpdatedBy=stuff(suser_sname(), 1, charindex('\', suser_sname()), ''), UpdatedDT=GETDATE()
	--		WHERE TagID IN (SELECT TagID FROM inserted)
	--END
	
	-- update tag's archiving parameters
	UPDATE dbo.TagSnapshot SET ArchiveRate=@archrate, DeadBand=@deadband, StepChange=@stepchange WHERE TagID IN (SELECT TagID FROM inserted)

END
GO
ALTER TABLE [dbo].[Tags] ENABLE TRIGGER [updateTags]
GO
-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- Modified:	26DEC2026 - TagData.TimeStampUTC was the UTC time of the previous write;
--				        a new step-change tag refused its first value (NULL old value)
-- =============================================
CREATE TRIGGER [dbo].[updateTagSnapshot]
   ON  [dbo].[TagSnapshot]  
   AFTER UPDATE 
AS 
BEGIN
	-- declare variables
	DECLARE @timeDiff int 
	DECLARE @archrate int
	DECLARE @nextarch Datetime
	DECLARE @timestamp Datetime
	DECLARE @tstampUTC Datetime
	DECLARE @lastvalue real
	DECLARE @newvalue real
	DECLARE @oldvalue real
	DECLARE @deadband real
	DECLARE @highlimit real
	DECLARE @lowlimit real
	DECLARE @step bit
	DECLARE @tagid int
	DECLARE @tstampminus datetime
	DECLARE @tstampUTCminus datetime

	-- compute the UTC time
	SELECT @timestamp = TimeStamp FROM inserted
	SELECT @timeDiff = DATEDIFF(hh, GETDATE(), GETUTCDATE())
	SELECT @tstampUTC = DATEADD(hh, @timeDiff,@timestamp)
	UPDATE dbo.TagSnapshot SET TimeStampUTC=@tstampUTC WHERE TagID IN (SELECT TagID FROM inserted)

	-- get the archive rate and the next archive 
	SELECT @archrate=ArchiveRate FROM inserted
	SELECT @nextarch=NextArchive FROM inserted
	SELECT @lastvalue = LastStoredValue FROM inserted
	SELECT @newvalue = Value from inserted
	SELECT @oldvalue = Value from deleted
	SELECT @deadband = DeadBand from inserted
	SELECT @highlimit = @lastvalue+@deadband
	SELECT @lowlimit = @lastvalue-@deadband
	SELECT @step = StepChange from inserted
	SELECT @tagid = TagID from inserted
	SELECT @tstampminus = DATEADD(ss,-5,@timestamp)
	SELECT @tstampUTCminus = DATEADD(ss,-5,@tstampUTC)

	IF @TimeStamp IS NOT NULL 
	BEGIN 
		-- if the new value is outside the deadband, store it OR the next archive reset is due
		IF (@deadband IS NOT NULL AND @deadband <> 0  AND (@newvalue > @highlimit OR @newvalue < @lowlimit)) OR GETDATE() > @NextArch 
		BEGIN
			-- if step change, pre insert the old value
			-- (skipped on the first write of a tag: there is no old value yet)
			IF @step=1 AND @oldvalue IS NOT NULL
			BEGIN
				INSERT INTO TagData (TagID,TimeStamp,TimeStampUTC,Value) VALUES(@tagid,@tstampminus,@tstampUTCminus,@oldvalue)
			END
			-- insert the tag value in TagData
			INSERT INTO TagData (TagID,TimeStamp,TimeStampUTC,Value,Signal) -- TimeStampUTC is computed here: "inserted" still holds the previous one
				SELECT TagID,TimeStamp,DATEADD(hh,@timeDiff,TimeStamp),Value,Signal FROM inserted
			-- Update NextArchive and LastStoredValue
			UPDATE dbo.TagSnapshot SET NextArchive = DATEADD(s,@archrate,GETDATE()), LastStoredValue=@newvalue, LastStoredTimeStamp=GETDATE() 
				WHERE TagID IN (SELECT TagID FROM inserted)
		END
	END 
END
GO
ALTER TABLE [dbo].[TagSnapshot] ENABLE TRIGGER [updateTagSnapshot]
GO
CREATE   TRIGGER [dbo].[trg_TextLib_AppUser]
ON [dbo].[TextLib] AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- already running higher in the stack: stop the loop
    DECLARE @u nvarchar(256) = CONVERT(nvarchar(256), SESSION_CONTEXT(N'app_user'));
    IF @u IS NULL   -- the command is not launched from Django web site
        SET @u = STUFF(ORIGINAL_LOGIN(), 1, CHARINDEX('\', ORIGINAL_LOGIN()),'');
    UPDATE t SET UpdatedBy = LEFT(@u, 50), UpdatedDT = SYSDATETIME()
    FROM [dbo].[TextLib] t
    JOIN inserted i ON t.[ID] = i.[ID];
END
GO
ALTER TABLE [dbo].[TextLib] ENABLE TRIGGER [trg_TextLib_AppUser]
GO
