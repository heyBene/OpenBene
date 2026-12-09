"""Turn recognised intents into timed motor pulses."""

from __future__ import annotations

import time
from typing import Optional

from .bridge import Transport
from .intents import Intent, RuleResolver
from .safety import SafetyGate, SafetyPolicy, wheel_speeds


class VoiceDriver:
    """Apply the safety envelope, then emit drive/stop commands."""

    def __init__(
        self,
        transport: Transport,
        resolver: Optional[RuleResolver] = None,
        policy: Optional[SafetyPolicy] = None,
        speed: float = 0.3,
        pulse_seconds: float = 0.8,
    ) -> None:
        self.transport = transport
        self.resolver = resolver or RuleResolver()
        self.gate = SafetyGate(policy)
        self.speed = self.gate.clamp_speed(speed)
        self.pulse_seconds = self.gate.clamp_pulse(pulse_seconds)
        self.history: list[Intent] = []

    def handle_text(self, text: str) -> Optional[Intent]:
        intent = self.resolver.resolve(text)
        if intent is None:
            return None
        if not self.gate.allow(intent.action):
            return None
        self.history.append(intent)
        self._apply(intent)
        return intent

    def stop(self) -> None:
        self.gate.allow("stop")
        self.transport.send({"cmd": "stop"})

    def _apply(self, intent: Intent) -> None:
        if intent.action == "stop":
            self.stop()
            return

        if intent.action == "slower":
            self.speed = self.gate.clamp_speed(self.speed * 0.7)
            return
        if intent.action == "faster":
            self.speed = self.gate.clamp_speed(self.speed * 1.3)
            return

        if intent.action in ("follow", "come"):
            # The phone side owns these modes; send a marker command and let
            # the app decide whether the feature exists.
            self.transport.send({"cmd": intent.action})
            return

        left, right = wheel_speeds(intent.action, self.speed)
        self.transport.send({"cmd": "drive", "val": [left, right]})
        self._schedule_stop(self.pulse_seconds)

    def _schedule_stop(self, seconds: float) -> None:
        # The CLI owns the loop; a production build should use a timer thread
        # or asyncio task. Tests call stop() explicitly.
        self._stop_due = time.monotonic() + seconds

    def tick(self) -> None:
        """Send a stop once the pulse or the watchdog expires."""

        due = getattr(self, "_stop_due", None)
        if due is not None and time.monotonic() >= due:
            self._stop_due = None
            self.stop()
            return
        if self.gate.watchdog_expired():
            self.stop()
