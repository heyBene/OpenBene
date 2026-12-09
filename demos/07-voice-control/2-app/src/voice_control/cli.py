"""Command-line entry point.

Examples:

    python -m voice_control.cli --text "前进"
    python -m voice_control.cli --interactive --dry-run
    python -m voice_control.cli --endpoint ws://192.168.1.23:8765
"""

from __future__ import annotations

import argparse
import sys
import time

from .bridge import DryRunTransport, WebSocketTransport
from .driver import VoiceDriver


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="OpenBene voice control")
    parser.add_argument("--endpoint", help="phone WebSocket, e.g. ws://192.168.1.23:8765")
    parser.add_argument("--dry-run", action="store_true", help="print commands only")
    parser.add_argument("--text", help="resolve and execute one transcript")
    parser.add_argument("--interactive", action="store_true", help="read transcripts from stdin")
    parser.add_argument("--speed", type=float, default=0.3, help="0.0-1.0, clamped by policy")
    parser.add_argument("--pulse", type=float, default=0.8, help="seconds per movement")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.endpoint and not args.dry_run:
        transport = WebSocketTransport(args.endpoint)
    else:
        transport = DryRunTransport()

    driver = VoiceDriver(
        transport, speed=args.speed, pulse_seconds=args.pulse
    )

    if args.text:
        intent = driver.handle_text(args.text)
        if intent is None:
            print("no matching command", file=sys.stderr)
            return 2
        if intent.action != "stop":
            driver.stop()
        return 0

    if not args.interactive:
        print("nothing to do; pass --text or --interactive", file=sys.stderr)
        return 1

    print("type a command (Ctrl+C to stop)")
    try:
        while True:
            try:
                text = input("> ").strip()
            except EOFError:
                break
            if text:
                if driver.handle_text(text) is None:
                    print("no matching command")
            driver.tick()
    except KeyboardInterrupt:
        pass
    finally:
        driver.stop()
        transport.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
