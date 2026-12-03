"""Speech-to-text sources.

The project ships with a text source so the pipeline can be tested without
a microphone. Real recognisers plug in here:

- Windows: SAPI via `pywin32`, or a local faster-whisper model
- Android: system SpeechRecognizer, streamed to the PC as text
- Cross-platform: Vosk with a small Chinese model
"""

from __future__ import annotations

from typing import Iterable, Protocol


class TranscriptSource(Protocol):
    def transcripts(self) -> Iterable[str]: ...


class TextSource:
    """Replay a list of transcripts, for tests and dry runs."""

    def __init__(self, lines: Iterable[str]) -> None:
        self._lines = list(lines)

    def transcripts(self) -> Iterable[str]:
        for line in self._lines:
            yield line


class StdinSource:
    """Read typed transcripts from the terminal."""

    def transcripts(self) -> Iterable[str]:
        while True:
            try:
                line = input("> ")
            except EOFError:
                return
            if line.strip():
                yield line.strip()
