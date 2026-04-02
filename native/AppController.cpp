#include "AppController.h"

#include <QColor>
#include <QDBusArgument>
#include <QDBusError>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDBusSignature>
#include <QDBusVariant>
#include <QFile>
#include <QJsonDocument>
#include <QMap>
#include <QMetaType>
#include <QRegularExpression>
#include <QSet>
#include <QStringList>

#include <functional>
#include <stdexcept>
#include <utility>

namespace
{
constexpr int kExpectedApiVersion = 2;

const QString kServiceName = QStringLiteral("org.freedesktop.ratbag1");
const QString kRootObjectPath = QStringLiteral("/org/freedesktop/ratbag1");
const QString kPropertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");
const QString kDbusInterface = QStringLiteral("org.freedesktop.DBus");
const QString kDbusPath = QStringLiteral("/org/freedesktop/DBus");

const QString kManagerInterface = QStringLiteral("org.freedesktop.ratbag1.Manager");
const QString kDeviceInterface = QStringLiteral("org.freedesktop.ratbag1.Device");
const QString kProfileInterface = QStringLiteral("org.freedesktop.ratbag1.Profile");
const QString kResolutionInterface = QStringLiteral("org.freedesktop.ratbag1.Resolution");
const QString kButtonInterface = QStringLiteral("org.freedesktop.ratbag1.Button");
const QString kLedInterface = QStringLiteral("org.freedesktop.ratbag1.Led");

constexpr quint32 kActionTypeNone = 0;
constexpr quint32 kActionTypeButton = 1;
constexpr quint32 kActionTypeSpecial = 2;
constexpr quint32 kActionTypeKey = 3;
constexpr quint32 kActionTypeMacro = 4;
constexpr quint32 kActionTypeUnknown = 1000;

constexpr quint32 kMacroPress = 1;
constexpr quint32 kMacroRelease = 2;
constexpr quint32 kMacroWait = 3;

// Label maps are built once (static local) and returned by const-ref to avoid
// repeated heap allocation on every property read / snapshot build.

const QMap<int, QString>& deviceTypeLabels()
{
    static const QMap<int, QString> map = {
        {0, QStringLiteral("Unspecified")},
        {1, QStringLiteral("Other")},
        {2, QStringLiteral("Mouse")},
        {3, QStringLiteral("Keyboard")},
    };
    return map;
}

const QMap<int, QString>& profileCapabilityLabels()
{
    static const QMap<int, QString> map = {
        {100, QStringLiteral("Writable name")},
        {101, QStringLiteral("Set default")},
        {102, QStringLiteral("Disable")},
        {103, QStringLiteral("Write only")},
    };
    return map;
}

const QMap<int, QString>& resolutionCapabilityLabels()
{
    static const QMap<int, QString> map = {
        {1, QStringLiteral("Separate X/Y DPI")},
        {2, QStringLiteral("Enable/disable")},
    };
    return map;
}

const QMap<int, QString>& actionTypeLabels()
{
    static const QMap<int, QString> map = {
        {static_cast<int>(kActionTypeNone),    QStringLiteral("Disabled")},
        {static_cast<int>(kActionTypeButton),  QStringLiteral("Button")},
        {static_cast<int>(kActionTypeSpecial), QStringLiteral("Special")},
        {static_cast<int>(kActionTypeKey),     QStringLiteral("Key")},
        {static_cast<int>(kActionTypeMacro),   QStringLiteral("Macro")},
        {static_cast<int>(kActionTypeUnknown), QStringLiteral("Unknown")},
    };
    return map;
}

const QMap<int, QString>& specialActionLabels()
{
    static const QMap<int, QString> map = {
        {1 << 30,        QStringLiteral("Unknown")},
        {(1 << 30) +  1, QStringLiteral("Doubleclick")},
        {(1 << 30) +  2, QStringLiteral("Wheel left")},
        {(1 << 30) +  3, QStringLiteral("Wheel right")},
        {(1 << 30) +  4, QStringLiteral("Wheel up")},
        {(1 << 30) +  5, QStringLiteral("Wheel down")},
        {(1 << 30) +  6, QStringLiteral("Ratchet mode switch")},
        {(1 << 30) +  7, QStringLiteral("Resolution cycle up")},
        {(1 << 30) +  8, QStringLiteral("Resolution cycle down")},
        {(1 << 30) +  9, QStringLiteral("Resolution up")},
        {(1 << 30) + 10, QStringLiteral("Resolution down")},
        {(1 << 30) + 11, QStringLiteral("Resolution alternate")},
        {(1 << 30) + 12, QStringLiteral("Resolution default")},
        {(1 << 30) + 13, QStringLiteral("Profile cycle up")},
        {(1 << 30) + 14, QStringLiteral("Profile cycle down")},
        {(1 << 30) + 15, QStringLiteral("Profile up")},
        {(1 << 30) + 16, QStringLiteral("Profile down")},
        {(1 << 30) + 17, QStringLiteral("Second mode")},
        {(1 << 30) + 18, QStringLiteral("Battery level")},
    };
    return map;
}

const QMap<int, QString>& ledModeLabels()
{
    static const QMap<int, QString> map = {
        {0, QStringLiteral("Off")},
        {1, QStringLiteral("On")},
        {2, QStringLiteral("Cycle")},
        {3, QStringLiteral("Breathing")},
    };
    return map;
}

const QMap<int, QString>& colorDepthLabels()
{
    static const QMap<int, QString> map = {
        {0, QStringLiteral("Monochrome")},
        {1, QStringLiteral("RGB 8-bit")},
        {2, QStringLiteral("RGB 1-bit")},
    };
    return map;
}

QVariantMap optionMap(int value, const QString &label)
{
    return {
        {QStringLiteral("value"), value},
        {QStringLiteral("label"), label},
    };
}

QVariantList optionsFromLabels(const QMap<int, QString> &labels)
{
    QVariantList options;
    for (auto it = labels.cbegin(); it != labels.cend(); ++it) {
        options.append(optionMap(it.key(), it.value()));
    }
    return options;
}

QVariantList recursiveList(const QVariantList &list);
QVariantMap recursiveMap(const QVariantMap &map);
QVariant unwrapVariant(const QVariant &value);
QVariant decodeResolutionValue(const QVariant &value);
QVariant decodeButtonMappingValue(const QVariant &value);
QVariant decodeLedColorValue(const QVariant &value);

QVariantList objectPathListToVariantList(const QList<QDBusObjectPath> &paths)
{
    QVariantList result;
    result.reserve(paths.size());
    for (const auto &path : paths) {
        result.append(path.path());
    }
    return result;
}

QVariantList uintListToVariantList(const QList<uint> &values)
{
    QVariantList result;
    result.reserve(values.size());
    for (const auto value : values) {
        result.append(static_cast<int>(value));
    }
    return result;
}

QVariantList decodeMacroEvents(const QDBusArgument &argument)
{
    QVariantList events;
    argument.beginArray();
    while (!argument.atEnd()) {
        quint32 type = 0;
        quint32 value = 0;
        argument.beginStructure();
        argument >> type >> value;
        argument.endStructure();
        events.append(QVariantList{static_cast<int>(type), static_cast<int>(value)});
    }
    argument.endArray();
    return events;
}

QVariant decodeMappingPayload(const QVariant &value)
{
    if (!value.isValid()) {
        return {};
    }

    if (value.metaType() == QMetaType::fromType<QDBusVariant>()) {
        return decodeMappingPayload(qvariant_cast<QDBusVariant>(value).variant());
    }

    if (value.metaType() == QMetaType::fromType<QDBusArgument>()) {
        const auto argument = qvariant_cast<QDBusArgument>(value);
        if (argument.currentType() == QDBusArgument::ArrayType) {
            return decodeMacroEvents(argument);
        }
    }

    return unwrapVariant(value);
}

QVariant unwrapVariant(const QVariant &value)
{
    if (!value.isValid()) {
        return {};
    }

    if (value.metaType() == QMetaType::fromType<QDBusVariant>()) {
        return unwrapVariant(qvariant_cast<QDBusVariant>(value).variant());
    }

    if (value.metaType() == QMetaType::fromType<QDBusObjectPath>()) {
        return qvariant_cast<QDBusObjectPath>(value).path();
    }

    if (value.metaType() == QMetaType::fromType<QDBusSignature>()) {
        return qvariant_cast<QDBusSignature>(value).signature();
    }

    if (value.metaType() == QMetaType::fromType<QDBusArgument>()) {
        return value;
    }

    if (value.metaType() == QMetaType::fromType<QVariantList>()) {
        return recursiveList(value.toList());
    }

    if (value.metaType() == QMetaType::fromType<QStringList>()) {
        QVariantList converted;
        const auto strings = value.toStringList();
        for (const auto &item : strings) {
            converted.append(item);
        }
        return converted;
    }

    if (value.metaType() == QMetaType::fromType<QVariantMap>()) {
        return recursiveMap(value.toMap());
    }

    return value;
}

QVariant decodeResolutionValue(const QVariant &value)
{
    if (!value.isValid()) {
        return {};
    }

    if (value.metaType() == QMetaType::fromType<QDBusVariant>()) {
        return decodeResolutionValue(qvariant_cast<QDBusVariant>(value).variant());
    }

    if (value.metaType() == QMetaType::fromType<QDBusArgument>()) {
        const auto argument = qvariant_cast<QDBusArgument>(value);
        quint32 x = 0;
        quint32 y = 0;
        argument.beginStructure();
        argument >> x >> y;
        argument.endStructure();
        return QVariantList{static_cast<int>(x), static_cast<int>(y)};
    }

    return unwrapVariant(value);
}

QVariant decodeButtonMappingValue(const QVariant &value)
{
    if (value.metaType() != QMetaType::fromType<QDBusArgument>()) {
        return unwrapVariant(value);
    }

    const auto argument = qvariant_cast<QDBusArgument>(value);
    quint32 actionType = 0;
    QDBusVariant payload;
    argument.beginStructure();
    argument >> actionType >> payload;
    argument.endStructure();

    return QVariantList{
        static_cast<int>(actionType),
        decodeMappingPayload(payload.variant()),
    };
}

QVariant decodeLedColorValue(const QVariant &value)
{
    if (value.metaType() != QMetaType::fromType<QDBusArgument>()) {
        return unwrapVariant(value);
    }

    const auto argument = qvariant_cast<QDBusArgument>(value);
    quint32 red = 0;
    quint32 green = 0;
    quint32 blue = 0;
    argument.beginStructure();
    argument >> red >> green >> blue;
    argument.endStructure();

    return QVariantList{
        static_cast<int>(red),
        static_cast<int>(green),
        static_cast<int>(blue),
    };
}

QVariantList recursiveList(const QVariantList &list)
{
    QVariantList result;
    result.reserve(list.size());
    for (const auto &item : list) {
        result.append(unwrapVariant(item));
    }
    return result;
}

QVariantMap recursiveMap(const QVariantMap &map)
{
    QVariantMap result;
    for (auto it = map.cbegin(); it != map.cend(); ++it) {
        result.insert(it.key(), unwrapVariant(it.value()));
    }
    return result;
}

QVariantList toVariantList(const QVariant &value)
{
    const auto unwrapped = unwrapVariant(value);
    if (unwrapped.metaType() == QMetaType::fromType<QVariantList>()) {
        return unwrapped.toList();
    }

    if (unwrapped.metaType() == QMetaType::fromType<QStringList>()) {
        QVariantList list;
        for (const auto &entry : unwrapped.toStringList()) {
            list.append(entry);
        }
        return list;
    }

    return {};
}

QStringList toStringList(const QVariant &value)
{
    QStringList result;
    for (const auto &entry : toVariantList(value)) {
        result.append(entry.toString());
    }
    return result;
}

QVariantList intListToVariantList(const QList<int> &list)
{
    QVariantList result;
    for (const auto value : list) {
        result.append(value);
    }
    return result;
}

QList<int> toIntList(const QVariant &value)
{
    QList<int> result;
    for (const auto &entry : toVariantList(value)) {
        result.append(entry.toInt());
    }
    return result;
}

QStringList capabilityLabels(const QList<int> &capabilities, const QMap<int, QString> &labelMap)
{
    QStringList labels;
    for (const auto capability : capabilities) {
        labels.append(labelMap.value(capability, QStringLiteral("Capability %1").arg(capability)));
    }
    return labels;
}

QVariantList stringsToVariantList(const QStringList &strings)
{
    QVariantList list;
    for (const auto &string : strings) {
        list.append(string);
    }
    return list;
}

QVariantList normalizeResolution(const QVariant &value)
{
    const auto unwrapped = unwrapVariant(value);
    if (unwrapped.canConvert<int>()) {
        return {unwrapped.toInt()};
    }
    return toVariantList(unwrapped);
}

QString formatResolution(const QVariantList &resolution)
{
    if (resolution.isEmpty()) {
        return QStringLiteral("Unknown");
    }
    if (resolution.size() == 1) {
        return QStringLiteral("%1 dpi").arg(resolution.at(0).toInt());
    }
    return QStringLiteral("%1 x %2 dpi").arg(resolution.at(0).toInt()).arg(resolution.at(1).toInt());
}

QString profileLabel(int index, bool isActive, bool disabled, bool isDirty)
{
    QStringList suffixes;
    if (isActive) {
        suffixes.append(QStringLiteral("active"));
    }
    if (disabled) {
        suffixes.append(QStringLiteral("disabled"));
    }
    if (isDirty) {
        suffixes.append(QStringLiteral("dirty"));
    }
    const auto suffix = suffixes.isEmpty() ? QString() : QStringLiteral(" (%1)").arg(suffixes.join(QStringLiteral(", ")));
    return QStringLiteral("Profile %1%2").arg(index).arg(suffix);
}

QString rgbToHex(const QVariantList &color)
{
    if (color.size() != 3) {
        return QStringLiteral("000000");
    }
    return QStringLiteral("%1%2%3")
        .arg(color.at(0).toUInt(), 2, 16, QLatin1Char('0'))
        .arg(color.at(1).toUInt(), 2, 16, QLatin1Char('0'))
        .arg(color.at(2).toUInt(), 2, 16, QLatin1Char('0'));
}

QVariant makeUIntStruct(quint32 first, quint32 second)
{
    QDBusArgument argument;
    argument.beginStructure();
    argument << first << second;
    argument.endStructure();
    return QVariant::fromValue(argument);
}

QVariant makeColorStruct(quint32 red, quint32 green, quint32 blue)
{
    QDBusArgument argument;
    argument.beginStructure();
    argument << red << green << blue;
    argument.endStructure();
    return QVariant::fromValue(argument);
}

QVariant makeMappingStruct(quint32 actionType, const QVariant &payload)
{
    QDBusArgument argument;
    argument.beginStructure();
    argument << actionType << QDBusVariant(payload);
    argument.endStructure();
    return QVariant::fromValue(argument);
}

QVariant makeMacroArray(const QList<std::pair<quint32, quint32>> &events)
{
    QDBusArgument argument;
    argument << events;
    return QVariant::fromValue(argument);
}

QColor parseRgb(const QString &text)
{
    const auto trimmed = text.trimmed().startsWith(QLatin1Char('#'))
        ? text.trimmed().mid(1)
        : text.trimmed();
    bool ok = false;
    const auto value = trimmed.toUInt(&ok, 16);
    if (!ok || trimmed.size() != 6) {
        throw std::runtime_error(QStringLiteral("LED colors must be 6-digit RGB hex values like ff00aa").toStdString());
    }
    return QColor::fromRgb((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF);
}

QHash<QString, int> loadKeycodes()
{
    const QStringList candidates = {
        QStringLiteral("/usr/include/linux/input-event-codes.h"),
        QStringLiteral("/usr/include/linux/input.h"),
    };

    const QRegularExpression defineExpression(QStringLiteral("^#define\\s+(KEY_[A-Z0-9_]+|BTN_[A-Z0-9_]+)\\s+(\\d+)\\b"));
    QHash<QString, int> mapping;

    for (const auto &candidate : candidates) {
        QFile file(candidate);
        if (!file.exists() || !file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            continue;
        }

        while (!file.atEnd()) {
            const auto line = QString::fromUtf8(file.readLine()).trimmed();
            const auto match = defineExpression.match(line);
            if (!match.hasMatch()) {
                continue;
            }
            mapping.insert(match.captured(1), match.captured(2).toInt());
        }

        if (!mapping.isEmpty()) {
            break;
        }
    }

    return mapping;
}

const QHash<QString, int> &keyNameToCode()
{
    static const auto mapping = loadKeycodes();
    return mapping;
}

QHash<int, QString> buildReverseKeycodes()
{
    QHash<int, QString> reverse;
    for (auto it = keyNameToCode().cbegin(); it != keyNameToCode().cend(); ++it) {
        if (!reverse.contains(it.value())) {
            reverse.insert(it.value(), it.key());
        }
    }
    return reverse;
}

const QHash<int, QString> &codeToKeyName()
{
    static const auto mapping = buildReverseKeycodes();
    return mapping;
}

QString normalizeKeyName(const QString &name)
{
    return name.trimmed().toUpper();
}

int keyCodeFromName(const QString &name)
{
    const auto normalized = normalizeKeyName(name);
    if (!normalized.startsWith(QStringLiteral("KEY_")) && !normalized.startsWith(QStringLiteral("BTN_"))) {
        throw std::runtime_error(QStringLiteral("%1 is not a KEY_* or BTN_* name").arg(name).toStdString());
    }
    if (!keyNameToCode().contains(normalized)) {
        throw std::runtime_error(QStringLiteral("Unknown key name: %1").arg(normalized).toStdString());
    }
    return keyNameToCode().value(normalized);
}

QString keyNameFromCode(int code)
{
    return codeToKeyName().value(code, QStringLiteral("CODE_%1").arg(code));
}

QList<std::pair<quint32, quint32>> parseMacroText(const QString &text)
{
    QList<std::pair<quint32, quint32>> events;
    const auto tokens = text.trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);

    for (QString token : tokens) {
        bool isPress = true;
        bool isRelease = true;
        bool isTimeout = false;

        token = token.toUpper();
        if (token.startsWith(QLatin1Char('T'))) {
            isTimeout = true;
            isPress = false;
            isRelease = false;
        } else if (token.startsWith(QLatin1Char('+'))) {
            isRelease = false;
            token = token.mid(1);
        } else if (token.startsWith(QLatin1Char('-'))) {
            isPress = false;
            token = token.mid(1);
        }

        if (isTimeout) {
            bool ok = false;
            const auto delay = token.mid(1).toUInt(&ok);
            if (!ok) {
                throw std::runtime_error(QStringLiteral("Invalid macro delay token: %1").arg(token).toStdString());
            }
            events.append({kMacroWait, delay});
            continue;
        }

        const auto keyCode = static_cast<quint32>(keyCodeFromName(token));
        if (isPress) {
            if (events.isEmpty() || events.constLast() != std::pair<quint32, quint32>{kMacroPress, keyCode}) {
                events.append({kMacroPress, keyCode});
            }
        }
        if (isRelease) {
            if (events.isEmpty() || events.constLast() != std::pair<quint32, quint32>{kMacroRelease, keyCode}) {
                events.append({kMacroRelease, keyCode});
            }
        }
    }

    return events;
}

QString formatMacroEvents(const QVariantList &events)
{
    QStringList tokens;

    for (int index = 0; index < events.size(); ++index) {
        const auto entry = events.at(index).toList();
        if (entry.size() < 2) {
            continue;
        }

        const auto type = entry.at(0).toUInt();
        const auto value = entry.at(1).toUInt();

        if (type == kMacroWait) {
            tokens.append(QStringLiteral("t%1").arg(value));
            continue;
        }

        if (type == kMacroPress
            && index + 1 < events.size()
            && events.at(index + 1).toList().size() >= 2
            && events.at(index + 1).toList().at(0).toUInt() == kMacroRelease
            && events.at(index + 1).toList().at(1).toUInt() == value) {
            tokens.append(keyNameFromCode(value));
            ++index;
            continue;
        }

        if (type == kMacroPress) {
            tokens.append(QStringLiteral("+%1").arg(keyNameFromCode(value)));
        } else if (type == kMacroRelease) {
            tokens.append(QStringLiteral("-%1").arg(keyNameFromCode(value)));
        }
    }

    return tokens.join(QLatin1Char(' '));
}

QVariantList macroEventMaps(const QVariantList &events)
{
    QVariantList result;
    for (const auto &entryValue : events) {
        const auto entry = entryValue.toList();
        if (entry.size() < 2) {
            continue;
        }
        result.append(QVariantMap{
            {QStringLiteral("type"), entry.at(0).toInt()},
            {QStringLiteral("value"), entry.at(1).toInt()},
        });
    }
    return result;
}

} // namespace

