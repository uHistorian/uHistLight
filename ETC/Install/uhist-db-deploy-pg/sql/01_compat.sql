-- uHistorian PostgreSQL prototype: compatibility helpers  (26DEC2026)
-- They let the existing "FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss')" statements run unchanged.
CREATE EXTENSION IF NOT EXISTS citext;     -- case-insensitive names, as SQL_Latin1_General_CP1_CI_AS

CREATE FUNCTION getdate() RETURNS timestamp(3)
LANGUAGE sql VOLATILE AS 'SELECT clock_timestamp()::timestamp(3)';   -- not now(): now() is frozen per transaction

CREATE FUNCTION format(p_value timestamp, p_pattern text) RETURNS timestamp
LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    IF p_pattern <> 'yyyy-MM-dd HH:mm:ss' THEN
        RAISE EXCEPTION 'format(): unsupported pattern %', p_pattern;
    END IF;
    RETURN date_trunc('second', p_value);
END $$;
