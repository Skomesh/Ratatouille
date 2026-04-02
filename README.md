# Ratatouille

A native Linux mouse configuration app built on top of [libratbag](https://github.com/libratbag/libratbag)'s `ratbagd` DBus daemon. Ratatouille gives you a clean, modern Qt interface to configure your gaming mouse — profiles, DPI, button mappings, LEDs, polling rate, and more — without touching the terminal.

This app was created because I had issues with other GUI-based programs that implement libratbag and wanted a quick solution using generative AI coding tools.

---

## Features

- **Tabbed interface** — tabs appear dynamically based on what your device actually supports (Device Info, Profile, Performance, Resolutions, Buttons, LEDs, Diagnostics)
- **Profiles** — list, activate, rename, enable/disable per-profile settings
- **Performance** — polling rate selector, angle snapping toggle, debounce control
- **Resolutions/DPI** — horizontal slider with labeled tick marks at common DPI values; distinct active/default indicators per resolution stage
- **Button mapping** — remap any button to another button, a key binding, a macro, a special action, or disable it
- **LED configuration** — full color picker with hex, RGB, and HSV inputs that all stay in sync; brightness, effect duration, and mode controls
- **Dark and light mode** — adapts to your desktop color scheme via the XDG portal (KDE/GNOME)
- **Diagnostics** — raw backend state and recent event log, scrollable

---

## Requirements

### Runtime

- `ratbagd` (libratbag) running on the system DBus — API version **2** is required
- A `libratbag`-supported mouse ([device support list](https://github.com/libratbag/libratbag/tree/master/data/devices))

### Build

- CMake 3.21+
- Ninja (or another CMake generator)
- Qt 6.8+ with `Qt6::Core`, `Qt6::DBus`, `Qt6::Gui`, `Qt6::Qml`, and `Qt6::Quick`
- A C++17 compiler (GCC or Clang)

---

## Getting started

### Option A — system Qt (simplest)

If you already have Qt 6.8+ development packages installed:

```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
```

Then run directly:

```bash
./build/ratatouille
```

### Option B — repo-local Qt SDK

The repository ships a helper script that handles everything: build, bundle Qt runtime, and install a desktop entry.

```bash
./packaging/linux/install-local.sh
```

This expects a Qt SDK at `.qt/6.8.3/gcc_64/` and OpenGL headers at `.sysdeps/root/usr/include/`. After it runs:

```bash
ratatouille          # if ~/.local/bin is on your PATH
```

Or launch it from your application menu.

The script installs to:

| Path | Contents |
|---|---|
| `~/.local/opt/ratatouille/` | Binary + bundled Qt runtime |
| `~/.local/bin/ratatouille` | Launcher wrapper script |
| `~/.local/share/applications/ratatouille.desktop` | Desktop entry |
| `~/.local/share/icons/hicolor/scalable/apps/ratatouille.svg` | App icon |

If `~/.local/bin` is not on your `PATH`, add it in your shell profile:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

---

## Building manually with a local Qt SDK

If you want to build without the install script (e.g. to iterate during development):

```bash
QT_ROOT="$PWD/.qt/6.8.3/gcc_64"

cmake -S . -B build-native -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="$QT_ROOT" \
  -DOPENGL_INCLUDE_DIR="$PWD/.sysdeps/root/usr/include" \
  -DOPENGL_gl_LIBRARY=/usr/lib/x86_64-linux-gnu/libGL.so.1 \
  -DOPENGL_opengl_LIBRARY=/usr/lib/x86_64-linux-gnu/libOpenGL.so.0 \
  -DOPENGL_glx_LIBRARY=/usr/lib/x86_64-linux-gnu/libGLX.so.0

cmake --build build-native
```

Run it from the build directory (loading Qt libraries from the local SDK):

```bash
LD_LIBRARY_PATH="$PWD/.qt/6.8.3/gcc_64/lib" ./build-native/ratatouille
```

---

## Smoke test

A headless smoke test verifies that the app starts, initialises the backend, and exits cleanly without a display:

```bash
QT_QPA_PLATFORM=offscreen ./build-native/ratatouille --smoke-test
```

CMake also registers it as a CTest case:

```bash
ctest --test-dir build-native --output-on-failure
```

---

## Architecture

```
┌────────────────────────────────────────────┐
│              Qt Quick UI (QML)             │
│  Main.qml · ColorEditor.qml               │
└─────────────────┬──────────────────────────┘
                  │ Q_PROPERTY / Q_INVOKABLE
┌─────────────────▼──────────────────────────┐
│           AppController (C++)              │
│  Reads and writes ratbagd properties;      │
│  calls Device.Commit() on apply;           │
│  handles Resync() and service signals.     │
└─────────────────┬──────────────────────────┘
                  │ DBus (session bus)
┌─────────────────▼──────────────────────────┐
│               ratbagd                      │
│  libratbag daemon — talks to hardware      │
└────────────────────────────────────────────┘
```

---

## Device compatibility

Ratatouille works with any mouse supported by [libratbag](https://github.com/libratbag/libratbag). Check the [device support list](https://github.com/libratbag/libratbag/tree/master/data/devices) to see if your mouse is included.

Tested on: **Logitech G703 LS**.

---

## Setting up ratbagd

If `ratbagd` is not already running, install it from your distribution:

```bash
# Arch / Manjaro
sudo pacman -S libratbag

# Fedora
sudo dnf install libratbag

# Ubuntu / Debian
sudo apt install ratbagd
```

Then make sure the service is enabled and your user is in the `plugdev` group (distribution-dependent):

```bash
sudo systemctl enable --now ratbagd
```

If `ratbagd` is not available when Ratatouille starts, the app shows a backend error and waits — it will automatically reconnect once the daemon comes up.

---

## Project structure

```
.
├── native/
│   ├── main.cpp              # Entry point, smoke-test flag
│   ├── AppController.cpp     # ratbagd DBus client + QML backend
│   └── AppController.h
├── qml/
│   ├── Main.qml              # Application window, tabs, all UI
│   └── ColorEditor.qml       # Reusable hex/RGB/HSV color picker
├── packaging/
│   └── linux/
│       ├── install-local.sh  # Build + bundle + install helper
│       ├── ratatouille.desktop
│       └── ratatouille.svg
├── tests/                    # (future test assets)
└── CMakeLists.txt
```

---

## License

This project uses the GNU General Public License v3.0.

---

## Development notes

This project was built with assistance from **GitHub Copilot** (powered by Claude Sonnet and OpenAI GPT-5.4), a generative AI coding tool. AI assistance was used throughout: architecture planning, DBus integration code, QML UI design, dark/light mode theming, and documentation.
