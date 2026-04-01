from __future__ import annotations

import unittest

from ratatouille.constants import MACRO_EVENT_PRESS, MACRO_EVENT_RELEASE, MACRO_EVENT_WAIT
from ratatouille.transformers import format_macro_events, parse_macro_text, parse_rgb_hex, rgb_to_hex


class TransformerTests(unittest.TestCase):
    def test_rgb_round_trip(self) -> None:
        rgb = parse_rgb_hex("#12abef")
        self.assertEqual(rgb, (0x12, 0xAB, 0xEF))
        self.assertEqual(rgb_to_hex(rgb), "12abef")

    def test_macro_round_trip(self) -> None:
        text = "KEY_A t300 +KEY_LEFTCTRL -KEY_LEFTCTRL"
        events = parse_macro_text(text)
        self.assertEqual(
            events,
            [
                (MACRO_EVENT_PRESS, events[0][1]),
                (MACRO_EVENT_RELEASE, events[1][1]),
                (MACRO_EVENT_WAIT, 300),
                (MACRO_EVENT_PRESS, events[3][1]),
                (MACRO_EVENT_RELEASE, events[4][1]),
            ],
        )
        self.assertIn("KEY_A", format_macro_events(events))


if __name__ == "__main__":
    unittest.main()
