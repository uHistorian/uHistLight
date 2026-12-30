#!/usr/bin/env python3
#################################################################################
#
#   uHistorian MQTT device simulator
#
#   Publishes fake measurements (temperature, humidity, vbat, rssi, boot) the way
#   a real device does: <prefix>/<device-id>/<measurement>, plain number payload,
#   retain = false, QoS 0.
#
#   The password is read from the environment (MQTT_SIM_PASSWORD), never from the
#   command line.
#
#   Examples:
#     python3 mqtt_device_simulator.py --dry-run --count 2
#     MQTT_SIM_PASSWORD='...' python3 mqtt_device_simulator.py --host 127.0.0.1 \
#         --user sim --devices 3 --interval 5
#     ... --bad-rate 0.2        # 20 % of the messages are invalid on purpose
#     ... --port 8883 --cafile /etc/mosquitto/certs/ca.crt
#
##################################################################################

import argparse
import os
import random
import sys
import time

BAD_PAYLOADS = ["abc", "21,5", "nan", "inf", '{"temperature": 21.5}', "21.5 C", ""]


class SimDevice:
    def __init__(self, device_id, prefix):
        self.device_id = device_id
        self.base = prefix.rstrip('/') + '/' + device_id
        self.temperature = random.uniform(18, 24)
        self.humidity = random.uniform(40, 60)
        self.vbat = random.uniform(2.9, 3.2)
        self.boot = 0
        self.client = None

    def step(self):
        # random walk, kept inside a realistic range
        self.temperature = min(35, max(-10, self.temperature + random.uniform(-0.3, 0.3)))
        self.humidity = min(100, max(0, self.humidity + random.uniform(-1, 1)))
        self.vbat = max(2.4, self.vbat - random.uniform(0, 0.0005))
        self.boot += 1

    def messages(self):
        # (measurement, payload) as a real device would format them
        return [
            ("temperature", "%.2f" % self.temperature),
            ("humidity", "%.2f" % self.humidity),
            ("vbat", "%.2f" % self.vbat),
            ("rssi", "%d" % random.randint(-80, -40)),
            ("boot", "%d" % self.boot),
        ]


def make_client(device, args, password):
    from paho.mqtt import client as mqtt_client
    client = mqtt_client.Client(mqtt_client.CallbackAPIVersion.VERSION2, client_id=device.device_id)
    if args.user:
        client.username_pw_set(args.user, password)
    if args.cafile:
        client.tls_set(ca_certs=args.cafile)

    def on_connect(c, userdata, flags, reason_code, properties):
        print("[%s] %s" % (device.device_id, "connect failed: " + str(reason_code) if reason_code.is_failure else "connected"))
    client.on_connect = on_connect
    client.connect(args.host, args.port, 60)
    client.loop_start()
    return client


def main():
    p = argparse.ArgumentParser(description="uHistorian MQTT device simulator")
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=1883)
    p.add_argument("--user", default=None, help="broker user (password from MQTT_SIM_PASSWORD)")
    p.add_argument("--cafile", default=None, help="CA certificate for TLS (use with port 8883)")
    p.add_argument("--prefix", default="uhist", help="topic prefix (default: uhist)")
    p.add_argument("--devices", type=int, default=3, help="number of simulated devices")
    p.add_argument("--interval", type=float, default=5.0, help="seconds between cycles")
    p.add_argument("--count", type=int, default=0, help="number of cycles (0 = until Ctrl-C)")
    p.add_argument("--bad-rate", type=float, default=0.0,
                   help="probability (0-1) that a message carries an invalid payload")
    p.add_argument("--dry-run", action="store_true", help="print the messages, do not connect")
    args = p.parse_args()

    password = os.environ.get("MQTT_SIM_PASSWORD", "")
    if args.user and not args.dry_run and not password:
        print("Set MQTT_SIM_PASSWORD in the environment.")
        sys.exit(1)

    devices = [SimDevice("sim-%02d" % (i + 1), args.prefix) for i in range(args.devices)]
    if not args.dry_run:
        for d in devices:
            d.client = make_client(d, args, password)
        time.sleep(1)       # let the connections settle

    cycle = 0
    try:
        while args.count == 0 or cycle < args.count:
            cycle += 1
            for d in devices:
                d.step()
                for measurement, payload in d.messages():
                    if random.random() < args.bad_rate:
                        payload = random.choice(BAD_PAYLOADS)
                    topic = d.base + "/" + measurement
                    print("%s %r" % (topic, payload))
                    if not args.dry_run:
                        d.client.publish(topic, payload, qos=0, retain=False)
            time.sleep(args.interval if not args.dry_run else 0)
    except KeyboardInterrupt:
        pass
    finally:
        for d in devices:
            if d.client:
                d.client.loop_stop()
                d.client.disconnect()


if __name__ == "__main__":
    main()
