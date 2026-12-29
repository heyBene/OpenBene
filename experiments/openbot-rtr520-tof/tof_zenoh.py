"""Zenoh relay for tof_usb JSON lines. stdout of sub feeds tof_ros."""
import argparse
import json
import sys
import time
import zenoh


def config(endpoint, listen):
    cfg = zenoh.Config()
    cfg.insert_json5('mode', json.dumps('peer' if listen else 'client'))
    cfg.insert_json5('scouting/multicast/enabled', 'false')
    cfg.insert_json5(('listen' if listen else 'connect') + '/endpoints', json.dumps([endpoint]))
    return cfg


def validate(raw):
    frame = json.loads(raw)
    if not isinstance(frame, dict):
        raise ValueError('expected object')
    frame.setdefault('arrival', time.time())
    mm = frame['mm']
    if not (isinstance(mm, list) and len(mm) == 64 and
            all(type(x) is int and -1 <= x <= 65535 for x in mm)
            and isinstance(frame['arrival'], (float, int))
            and type(frame['frame']) is int and type(frame['device_ms']) is int):
        raise ValueError('invalid ToF frame')
    return frame


def main():
    p = argparse.ArgumentParser()
    p.add_argument('action', choices=['pub', 'sub'])
    p.add_argument('--endpoint', default='tcp/127.0.0.1:7447')
    p.add_argument('--listen', action='store_true')
    p.add_argument('--key', default='openbene/rtr520/tof/raw')
    args = p.parse_args()
    with zenoh.open(config(args.endpoint, args.listen)) as session:
        if args.action == 'pub':
            pub = session.declare_publisher(args.key)
            for line in sys.stdin:
                validate(line)
                pub.put(line.strip().encode())
        else:
            def receive(sample):
                try:
                    frame = validate(bytes(sample.payload))
                except (ValueError, TypeError, KeyError):
                    return
                print(json.dumps(frame), flush=True)
            sub = session.declare_subscriber(args.key, receive)
            try:
                while True:
                    time.sleep(1)
            finally:
                sub.undeclare()


if __name__ == '__main__':
    main()

