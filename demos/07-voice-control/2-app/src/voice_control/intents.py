"""Fixed command vocabulary for the MVP voice layer.

The resolver only maps text to one of a small set of actions. Anything
outside the vocabulary is rejected, so the safety layer never sees an
unknown action.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Iterable, Optional


ACTIONS = (
    "stop",
    "forward",
    "backward",
    "left",
    "right",
    "come",
    "follow",
    "slower",
    "faster",
)


@dataclass(frozen=True)
class Intent:
    """A recognised command."""

    action: str
    text: str
    source: str = "rule"

    def __post_init__(self) -> None:
        if self.action not in ACTIONS:
            raise ValueError(f"unknown action: {self.action}")


# Phrases are matched after removing spaces and punctuation. The longest
# matching phrase wins, which keeps "stop now" from being read as "now".
PHRASES: dict[str, tuple[str, ...]] = {
    "stop": ("停车", "停下", "停", "别动", "急停", "stop", "emergency stop", "halt"),
    "forward": ("前进", "往前", "向前", "前", "forward", "go forward", "go"),
    "backward": ("后退", "往后", "向后", "back", "backward", "reverse"),
    "left": ("左转", "向左", "往左", "左边", "left", "turn left"),
    "right": ("右转", "向右", "往右", "右边", "right", "turn right"),
    "come": ("过来", "过来吧", "到这里", "come", "come here"),
    "follow": ("跟着我", "跟着", "跟随", "follow me", "follow"),
    "slower": ("慢一点", "慢点", "减速", "slower", "slow down"),
    "faster": ("快一点", "快点", "加速", "faster", "speed up"),
}

_STRIP = " \t\r\n，。！？、,.!?;；:：\"\'"


def normalise(text: str) -> str:
    """Lowercase and drop spacing/punctuation."""

    out = []
    for ch in text.strip().lower():
        if ch in _STRIP:
            continue
        out.append(ch)
    return "".join(out)


class RuleResolver:
    """Map a transcript to a fixed action using a phrase table."""

    def __init__(self, phrases: Optional[dict[str, Iterable[str]]] = None) -> None:
        table = phrases or PHRASES
        self._pairs = []
        for action, words in table.items():
            for word in words:
                key = normalise(word)
                if key:
                    self._pairs.append((key, action))
        self._pairs.sort(key=lambda item: len(item[0]), reverse=True)

    def resolve(self, text: str) -> Optional[Intent]:
        clean = normalise(text)
        if not clean:
            return None
        for phrase, action in self._pairs:
            if phrase in clean:
                return Intent(action=action, text=text.strip())
        return None
