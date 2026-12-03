"""Safety envelope around every motor command.

The voice layer can ask for a movement, but this module decides whether it
is allowed and how long it may last. A stop always wins.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Optional
import time


@dataclass
class SafetyPolicy:
    max_speed: float = 0.35
    max_pulse_seconds: float = 2.0
    min_gap_seconds: float = 0.30
    watchdog_seconds: float = 3.0


@dataclass
class SafetyState:
    last_command_at: Optional[float] = None
    last_stop_at: Optional[float] = None
    last_pulse_seconds: float = 0.0


class SafetyGate:
    """Clamp speeds, cap pulse length, and rate-limit repeated commands."""

    def __init__(self, policy: Optional[SafetyPolicy] = None, clock=time.monotonic) -> None:
        self.policy = policy or SafetyPolicy()
        self.state = SafetyState()
        self._clock = clock

    def clamp_speed(self, value: float) -> float:
        limit = abs(self.policy.max_speed)
        return max(-limit, min(limit, float(value)))

    def clamp_pulse(self, seconds: float) -> float:
        return max(0.0, min(self.policy.max_pulse_seconds, float(seconds)))

    def allow(self, action: str) -> bool:
        """Stop is never rate-limited; other actions respect the gap."""

        now = self._clock()
        if action == "stop":
            self.state.last_stop_at = now
            self.state.last_command_at = now
            return True
        if self.state.last_command_at is not None:
            gap = now - self.state.last_command_at
            if gap < self.policy.min_gap_seconds:
                return False
        self.state.last_command_at = now
        return True

    def watchdog_expired(self, now: Optional[float] = None) -> bool:
        now = self._clock() if now is None else now
        if self.state.last_command_at is None:
            return False
        return (now - self.state.last_command_at) > self.policy.watchdog_seconds


def wheel_speeds(action: str, speed: float) -> tuple[float, float]:
    """Turn an action into (left, right) in -1..1."""

    s = abs(float(speed))
    if action == "forward":
        return (s, s)
    if action == "backward":
        return (-s, -s)
    if action == "left":
        return (-s, s)
    if action == "right":
        return (s, -s)
    return (0.0, 0.0)
