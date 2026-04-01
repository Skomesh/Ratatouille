from __future__ import annotations

import copy
from typing import Any

from PySide6.QtCore import QObject, QTimer, Signal
from gi.repository import Gio, GLib

from .constants import (
    ACTION_TYPE_BUTTON,
    ACTION_TYPE_LABELS,
    ACTION_TYPE_MACRO,
    ACTION_TYPE_NONE,
    ACTION_TYPE_OPTIONS,
    ACTION_TYPE_SPECIAL,
    ACTION_TYPE_KEY,
    BUTTON_IFACE,
    COLOR_DEPTH_LABELS,
    DBUS_IFACE,
    DBUS_PATH,
    DEVICE_IFACE,
    DEVICE_TYPE_LABELS,
    EXPECTED_API_VERSION,
    LED_IFACE,
    LED_MODE_LABELS,
    LED_MODE_OPTIONS,
    MANAGER_IFACE,
    PROFILE_CAPABILITY_LABELS,
    PROFILE_IFACE,
    PROPERTIES_IFACE,
    RESOLUTION_CAPABILITY_LABELS,
    RESOLUTION_IFACE,
    ROOT_OBJECT_PATH,
    SERVICE_NAME,
    SPECIAL_ACTION_LABELS,
    SPECIAL_ACTION_OPTIONS,
)
from .keycodes import code_from_name, name_from_code
from .transformers import capability_labels, format_macro_events, format_resolution, parse_rgb_hex


class RatbagBackendError(Exception):
    """Raised when a ratbag operation fails."""


def _unwrap(value: Any) -> Any:
    if isinstance(value, GLib.Variant):
        return _unwrap(value.unpack())
    if isinstance(value, tuple):
        return tuple(_unwrap(item) for item in value)
    if isinstance(value, list):
        return [_unwrap(item) for item in value]
    if isinstance(value, dict):
        return {key: _unwrap(item) for key, item in value.items()}
    return value


def _full_interface(short_name: str) -> str:
    return f"{SERVICE_NAME}.{short_name}"


