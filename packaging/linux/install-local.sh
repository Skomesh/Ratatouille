#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
QT_ROOT="$REPO_ROOT/.qt/6.8.3/gcc_64"
SYSDEPS_ROOT="$REPO_ROOT/.sysdeps/root/usr/include"
BUILD_DIR="$REPO_ROOT/build-native"
APP_ROOT="$HOME/.local/opt/ratatouille"

APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APPLICATIONS_DIR="$APP_DIR/applications"
ICONS_DIR="$APP_DIR/icons/hicolor/scalable/apps"
BIN_DIR="$HOME/.local/bin"

if [[ ! -d "$QT_ROOT" ]]; then
  echo "Missing Qt SDK at $QT_ROOT" >&2
  echo "Install Qt there or edit packaging/linux/install-local.sh for your Qt path." >&2
  exit 1
fi

mkdir -p "$APPLICATIONS_DIR" "$ICONS_DIR" "$BIN_DIR" "$APP_ROOT"

cmake -S "$REPO_ROOT" -B "$BUILD_DIR" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="$QT_ROOT" \
  -DOPENGL_INCLUDE_DIR="$SYSDEPS_ROOT" \
  -DOPENGL_gl_LIBRARY=/usr/lib/x86_64-linux-gnu/libGL.so.1 \
  -DOPENGL_opengl_LIBRARY=/usr/lib/x86_64-linux-gnu/libOpenGL.so.0 \
  -DOPENGL_glx_LIBRARY=/usr/lib/x86_64-linux-gnu/libGLX.so.0

cmake --build "$BUILD_DIR"
cmake --install "$BUILD_DIR" --prefix "$APP_ROOT"

rm -rf "$APP_ROOT/qt"
mkdir -p "$APP_ROOT/qt"
cp -a "$QT_ROOT/lib" "$APP_ROOT/qt/"
cp -a "$QT_ROOT/plugins" "$APP_ROOT/qt/"
cp -a "$QT_ROOT/qml" "$APP_ROOT/qt/"
if [[ -d "$QT_ROOT/translations" ]]; then
  cp -a "$QT_ROOT/translations" "$APP_ROOT/qt/"
fi
if [[ -d "$QT_ROOT/libexec" ]]; then
  cp -a "$QT_ROOT/libexec" "$APP_ROOT/qt/"
fi

cat > "$BIN_DIR/ratatouille" <<EOF
#!/usr/bin/env bash
set -euo pipefail
export LD_LIBRARY_PATH="$APP_ROOT/qt/lib:\${LD_LIBRARY_PATH:-}"
export QT_PLUGIN_PATH="$APP_ROOT/qt/plugins"
export QML_IMPORT_PATH="$APP_ROOT/qt/qml"
export QML2_IMPORT_PATH="$APP_ROOT/qt/qml"
exec "$APP_ROOT/bin/ratatouille" "\$@"
EOF

chmod +x "$BIN_DIR/ratatouille"

install -m 0644 "$SCRIPT_DIR/ratatouille.desktop" "$APPLICATIONS_DIR/ratatouille.desktop"
install -m 0644 "$SCRIPT_DIR/ratatouille.svg" "$ICONS_DIR/ratatouille.svg"
python3 - "$APPLICATIONS_DIR/ratatouille.desktop" "$BIN_DIR/ratatouille" <<'PY'
from pathlib import Path
import sys

desktop_path = Path(sys.argv[1])
exec_path = sys.argv[2]
text = desktop_path.read_text(encoding="utf-8")
text = text.replace("Exec=ratatouille", f"Exec={exec_path}")
desktop_path.write_text(text, encoding="utf-8")
PY

echo "Installed native app to $APP_ROOT"
echo "Installed launcher to $BIN_DIR/ratatouille"
echo "Installed desktop file to $APPLICATIONS_DIR/ratatouille.desktop"
echo "Installed icon to $ICONS_DIR/ratatouille.svg"
echo
echo "If $BIN_DIR is not on your PATH, add it before launching Ratatouille from a terminal."
