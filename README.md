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

- Qt 6.8+ with `Qt6::Core`, `Qt6::DBus`, `Qt6::Gui`, `Qt6::Qml`, and `Qt6::Quick`
- CMake 3.21+
- Ninja or another CMake generator
- `ratbagd` available on the system bus

## Build

```bash
cmake -S . -B build-native -G Ninja \
  -DCMAKE_PREFIX_PATH="$PWD/.qt/6.8.3/gcc_64" \
  -DOPENGL_INCLUDE_DIR="$PWD/.sysdeps/root/usr/include" \
  -DOPENGL_gl_LIBRARY=/usr/lib/x86_64-linux-gnu/libGL.so.1 \
  -DOPENGL_opengl_LIBRARY=/usr/lib/x86_64-linux-gnu/libOpenGL.so.0 \
  -DOPENGL_glx_LIBRARY=/usr/lib/x86_64-linux-gnu/libGLX.so.0

cmake --build build-native
```

That exact command line matches the validated no-sudo toolchain used in this repository: a local Qt SDK in `.qt/` plus locally unpacked OpenGL headers in `.sysdeps/`.

If you already have a system Qt 6 development environment, point `CMAKE_PREFIX_PATH` there instead.

## Run

```bash
LD_LIBRARY_PATH="$PWD/.qt/6.8.3/gcc_64/lib:/usr/lib/x86_64-linux-gnu" \
QT_QPA_PLATFORM=offscreen \
./build-native/ratatouille --smoke-test
```

For a normal desktop launch, omit `--smoke-test` and `QT_QPA_PLATFORM=offscreen`.

## Local install / bundle

```bash
./packaging/linux/install-local.sh
```

This builds the native binary, bundles the required Qt runtime files into `~/.local/opt/ratatouille`, and installs:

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
- `Device.Resync()` and DBus property changes trigger a UI refresh so the native app follows ratbag's async commit model.
- The earlier Python prototype was checkpointed in git at commit `e352d25` and is no longer the primary app path.
