-- uHistorian PostgreSQL prototype: archiving test  (26DEC2026)
-- Same scenario as compare_sqlserver.sql. Everything is rolled back at the end.
\set ON_ERROR_STOP on
BEGIN;
INSERT INTO tags (tagname, deadband, archiverate, stepchange) VALUES ('ZZ_DB',   1, 3600, 0);
INSERT INTO tags (tagname, deadband, archiverate, stepchange) VALUES ('ZZ_RATE', 0,    3, 0);
INSERT INTO tags (tagname, deadband, archiverate, stepchange) VALUES ('ZZ_STEP', 1, 3600, 0);

-- Written the same way as UHistLib and the services do it
CREATE FUNCTION pg_temp.w(p_name citext, p_value real) RETURNS void LANGUAGE sql AS $$
    UPDATE vwtagsnapshot_tags
       SET value = p_value, signal = p_value,
           timestamp = format(getdate(), 'yyyy-MM-dd HH:mm:ss')
     WHERE tagname = p_name
$$;

\o /dev/null
SELECT pg_temp.w('zz_db', 10);                 -- lower case on purpose: names ignore case
SELECT pg_temp.w('ZZ_DB', 10.5);
SELECT pg_temp.w('ZZ_DB', 11.5);
SELECT pg_temp.w('ZZ_DB', 10.6);
SELECT pg_temp.w('ZZ_DB', 8);
SELECT pg_temp.w('ZZ_RATE', 5);
SELECT pg_temp.w('ZZ_RATE', 6);
SELECT pg_sleep(4);
SELECT pg_temp.w('ZZ_RATE', 7);
SELECT pg_temp.w('ZZ_STEP', 100);              -- first value, then step change on
UPDATE tags SET stepchange = 1 WHERE tagname = 'ZZ_STEP';
SELECT pg_temp.w('ZZ_STEP', 105);
\o

\echo Stored values
SELECT t.tagname, string_agg(d.value::text, ', ' ORDER BY d.recid) AS stored
FROM tagdata d JOIN tags t USING (tagid) WHERE t.tagname LIKE 'ZZ%' GROUP BY t.tagname ORDER BY t.tagname;

\o /dev/null
DO $$
DECLARE
    v text;
BEGIN
    SELECT string_agg(t.tagname || '=' || d.value, ' ' ORDER BY t.tagname, d.recid) INTO v
    FROM tagdata d JOIN tags t USING (tagid) WHERE t.tagname LIKE 'ZZ%';
    ASSERT v = 'ZZ_DB=10 ZZ_DB=11.5 ZZ_DB=8 ZZ_RATE=5 ZZ_RATE=7 ZZ_STEP=100 ZZ_STEP=100 ZZ_STEP=105',
           'unexpected archive: ' || v;
    ASSERT (SELECT bool_and(timestamputc = timestamp
                    + (date_trunc('hour', clock_timestamp() AT TIME ZONE 'UTC')
                       - date_trunc('hour', localtimestamp)))
              FROM tagdata JOIN tags USING (tagid) WHERE tagname LIKE 'ZZ%'), 'wrong UTC time';
    ASSERT (SELECT count(*) = 3 FROM taggrouptag g JOIN tags t USING (tagid)
             WHERE g.groupid = 1 AND t.tagname LIKE 'ZZ%'), 'default group';

    BEGIN
        DELETE FROM taggrouptag WHERE groupid = 1;
        RAISE EXCEPTION 'NOT PROTECTED';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE 'Tags cannot be removed%', SQLERRM;
    END;
    BEGIN
        DELETE FROM taggroup WHERE groupid = 1;
        RAISE EXCEPTION 'NOT PROTECTED';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE 'The default tag group%', SQLERRM;
    END;
    BEGIN
        UPDATE vwtagsnapshot_tags SET description = 'x' WHERE tagname = 'ZZ_DB';
        RAISE EXCEPTION 'NOT PROTECTED';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE 'vwtagsnapshot_tags:%', SQLERRM;
    END;
    BEGIN
        INSERT INTO tags (tagname) VALUES ('zz_db');
        RAISE EXCEPTION 'duplicate name accepted';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        UPDATE configmain SET maxtag = (SELECT count(*) FROM tags);
        INSERT INTO tags (tagname) VALUES ('ZZ_TOOMANY');
        RAISE EXCEPTION 'NOT PROTECTED';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE 'You have reached the maximum%', SQLERRM;
    END;

    UPDATE tags SET span = 200, zero = 0, deadbandpct = 2.5, deadbandpctswitch = 1 WHERE tagname = 'ZZ_DB';
    ASSERT (SELECT deadband = 5 FROM vwtagsnapshot_tags v JOIN tagsnapshot s USING (tagid)
             WHERE v.tagname = 'ZZ_DB'), 'percent deadband';

    DELETE FROM tags WHERE tagname = 'ZZ_DB';
    ASSERT (SELECT count(*) FROM tagsnapshot) = (SELECT count(*) FROM tags), 'snapshot not removed';
    ASSERT (SELECT count(*) FROM taggrouptag) = (SELECT count(*) FROM tags), 'membership not removed';
END $$;
\o
\echo ALL CHECKS PASSED
ROLLBACK;
