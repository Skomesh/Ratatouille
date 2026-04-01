from __future__ import annotations

import re
from typing import Iterable, Sequence

from .constants import MACRO_EVENT_PRESS, MACRO_EVENT_RELEASE, MACRO_EVENT_WAIT
from .keycodes import code_from_name, name_from_code


def parse_rgb_hex(text: str) -> tuple[int, int, int]:
    value = text.strip().lstrip("#")
    if len(value) != 6:
        raise ValueError("LED colors must be 6-digit RGB hex values like ff00aa")
    try:
        rgb = int(value, 16)
    except ValueError as exc:
        raise ValueError(f"{text!r} is not valid RGB hex") from exc
    return ((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF)


def rgb_to_hex(rgb: Sequence[int]) -> str:
    if len(rgb) != 3:
        return "000000"
    return f"{rgb[0]:02x}{rgb[1]:02x}{rgb[2]:02x}"


def format_resolution(resolution: Sequence[int]) -> str:
    if not resolution:
        return "Unknown"
    if len(resolution) == 1:
        return f"{resolution[0]} dpi"
    return f"{resolution[0]} x {resolution[1]} dpi"


def format_macro_events(events: Sequence[tuple[int, int]]) -> str:
    tokens: list[str] = []
    index = 0
    while index < len(events):
        event_type, value = events[index]
        if event_type == MACRO_EVENT_WAIT:
            tokens.append(f"t{value}")
        elif event_type == MACRO_EVENT_PRESS:
            if index + 1 < len(events) and events[index + 1] == (MACRO_EVENT_RELEASE, value):
                tokens.append(name_from_code(value))
                index += 1
            else:
                tokens.append(f"+{name_from_code(value)}")
        elif event_type == MACRO_EVENT_RELEASE:
            tokens.append(f"-{name_from_code(value)}")
        index += 1
    return " ".join(tokens)


def parse_macro_text(text: str) -> list[tuple[int, int]]:
    if not text.strip():
        return []

    events: list[tuple[int, int]] = []
    for raw_token in re.split(r"\s+", text.strip()):
        token = raw_token.strip()
        if not token:
            continue

        if token[0] in {"t", "T"}:
            try:
                delay = int(token[1:])
            except ValueError as exc:
                raise ValueError(f"Invalid macro delay token: {token!r}") from exc
            events.append((MACRO_EVENT_WAIT, delay))
            continue

        if token[0] == "+":
            events.append((MACRO_EVENT_PRESS, code_from_name(token[1:])))
            continue

        if token[0] == "-":
            events.append((MACRO_EVENT_RELEASE, code_from_name(token[1:])))
            continue

        code = code_from_name(token)
        events.append((MACRO_EVENT_PRESS, code))
        events.append((MACRO_EVENT_RELEASE, code))

    deduped: list[tuple[int, int]] = []
    for event in events:
        if not deduped or deduped[-1] != event:
            deduped.append(event)
    return deduped


def capability_labels(capabilities: Iterable[int], mapping: dict[int, str]) -> list[str]:
    return [mapping.get(value, f"Capability {value}") for value in capabilities]
