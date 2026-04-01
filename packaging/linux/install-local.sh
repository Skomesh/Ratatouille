#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APPLICATIONS_DIR="$APP_DIR/applications"
ICONS_DIR="$APP_DIR/icons/hicolor/scalable/apps"
BIN_DIR="$HOME/.local/bin"

mkdir -p "$APPLICATIONS_DIR" "$ICONS_DIR" "$BIN_DIR"

cat > "$BIN_DIR/ratatouille" <<EOF
#!/usr/bin/env bash
set -euo pipefail
exec python3 "$REPO_ROOT/main.py" "\$@"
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

echo "Installed launcher to $BIN_DIR/ratatouille"
echo "Installed desktop file to $APPLICATIONS_DIR/ratatouille.desktop"
echo "Installed icon to $ICONS_DIR/ratatouille.svg"
echo
echo "If $BIN_DIR is not on your PATH, add it before launching Ratatouille from a terminal."