AppController::AppController(QObject *parent)
    : QObject(parent)
    , m_bus(QDBusConnection::systemBus())
{
    m_refreshTimer.setSingleShot(true);
    connect(&m_refreshTimer, &QTimer::timeout, this, &AppController::onRefreshTimeout);

    m_bus.connect(kDbusInterface, kDbusPath, kDbusInterface, QStringLiteral("NameOwnerChanged"),
                  this, SLOT(onServiceOwnerChanged(QString,QString,QString)));
    m_bus.connect(kServiceName, QString(), kPropertiesInterface, QStringLiteral("PropertiesChanged"),
                  this, SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
    m_bus.connect(kServiceName, QString(), kDeviceInterface, QStringLiteral("Resync"),
                  this, SLOT(onResync()));

    m_lastEvent = QStringLiteral("Starting up");
    refresh();
}

bool AppController::available() const
{
    return m_snapshot.value(QStringLiteral("available")).toBool();
}

bool AppController::incompatible() const
{
    return m_snapshot.value(QStringLiteral("incompatible")).toBool();
}

int AppController::expectedApiVersion() const
{
    return kExpectedApiVersion;
}

QVariant AppController::apiVersion() const
{
    return m_snapshot.value(QStringLiteral("apiVersion"));
}

QString AppController::errorMessage() const
{
    return m_snapshot.value(QStringLiteral("errorMessage")).toString();
}

QString AppController::statusMessage() const
{
    if (!m_statusMessage.isEmpty()) {
        return m_statusMessage;
    }
    return m_snapshot.value(QStringLiteral("lastEvent")).toString();
}

QVariantList AppController::devices() const
{
    return listForKey(QStringLiteral("devices"));
}

QVariantMap AppController::selectedDevice() const
{
    return findByObjectPath(devices(), m_selectedDevicePath, emptyDevice());
}

QVariantList AppController::profiles() const
{
    return selectedDevice().value(QStringLiteral("profiles")).toList();
}

QVariantMap AppController::selectedProfile() const
{
    return findByObjectPath(profiles(), m_selectedProfilePath, emptyProfile());
}

QVariantList AppController::resolutions() const
{
    return selectedProfile().value(QStringLiteral("resolutions")).toList();
}

QVariantList AppController::buttons() const
{
    return selectedProfile().value(QStringLiteral("buttons")).toList();
}

QVariantList AppController::leds() const
{
    return selectedProfile().value(QStringLiteral("leds")).toList();
}

QVariantList AppController::specialActionOptions() const
{
    return optionsFromLabels(specialActionLabels());
}

QVariantList AppController::ledModeOptions() const
{
    return optionsFromLabels(ledModeLabels());
}

QVariantList AppController::actionTypeOptions() const
{
    return optionsFromLabels(actionTypeLabels());
}

bool AppController::commitEnabled() const
{
    return selectedDevice().value(QStringLiteral("hasDirtyProfiles")).toBool();
}

QString AppController::diagnosticsText() const
{
    const auto payload = selectedDevice().value(QStringLiteral("objectPath")).toString().isEmpty()
        ? QVariant(m_snapshot)
        : QVariant(selectedDevice());
    return QString::fromUtf8(QJsonDocument::fromVariant(payload).toJson(QJsonDocument::Indented));
}

void AppController::refresh()
{
    if (m_refreshTimer.isActive()) {
        m_refreshTimer.stop();
    }

    try {
        m_snapshot = buildSnapshot();
    } catch (const std::exception &exception) {
        m_snapshot = unavailableSnapshot(QString::fromUtf8(exception.what()));
    }

    if (available() && devices().isEmpty()) {
        if (m_pendingEnumerationRefreshes < 5) {
            ++m_pendingEnumerationRefreshes;
            scheduleRefresh(QStringLiteral("Waiting for ratbagd device enumeration"));
        }
    } else {
        m_pendingEnumerationRefreshes = 0;
    }

    reconcileSelection();
    emit stateChanged();
}

void AppController::selectDevice(const QString &objectPath)
{
    m_selectedDevicePath = objectPath;
    m_selectedProfilePath.clear();
    reconcileSelection();
    emit stateChanged();
}

void AppController::selectProfile(const QString &objectPath)
{
    m_selectedProfilePath = objectPath;
    emit stateChanged();
}

void AppController::commitSelectedDevice()
{
    const auto device = selectedDevice();
    if (device.value(QStringLiteral("objectPath")).toString().isEmpty()) {
        setStatusMessage(QStringLiteral("No device selected"));
        emit stateChanged();
        return;
    }

    invokeOperation(QStringLiteral("Applying changes to device…"), [&]() {
        callRemoteMethod(device.value(QStringLiteral("objectPath")).toString(), kDeviceInterface, QStringLiteral("Commit"));
        scheduleRefresh(QStringLiteral("Commit requested; waiting for device sync"));
        QTimer::singleShot(400, this, &AppController::refresh);
        QTimer::singleShot(1200, this, &AppController::refresh);
        QTimer::singleShot(2500, this, &AppController::refresh);
    });
}

void AppController::setProfileName(const QString &profilePath, const QString &name)
{
    invokeOperation(QStringLiteral("Profile name updated"), [&]() {
        setRemoteProperty(profilePath, kProfileInterface, QStringLiteral("Name"), name.trimmed());
        scheduleRefresh(QStringLiteral("Profile name updated"));
    });
}

void AppController::setProfileDisabled(const QString &profilePath, bool disabled)
{
    invokeOperation(QStringLiteral("Profile state updated"), [&]() {
        setRemoteProperty(profilePath, kProfileInterface, QStringLiteral("Disabled"), disabled);
        scheduleRefresh(QStringLiteral("Profile enabled state updated"));
    });
}

void AppController::activateProfile(const QString &profilePath)
{
    invokeOperation(QStringLiteral("Active profile set"), [&]() {
        callRemoteMethod(profilePath, kProfileInterface, QStringLiteral("SetActive"));
        scheduleRefresh(QStringLiteral("Active profile changed"));
    });
}

void AppController::setReportRate(const QString &profilePath, int rate)
{
    invokeOperation(QStringLiteral("Report rate updated"), [&]() {
        setRemoteProperty(profilePath, kProfileInterface, QStringLiteral("ReportRate"), static_cast<uint>(rate));
        scheduleRefresh(QStringLiteral("Report rate updated"));
    });
}

void AppController::setAngleSnapping(const QString &profilePath, bool enabled)
{
    invokeOperation(QStringLiteral("Angle snapping updated"), [&]() {
        setRemoteProperty(profilePath, kProfileInterface, QStringLiteral("AngleSnapping"), enabled ? 1 : 0);
        scheduleRefresh(QStringLiteral("Angle snapping updated"));
    });
}

void AppController::setDebounce(const QString &profilePath, int debounceMs)
{
    invokeOperation(QStringLiteral("Debounce updated"), [&]() {
        setRemoteProperty(profilePath, kProfileInterface, QStringLiteral("Debounce"), debounceMs);
        scheduleRefresh(QStringLiteral("Debounce updated"));
    });
}

void AppController::setResolutionValue(const QString &resolutionPath, const QString &xValue, const QString &yValue)
{
    invokeOperation(QStringLiteral("Resolution DPI updating"), [&]() {
        bool xOk = false;
        const auto xInt = xValue.trimmed().toUInt(&xOk);
        if (!xOk) {
            throw std::runtime_error("X DPI must be a number");
        }

        QVariant value;
        if (yValue.trimmed().isEmpty()) {
            value = QVariant::fromValue(xInt);
        } else {
            bool yOk = false;
            const auto yInt = yValue.trimmed().toUInt(&yOk);
            if (!yOk) {
                throw std::runtime_error("Y DPI must be a number");
            }
            value = makeUIntStruct(xInt, yInt);
        }

        setRemoteProperty(resolutionPath, kResolutionInterface, QStringLiteral("Resolution"), value);
        scheduleRefresh(QStringLiteral("Resolution updated"));
    });
}

void AppController::activateResolution(const QString &resolutionPath)
{
    invokeOperation(QStringLiteral("Active resolution set"), [&]() {
        callRemoteMethod(resolutionPath, kResolutionInterface, QStringLiteral("SetActive"));
        scheduleRefresh(QStringLiteral("Active resolution changed"));
    });
}

void AppController::setDefaultResolution(const QString &resolutionPath)
{
    invokeOperation(QStringLiteral("Default resolution set"), [&]() {
        callRemoteMethod(resolutionPath, kResolutionInterface, QStringLiteral("SetDefault"));
        scheduleRefresh(QStringLiteral("Default resolution changed"));
    });
}

void AppController::setResolutionDisabled(const QString &resolutionPath, bool disabled)
{
    invokeOperation(QStringLiteral("Resolution enabled state updated"), [&]() {
        setRemoteProperty(resolutionPath, kResolutionInterface, QStringLiteral("IsDisabled"), disabled);
        scheduleRefresh(QStringLiteral("Resolution enabled state updated"));
    });
}

void AppController::disableButton(const QString &buttonPath)
{
    invokeOperation(QStringLiteral("Button disabled"), [&]() {
        setRemoteProperty(buttonPath, kButtonInterface, QStringLiteral("Mapping"),
                          makeMappingStruct(kActionTypeNone, QVariant::fromValue(0u)));
        scheduleRefresh(QStringLiteral("Button disabled"));
    });
}

void AppController::setButtonTarget(const QString &buttonPath, int targetButton)
{
    invokeOperation(QStringLiteral("Button remap updated"), [&]() {
        setRemoteProperty(buttonPath, kButtonInterface, QStringLiteral("Mapping"),
                          makeMappingStruct(kActionTypeButton, QVariant::fromValue(static_cast<uint>(targetButton))));
        scheduleRefresh(QStringLiteral("Button remap updated"));
    });
}

void AppController::setButtonSpecial(const QString &buttonPath, int specialValue)
{
    invokeOperation(QStringLiteral("Special action updated"), [&]() {
        setRemoteProperty(buttonPath, kButtonInterface, QStringLiteral("Mapping"),
                          makeMappingStruct(kActionTypeSpecial, QVariant::fromValue(static_cast<uint>(specialValue))));
        scheduleRefresh(QStringLiteral("Button special action updated"));
    });
}

void AppController::setButtonKey(const QString &buttonPath, const QString &keyName)
{
    invokeOperation(QStringLiteral("Key mapping updated"), [&]() {
        const auto keyCode = static_cast<uint>(keyCodeFromName(keyName));
        setRemoteProperty(buttonPath, kButtonInterface, QStringLiteral("Mapping"),
                          makeMappingStruct(kActionTypeKey, QVariant::fromValue(keyCode)));
        scheduleRefresh(QStringLiteral("Button key mapping updated"));
    });
}

void AppController::setButtonMacro(const QString &buttonPath, const QString &macroText)
{
    invokeOperation(QStringLiteral("Macro updated"), [&]() {
        const auto events = parseMacroText(macroText);
        setRemoteProperty(buttonPath, kButtonInterface, QStringLiteral("Mapping"),
                          makeMappingStruct(kActionTypeMacro, makeMacroArray(events)));
        scheduleRefresh(QStringLiteral("Button macro updated"));
    });
}

void AppController::setLedMode(const QString &ledPath, int modeValue)
{
    invokeOperation(QStringLiteral("LED mode updated"), [&]() {
        setRemoteProperty(ledPath, kLedInterface, QStringLiteral("Mode"), static_cast<uint>(modeValue));
        scheduleRefresh(QStringLiteral("LED mode updated"));
    });
}

void AppController::setLedColor(const QString &ledPath, const QString &colorText)
{
    invokeOperation(QStringLiteral("LED color updated"), [&]() {
        const auto color = parseRgb(colorText);
        setRemoteProperty(ledPath, kLedInterface, QStringLiteral("Color"),
                          makeColorStruct(color.red(), color.green(), color.blue()));
        scheduleRefresh(QStringLiteral("LED color updated"));
    });
}

void AppController::setLedEffectDuration(const QString &ledPath, int durationMs)
{
    invokeOperation(QStringLiteral("LED duration updated"), [&]() {
        setRemoteProperty(ledPath, kLedInterface, QStringLiteral("EffectDuration"), static_cast<uint>(durationMs));
        scheduleRefresh(QStringLiteral("LED duration updated"));
    });
}

void AppController::setLedBrightness(const QString &ledPath, int brightness)
{
    invokeOperation(QStringLiteral("LED brightness updated"), [&]() {
        setRemoteProperty(ledPath, kLedInterface, QStringLiteral("Brightness"), static_cast<uint>(brightness));
        scheduleRefresh(QStringLiteral("LED brightness updated"));
    });
}

void AppController::onRefreshTimeout()
{
    refresh();
}

void AppController::onServiceOwnerChanged(const QString &name, const QString &, const QString &)
{
    if (name == kServiceName) {
        scheduleRefresh(QStringLiteral("ratbagd service owner changed"));
    }
}

void AppController::onPropertiesChanged(const QString &, const QVariantMap &, const QStringList &)
{
    scheduleRefresh(QStringLiteral("Property change received from ratbagd"));
}

void AppController::onResync()
{
    scheduleRefresh(QStringLiteral("Device resync received"));
}

QVariantList AppController::listForKey(const QString &key) const
{
    return m_snapshot.value(key).toList();
}

QVariantMap AppController::mapForKey(const QString &key) const
{
    return m_snapshot.value(key).toMap();
}

QVariantMap AppController::emptyDevice() const
{
    return {
        {QStringLiteral("objectPath"), QString()},
        {QStringLiteral("name"), QString()},
        {QStringLiteral("model"), QString()},
        {QStringLiteral("deviceTypeLabel"), QString()},
        {QStringLiteral("firmwareVersion"), QString()},
        {QStringLiteral("profileCount"), 0},
        {QStringLiteral("buttonCount"), 0},
        {QStringLiteral("ledCount"), 0},
        {QStringLiteral("hasDirtyProfiles"), false},
        {QStringLiteral("profiles"), QVariantList()},
    };
}

QVariantMap AppController::emptyProfile() const
{
    return {
        {QStringLiteral("objectPath"), QString()},
        {QStringLiteral("index"), 0},
        {QStringLiteral("name"), QString()},
        {QStringLiteral("canRename"), false},
        {QStringLiteral("disabled"), false},
        {QStringLiteral("isActive"), false},
        {QStringLiteral("isDirty"), false},
        {QStringLiteral("capabilityLabels"), QVariantList()},
        {QStringLiteral("reportRate"), QVariant()},
        {QStringLiteral("reportRates"), QVariantList()},
        {QStringLiteral("angleSnapping"), QVariant()},
        {QStringLiteral("debounce"), QVariant()},
        {QStringLiteral("debounces"), QVariantList()},
        {QStringLiteral("resolutions"), QVariantList()},
        {QStringLiteral("buttons"), QVariantList()},
        {QStringLiteral("leds"), QVariantList()},
    };
}

QVariantMap AppController::unavailableSnapshot(const QString &message) const
{
    return {
        {QStringLiteral("available"), false},
        {QStringLiteral("incompatible"), false},
        {QStringLiteral("apiVersion"), QVariant()},
        {QStringLiteral("expectedApiVersion"), kExpectedApiVersion},
        {QStringLiteral("devices"), QVariantList()},
        {QStringLiteral("errorMessage"), message},
        {QStringLiteral("lastEvent"), m_lastEvent},
    };
}

QVariantMap AppController::buildSnapshot()
{
    if (!m_bus.isConnected()) {
        return unavailableSnapshot(QStringLiteral("System DBus is not available"));
    }

    const auto apiVersionValue = remoteProperty(kRootObjectPath, kManagerInterface, QStringLiteral("APIVersion"));
    const auto apiVersionInt = apiVersionValue.toInt();
    if (apiVersionInt != kExpectedApiVersion) {
        return {
            {QStringLiteral("available"), false},
            {QStringLiteral("incompatible"), true},
            {QStringLiteral("apiVersion"), apiVersionInt},
            {QStringLiteral("expectedApiVersion"), kExpectedApiVersion},
            {QStringLiteral("devices"), QVariantList()},
            {QStringLiteral("errorMessage"),
             QStringLiteral("ratbagd API version %1 is incompatible (expected version %2)")
                 .arg(apiVersionInt)
                 .arg(kExpectedApiVersion)},
            {QStringLiteral("lastEvent"), m_lastEvent},
        };
    }

    QVariantList devicesValue;
    for (const auto &path : toStringList(remoteProperty(kRootObjectPath, kManagerInterface, QStringLiteral("Devices")))) {
        devicesValue.append(buildDevice(path));
    }

    return {
        {QStringLiteral("available"), true},
        {QStringLiteral("incompatible"), false},
        {QStringLiteral("apiVersion"), apiVersionInt},
        {QStringLiteral("expectedApiVersion"), kExpectedApiVersion},
        {QStringLiteral("devices"), devicesValue},
        {QStringLiteral("errorMessage"), QString()},
        {QStringLiteral("lastEvent"), m_lastEvent},
    };
}

QVariantMap AppController::buildDevice(const QString &objectPath)
{
    QVariantList profilesValue;
    for (const auto &profilePath : toStringList(remoteProperty(objectPath, kDeviceInterface, QStringLiteral("Profiles")))) {
        profilesValue.append(buildProfile(profilePath));
    }

    const auto firstProfile = profilesValue.isEmpty() ? QVariantMap{} : profilesValue.constFirst().toMap();
    const auto buttonCount = firstProfile.value(QStringLiteral("buttons")).toList().size();
    const auto ledCount = firstProfile.value(QStringLiteral("leds")).toList().size();

    bool hasDirtyProfiles = false;
    for (const auto &profile : profilesValue) {
        if (profile.toMap().value(QStringLiteral("isDirty")).toBool()) {
            hasDirtyProfiles = true;
            break;
        }
    }

    const auto deviceType = remoteProperty(objectPath, kDeviceInterface, QStringLiteral("DeviceType")).toInt();

    return {
        {QStringLiteral("objectPath"), objectPath},
        {QStringLiteral("name"), remoteProperty(objectPath, kDeviceInterface, QStringLiteral("Name")).toString()},
        {QStringLiteral("model"), remoteProperty(objectPath, kDeviceInterface, QStringLiteral("Model")).toString()},
        {QStringLiteral("deviceType"), deviceType},
        {QStringLiteral("deviceTypeLabel"), deviceTypeLabels().value(deviceType, QStringLiteral("Unknown"))},
        {QStringLiteral("firmwareVersion"), remoteProperty(objectPath, kDeviceInterface, QStringLiteral("FirmwareVersion")).toString()},
        {QStringLiteral("profiles"), profilesValue},
        {QStringLiteral("profileCount"), profilesValue.size()},
        {QStringLiteral("buttonCount"), buttonCount},
        {QStringLiteral("ledCount"), ledCount},
        {QStringLiteral("hasDirtyProfiles"), hasDirtyProfiles},
    };
}

QVariantMap AppController::buildProfile(const QString &objectPath)
{
    QVariantList resolutionsValue;
    for (const auto &resolutionPath : toStringList(remoteProperty(objectPath, kProfileInterface, QStringLiteral("Resolutions")))) {
        resolutionsValue.append(buildResolution(resolutionPath));
    }

    QVariantList buttonsValue;
    for (const auto &buttonPath : toStringList(remoteProperty(objectPath, kProfileInterface, QStringLiteral("Buttons")))) {
        buttonsValue.append(buildButton(buttonPath));
    }

    QVariantList ledsValue;
    for (const auto &ledPath : toStringList(remoteProperty(objectPath, kProfileInterface, QStringLiteral("Leds")))) {
        ledsValue.append(buildLed(ledPath));
    }

    const auto capabilities    = toIntList(remoteProperty(objectPath, kProfileInterface, QStringLiteral("Capabilities")));
    const auto reportRates     = toIntList(remoteProperty(objectPath, kProfileInterface, QStringLiteral("ReportRates")));
    const auto debounceOptions = toIntList(remoteProperty(objectPath, kProfileInterface, QStringLiteral("Debounces")));
    const auto angleSnappingRaw = remoteProperty(objectPath, kProfileInterface, QStringLiteral("AngleSnapping"));
    const auto debounceRaw = remoteProperty(objectPath, kProfileInterface, QStringLiteral("Debounce"));
    const auto name = remoteProperty(objectPath, kProfileInterface, QStringLiteral("Name")).toString();
    const auto index = remoteProperty(objectPath, kProfileInterface, QStringLiteral("Index")).toInt();
    const auto disabled = remoteProperty(objectPath, kProfileInterface, QStringLiteral("Disabled")).toBool();
    const auto isActive = remoteProperty(objectPath, kProfileInterface, QStringLiteral("IsActive")).toBool();
    const auto isDirty = remoteProperty(objectPath, kProfileInterface, QStringLiteral("IsDirty")).toBool();

    QVariant angleSnappingValue;
    if (angleSnappingRaw.isValid() && angleSnappingRaw.toInt() != -1) {
        angleSnappingValue = angleSnappingRaw.toInt() != 0;
    }

    QVariant debounceValue;
    if (debounceRaw.isValid() && debounceRaw.toInt() != -1) {
        debounceValue = debounceRaw.toInt();
    }

    QVariant reportRateValue;
    if (!reportRates.isEmpty()) {
        reportRateValue = remoteProperty(objectPath, kProfileInterface, QStringLiteral("ReportRate")).toInt();
    }

    return {
        {QStringLiteral("objectPath"), objectPath},
        {QStringLiteral("index"), index},
        {QStringLiteral("name"), name},
        {QStringLiteral("canRename"), !name.isEmpty()},
        {QStringLiteral("disabled"), disabled},
        {QStringLiteral("isActive"), isActive},
        {QStringLiteral("isDirty"), isDirty},
        {QStringLiteral("capabilities"), intListToVariantList(capabilities)},
        {QStringLiteral("capabilityLabels"), stringsToVariantList(capabilityLabels(capabilities, profileCapabilityLabels()))},
        {QStringLiteral("reportRate"), reportRateValue},
        {QStringLiteral("reportRates"), intListToVariantList(reportRates)},
        {QStringLiteral("angleSnapping"), angleSnappingValue},
        {QStringLiteral("debounce"), debounceValue},
        {QStringLiteral("debounces"), intListToVariantList(debounceOptions)},
        {QStringLiteral("resolutions"), resolutionsValue},
        {QStringLiteral("buttons"), buttonsValue},
        {QStringLiteral("leds"), ledsValue},
        {QStringLiteral("label"), profileLabel(index, isActive, disabled, isDirty)},
    };
}

QVariantMap AppController::buildResolution(const QString &objectPath)
{
    const auto capabilities    = toIntList(remoteProperty(objectPath, kResolutionInterface, QStringLiteral("Capabilities")));
    const auto resolution      = normalizeResolution(remoteProperty(objectPath, kResolutionInterface, QStringLiteral("Resolution")));
    const auto supportedValues = toIntList(remoteProperty(objectPath, kResolutionInterface, QStringLiteral("Resolutions")));
    const auto index           = remoteProperty(objectPath, kResolutionInterface, QStringLiteral("Index")).toInt();

    return {
        {QStringLiteral("objectPath"), objectPath},
        {QStringLiteral("index"), index},
        {QStringLiteral("capabilities"), intListToVariantList(capabilities)},
        {QStringLiteral("capabilityLabels"), stringsToVariantList(capabilityLabels(capabilities, resolutionCapabilityLabels()))},
        {QStringLiteral("supportsSeparateXY"), capabilities.contains(1) || resolution.size() == 2},
        {QStringLiteral("canDisable"), capabilities.contains(2)},
        {QStringLiteral("isActive"),   remoteProperty(objectPath, kResolutionInterface, QStringLiteral("IsActive")).toBool()},
        {QStringLiteral("isDefault"),  remoteProperty(objectPath, kResolutionInterface, QStringLiteral("IsDefault")).toBool()},
        {QStringLiteral("isDisabled"), remoteProperty(objectPath, kResolutionInterface, QStringLiteral("IsDisabled")).toBool()},
        {QStringLiteral("resolution"),      resolution},
        {QStringLiteral("supportedValues"), intListToVariantList(supportedValues)},
        {QStringLiteral("displayValue"),    formatResolution(resolution)},
        {QStringLiteral("label"), QStringLiteral("Slot %1 - %2").arg(index).arg(formatResolution(resolution))},
    };
}

QVariantMap AppController::buildButton(const QString &objectPath)
{
    const auto actionTypes = toIntList(remoteProperty(objectPath, kButtonInterface, QStringLiteral("ActionTypes")));
    const auto mapping = toVariantList(remoteProperty(objectPath, kButtonInterface, QStringLiteral("Mapping")));
    const auto actionType = mapping.isEmpty() ? static_cast<int>(kActionTypeNone) : mapping.at(0).toInt();
    const auto payload = mapping.size() > 1 ? mapping.at(1) : QVariant{};

    QVariant mappingButton;
    QVariant specialValue;
    QString specialLabel;
    QVariant keyCode;
    QString keyName;
    QVariantList macroEvents;
    QString macroText;

    if (actionType == static_cast<int>(kActionTypeButton)) {
        mappingButton = payload.toInt();
    } else if (actionType == static_cast<int>(kActionTypeSpecial)) {
        specialValue = payload.toInt();
        specialLabel = specialActionLabels().value(payload.toInt(), QStringLiteral("Special %1").arg(payload.toInt()));
    } else if (actionType == static_cast<int>(kActionTypeKey)) {
        keyCode = payload.toInt();
        keyName = keyNameFromCode(payload.toInt());
    } else if (actionType == static_cast<int>(kActionTypeMacro)) {
        macroEvents = toVariantList(payload);
        macroText = formatMacroEvents(macroEvents);
    }

    QVariantList actionTypeOptionsValue;
    const auto labels = actionTypeLabels();
    for (const auto type : actionTypes) {
        if (type == static_cast<int>(kActionTypeUnknown)) {
            continue;
        }
        actionTypeOptionsValue.append(optionMap(type, labels.value(type, QStringLiteral("Unknown"))));
    }

    QString displayValue = labels.value(actionType, QStringLiteral("Unknown"));
    if (actionType == static_cast<int>(kActionTypeNone)) {
        displayValue = QStringLiteral("Disabled");
    } else if (actionType == static_cast<int>(kActionTypeButton) && mappingButton.isValid()) {
        displayValue = QStringLiteral("Button %1").arg(mappingButton.toInt());
    } else if (actionType == static_cast<int>(kActionTypeSpecial) && !specialLabel.isEmpty()) {
        displayValue = specialLabel;
    } else if (actionType == static_cast<int>(kActionTypeKey) && !keyName.isEmpty()) {
        displayValue = keyName;
    } else if (actionType == static_cast<int>(kActionTypeMacro)) {
        displayValue = macroText.isEmpty() ? QStringLiteral("Macro") : macroText;
    }

    const auto index = remoteProperty(objectPath, kButtonInterface, QStringLiteral("Index")).toInt();
    return {
        {QStringLiteral("objectPath"), objectPath},
        {QStringLiteral("index"), index},
        {QStringLiteral("actionType"), actionType},
        {QStringLiteral("actionTypeLabel"), labels.value(actionType, QStringLiteral("Unknown"))},
        {QStringLiteral("actionTypes"), intListToVariantList(actionTypes)},
        {QStringLiteral("actionTypeOptions"), actionTypeOptionsValue},
        {QStringLiteral("mappingButton"), mappingButton},
        {QStringLiteral("specialValue"), specialValue},
        {QStringLiteral("specialLabel"), specialLabel},
        {QStringLiteral("keyCode"), keyCode},
        {QStringLiteral("keyName"), keyName},
        {QStringLiteral("macroEvents"), macroEventMaps(macroEvents)},
        {QStringLiteral("macroText"), macroText},
        {QStringLiteral("displayValue"), displayValue},
        {QStringLiteral("label"), QStringLiteral("Button %1 - %2").arg(index).arg(displayValue)},
    };
}

QVariantMap AppController::buildLed(const QString &objectPath)
{
    const auto supportedModes = toIntList(remoteProperty(objectPath, kLedInterface, QStringLiteral("Modes")));
    QVariantList modeOptionsValue;
    const auto labels = ledModeLabels();
    for (const auto mode : supportedModes) {
        modeOptionsValue.append(optionMap(mode, labels.value(mode, QStringLiteral("Unknown"))));
    }

    const auto color = toVariantList(remoteProperty(objectPath, kLedInterface, QStringLiteral("Color")));
    const auto mode = remoteProperty(objectPath, kLedInterface, QStringLiteral("Mode")).toInt();
    const auto colorDepth = remoteProperty(objectPath, kLedInterface, QStringLiteral("ColorDepth")).toInt();
    const auto index = remoteProperty(objectPath, kLedInterface, QStringLiteral("Index")).toInt();

    return {
        {QStringLiteral("objectPath"), objectPath},
        {QStringLiteral("index"), index},
        {QStringLiteral("mode"), mode},
        {QStringLiteral("modeLabel"), labels.value(mode, QStringLiteral("Unknown"))},
        {QStringLiteral("modeOptions"), modeOptionsValue},
        {QStringLiteral("supportedModes"), intListToVariantList(supportedModes)},
        {QStringLiteral("color"), color},
        {QStringLiteral("colorHex"), rgbToHex(color)},
        {QStringLiteral("colorDepth"), colorDepth},
        {QStringLiteral("colorDepthLabel"), colorDepthLabels().value(colorDepth, QStringLiteral("Unknown"))},
        {QStringLiteral("effectDuration"), remoteProperty(objectPath, kLedInterface, QStringLiteral("EffectDuration")).toInt()},
        {QStringLiteral("brightness"), remoteProperty(objectPath, kLedInterface, QStringLiteral("Brightness")).toInt()},
        {QStringLiteral("label"), QStringLiteral("LED %1 - %2").arg(index).arg(labels.value(mode, QStringLiteral("Unknown")))},
    };
}

QVariant AppController::remoteProperty(const QString &objectPath, const QString &interfaceName, const QString &propertyName) const
{
    QDBusInterface interface(kServiceName, objectPath, kPropertiesInterface, m_bus);
    QDBusReply<QDBusVariant> reply = interface.call(QStringLiteral("Get"), interfaceName, propertyName);
    if (!reply.isValid()) {
        throw std::runtime_error(reply.error().message().toStdString());
    }

    const auto rawValue = reply.value().variant();

    // ratbag returns several properties as typed DBus containers that require
    // interface-specific decoding before they can be used as plain QVariants.
    if ((interfaceName == kManagerInterface && propertyName == QStringLiteral("Devices"))
        || (interfaceName == kDeviceInterface && propertyName == QStringLiteral("Profiles"))
        || (interfaceName == kProfileInterface && (propertyName == QStringLiteral("Resolutions")
                                                   || propertyName == QStringLiteral("Buttons")
                                                   || propertyName == QStringLiteral("Leds")))) {
        return objectPathListToVariantList(qdbus_cast<QList<QDBusObjectPath>>(rawValue));
    }

    if ((interfaceName == kProfileInterface && (propertyName == QStringLiteral("Capabilities")
                                                || propertyName == QStringLiteral("ReportRates")
                                                || propertyName == QStringLiteral("Debounces")))
        || (interfaceName == kResolutionInterface && (propertyName == QStringLiteral("Capabilities")
                                                      || propertyName == QStringLiteral("Resolutions")))
        || (interfaceName == kButtonInterface && propertyName == QStringLiteral("ActionTypes"))
        || (interfaceName == kLedInterface && propertyName == QStringLiteral("Modes"))) {
        return uintListToVariantList(qdbus_cast<QList<uint>>(rawValue));
    }

    if (interfaceName == kResolutionInterface && propertyName == QStringLiteral("Resolution")) {
        return decodeResolutionValue(rawValue);
    }

    if (interfaceName == kButtonInterface && propertyName == QStringLiteral("Mapping")) {
        return decodeButtonMappingValue(rawValue);
    }

    if (interfaceName == kLedInterface && propertyName == QStringLiteral("Color")) {
        return decodeLedColorValue(rawValue);
    }

    return unwrapVariant(rawValue);
}

void AppController::setRemoteProperty(const QString &objectPath, const QString &interfaceName, const QString &propertyName, const QVariant &value)
{
    QDBusInterface interface(kServiceName, objectPath, kPropertiesInterface, m_bus);
    const auto reply = interface.call(QStringLiteral("Set"), interfaceName, propertyName, QVariant::fromValue(QDBusVariant(value)));
    if (reply.type() == QDBusMessage::ErrorMessage) {
        throw std::runtime_error(reply.errorMessage().toStdString());
    }
}

QVariant AppController::callRemoteMethod(const QString &objectPath, const QString &interfaceName, const QString &methodName, const QVariantList &arguments) const
{
    QDBusInterface interface(kServiceName, objectPath, interfaceName, m_bus);
    const auto reply = interface.callWithArgumentList(QDBus::Block, methodName, arguments);
    if (reply.type() == QDBusMessage::ErrorMessage) {
        throw std::runtime_error(reply.errorMessage().toStdString());
    }
    if (reply.arguments().isEmpty()) {
        return {};
    }
    return unwrapVariant(reply.arguments().constFirst());
}

bool AppController::serviceHasOwner() const
{
    QDBusInterface interface(kDbusInterface, kDbusPath, kDbusInterface, m_bus);
    QDBusReply<bool> reply = interface.call(QStringLiteral("NameHasOwner"), kServiceName);
    return reply.isValid() && reply.value();
}

void AppController::scheduleRefresh(const QString &reason)
{
    m_lastEvent = reason;
    if (!m_refreshTimer.isActive()) {
        m_refreshTimer.start(150);
    }
}

void AppController::setStatusMessage(const QString &message)
{
    m_statusMessage = message;
}

void AppController::reconcileSelection()
{
    const auto deviceList = devices();
    if (findByObjectPath(deviceList, m_selectedDevicePath, emptyDevice()).value(QStringLiteral("objectPath")).toString().isEmpty()) {
        m_selectedDevicePath.clear();
    }
    if (m_selectedDevicePath.isEmpty() && !deviceList.isEmpty()) {
        m_selectedDevicePath = deviceList.constFirst().toMap().value(QStringLiteral("objectPath")).toString();
    }

    const auto profileList = profiles();
    if (findByObjectPath(profileList, m_selectedProfilePath, emptyProfile()).value(QStringLiteral("objectPath")).toString().isEmpty()) {
        m_selectedProfilePath.clear();
    }
    if (m_selectedProfilePath.isEmpty() && !profileList.isEmpty()) {
        for (const auto &profileValue : profileList) {
            const auto profile = profileValue.toMap();
            if (profile.value(QStringLiteral("isActive")).toBool()) {
                m_selectedProfilePath = profile.value(QStringLiteral("objectPath")).toString();
                return;
            }
        }
        m_selectedProfilePath = profileList.constFirst().toMap().value(QStringLiteral("objectPath")).toString();
    }
}

QVariantMap AppController::findByObjectPath(const QVariantList &list, const QString &objectPath, const QVariantMap &fallback) const
{
    for (const auto &entry : list) {
        const auto map = entry.toMap();
        if (map.value(QStringLiteral("objectPath")).toString() == objectPath) {
            return map;
        }
    }
    return fallback;
}

void AppController::invokeOperation(const QString &successMessage, const std::function<void()> &operation)
{
    try {
        operation();
        setStatusMessage(successMessage);
    } catch (const std::exception &exception) {
        setStatusMessage(QString::fromUtf8(exception.what()));
    }
    emit stateChanged();
}
