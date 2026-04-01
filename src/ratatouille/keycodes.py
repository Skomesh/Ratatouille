from __future__ import annotations

import re
from pathlib import Path

HEADER_CANDIDATES = (
    Path("/usr/include/linux/input-event-codes.h"),
    Path("/usr/include/linux/input.h"),
)

DEFINE_RE = re.compile(r"^#define\s+(KEY_[A-Z0-9_]+|BTN_[A-Z0-9_]+)\s+(\d+)\b")


def _load_keycodes() -> tuple[dict[str, int], dict[int, str]]:
    name_to_code: dict[str, int] = {}
    code_to_name: dict[int, str] = {}

    for header in HEADER_CANDIDATES:
        if not header.exists():
            continue

        for line in header.read_text(encoding="utf-8", errors="ignore").splitlines():
            match = DEFINE_RE.match(line.strip())
            if not match:
                continue

            name = match.group(1)
            code = int(match.group(2))
            name_to_code.setdefault(name, code)
            code_to_name.setdefault(code, name)

        if name_to_code:
            break

    return name_to_code, code_to_name


NAME_TO_CODE, CODE_TO_NAME = _load_keycodes()


def normalize_key_name(name: str) -> str:
    return name.strip().upper()


def code_from_name(name: str) -> int:
    normalized = normalize_key_name(name)
    if not normalized.startswith("KEY_") and not normalized.startswith("BTN_"):
        raise ValueError(f"{name!r} is not a KEY_* or BTN_* name")
    try:
        return NAME_TO_CODE[normalized]
    except KeyError as exc:
        raise ValueError(f"Unknown key name: {normalized}") from exc


def name_from_code(code: int) -> str:
    return CODE_TO_NAME.get(code, f"CODE_{code}")
