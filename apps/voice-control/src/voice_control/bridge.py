"""Transports that carry commands to the phone app."""

from __future__ import annotations

import json
from typing import Any, Protocol


class Transport(Protocol):
    def send(self, message: dict[str, Any]) -> bool: ...

    def close(self) -> None: ...


class DryRunTransport:
    """Print commands instead of sending them. Used by tests and demos."""

    def __init__(self, echo=print) -> None:
        self.sent: list[dict[str, Any]] = []
        self._echo = echo

    def send(self, message: dict[str, Any]) -> bool:
        self.sent.append(message)
        self._echo("dry-run: " + json.dumps(message, ensure_ascii=False))
        return True

    def close(self) -> None:
        return None


class WebSocketTransport:
    """Client for the phone app's WebSocket server (default port 8765)."""

    def __init__(self, endpoint: str) -> None:
        self.endpoint = endpoint
        self._ws: Any = None

    async def connect(self) -> None:
        try:
            import websockets  # type: ignore
        except ImportError as exc:  # pragma: no cover - depends on env
            raise RuntimeError(
                "websockets is not installed; run: pip install websockets"
            ) from exc
        self._ws = await websockets.connect(self.endpoint)

    def send(self, message: dict[str, Any]) -> bool:
        if self._ws is None:
            raise RuntimeError("WebSocketTransport.connect() was not called")
        # The caller drives the event loop; this is a thin, blocking-free shim.
        import asyncio

        asyncio.get_event_loop().create_task(
            self._ws.send(json.dumps(message, ensure_ascii=False))
        )
        return True

    def close(self) -> None:
        if self._ws is not None:
            import asyncio

            asyncio.get_event_loop().create_task(self._ws.close())
            self._ws = None
