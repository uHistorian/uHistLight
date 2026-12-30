-- uHistorian PostgreSQL prototype: what the PCInfo and Calc services need  (26DEC2026)
CREATE TABLE messagelog (
    messageid   int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    timestamp   timestamp(3) NOT NULL,
    messagelog  text NOT NULL,
    messagecode int DEFAULT 1,
    appname     varchar(50)
);
CREATE INDEX ix_messagelog_time ON messagelog (timestamp);

-- Same tags as BIN/Interface/PCInfo/Create_PCInfo_Tags.sql.
INSERT INTO tags (tagname, description, engunit, datasource, archiverate, deadband, instrumenttag) VALUES
    ('UH:UTIL:pctCPU.pv',          'Pourcentage d''utilisation du CPU',            'Pct', 3, 30, 1, 'PC_pctCPU'),
    ('UH:UTIL:pctRAM.pv',          'Pourcentage d''utilisation de la mémoire RAM', 'Pct', 3, 30, 1, 'PC_pctRAM'),
    ('UH:UTIL:DISKTotal.pv',       'Dimension totale du disque',                   'GO',  3, 30, 1, 'PC_totalDisk'),
    ('UH:UTIL:DISKUtilisation.pv', 'Utilisation du disque',                        'GO',  3, 30, 1, 'PC_usedDisk'),
    ('UH:DISKFree.pv',             'Disk free space',                              'GB',  3, 30, 1, 'PC_freeDisk');

-- Calculated tags (tagtype and datasource 2): the disk usage of PCInfo and the
-- two demonstration tags of the SQL Server base data.
INSERT INTO tags (tagname, description, engunit, tagtype, datasource, equation, archiverate, deadband) VALUES
    ('UH:UTIL:DISKPctUtilisation.pv', 'Pourcentage d''utilisation du disque', 'Pct', 2, 2,
     '#UH:UTIL:DISKUtilisation.pv# / #UH:UTIL:DISKTotal.pv# * 100', 300, 1),
    ('UH:SINUSOID:15sec.cv',  '15 Seconds Cycle Sinusoid',        '', 2, 2, 'CalcSinus(100)', 60, 5),
    ('UH:DEMO:WhiteNoise.cv', 'Valeurs aléatoires (White Noise)', '', 2, 2, 'WhiteNoise(40)', 60, 20);
