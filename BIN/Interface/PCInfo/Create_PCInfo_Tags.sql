-- =============================================================================
-- Tags of the PCInfo interface (run once per database)
--   M.Daigle  26DEC2026  Match the current schema (TagType, DigitalSetID, SensorID),
--                        PC_freeDisk instrument tag, tag names in the equation
--
-- One INSERT per tag: the triggers of dbo.Tags handle one row at a time.
-- TagType and DataSource: 2 = calculated, 3 = external (written by PCInfo.py).
-- =============================================================================
USE [UHIST]
GO
INSERT [dbo].[Tags] ([TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [TagType], [DataSource], [Equation], [SignalToValueEq], [Notes], [ArchiveRate], [DeadBand], [InstrumentTag])
VALUES (N'UH:UTIL:pctCPU.pv', N'Pourcentage d''utilisation du CPU', N'', N'Pct', N'', 3, 3, N'', N'', N'', 30, 1, N'PC_pctCPU');
INSERT [dbo].[Tags] ([TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [TagType], [DataSource], [Equation], [SignalToValueEq], [Notes], [ArchiveRate], [DeadBand], [InstrumentTag])
VALUES (N'UH:UTIL:DISKUtilisation.pv', N'Utilisation du disque', N'', N'GO', N'', 3, 3, N'', N'', N'', 30, 1, N'PC_usedDisk');
INSERT [dbo].[Tags] ([TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [TagType], [DataSource], [Equation], [SignalToValueEq], [Notes], [ArchiveRate], [DeadBand], [InstrumentTag])
VALUES (N'UH:UTIL:DISKTotal.pv', N'Dimension totale du disque', N'', N'GO', N'', 3, 3, N'', N'', N'', 30, 1, N'PC_totalDisk');
INSERT [dbo].[Tags] ([TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [TagType], [DataSource], [Equation], [SignalToValueEq], [Notes], [ArchiveRate], [DeadBand], [InstrumentTag])
VALUES (N'UH:UTIL:DISKPctUtilisation.pv', N'Pourcentage d''utilisation du disque', N'', N'Pct', N'', 2, 2, N'#UH:UTIL:DISKUtilisation.pv# / #UH:UTIL:DISKTotal.pv# * 100', N'', N'', 300, 1, N'');
INSERT [dbo].[Tags] ([TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [TagType], [DataSource], [Equation], [SignalToValueEq], [Notes], [ArchiveRate], [DeadBand], [InstrumentTag])
VALUES (N'UH:UTIL:pctRAM.pv', N'Pourcentage d''utilisation de la mémoire RAM', N'', N'Pct', N'', 3, 3, N'', N'', N'', 30, 1, N'PC_pctRAM');
INSERT [dbo].[Tags] ([TagName], [Description], [DescriptionShort], [EngUnit], [SignalEngUnit], [TagType], [DataSource], [Equation], [SignalToValueEq], [Notes], [ArchiveRate], [DeadBand], [InstrumentTag])
VALUES (N'UH:DISKFree.pv', N'Disk free space', N'', N'GB', N'', 3, 3, N'', N'', N'', 30, 1, N'PC_freeDisk');
GO
