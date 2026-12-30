-- PostgreSQL prototype, run once  (27DEC2026)
-- The device of a topic is now its second section: move the sensors already registered
-- under the first one. Tags and their history are not changed.
BEGIN;
CREATE TEMP TABLE moved ON COMMIT DROP AS
SELECT s.sensorid, s.deviceid AS old_id, split_part(s.sensorname, '.', 2) AS name
  FROM devicesensor s JOIN device d ON d.deviceid = s.deviceid
 WHERE s.sensorname LIKE '%.%.%' AND lower(d.devicename) = lower(split_part(s.sensorname, '.', 1))
   AND lower(split_part(s.sensorname, '.', 2)) <> lower(d.devicename);
SELECT sc_getdevice(name, ('MQTT ' || name)::varchar, 'MQTT') FROM (SELECT DISTINCT name::varchar FROM moved) n;
UPDATE devicesensor s SET deviceid = d.deviceid
  FROM moved m, device d WHERE s.sensorid = m.sensorid AND lower(d.devicename) = lower(m.name);
DELETE FROM device d WHERE d.deviceid IN (SELECT old_id FROM moved)
   AND NOT EXISTS (SELECT 1 FROM devicesensor s WHERE s.deviceid = d.deviceid);
COMMIT;
SELECT d.devicename, s.sensorname FROM device d JOIN devicesensor s ON s.deviceid = d.deviceid ORDER BY 1, 2;
