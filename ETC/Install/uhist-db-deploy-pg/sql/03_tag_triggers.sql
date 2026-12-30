-- uHistorian PostgreSQL prototype: tag triggers  (26DEC2026)

---------------------------------------------------------------- archiving (updateTagSnapshot)
CREATE FUNCTION trg_tagsnapshot_archive() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    v_now     timestamp(3) := getdate();
    v_offset  interval;
BEGIN
    -- Same as DATEADD(hh, DATEDIFF(hh, GETDATE(), GETUTCDATE()), TimeStamp)
    v_offset := date_trunc('hour', clock_timestamp() AT TIME ZONE 'UTC')
              - date_trunc('hour', v_now);
    NEW.timestamputc := NEW.timestamp + v_offset;

    IF NEW.timestamp IS NULL THEN
        RETURN NEW;
    END IF;

    IF (NEW.deadband IS NOT NULL AND NEW.deadband <> 0
          AND (NEW.value > NEW.laststoredvalue + NEW.deadband
               OR NEW.value < NEW.laststoredvalue - NEW.deadband))
       OR v_now > NEW.nextarchive
    THEN
        -- Step change: first repeat the old value 5 s earlier.
        -- Skipped when there is no old value yet (first write of a tag).
        IF NEW.stepchange = 1 AND OLD.value IS NOT NULL THEN
            INSERT INTO tagdata (tagid, timestamp, timestamputc, value)
            VALUES (NEW.tagid, NEW.timestamp - interval '5 seconds',
                    NEW.timestamputc - interval '5 seconds', OLD.value);
        END IF;

        INSERT INTO tagdata (tagid, timestamp, timestamputc, value, signal)
        VALUES (NEW.tagid, NEW.timestamp, NEW.timestamputc, NEW.value, NEW.signal);

        NEW.nextarchive         := v_now + make_interval(secs => NEW.archiverate);
        NEW.laststoredvalue     := NEW.value;
        NEW.laststoredtimestamp := v_now;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER updatetagsnapshot BEFORE UPDATE ON tagsnapshot
    FOR EACH ROW EXECUTE FUNCTION trg_tagsnapshot_archive();

---------------------------------------------------------------- tags: before write
-- Percent deadband (updateTags) and traceability (trg_Tags_AppUser)
CREATE FUNCTION trg_tags_before() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.deadbandpctswitch = 1 AND NEW.deadbandpct > 0 AND NEW.deadbandpct <= 100 THEN
        NEW.deadband := round((NEW.deadbandpct * (NEW.span - NEW.zero) / 100)::numeric, 2);
    END IF;
    NEW.updatedby := left(coalesce(nullif(current_setting('uhist.app_user', true), ''), session_user), 50);
    NEW.updateddt := getdate();
    RETURN NEW;
END $$;

CREATE TRIGGER tags_before BEFORE INSERT OR UPDATE ON tags
    FOR EACH ROW EXECUTE FUNCTION trg_tags_before();

---------------------------------------------------------------- tags: after write
CREATE FUNCTION trg_tags_after() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN                                   -- insertTags
        IF (SELECT count(*) FROM tags) > (SELECT maxtag FROM configmain) THEN
            RAISE EXCEPTION 'You have reached the maximum number of Tags.';
        END IF;
        INSERT INTO taggrouptag (groupid, tagid) VALUES (1, NEW.tagid);
        INSERT INTO tagsnapshot (tagid) VALUES (NEW.tagid);
    END IF;
    -- updateTags: copy the archiving settings (deadband rounded to 2 decimals, as in SQL Server)
    UPDATE tagsnapshot
       SET archiverate = NEW.archiverate,
           deadband    = round(NEW.deadband::numeric, 2),
           stepchange  = NEW.stepchange
     WHERE tagid = NEW.tagid;
    RETURN NULL;
END $$;

CREATE TRIGGER tags_after AFTER INSERT OR UPDATE ON tags
    FOR EACH ROW EXECUTE FUNCTION trg_tags_after();

---------------------------------------------------------------- tags: delete (deleteTags)
CREATE FUNCTION trg_tags_delete() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    DELETE FROM taggrouptag WHERE tagid = OLD.tagid;
    DELETE FROM tagsnapshot WHERE tagid = OLD.tagid;
    RETURN NULL;
END $$;

CREATE TRIGGER deletetags AFTER DELETE ON tags
    FOR EACH ROW EXECUTE FUNCTION trg_tags_delete();

---------------------------------------------------------------- default group protection
CREATE FUNCTION trg_protect_default_group() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.groupid = 1 THEN
        RAISE EXCEPTION 'The default tag group (All Tags) cannot be deleted.';
    END IF;
    RETURN NULL;
END $$;

CREATE TRIGGER protectdefaulttaggroup AFTER DELETE ON taggroup
    FOR EACH ROW EXECUTE FUNCTION trg_protect_default_group();

-- A membership of group 1 may only disappear together with its tag.
CREATE FUNCTION trg_protect_default_member() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.groupid = 1
       AND EXISTS (SELECT 1 FROM tags WHERE tagid = OLD.tagid)
       AND NOT EXISTS (SELECT 1 FROM taggrouptag WHERE groupid = 1 AND tagid = OLD.tagid) THEN
        RAISE EXCEPTION 'Tags cannot be removed from the default tag group (All Tags).';
    END IF;
    RETURN NULL;
END $$;

CREATE TRIGGER protectdefaulttaggrouptag AFTER DELETE OR UPDATE ON taggrouptag
    FOR EACH ROW EXECUTE FUNCTION trg_protect_default_member();
