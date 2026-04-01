#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QTimer>
#include <QVariant>
#include <QVariantList>
#include <QVariantMap>

#include <functional>

class AppController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(bool incompatible READ incompatible NOTIFY stateChanged)
    Q_PROPERTY(int expectedApiVersion READ expectedApiVersion CONSTANT)
    Q_PROPERTY(QVariant apiVersion READ apiVersion NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY stateChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY stateChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap selectedDevice READ selectedDevice NOTIFY stateChanged)
    Q_PROPERTY(QVariantList profiles READ profiles NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap selectedProfile READ selectedProfile NOTIFY stateChanged)
    Q_PROPERTY(QVariantList resolutions READ resolutions NOTIFY stateChanged)
    Q_PROPERTY(QVariantList buttons READ buttons NOTIFY stateChanged)
    Q_PROPERTY(QVariantList leds READ leds NOTIFY stateChanged)
    Q_PROPERTY(QVariantList specialActionOptions READ specialActionOptions CONSTANT)
    Q_PROPERTY(QVariantList ledModeOptions READ ledModeOptions CONSTANT)
    Q_PROPERTY(QVariantList actionTypeOptions READ actionTypeOptions CONSTANT)
    Q_PROPERTY(bool commitEnabled READ commitEnabled NOTIFY stateChanged)
    Q_PROPERTY(QString diagnosticsText READ diagnosticsText NOTIFY stateChanged)

public:
    explicit AppController(QObject *parent = nullptr);

    bool available() const;
    bool incompatible() const;
    int expectedApiVersion() const;
    QVariant apiVersion() const;
    QString errorMessage() const;
    QString statusMessage() const;

    QVariantList devices() const;
    QVariantMap selectedDevice() const;
    QVariantList profiles() const;
    QVariantMap selectedProfile() const;
    QVariantList resolutions() const;
    QVariantList buttons() const;
    QVariantList leds() const;

    QVariantList specialActionOptions() const;
    QVariantList ledModeOptions() const;
    QVariantList actionTypeOptions() const;

    bool commitEnabled() const;
    QString diagnosticsText() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void selectDevice(const QString &objectPath);
    Q_INVOKABLE void selectProfile(const QString &objectPath);

    Q_INVOKABLE void commitSelectedDevice();

    Q_INVOKABLE void setProfileName(const QString &profilePath, const QString &name);
    Q_INVOKABLE void setProfileDisabled(const QString &profilePath, bool disabled);
    Q_INVOKABLE void activateProfile(const QString &profilePath);
    Q_INVOKABLE void setReportRate(const QString &profilePath, int rate);
    Q_INVOKABLE void setAngleSnapping(const QString &profilePath, bool enabled);
    Q_INVOKABLE void setDebounce(const QString &profilePath, int debounceMs);

    Q_INVOKABLE void setResolutionValue(const QString &resolutionPath, const QString &xValue, const QString &yValue);
    Q_INVOKABLE void activateResolution(const QString &resolutionPath);
    Q_INVOKABLE void setDefaultResolution(const QString &resolutionPath);
    Q_INVOKABLE void setResolutionDisabled(const QString &resolutionPath, bool disabled);

    Q_INVOKABLE void disableButton(const QString &buttonPath);
    Q_INVOKABLE void setButtonTarget(const QString &buttonPath, int targetButton);
    Q_INVOKABLE void setButtonSpecial(const QString &buttonPath, int specialValue);
    Q_INVOKABLE void setButtonKey(const QString &buttonPath, const QString &keyName);
    Q_INVOKABLE void setButtonMacro(const QString &buttonPath, const QString &macroText);

    Q_INVOKABLE void setLedMode(const QString &ledPath, int modeValue);
    Q_INVOKABLE void setLedColor(const QString &ledPath, const QString &colorText);
    Q_INVOKABLE void setLedEffectDuration(const QString &ledPath, int durationMs);
    Q_INVOKABLE void setLedBrightness(const QString &ledPath, int brightness);

signals:
    void stateChanged();

private slots:
    void onRefreshTimeout();
    void onServiceOwnerChanged(const QString &name, const QString &oldOwner, const QString &newOwner);
    void onPropertiesChanged(const QString &interfaceName, const QVariantMap &changedProperties, const QStringList &invalidatedProperties);
    void onResync();

private:
    QVariantList listForKey(const QString &key) const;
    QVariantMap mapForKey(const QString &key) const;
    QVariantMap emptyDevice() const;
    QVariantMap emptyProfile() const;
    QVariantMap unavailableSnapshot(const QString &message) const;
    QVariantMap buildSnapshot();
    QVariantMap buildDevice(const QString &objectPath);
    QVariantMap buildProfile(const QString &objectPath);
    QVariantMap buildResolution(const QString &objectPath);
    QVariantMap buildButton(const QString &objectPath);
    QVariantMap buildLed(const QString &objectPath);

    QVariant remoteProperty(const QString &objectPath, const QString &interfaceName, const QString &propertyName) const;
    void setRemoteProperty(const QString &objectPath, const QString &interfaceName, const QString &propertyName, const QVariant &value);
    QVariant callRemoteMethod(const QString &objectPath, const QString &interfaceName, const QString &methodName, const QVariantList &arguments = {}) const;
    bool serviceHasOwner() const;
    void scheduleRefresh(const QString &reason);
    void setStatusMessage(const QString &message);
    void reconcileSelection();
    QVariantMap findByObjectPath(const QVariantList &list, const QString &objectPath, const QVariantMap &fallback) const;
    void invokeOperation(const QString &successMessage, const std::function<void()> &operation);

    QDBusConnection m_bus;
    QTimer m_refreshTimer;
    QVariantMap m_snapshot;
    QString m_selectedDevicePath;
    QString m_selectedProfilePath;
    QString m_statusMessage;
    QString m_lastEvent;
    int m_pendingEnumerationRefreshes = 0;
};
