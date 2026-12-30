-- =============================================================================
-- Existing databases whose PCInfo tags were created with the old values
--   M.Daigle  26DEC2026
-- Changes only rows that still hold the wrong value; safe to run twice.
-- =============================================================================
USE [UHIST]
GO
-- free disk space was fed with the RAM percentage
UPDATE dbo.Tags SET InstrumentTag = 'PC_freeDisk'
 WHERE TagName = 'UH:DISKFree.pv' AND InstrumentTag = 'PC_pctRAM';

-- disk usage equation naming tags that do not exist
UPDATE dbo.Tags SET Equation = '#UH:UTIL:DISKUtilisation.pv# / #UH:UTIL:DISKTotal.pv# * 100'
 WHERE TagName = 'UH:UTIL:DISKPctUtilisation.pv'
   AND Equation = '#UH:DISKUtilisation.pv# / #UH:DISKTotal.pv# * 100'
   AND NOT EXISTS (SELECT 1 FROM dbo.Tags
                    WHERE TagName IN ('UH:DISKUtilisation.pv', 'UH:DISKTotal.pv'));
GO
