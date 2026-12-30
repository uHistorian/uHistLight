-- uHistorian PostgreSQL prototype: writable snapshot view  (26DEC2026)
CREATE VIEW vwtagsnapshot_tags AS
SELECT s.tagid, t.tagguid, t.tagname, t.description, t.engunit, t.signalengunit,
       t.datatype, t.sensorid, t.equation, t.tagtype, t.signaltovalueeq, t.zero,
       t.span, t.typical, t.displaydigits, t.lowlowlimit, t.lowlimit, t.highlimit,
       t.highhighlimit, t.notes, t.archiverate, t.scanstate, t.status,
       s.signal, s.value, s.timestamp, s.timestamputc,
       t.totalizertype, t.totalsourcetagid, t.totaltimeunit, t.instrumenttag,
       t.descriptionshort, t.scanrate, t.datasource
FROM tagsnapshot s
LEFT JOIN tags t ON t.tagid = s.tagid;

-- The services write through the view. Only the snapshot columns are writable.
CREATE FUNCTION trg_vwtagsnapshot_update() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    c_writable CONSTANT text[] := ARRAY['signal','value','timestamp','timestamputc'];
BEGIN
    IF (to_jsonb(NEW) - c_writable) IS DISTINCT FROM (to_jsonb(OLD) - c_writable) THEN
        RAISE EXCEPTION 'vwtagsnapshot_tags: only signal, value and timestamps can be updated';
    END IF;
    UPDATE tagsnapshot
       SET signal = NEW.signal, value = NEW.value,
           timestamp = NEW.timestamp, timestamputc = NEW.timestamputc
     WHERE tagid = OLD.tagid;
    RETURN NEW;
END $$;

CREATE TRIGGER vwtagsnapshot_update INSTEAD OF UPDATE ON vwtagsnapshot_tags
    FOR EACH ROW EXECUTE FUNCTION trg_vwtagsnapshot_update();