class RatbagBackend(QObject):
    snapshotChanged = Signal()

    def __init__(self) -> None:
        super().__init__()
        self._bus: Gio.DBusConnection | None = None
        self._subscriptions: list[int] = []
        self._refresh_scheduled = False
        self._last_event = "Starting up"
        self._snapshot = self._unavailable_snapshot("Attempting to connect to ratbagd")
        QTimer.singleShot(0, self.refresh)

    @property
    def snapshot(self) -> dict[str, Any]:
        return copy.deepcopy(self._snapshot)

    def schedule_refresh(self, reason: str) -> None:
        self._last_event = reason
        if self._refresh_scheduled:
            return
        self._refresh_scheduled = True
        QTimer.singleShot(150, self.refresh)

    def refresh(self) -> None:
        self._refresh_scheduled = False
        try:
            bus = self._ensure_bus()
            self._ensure_subscriptions(bus)

            manager = self._make_proxy("Manager", ROOT_OBJECT_PATH)
            owner = manager.get_name_owner()
            if not owner:
                self._snapshot = self._unavailable_snapshot(
                    "ratbagd is not running on the system bus",
                )
                self.snapshotChanged.emit()
                return

            api_version = self._get_property(manager, "APIVersion")
            if api_version != EXPECTED_API_VERSION:
                self._snapshot = {
                    "available": False,
                    "incompatible": True,
                    "apiVersion": api_version,
                    "expectedApiVersion": EXPECTED_API_VERSION,
                    "devices": [],
                    "errorMessage": (
                        f"ratbagd API version {api_version} is incompatible with "
                        f"Ratatouille's expected version {EXPECTED_API_VERSION}"
                    ),
                    "lastEvent": self._last_event,
                }
                self.snapshotChanged.emit()
                return

            device_paths = self._get_property(manager, "Devices") or []
            devices = [self._load_device(path) for path in device_paths]
            self._snapshot = {
                "available": True,
                "incompatible": False,
                "apiVersion": api_version,
                "expectedApiVersion": EXPECTED_API_VERSION,
                "devices": devices,
                "errorMessage": "",
                "lastEvent": self._last_event,
            }
        except GLib.Error as exc:
            self._snapshot = self._unavailable_snapshot(str(exc))
        except Exception as exc:  # pragma: no cover - defensive UI guard
            self._snapshot = self._unavailable_snapshot(str(exc))

        self.snapshotChanged.emit()

    def commit(self, device_path: str) -> None:
        self._call_method(device_path, "Device", "Commit")
        self.schedule_refresh("Commit requested; waiting for device sync")
        for delay in (400, 1200, 2500):
            QTimer.singleShot(delay, self.refresh)

    def set_profile_name(self, profile_path: str, name: str) -> None:
        self._set_property(profile_path, "Profile", "Name", "s", name)
        self.schedule_refresh("Profile name updated")

    def set_profile_disabled(self, profile_path: str, disabled: bool) -> None:
        self._set_property(profile_path, "Profile", "Disabled", "b", disabled)
        self.schedule_refresh("Profile enabled state updated")

    def activate_profile(self, profile_path: str) -> None:
        self._call_method(profile_path, "Profile", "SetActive")
        self.schedule_refresh("Active profile changed")

    def set_report_rate(self, profile_path: str, rate: int) -> None:
        self._set_property(profile_path, "Profile", "ReportRate", "u", rate)
        self.schedule_refresh("Report rate updated")

    def set_angle_snapping(self, profile_path: str, enabled: bool) -> None:
        self._set_property(profile_path, "Profile", "AngleSnapping", "i", 1 if enabled else 0)
        self.schedule_refresh("Angle snapping updated")

    def set_debounce(self, profile_path: str, debounce_ms: int) -> None:
        self._set_property(profile_path, "Profile", "Debounce", "i", debounce_ms)
        self.schedule_refresh("Debounce updated")

    def set_resolution_value(self, resolution_path: str, x_value: int, y_value: int | None = None) -> None:
        if y_value is None:
            variant = GLib.Variant("u", x_value)
        else:
            variant = GLib.Variant("(uu)", (x_value, y_value))
        self._set_property(resolution_path, "Resolution", "Resolution", "v", variant)
        self.schedule_refresh("Resolution updated")

    def activate_resolution(self, resolution_path: str) -> None:
        self._call_method(resolution_path, "Resolution", "SetActive")
        self.schedule_refresh("Active resolution changed")

    def set_default_resolution(self, resolution_path: str) -> None:
        self._call_method(resolution_path, "Resolution", "SetDefault")
        self.schedule_refresh("Default resolution changed")

    def set_resolution_disabled(self, resolution_path: str, disabled: bool) -> None:
        self._set_property(resolution_path, "Resolution", "IsDisabled", "b", disabled)
        self.schedule_refresh("Resolution enabled state updated")

    def set_button_disabled(self, button_path: str) -> None:
        zero = GLib.Variant("u", 0)
        mapping = GLib.Variant("(uv)", (ACTION_TYPE_NONE, zero))
        self._set_property(button_path, "Button", "Mapping", "(uv)", mapping)
        self.schedule_refresh("Button disabled")

    def set_button_mapping_button(self, button_path: str, target_button: int) -> None:
        mapping = GLib.Variant("(uv)", (ACTION_TYPE_BUTTON, GLib.Variant("u", target_button)))
        self._set_property(button_path, "Button", "Mapping", "(uv)", mapping)
        self.schedule_refresh("Button remap updated")

    def set_button_mapping_special(self, button_path: str, special_value: int) -> None:
        mapping = GLib.Variant("(uv)", (ACTION_TYPE_SPECIAL, GLib.Variant("u", special_value)))
        self._set_property(button_path, "Button", "Mapping", "(uv)", mapping)
        self.schedule_refresh("Button special action updated")

    def set_button_mapping_key(self, button_path: str, key_name: str) -> None:
        key_code = code_from_name(key_name)
        mapping = GLib.Variant("(uv)", (ACTION_TYPE_KEY, GLib.Variant("u", key_code)))
        self._set_property(button_path, "Button", "Mapping", "(uv)", mapping)
        self.schedule_refresh("Button key mapping updated")

    def set_button_mapping_macro(self, button_path: str, events: list[tuple[int, int]]) -> None:
        mapping = GLib.Variant("(uv)", (ACTION_TYPE_MACRO, GLib.Variant("a(uu)", events)))
        self._set_property(button_path, "Button", "Mapping", "(uv)", mapping)
        self.schedule_refresh("Button macro updated")

    def set_led_mode(self, led_path: str, mode_value: int) -> None:
        self._set_property(led_path, "Led", "Mode", "u", mode_value)
        self.schedule_refresh("LED mode updated")

    def set_led_color(self, led_path: str, color_text: str) -> None:
        color = parse_rgb_hex(color_text)
        self._set_property(led_path, "Led", "Color", "(uuu)", color)
        self.schedule_refresh("LED color updated")

    def set_led_effect_duration(self, led_path: str, duration_ms: int) -> None:
        self._set_property(led_path, "Led", "EffectDuration", "u", duration_ms)
        self.schedule_refresh("LED duration updated")

    def set_led_brightness(self, led_path: str, brightness: int) -> None:
        self._set_property(led_path, "Led", "Brightness", "u", brightness)
        self.schedule_refresh("LED brightness updated")

    def _ensure_bus(self) -> Gio.DBusConnection:
        if self._bus is None:
            self._bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        return self._bus

    def _ensure_subscriptions(self, bus: Gio.DBusConnection) -> None:
        if self._subscriptions:
            return

        self._subscriptions.append(
            bus.signal_subscribe(
                None,
                DBUS_IFACE,
                "NameOwnerChanged",
                DBUS_PATH,
                None,
                Gio.DBusSignalFlags.NONE,
                self._on_name_owner_changed,
            )
        )
        self._subscriptions.append(
            bus.signal_subscribe(
                SERVICE_NAME,
                PROPERTIES_IFACE,
                "PropertiesChanged",
                None,
                None,
                Gio.DBusSignalFlags.NONE,
                self._on_properties_changed,
            )
        )
        self._subscriptions.append(
            bus.signal_subscribe(
                SERVICE_NAME,
                DEVICE_IFACE,
                "Resync",
                None,
                None,
                Gio.DBusSignalFlags.NONE,
                self._on_resync,
            )
        )

    def _on_name_owner_changed(self, *_args: Any) -> None:
        if len(_args) < 6:
            return
        parameters = _args[5]
        name, _old_owner, _new_owner = parameters.unpack()
        if name == SERVICE_NAME:
            self.schedule_refresh("ratbagd service owner changed")

    def _on_properties_changed(self, *_args: Any) -> None:
        if len(_args) < 6:
            return
        object_path = _args[2]
        self.schedule_refresh(f"Property change received for {object_path}")

    def _on_resync(self, *_args: Any) -> None:
        if len(_args) < 6:
            return
        object_path = _args[2]
        self.schedule_refresh(f"Device resync received from {object_path}")

    def _make_proxy(self, short_iface: str, object_path: str) -> Gio.DBusProxy:
        try:
            return Gio.DBusProxy.new_sync(
                self._ensure_bus(),
                Gio.DBusProxyFlags.NONE,
                None,
                SERVICE_NAME,
                object_path,
                _full_interface(short_iface),
                None,
            )
        except GLib.Error as exc:
            raise RatbagBackendError(exc.message) from exc

    def _get_property(self, proxy: Gio.DBusProxy, name: str, default: Any = None) -> Any:
        variant = proxy.get_cached_property(name)
        if variant is None:
            return default
        return _unwrap(variant.unpack())

    def _set_property(
        self,
        object_path: str,
        short_iface: str,
        property_name: str,
        signature: str,
        value: Any,
    ) -> None:
        proxy = self._make_proxy(short_iface, object_path)
        variant = value if isinstance(value, GLib.Variant) else GLib.Variant(signature, value)
        payload = GLib.Variant("(ssv)", (_full_interface(short_iface), property_name, variant))
        try:
            proxy.call_sync(
                f"{PROPERTIES_IFACE}.Set",
                payload,
                Gio.DBusCallFlags.NO_AUTO_START,
                2000,
                None,
            )
        except GLib.Error as exc:
            raise RatbagBackendError(exc.message) from exc

    def _call_method(self, object_path: str, short_iface: str, method_name: str) -> None:
        proxy = self._make_proxy(short_iface, object_path)
        try:
            proxy.call_sync(
                method_name,
                GLib.Variant("()", ()),
                Gio.DBusCallFlags.NO_AUTO_START,
                2000,
                None,
            )
        except GLib.Error as exc:
            raise RatbagBackendError(exc.message) from exc

    def _load_device(self, object_path: str) -> dict[str, Any]:
        proxy = self._make_proxy("Device", object_path)
        profile_paths = list(self._get_property(proxy, "Profiles", []) or [])
        profiles = [self._load_profile(path) for path in profile_paths]
        first_profile = profiles[0] if profiles else {}
        button_count = len(first_profile.get("buttons", []))
        led_count = len(first_profile.get("leds", []))

        return {
            "objectPath": object_path,
            "name": self._get_property(proxy, "Name", "Unknown device"),
            "model": self._get_property(proxy, "Model", "unknown"),
            "deviceType": int(self._get_property(proxy, "DeviceType", 0) or 0),
            "deviceTypeLabel": DEVICE_TYPE_LABELS.get(int(self._get_property(proxy, "DeviceType", 0) or 0), "Unknown"),
            "firmwareVersion": self._get_property(proxy, "FirmwareVersion", ""),
            "profiles": profiles,
            "profileCount": len(profiles),
            "buttonCount": button_count,
            "ledCount": led_count,
            "hasDirtyProfiles": any(profile.get("isDirty") for profile in profiles),
        }

    def _load_profile(self, object_path: str) -> dict[str, Any]:
        proxy = self._make_proxy("Profile", object_path)
        capabilities = [int(value) for value in (self._get_property(proxy, "Capabilities", []) or [])]
        resolution_paths = list(self._get_property(proxy, "Resolutions", []) or [])
        button_paths = list(self._get_property(proxy, "Buttons", []) or [])
        led_paths = list(self._get_property(proxy, "Leds", []) or [])

        angle_snapping = self._get_property(proxy, "AngleSnapping", -1)
        if angle_snapping == -1:
            angle_snapping = None

        debounce = self._get_property(proxy, "Debounce", -1)
        if debounce == -1:
            debounce = None

        report_rates = [int(value) for value in (self._get_property(proxy, "ReportRates", []) or [])]
        report_rate = self._get_property(proxy, "ReportRate", 0)
        if not report_rates:
            report_rate = None

        name = self._get_property(proxy, "Name", "")

        return {
            "objectPath": object_path,
            "index": int(self._get_property(proxy, "Index", 0) or 0),
            "name": name,
            "canRename": bool(name),
            "disabled": bool(self._get_property(proxy, "Disabled", False)),
            "isActive": bool(self._get_property(proxy, "IsActive", False)),
            "isDirty": bool(self._get_property(proxy, "IsDirty", False)),
            "capabilities": capabilities,
            "capabilityLabels": capability_labels(capabilities, PROFILE_CAPABILITY_LABELS),
            "reportRate": report_rate,
            "reportRates": report_rates,
            "angleSnapping": None if angle_snapping is None else bool(angle_snapping),
            "debounce": debounce,
            "debounces": [int(value) for value in (self._get_property(proxy, "Debounces", []) or [])],
            "resolutions": [self._load_resolution(path) for path in resolution_paths],
            "buttons": [self._load_button(path) for path in button_paths],
            "leds": [self._load_led(path) for path in led_paths],
            "label": self._profile_label(
                int(self._get_property(proxy, "Index", 0) or 0),
                bool(self._get_property(proxy, "IsActive", False)),
                bool(self._get_property(proxy, "Disabled", False)),
                bool(self._get_property(proxy, "IsDirty", False)),
            ),
        }

    def _load_resolution(self, object_path: str) -> dict[str, Any]:
        proxy = self._make_proxy("Resolution", object_path)
        capabilities = [int(value) for value in (self._get_property(proxy, "Capabilities", []) or [])]
        resolution_value = self._normalize_resolution(self._get_property(proxy, "Resolution", (0,)))

        return {
            "objectPath": object_path,
            "index": int(self._get_property(proxy, "Index", 0) or 0),
            "capabilities": capabilities,
            "capabilityLabels": capability_labels(capabilities, RESOLUTION_CAPABILITY_LABELS),
            "supportsSeparateXY": 1 in capabilities or len(resolution_value) == 2,
            "canDisable": 2 in capabilities,
            "isActive": bool(self._get_property(proxy, "IsActive", False)),
            "isDefault": bool(self._get_property(proxy, "IsDefault", False)),
            "isDisabled": bool(self._get_property(proxy, "IsDisabled", False)),
            "resolution": list(resolution_value),
            "supportedValues": [int(value) for value in (self._get_property(proxy, "Resolutions", []) or [])],
            "displayValue": format_resolution(resolution_value),
            "label": f"Slot {int(self._get_property(proxy, 'Index', 0) or 0)} - {format_resolution(resolution_value)}",
        }

    def _load_button(self, object_path: str) -> dict[str, Any]:
        proxy = self._make_proxy("Button", object_path)
        action_types = [int(value) for value in (self._get_property(proxy, "ActionTypes", []) or [])]
        mapping = self._normalize_mapping(self._get_property(proxy, "Mapping", (ACTION_TYPE_NONE, 0)))
        action_type = int(mapping[0])
        payload = mapping[1]

        target_button = None
        special_value = None
        special_label = ""
        key_code = None
        key_name = ""
        macro_events: list[tuple[int, int]] = []
        macro_text = ""

        if action_type == ACTION_TYPE_BUTTON:
            target_button = int(payload)
        elif action_type == ACTION_TYPE_SPECIAL:
            special_value = int(payload)
            special_label = SPECIAL_ACTION_LABELS.get(special_value, f"Special {special_value}")
        elif action_type == ACTION_TYPE_KEY:
            key_code = int(payload)
            key_name = name_from_code(key_code)
        elif action_type == ACTION_TYPE_MACRO:
            macro_events = [(int(item[0]), int(item[1])) for item in payload]
            macro_text = format_macro_events(macro_events)

        return {
            "objectPath": object_path,
            "index": int(self._get_property(proxy, "Index", 0) or 0),
            "actionType": action_type,
            "actionTypeLabel": ACTION_TYPE_LABELS.get(action_type, "Unknown"),
            "actionTypes": action_types,
            "actionTypeOptions": [
                option for option in ACTION_TYPE_OPTIONS if option["value"] in action_types and option["value"] != 1000
            ],
            "mappingButton": target_button,
            "specialValue": special_value,
            "specialLabel": special_label,
            "keyCode": key_code,
            "keyName": key_name,
            "macroEvents": [{"type": event_type, "value": value} for event_type, value in macro_events],
            "macroText": macro_text,
            "displayValue": self._button_display_value(
                action_type,
                target_button,
                special_label,
                key_name,
                macro_text,
            ),
            "label": f"Button {int(self._get_property(proxy, 'Index', 0) or 0)} - {self._button_display_value(action_type, target_button, special_label, key_name, macro_text)}",
        }

    def _load_led(self, object_path: str) -> dict[str, Any]:
        proxy = self._make_proxy("Led", object_path)
        modes = [int(value) for value in (self._get_property(proxy, "Modes", []) or [])]
        mode = int(self._get_property(proxy, "Mode", 0) or 0)
        color = tuple(int(value) for value in (self._get_property(proxy, "Color", (0, 0, 0)) or (0, 0, 0)))
        color_depth = int(self._get_property(proxy, "ColorDepth", 0) or 0)
        effect_duration = int(self._get_property(proxy, "EffectDuration", 0) or 0)
        brightness = int(self._get_property(proxy, "Brightness", 0) or 0)

        return {
            "objectPath": object_path,
            "index": int(self._get_property(proxy, "Index", 0) or 0),
            "mode": mode,
            "modeLabel": LED_MODE_LABELS.get(mode, "Unknown"),
            "modeOptions": [option for option in LED_MODE_OPTIONS if option["value"] in modes],
            "supportedModes": modes,
            "color": list(color),
            "colorHex": f"{color[0]:02x}{color[1]:02x}{color[2]:02x}",
            "colorDepth": color_depth,
            "colorDepthLabel": COLOR_DEPTH_LABELS.get(color_depth, "Unknown"),
            "effectDuration": effect_duration,
            "brightness": brightness,
            "label": f"LED {int(self._get_property(proxy, 'Index', 0) or 0)} - {LED_MODE_LABELS.get(mode, 'Unknown')}",
        }

    def _normalize_resolution(self, value: Any) -> tuple[int, ...]:
        unpacked = _unwrap(value)
        if isinstance(unpacked, int):
            return (unpacked,)
        if isinstance(unpacked, (list, tuple)):
            return tuple(int(item) for item in unpacked)
        return (0,)

    def _normalize_mapping(self, value: Any) -> tuple[int, Any]:
        unpacked = _unwrap(value)
        if not isinstance(unpacked, (list, tuple)) or len(unpacked) != 2:
            return (ACTION_TYPE_NONE, 0)
        action_type = int(unpacked[0])
        payload = _unwrap(unpacked[1])
        return (action_type, payload)

    def _button_display_value(
        self,
        action_type: int,
        target_button: int | None,
        special_label: str,
        key_name: str,
        macro_text: str,
    ) -> str:
        if action_type == ACTION_TYPE_NONE:
            return "Disabled"
        if action_type == ACTION_TYPE_BUTTON and target_button is not None:
            return f"Button {target_button}"
        if action_type == ACTION_TYPE_SPECIAL and special_label:
            return special_label
        if action_type == ACTION_TYPE_KEY and key_name:
            return key_name
        if action_type == ACTION_TYPE_MACRO:
            return macro_text or "Macro"
        return ACTION_TYPE_LABELS.get(action_type, "Unknown")

    def _profile_label(self, index: int, is_active: bool, disabled: bool, is_dirty: bool) -> str:
        suffixes: list[str] = []
        if is_active:
            suffixes.append("active")
        if disabled:
            suffixes.append("disabled")
        if is_dirty:
            suffixes.append("dirty")
        suffix = f" ({', '.join(suffixes)})" if suffixes else ""
        return f"Profile {index}{suffix}"

    def _unavailable_snapshot(self, message: str) -> dict[str, Any]:
        return {
            "available": False,
            "incompatible": False,
            "apiVersion": None,
            "expectedApiVersion": EXPECTED_API_VERSION,
            "devices": [],
            "errorMessage": message,
            "lastEvent": self._last_event,
        }
