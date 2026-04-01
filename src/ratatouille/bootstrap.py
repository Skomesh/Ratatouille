from __future__ import annotations

import os
import sys
from pathlib import Path

from PySide6.QtCore import QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from gi.repository import GLib

from .app_controller import AppController

PACKAGE_ROOT = Path(__file__).resolve().parent


def pump_glib() -> None:
    context = GLib.MainContext.default()
    while context.pending():
        context.iteration(False)


def main() -> int:
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Ratatouille")
    app.setOrganizationName("Ratatouille")

    controller = AppController()
    controller.setParent(app)

    glib_timer = QTimer()
    glib_timer.setInterval(50)
    glib_timer.timeout.connect(pump_glib)
    glib_timer.start()
    pump_glib()

    auto_exit_ms = int(os.environ.get("RATATOUILLE_AUTOTEST_EXIT_MS", "0") or "0")
    if auto_exit_ms > 0:
        QTimer.singleShot(auto_exit_ms, app.quit)

    engine = QQmlApplicationEngine()
    engine.setInitialProperties({"appState": controller})
    engine.load(QUrl.fromLocalFile(str(PACKAGE_ROOT / "qml" / "Main.qml")))

    if not engine.rootObjects():
        return 1

    return app.exec()
