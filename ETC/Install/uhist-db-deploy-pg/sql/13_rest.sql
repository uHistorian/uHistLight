-- uHistorian PostgreSQL prototype: REST API  (27DEC2026)
-- vwTagGroupTag_REST, as in ETC/Install/uhist-db-deploy/sql/03_schema.sql.
CREATE VIEW vwtaggrouptag_rest AS
SELECT g.tagid, g.groupid, s.value, s.timestamp, s.archiverate,
       t.engunit, t.displaydigits, t.tagname
  FROM taggrouptag g
  LEFT JOIN tags t ON t.tagid = g.tagid
  LEFT JOIN tagsnapshot s ON s.tagid = g.tagid;
