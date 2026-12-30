-- uHistorian update for an existing database: trigger updateTagSnapshot (26DEC2026)
-- Run once, as a login allowed to alter triggers (sa). Not needed on a new installation.
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- Modified:	26DEC2026 - TagData.TimeStampUTC was the UTC time of the previous write;
--				        a new step-change tag refused its first value (NULL old value)
-- =============================================
CREATE OR ALTER TRIGGER [dbo].[updateTagSnapshot]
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
