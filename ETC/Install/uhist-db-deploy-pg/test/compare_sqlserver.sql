-- Same scenario on SQL Server, to compare with test_archiving.sql  (26DEC2026)
-- Creates three ZZ_ tags inside a transaction and rolls everything back.
-- It holds locks on the tag tables for a few seconds: use a test VM.
SET NOCOUNT ON;
GO
BEGIN TRANSACTION;
INSERT INTO Tags (TagName, DeadBand, ArchiveRate, StepChange) VALUES ('ZZ_DB',   1, 3600, 0);
INSERT INTO Tags (TagName, DeadBand, ArchiveRate, StepChange) VALUES ('ZZ_RATE', 0,    3, 0);
INSERT INTO Tags (TagName, DeadBand, ArchiveRate, StepChange) VALUES ('ZZ_STEP', 1, 3600, 0);
GO
CREATE PROCEDURE #w @name varchar(50), @value real AS
    UPDATE vwTagSnapShot_Tags
       SET Value = @value, Signal = @value, TimeStamp = FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss')
     WHERE TagName = @name;
GO
EXEC #w 'zz_db', 10;   EXEC #w 'ZZ_DB', 10.5;  EXEC #w 'ZZ_DB', 11.5;  EXEC #w 'ZZ_DB', 10.6;  EXEC #w 'ZZ_DB', 8;
EXEC #w 'ZZ_RATE', 5;  EXEC #w 'ZZ_RATE', 6;   WAITFOR DELAY '00:00:04'; EXEC #w 'ZZ_RATE', 7;
EXEC #w 'ZZ_STEP', 100;
UPDATE Tags SET StepChange = 1 WHERE TagName = 'ZZ_STEP';
EXEC #w 'ZZ_STEP', 105;
GO
PRINT 'Stored values';
SELECT CAST(t.TagName AS varchar(10)) AS TagName, d.Value,
       DATEDIFF(second, d.[TimeStamp], d.TimeStampUTC) / 3600.0 AS UtcOffsetHours
FROM TagData d JOIN Tags t ON t.TagID = d.TagID
WHERE t.TagName LIKE 'ZZ[_]%'
ORDER BY t.TagName, d.[TimeStamp], d.Value;
GO
ROLLBACK TRANSACTION;
GO
-- Second check: a NEW step-change tag (no value yet) receives its first value.
PRINT 'First write of a new step-change tag';
BEGIN TRANSACTION;
INSERT INTO Tags (TagName, DeadBand, ArchiveRate, StepChange) VALUES ('ZZ_NEWSTEP', 1, 3600, 1);
WAITFOR DELAY '00:00:02';
UPDATE vwTagSnapShot_Tags SET Value = 1, [TimeStamp] = GETDATE() WHERE TagName = 'ZZ_NEWSTEP';
SELECT s.StepChange, s.Value, (SELECT COUNT(*) FROM TagData d WHERE d.TagID = s.TagID) AS Archived FROM TagSnapshot s JOIN Tags t ON t.TagID = s.TagID WHERE t.TagName = 'ZZ_NEWSTEP';
GO
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
GO
