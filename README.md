# Ratatouille

`Ratatouille` is a Qt/QML frontend for `ratbagd` that exposes libratbag device capabilities through a capability-driven UI.

It is intentionally its own app instead of a Piper clone. The UI is organized around:

- device overview
- profiles
- resolutions / DPI
- report rate, angle snapping, debounce
- buttons, key bindings, macros, and special actions
- LEDs
- diagnostics and backend status

## Runtime requirements

- Python 3.10+
- `python3-gi` / PyGObject with `Gio` and `GLib`
- `PySide6`
- `ratbagd` available on the system bus

## Install Python dependencies

```bash
python3 -m pip install -r requirements.txt
```

Or install the app package itself:

```bash
python3 -m pip install .
```

## Run

```bash
python3 main.py
```

You can also run the packaged module form:

```bash
python3 -m ratatouille
```

## KDE/Linux desktop integration

Ratatouille now includes a local desktop launcher and icon setup for Linux:

```bash
./packaging/linux/install-local.sh
```

This installs:

- `~/.local/bin/ratatouille`
- `~/.local/share/applications/ratatouille.desktop`
- `~/.local/share/icons/hicolor/scalable/apps/ratatouille.svg`

After that, the app can be started from the KDE launcher or from a terminal with:

```bash
ratatouille
```

If `ratbagd` is not available, the app still starts and shows the backend error state.

## Notes

- The app talks to `ratbagd` directly. It does not parse `ratbagctl` output at runtime.
- `ratbagd` API version `2` is required.
- Device writes are staged in ratbag until `Commit()` is invoked.
- `PySide6` is packaged via `pip`, but the `Gio`/`GLib` bindings come from the system `python3-gi` package on Linux.
