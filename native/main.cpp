#include "AppController.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QTimer>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("Ratatouille"));
    app.setOrganizationName(QStringLiteral("Ratatouille"));

    AppController controller;

    QQmlApplicationEngine engine;
    engine.setInitialProperties({{QStringLiteral("appState"), QVariant::fromValue(static_cast<QObject *>(&controller))}});
    engine.loadFromModule(QStringLiteral("Ratatouille"), QStringLiteral("Main"));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    if (app.arguments().contains(QStringLiteral("--smoke-test"))
        || qEnvironmentVariableIsSet("RATATOUILLE_SMOKE_TEST")) {
        QTimer::singleShot(250, &app, &QCoreApplication::quit);
    }

    return app.exec();
}
