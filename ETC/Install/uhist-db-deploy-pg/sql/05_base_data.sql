-- uHistorian PostgreSQL prototype: base data  (26DEC2026)
INSERT INTO configmain (id, maxtag) VALUES (1, 250);
INSERT INTO taggroup (groupid, name) VALUES (1, 'All Tags');
SELECT setval(pg_get_serial_sequence('taggroup', 'groupid'), 1);
