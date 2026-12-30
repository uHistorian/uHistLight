-- uHistorian PostgreSQL prototype: WatchDog and Totalizer  (27DEC2026)
-- TextLib (texts of the WatchDog messages, rows of 07_base_data.sql) and
-- vwTagsSnapshot_TOT (view used by Totalizer.py).

CREATE TABLE textlib (
    id         int PRIMARY KEY,
    txten      varchar(1000),
    txtfr      varchar(1000),
    txtsp      varchar(1000),
    updatedby  varchar(50),
    updateddt  timestamp(3)
);

INSERT INTO textlib (id, txten, txtfr, txtsp, updatedby, updateddt) VALUES
(1000, 'UHistorian - Read failure of ',
       'UHistorian - Panne lecture de ',
       'UHistorian - Fallo de lectura de ', 'install', getdate()),
(1001, 'UHistorian - Failure to read Devices ***',
       'UHistorian - Panne lecture des dispositifs ***',
       'No leer los dispositivos ***', 'install', getdate()),
(1002, 'A total of ',
       'Un total de ',
       'Un total de ', 'install', getdate()),
(1003, ' devices have not been updated. See the list below.',
       ' dispositifs n''ont pas été mis à jour. Voir la liste ci-dessous.',
       ' dispositivos no han sido actualizados. Vea la lista a continuación.', 'install', getdate()),
(1004, 'UHistorian - Failure to read Tags ***',
       'UHistorian - Panne lecture de Tags ***',
       'No leer los Tags ***', 'install', getdate()),
(1005, ' tags have not been updated. See the list below.',
       ' tags n''ont pas été mis à jour. Voir la liste ci-dessous.',
       ' tags no han sido actualizados. Vea la lista a continuación.', 'install', getdate());

CREATE VIEW vwtagssnapshot_tot AS
SELECT t.tagid, t.tagname, t.description, t.totalizertype, t.totalsourcetagid,
       s.signal, s.value, s.timestamp, s.timestamputc, s.archiverate, s.nextarchive,
       s.lasttotaltimestamp, t.tagtype, t.totaltimeunit, t.scanstate, t.datasource
  FROM tags t
  JOIN tagsnapshot s ON s.tagid = t.tagid;

-- Totalizer.py resets through the view. Only the snapshot columns are writable.
CREATE FUNCTION trg_vwtagssnapshot_tot_update() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    c_writable CONSTANT text[] := ARRAY['signal','value','timestamp','timestamputc','lasttotaltimestamp'];
BEGIN
    IF (to_jsonb(NEW) - c_writable) IS DISTINCT FROM (to_jsonb(OLD) - c_writable) THEN
        RAISE EXCEPTION 'vwtagssnapshot_tot: only signal, value and timestamps can be updated';
    END IF;
    UPDATE tagsnapshot
       SET signal = NEW.signal, value = NEW.value,
           timestamp = NEW.timestamp, timestamputc = NEW.timestamputc,
           lasttotaltimestamp = NEW.lasttotaltimestamp
     WHERE tagid = OLD.tagid;
    RETURN NEW;
END $$;

CREATE TRIGGER vwtagssnapshot_tot_update INSTEAD OF UPDATE ON vwtagssnapshot_tot
    FOR EACH ROW EXECUTE FUNCTION trg_vwtagssnapshot_tot_update();
