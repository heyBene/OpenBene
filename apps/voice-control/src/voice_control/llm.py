"""Optional natural-language layer.

An LLM may only pick an action from the fixed vocabulary. It never emits
wheel speeds or durations directly; the safety layer decides those.
"""

from __future__ import annotations

import json
from typing import Optional, Protocol

from .intents import ACTIONS, Intent


class LLMClient(Protocol):
    def complete(self, prompt: str) -> str: ...


SYSTEM_PROMPT = (
    "You map a Chinese or English robot command to JSON.",
    "Allowed actions: " + ", ".join(ACTIONS) + ".",
    'Reply with {"action": "<one of the allowed actions>"} and nothing else.'
    "If the request is unrelated or unsafe, reply with {\"action\": \"stop\"}."
)


class LLMIntentResolver:
    def __init__(self, client: LLMClient) -> None:
        self.client = client

    def resolve(self, text: str) -> Optional[Intent]:
        raw = self.client.complete(SYSTEM_PROMPT + "\nUser: " + text)
        try:
            data = json.loads(raw)
        except json.JSONDecodeError:
            return None
        action = str(data.get("action", ""))
        if action not in ACTIONS:
            return None
        return Intent(action=action, text=text, source="llm")
