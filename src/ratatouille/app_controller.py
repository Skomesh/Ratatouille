from __future__ import annotations

import json
from typing import Any

from PySide6.QtCore import QObject, Property, Signal, Slot

from .constants import ACTION_TYPE_OPTIONS, EXPECTED_API_VERSION, LED_MODE_OPTIONS, SPECIAL_ACTION_OPTIONS
from .ratbag_backend import RatbagBackend, RatbagBackendError
from .transformers import parse_macro_text


class AppController(QObject):
    stateChanged = Signal()

    def __init__(self) -> None:
        super().__init__()
        self._backend = RatbagBackend()
        self._backend.snapshotChanged.connect(self._on_snapshot_changed)
        self._snapshot: dict[str, Any] = self._backend.snapshot
        self._selected_device_path = ""
        self._selected_profile_path = ""
        self._status_message = "Ready"
        self._reconcile_selection()

    def _empty_device(self) -> dict[str, Any]:
        return {
            "objectPath": "",
            "name": "",
            "model": "",
            "deviceTypeLabel": "",
            "firmwareVersion": "",
            "profileCount": 0,
            "buttonCount": 0,
            "ledCount": 0,
            "hasDirtyProfiles": False,
            "profiles": [],
        }

    def _empty_profile(self) -> dict[str, Any]:
        return {
            "objectPath": "",
            "index": 0,
            "name": "",
            "canRename": False,
            "disabled": False,
            "isActive": False,
            "isDirty": False,
            "capabilityLabels": [],
            "reportRate": None,
            "reportRates": [],
            "angleSnapping": None,
            "debounce": None,
            "debounces": [],
            "resolutions": [],
            "buttons": [],
            "leds": [],
        }

    def _on_snapshot_changed(self) -> None:
        self._snapshot = self._backend.snapshot
        self._reconcile_selection()
        self.stateChanged.emit()

    def _reconcile_selection(self) -> None:
        devices = self._snapshot.get("devices", [])

        if self._selected_device_path and not any(device["objectPath"] == self._selected_device_path for device in devices):
            self._selected_device_path = ""

        if not self._selected_device_path and devices:
            self._selected_device_path = devices[0]["objectPath"]

        profiles = self.profiles
        if self._selected_profile_path and not any(profile["objectPath"] == self._selected_profile_path for profile in profiles):
            self._selected_profile_path = ""

        if not self._selected_profile_path and profiles:
            active = next((profile for profile in profiles if profile.get("isActive")), profiles[0])
            self._selected_profile_path = active["objectPath"]

    def _selected_device(self) -> dict[str, Any]:
        for device in self._snapshot.get("devices", []):
            if device["objectPath"] == self._selected_device_path:
                return device
        return self._empty_device()

    def _selected_profile(self) -> dict[str, Any]:
        for profile in self.profiles:
            if profile["objectPath"] == self._selected_profile_path:
                return profile
        return self._empty_profile()

    def _run_operation(self, success_message: str, operation: Any) -> None:
        try:
            operation()
            self._status_message = success_message
        except (RatbagBackendError, ValueError) as exc:
            self._status_message = str(exc)
        self.stateChanged.emit()

    @Property(bool, notify=stateChanged)
    def available(self) -> bool:
        return bool(self._snapshot.get("available"))

    @Property(bool, notify=stateChanged)
    def incompatible(self) -> bool:
        return bool(self._snapshot.get("incompatible"))

    @Property(int, notify=stateChanged)
    def expectedApiVersion(self) -> int:
        return EXPECTED_API_VERSION

    @Property("QVariant", notify=stateChanged)
    def apiVersion(self) -> Any:
        return self._snapshot.get("apiVersion")

    @Property(str, notify=stateChanged)
    def errorMessage(self) -> str:
        return str(self._snapshot.get("errorMessage", ""))

    @Property(str, notify=stateChanged)
    def statusMessage(self) -> str:
        if self._status_message:
            return self._status_message
        return str(self._snapshot.get("lastEvent", ""))

    @Property("QVariantList", notify=stateChanged)
    def devices(self) -> list[dict[str, Any]]:
        return list(self._snapshot.get("devices", []))

    @Property("QVariantMap", notify=stateChanged)
    def selectedDevice(self) -> dict[str, Any]:
        return self._selected_device()

    @Property("QVariantList", notify=stateChanged)
    def profiles(self) -> list[dict[str, Any]]:
        return list(self._selected_device().get("profiles", []))

    @Property("QVariantMap", notify=stateChanged)
    def selectedProfile(self) -> dict[str, Any]:
        return self._selected_profile()

    @Property("QVariantList", notify=stateChanged)
    def resolutions(self) -> list[dict[str, Any]]:
        return list(self._selected_profile().get("resolutions", []))

    @Property("QVariantList", notify=stateChanged)
    def buttons(self) -> list[dict[str, Any]]:
        return list(self._selected_profile().get("buttons", []))

    @Property("QVariantList", notify=stateChanged)
    def leds(self) -> list[dict[str, Any]]:
        return list(self._selected_profile().get("leds", []))

    @Property("QVariantList", notify=stateChanged)
    def specialActionOptions(self) -> list[dict[str, Any]]:
        return SPECIAL_ACTION_OPTIONS

    @Property("QVariantList", notify=stateChanged)
    def ledModeOptions(self) -> list[dict[str, Any]]:
        return LED_MODE_OPTIONS

    @Property("QVariantList", notify=stateChanged)
    def actionTypeOptions(self) -> list[dict[str, Any]]:
        return ACTION_TYPE_OPTIONS

    @Property(bool, notify=stateChanged)
    def commitEnabled(self) -> bool:
        return bool(self._selected_device().get("hasDirtyProfiles"))

    @Property(str, notify=stateChanged)
    def diagnosticsText(self) -> str:
        payload = self._selected_device() or self._snapshot
        return json.dumps(payload, indent=2, sort_keys=True)

    @Slot()
    def refresh(self) -> None:
        self._status_message = "Refreshing ratbag state"
        self._backend.refresh()
        self.stateChanged.emit()

    @Slot(str)
    def selectDevice(self, object_path: str) -> None:
        self._selected_device_path = object_path
        self._selected_profile_path = ""
        self._reconcile_selection()
        self.stateChanged.emit()

    @Slot(str)
    def selectProfile(self, object_path: str) -> None:
        self._selected_profile_path = object_path
        self.stateChanged.emit()

    @Slot()
    def commitSelectedDevice(self) -> None:
        device = self._selected_device()
        if not device:
            self._status_message = "No device selected"
            self.stateChanged.emit()
            return
        self._run_operation(
            "Commit requested; watch diagnostics for resync or device errors",
            lambda: self._backend.commit(device["objectPath"]),
        )

    @Slot(str, str)
    def setProfileName(self, profile_path: str, name: str) -> None:
        self._run_operation("Profile name staged", lambda: self._backend.set_profile_name(profile_path, name.strip()))

    @Slot(str, bool)
    def setProfileDisabled(self, profile_path: str, disabled: bool) -> None:
        self._run_operation("Profile state staged", lambda: self._backend.set_profile_disabled(profile_path, disabled))

    @Slot(str)
    def activateProfile(self, profile_path: str) -> None:
        self._run_operation("Active profile staged", lambda: self._backend.activate_profile(profile_path))

    @Slot(str, int)
    def setReportRate(self, profile_path: str, rate: int) -> None:
        self._run_operation("Report rate staged", lambda: self._backend.set_report_rate(profile_path, int(rate)))

    @Slot(str, bool)
    def setAngleSnapping(self, profile_path: str, enabled: bool) -> None:
        self._run_operation("Angle snapping staged", lambda: self._backend.set_angle_snapping(profile_path, enabled))

    @Slot(str, int)
    def setDebounce(self, profile_path: str, debounce_ms: int) -> None:
        self._run_operation("Debounce staged", lambda: self._backend.set_debounce(profile_path, int(debounce_ms)))

    @Slot(str, str, str)
    def setResolutionValue(self, resolution_path: str, x_value: str, y_value: str) -> None:
        def _operation() -> None:
            x_int = int(x_value.strip())
            y_text = y_value.strip()
            if y_text:
                self._backend.set_resolution_value(resolution_path, x_int, int(y_text))
            else:
                self._backend.set_resolution_value(resolution_path, x_int, None)

        self._run_operation("Resolution staged", _operation)

    @Slot(str)
    def activateResolution(self, resolution_path: str) -> None:
        self._run_operation("Active resolution staged", lambda: self._backend.activate_resolution(resolution_path))

    @Slot(str)
    def setDefaultResolution(self, resolution_path: str) -> None:
        self._run_operation("Default resolution staged", lambda: self._backend.set_default_resolution(resolution_path))

    @Slot(str, bool)
    def setResolutionDisabled(self, resolution_path: str, disabled: bool) -> None:
        self._run_operation("Resolution enabled state staged", lambda: self._backend.set_resolution_disabled(resolution_path, disabled))

    @Slot(str)
    def disableButton(self, button_path: str) -> None:
        self._run_operation("Button disabled", lambda: self._backend.set_button_disabled(button_path))

    @Slot(str, int)
    def setButtonTarget(self, button_path: str, target_button: int) -> None:
        self._run_operation("Button remap staged", lambda: self._backend.set_button_mapping_button(button_path, int(target_button)))

    @Slot(str, int)
    def setButtonSpecial(self, button_path: str, special_value: int) -> None:
        self._run_operation("Special action staged", lambda: self._backend.set_button_mapping_special(button_path, int(special_value)))

    @Slot(str, str)
    def setButtonKey(self, button_path: str, key_name: str) -> None:
        self._run_operation("Key mapping staged", lambda: self._backend.set_button_mapping_key(button_path, key_name))

    @Slot(str, str)
    def setButtonMacro(self, button_path: str, macro_text: str) -> None:
        self._run_operation(
            "Macro staged",
            lambda: self._backend.set_button_mapping_macro(button_path, parse_macro_text(macro_text)),
        )

    @Slot(str, int)
    def setLedMode(self, led_path: str, mode_value: int) -> None:
        self._run_operation("LED mode staged", lambda: self._backend.set_led_mode(led_path, int(mode_value)))

    @Slot(str, str)
    def setLedColor(self, led_path: str, color_text: str) -> None:
        self._run_operation("LED color staged", lambda: self._backend.set_led_color(led_path, color_text))

    @Slot(str, int)
    def setLedEffectDuration(self, led_path: str, duration_ms: int) -> None:
        self._run_operation("LED duration staged", lambda: self._backend.set_led_effect_duration(led_path, int(duration_ms)))

    @Slot(str, int)
    def setLedBrightness(self, led_path: str, brightness: int) -> None:
        self._run_operation("LED brightness staged", lambda: self._backend.set_led_brightness(led_path, int(brightness)))
