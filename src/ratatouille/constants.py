from __future__ import annotations

EXPECTED_API_VERSION = 2

SERVICE_NAME = "org.freedesktop.ratbag1"
ROOT_OBJECT_PATH = "/org/freedesktop/ratbag1"
PROPERTIES_IFACE = "org.freedesktop.DBus.Properties"
DBUS_IFACE = "org.freedesktop.DBus"
DBUS_PATH = "/org/freedesktop/DBus"

MANAGER_IFACE = f"{SERVICE_NAME}.Manager"
DEVICE_IFACE = f"{SERVICE_NAME}.Device"
PROFILE_IFACE = f"{SERVICE_NAME}.Profile"
RESOLUTION_IFACE = f"{SERVICE_NAME}.Resolution"
BUTTON_IFACE = f"{SERVICE_NAME}.Button"
LED_IFACE = f"{SERVICE_NAME}.Led"

DEVICE_TYPE_LABELS = {
    0: "Unspecified",
    1: "Other",
    2: "Mouse",
    3: "Keyboard",
}

PROFILE_CAPABILITY_LABELS = {
    100: "Writable name",
    101: "Set default",
    102: "Disable",
    103: "Write only",
}

RESOLUTION_CAPABILITY_LABELS = {
    1: "Separate X/Y DPI",
    2: "Enable/disable",
}

ACTION_TYPE_NONE = 0
ACTION_TYPE_BUTTON = 1
ACTION_TYPE_SPECIAL = 2
ACTION_TYPE_KEY = 3
ACTION_TYPE_MACRO = 4
ACTION_TYPE_UNKNOWN = 1000

ACTION_TYPE_LABELS = {
    ACTION_TYPE_NONE: "Disabled",
    ACTION_TYPE_BUTTON: "Button",
    ACTION_TYPE_SPECIAL: "Special",
    ACTION_TYPE_KEY: "Key",
    ACTION_TYPE_MACRO: "Macro",
    ACTION_TYPE_UNKNOWN: "Unknown",
}

SPECIAL_ACTION_LABELS = {
    1 << 30: "Unknown",
    (1 << 30) + 1: "Doubleclick",
    (1 << 30) + 2: "Wheel left",
    (1 << 30) + 3: "Wheel right",
    (1 << 30) + 4: "Wheel up",
    (1 << 30) + 5: "Wheel down",
    (1 << 30) + 6: "Ratchet mode switch",
    (1 << 30) + 7: "Resolution cycle up",
    (1 << 30) + 8: "Resolution cycle down",
    (1 << 30) + 9: "Resolution up",
    (1 << 30) + 10: "Resolution down",
    (1 << 30) + 11: "Resolution alternate",
    (1 << 30) + 12: "Resolution default",
    (1 << 30) + 13: "Profile cycle up",
    (1 << 30) + 14: "Profile cycle down",
    (1 << 30) + 15: "Profile up",
    (1 << 30) + 16: "Profile down",
    (1 << 30) + 17: "Second mode",
    (1 << 30) + 18: "Battery level",
}

LED_MODE_LABELS = {
    0: "Off",
    1: "On",
    2: "Cycle",
    3: "Breathing",
}

COLOR_DEPTH_LABELS = {
    0: "Monochrome",
    1: "RGB 8-bit",
    2: "RGB 1-bit",
}

MACRO_EVENT_PRESS = 1
MACRO_EVENT_RELEASE = 2
MACRO_EVENT_WAIT = 3


def option_list(mapping: dict[int, str]) -> list[dict[str, object]]:
    return [{"value": value, "label": label} for value, label in mapping.items()]


SPECIAL_ACTION_OPTIONS = option_list(SPECIAL_ACTION_LABELS)
LED_MODE_OPTIONS = option_list(LED_MODE_LABELS)
ACTION_TYPE_OPTIONS = option_list(ACTION_TYPE_LABELS)
