import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    required property QtObject appState
    width: 1280
    height: 800
    minimumWidth: 900
    minimumHeight: 600
    visible: true
    title: "Ratatouille"
    color: th.bg

    // ── System color scheme detection ────────────────────────────────────
    // Application.styleHints.colorScheme (Qt 6.5+) is the reliable API;
    // fall back to SystemPalette window lightness as secondary heuristic.
    SystemPalette { id: _sysPal; colorGroup: SystemPalette.Active }

    // ── Theme ────────────────────────────────────────────────────────────
    QtObject {
        id: th
        readonly property bool dark: {
            var s = Application.styleHints.colorScheme
            if (s === Qt.ColorScheme.Dark)  return true
            if (s === Qt.ColorScheme.Light) return false
            return _sysPal.window.hslLightness < 0.5   // fallback
        }

        // Backgrounds
        readonly property color bg:       dark ? "#0f172a"  : "#f1f5f9"
        readonly property color panel:    dark ? "#1e293b"  : "#ffffff"
        readonly property color border:   dark ? "#334155"  : "#cbd5e1"

        // Accent (indigo)
        readonly property color accent:    dark ? "#6366f1" : "#4f46e5"
        readonly property color accentDim: dark ? "#4f46e5" : "#4338ca"

        // Text  (raised in dark mode for proper WCAG AA contrast)
        readonly property color text:      dark ? "#f1f5f9" : "#0f172a"
        readonly property color textMuted: dark ? "#cbd5e1" : "#475569"
        readonly property color textDim:   dark ? "#94a3b8" : "#64748b"

        // Semantic (lighter in dark mode for contrast on dark backgrounds)
        readonly property color success: dark ? "#4ade80" : "#16a34a"
        readonly property color warning: dark ? "#fbbf24" : "#d97706"
        readonly property color error:   dark ? "#f87171" : "#dc2626"

        // Hover overlay — white tint on dark, dark tint on light
        readonly property color hover:   dark ? "#ffffff0a" : "#00000009"
        readonly property color hoverMd: dark ? "#ffffff14" : "#00000012"

        // Option button surface — distinct from panel, usable as button bg
        // Dark: Slate-700 on Slate-800 panel; Light: Slate-200 on white panel
        readonly property color optionBg: dark ? "#334155" : "#e2e8f0"

        readonly property int   radius:   8
        readonly property int   radiusSm: 4
    }

    // ── State ────────────────────────────────────────────────────────────
    property int  _tabIdx:            0
    property int  currentButtonIndex: 0
    property int  currentLedIndex:    0
    property int  selectedActionType: -1
    property var  currentButton:      _getBtn(currentButtonIndex)
    property var  currentLed:         _getLed(currentLedIndex)

    onCurrentButtonChanged: {
        selectedActionType = currentButton ? currentButton.actionType : -1
    }

    // ── Tab model ────────────────────────────────────────────────────────
    property var visibleTabs: {
        var list = []
        list.push({ id: "info",        label: "Device Info" })
        if (!appState.available) return list
        var p = appState.selectedProfile
        if (p && p.objectPath) {
            list.push({ id: "profile", label: "Profile" })
            var hasPerf = (p.reportRates && p.reportRates.length > 0)
                       || (p.angleSnapping !== null && p.angleSnapping !== undefined)
                       || (p.debounces && p.debounces.length > 0)
            if (hasPerf) list.push({ id: "performance", label: "Performance" })
        }
        if (appState.resolutions && appState.resolutions.length > 0)
            list.push({ id: "resolutions", label: "Resolutions" })
        if (appState.buttons && appState.buttons.length > 0)
            list.push({ id: "buttons", label: "Buttons" })
        if (appState.leds && appState.leds.length > 0)
            list.push({ id: "leds", label: "LEDs" })
        list.push({ id: "diagnostics", label: "Diagnostics" })
        return list
    }

    property string currentTabId: {
        var i = Math.max(0, Math.min(_tabIdx, visibleTabs.length - 1))
        return visibleTabs.length > 0 ? visibleTabs[i].id : "info"
    }

    onVisibleTabsChanged: { if (_tabIdx >= visibleTabs.length) _tabIdx = 0 }

    // ── Helpers ──────────────────────────────────────────────────────────
    function _getBtn(idx) {
        if (!appState || !appState.buttons || appState.buttons.length === 0) return null
        var i = (idx < 0 || idx >= appState.buttons.length) ? 0 : idx
        return appState.buttons[i]
    }
    function _getLed(idx) {
        if (!appState || !appState.leds || appState.leds.length === 0) return null
        var i = (idx < 0 || idx >= appState.leds.length) ? 0 : idx
        return appState.leds[i]
    }
    function _optIdx(options, value) {
        if (!options) return 0
        for (var i = 0; i < options.length; ++i) {
            if (options[i].value === value) return i
        }
        return 0
    }

    // Returns marker objects {frac, label} for common DPI values present in sv
    function _dpiMarkers(sv) {
        var common = [600, 800, 1000, 1200, 2000, 4000, 8000, 16000]
        var out = []
        for (var i = 0; i < sv.length; i++) {
            if (common.indexOf(sv[i]) >= 0) {
                out.push({
                    frac:  sv.length > 1 ? i / (sv.length - 1) : 0.5,
                    label: sv[i] >= 1000 ? (sv[i] / 1000) + "k" : sv[i].toString()
                })
            }
        }
        return out
    }

    // ── Header ───────────────────────────────────────────────────────────
    header: ToolBar {
        height: 52
        background: Rectangle {
            color: th.panel
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: 1
                color: th.border
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 12
            spacing: 12

            Label {
                text: "Ratatouille"
                font.pixelSize: 18; font.bold: true; color: th.text
            }

            // ratbagd status chip
            Rectangle {
                radius: 12
                color: appState.available
                    ? Qt.rgba(th.success.r, th.success.g, th.success.b, 0.15)
                    : Qt.rgba(th.error.r,   th.error.g,   th.error.b,   0.15)
                border.color: appState.available ? th.success : th.error
                border.width: 1
                Layout.preferredHeight: 26
                implicitWidth: _stLbl.implicitWidth + 20
                Label {
                    id: _stLbl
                    anchors.centerIn: parent
                    color: appState.available ? th.success : th.error
                    font.pixelSize: 12
                    text: appState.available
                        ? ("ratbagd \u00b7 API " + appState.apiVersion)
                        : "ratbagd unavailable"
                }
            }

            // Incompatible chip
            Rectangle {
                visible: appState.incompatible
                radius: 12
                color: Qt.rgba(th.warning.r, th.warning.g, th.warning.b, 0.15)
                border.color: th.warning; border.width: 1
                Layout.preferredHeight: 26
                implicitWidth: _incompat.implicitWidth + 20
                Label {
                    id: _incompat
                    anchors.centerIn: parent
                    color: th.warning; font.pixelSize: 12
                    text: "Expected API " + appState.expectedApiVersion
                }
            }

            Label {
                Layout.fillWidth: true
                text: appState.statusMessage
                color: th.textMuted; font.pixelSize: 12; elide: Text.ElideRight
            }

            ToolButton {
                implicitWidth: 36; implicitHeight: 36
                onClicked: appState.refresh()
                ToolTip.text: "Refresh"; ToolTip.visible: hovered; ToolTip.delay: 700
                contentItem: Label {
                    text: "\u21bb"; font.pixelSize: 18; color: th.textMuted
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: th.radiusSm
                    color: parent.hovered ? th.hoverMd : "transparent"
                }
            }

            Button {
                id: _applyBtn
                enabled: appState.commitEnabled
                implicitWidth: 80; implicitHeight: 34
                onClicked: appState.commitSelectedDevice()
                background: Rectangle {
                    radius: th.radiusSm
                    color: _applyBtn.enabled
                        ? (_applyBtn.pressed ? th.accentDim : th.accent)
                        : th.border
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                contentItem: Label {
                    text: "Apply"
                    font.pixelSize: 13; font.bold: true
                    color: _applyBtn.enabled ? "white" : th.textDim
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    // ── Root column ──────────────────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Error banner
        Rectangle {
            Layout.fillWidth: true
            height: _errLbl.implicitHeight + 16
            visible: appState.errorMessage.length > 0
            color: Qt.rgba(th.error.r, th.error.g, th.error.b, 0.15)
            Rectangle {
                anchors.bottom: parent.bottom; width: parent.width; height: 1
                color: th.error; opacity: 0.4
            }
            Label {
                id: _errLbl
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                anchors.leftMargin: 16; anchors.rightMargin: 16
                text: "\u26a0  " + appState.errorMessage
                color: th.error; wrapMode: Text.Wrap; font.pixelSize: 13
            }
        }

        // ── Main row ─────────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // ── Sidebar ──────────────────────────────────────────────────
            Rectangle {
                Layout.preferredWidth: 256
                Layout.fillHeight: true
                color: th.panel

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Label {
                        text: "DEVICES"
                        font.pixelSize: 10; font.bold: true
                        color: th.textDim; leftPadding: 4
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(
                            Math.max(appState.devices.length, 1) * 64 + 8, 180)
                        color: th.bg; radius: th.radius
                        border.color: th.border; border.width: 1
                        clip: true

                        ListView {
                            anchors.fill: parent; anchors.margins: 4
                            model: appState.devices; clip: true
                            delegate: ItemDelegate {
                                required property var modelData
                                width: ListView.view.width
                                highlighted: appState.selectedDevice.objectPath === modelData.objectPath
                                background: Rectangle {
                                    radius: th.radiusSm
                                    color: parent.highlighted
                                        ? Qt.rgba(th.accent.r, th.accent.g, th.accent.b, 0.15)
                                        : (parent.hovered ? th.hover : "transparent")
                                }
                                contentItem: Column {
                                    spacing: 2; topPadding: 6; bottomPadding: 6; leftPadding: 6
                                    Label { text: modelData.name; font.pixelSize: 13; font.bold: true; color: th.text }
                                    Label { text: modelData.model; font.pixelSize: 11; color: th.textMuted }
                                    Label {
                                        text: modelData.hasDirtyProfiles ? "\u25cf Unsaved changes" : modelData.deviceTypeLabel
                                        font.pixelSize: 11
                                        color: modelData.hasDirtyProfiles ? th.warning : th.textDim
                                    }
                                }
                                onClicked: appState.selectDevice(modelData.objectPath)
                            }
                        }
                    }

                    Label {
                        text: "PROFILES"
                        font.pixelSize: 10; font.bold: true
                        color: th.textDim; leftPadding: 4
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: th.bg; radius: th.radius
                        border.color: th.border; border.width: 1
                        clip: true

                        ListView {
                            anchors.fill: parent; anchors.margins: 4
                            model: appState.profiles; clip: true
                            delegate: ItemDelegate {
                                required property var modelData
                                width: ListView.view.width
                                highlighted: appState.selectedProfile.objectPath === modelData.objectPath
                                background: Rectangle {
                                    radius: th.radiusSm
                                    color: parent.highlighted
                                        ? Qt.rgba(th.accent.r, th.accent.g, th.accent.b, 0.15)
                                        : (parent.hovered ? th.hover : "transparent")
                                }
                                contentItem: Item {
                                    implicitHeight: _profRow.implicitHeight + 12
                                    RowLayout {
                                    id: _profRow
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                    anchors.leftMargin: 4
                                    spacing: 8
                                    Rectangle {
                                        width: 3; height: 32; radius: 2
                                        color: modelData.isActive ? th.accent : "transparent"
                                    }
                                    Column {
                                        spacing: 2
                                        Label {
                                            text: modelData.label
                                            font.pixelSize: 13; font.bold: modelData.isActive
                                            color: th.text
                                        }
                                        Label {
                                            text: modelData.name.length > 0 ? modelData.name : "Unnamed"
                                            font.pixelSize: 11; color: th.textMuted
                                        }
                                    }
                                    } // RowLayout _profRow
                                } // Item contentItem
                                onClicked: appState.selectProfile(modelData.objectPath)
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: th.border }

            // ── Content area ─────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Custom tab strip
                Rectangle {
                    Layout.fillWidth: true
                    height: 44
                    color: th.panel
                    Rectangle {
                        anchors.bottom: parent.bottom; width: parent.width; height: 1
                        color: th.border
                    }
                    Row {
                        anchors.fill: parent; anchors.leftMargin: 8
                        Repeater {
                            model: root.visibleTabs
                            delegate: Item {
                                required property var modelData
                                required property int index
                                property bool active: root._tabIdx === index
                                height: 44
                                width: _tlbl.implicitWidth + 28

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width; height: 2
                                    color: parent.active ? th.accent : "transparent"
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                                MouseArea {
                                    id: _tma; anchors.fill: parent
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root._tabIdx = index
                                }
                                Label {
                                    id: _tlbl; anchors.centerIn: parent
                                    text: modelData.label; font.pixelSize: 13
                                    font.bold: parent.active
                                    color: parent.active ? th.text
                                         : (_tma.containsMouse ? th.textMuted : th.textDim)
                                    Behavior on color { ColorAnimation { duration: 80 } }
                                }
                            }
                        }
                    }
                }

                // ── Pages ─────────────────────────────────────────────────
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // ── Device Info ───────────────────────────────────────
                    Item {
                        id: infoPage
                        anchors.fill: parent
                        visible: root.currentTabId === "info"

                        ScrollView {
                            anchors.fill: parent; contentWidth: availableWidth; clip: true
                            ColumnLayout {
                                width: infoPage.width - 48
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top; anchors.topMargin: 24
                                spacing: 20

                                // Placeholder when no device
                                Item {
                                    visible: !appState.available || appState.devices.length === 0
                                    Layout.fillWidth: true; height: 140
                                    ColumnLayout {
                                        anchors.centerIn: parent; spacing: 8
                                        Label {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: appState.available ? "No devices found" : "Waiting for ratbagd\u2026"
                                            font.pixelSize: 16; color: th.textMuted
                                        }
                                        Label {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: appState.available
                                                ? "Connect a supported mouse and click Refresh."
                                                : "Start ratbagd and click Refresh."
                                            font.pixelSize: 13; color: th.textDim
                                        }
                                    }
                                }

                                // Device info card
                                Rectangle {
                                    visible: appState.selectedDevice.objectPath !== undefined
                                          && appState.selectedDevice.objectPath !== ""
                                    Layout.fillWidth: true
                                    color: th.panel; radius: th.radius
                                    border.color: th.border; border.width: 1
                                    implicitHeight: _dic.implicitHeight + 32

                                    ColumnLayout {
                                        id: _dic
                                        anchors { left: parent.left; right: parent.right; top: parent.top }
                                        anchors.margins: 20; spacing: 4

                                        Label {
                                            text: appState.selectedDevice.name || "Unknown device"
                                            font.pixelSize: 20; font.bold: true; color: th.text
                                        }
                                        Label {
                                            text: appState.selectedDevice.model || ""
                                            font.pixelSize: 13; color: th.textMuted; bottomPadding: 12
                                        }

                                        GridLayout {
                                            columns: 5; columnSpacing: 32; rowSpacing: 16
                                            Layout.fillWidth: true
                                            Repeater {
                                                model: [
                                                    { label: "Type",     value: appState.selectedDevice.deviceTypeLabel || "\u2014" },
                                                    { label: "Firmware", value: appState.selectedDevice.firmwareVersion || "n/a" },
                                                    { label: "Profiles", value: (appState.selectedDevice.profileCount || 0).toString() },
                                                    { label: "Buttons",  value: (appState.selectedDevice.buttonCount  || 0).toString() },
                                                    { label: "LEDs",     value: (appState.selectedDevice.ledCount     || 0).toString() },
                                                ]
                                                delegate: ColumnLayout {
                                                    required property var modelData
                                                    spacing: 4
                                                    Label { text: modelData.label; font.pixelSize: 11; color: th.textDim }
                                                    Label { text: modelData.value; font.pixelSize: 15; font.bold: true; color: th.text }
                                                }
                                            }
                                        }
                                    }
                                }

                                Item { height: 24 }
                            }
                        }
                    }

                    // ── Profile ───────────────────────────────────────────
                    Item {
                        id: profilePage
                        anchors.fill: parent
                        visible: root.currentTabId === "profile"

                        ScrollView {
                            anchors.fill: parent; contentWidth: availableWidth; clip: true
                            ColumnLayout {
                                width: profilePage.width - 48
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top; anchors.topMargin: 24
                                spacing: 16

                                Rectangle {
                                    Layout.fillWidth: true
                                    color: th.panel; radius: th.radius
                                    border.color: th.border; border.width: 1
                                    implicitHeight: _prc.implicitHeight + 28

                                    ColumnLayout {
                                        id: _prc
                                        anchors { left: parent.left; right: parent.right; top: parent.top }
                                        anchors.margins: 16; spacing: 12

                                        Label { text: "PROFILE SETTINGS"; font.pixelSize: 10; font.bold: true; color: th.textDim }

                                        RowLayout {
                                            spacing: 10; Layout.fillWidth: true
                                            TextField {
                                                id: _pnf
                                                Layout.fillWidth: true
                                                placeholderText: "Profile name"
                                                text: appState.selectedProfile.name || ""
                                                enabled: appState.selectedProfile.canRename
                                                onEditingFinished: appState.setProfileName(
                                                    appState.selectedProfile.objectPath, text)
                                                Connections {
                                                    target: appState
                                                    function onStateChanged() {
                                                        if (!_pnf.activeFocus)
                                                            _pnf.text = appState.selectedProfile.name || ""
                                                    }
                                                }
                                            }
                                            Button {
                                                visible: !appState.selectedProfile.isActive
                                                text: "Make Active"
                                                onClicked: appState.activateProfile(appState.selectedProfile.objectPath)
                                                background: Rectangle {
                                                    radius: th.radiusSm; color: parent.pressed ? th.accentDim : "transparent"
                                                    border.color: th.accent; border.width: 1
                                                }
                                                contentItem: Label {
                                                    text: "Make Active"; color: th.accent; font.pixelSize: 13
                                                    horizontalAlignment: Text.AlignHCenter
                                                }
                                            }
                                        }

                                        RowLayout {
                                            spacing: 16
                                            Switch {
                                                text: "Profile enabled"
                                                checked: appState.selectedProfile ? !appState.selectedProfile.disabled : false
                                                onClicked: appState.setProfileDisabled(
                                                    appState.selectedProfile.objectPath, !checked)
                                                contentItem: Label {
                                                    leftPadding: parent.indicator ? parent.indicator.width + parent.spacing : 0
                                                    text: parent.text; color: th.text; font.pixelSize: 13
                                                    verticalAlignment: Text.AlignVCenter
                                                }
                                            }
                                            Rectangle {
                                                visible: appState.selectedProfile.isDirty
                                                radius: 10; color: Qt.rgba(th.warning.r, th.warning.g, th.warning.b, 0.15)
                                                border.color: th.warning; border.width: 1
                                                implicitWidth: _dirtylbl.implicitWidth + 16; implicitHeight: 24
                                                Label {
                                                    id: _dirtylbl; anchors.centerIn: parent
                                                    text: "Unsaved changes"; color: th.warning; font.pixelSize: 11
                                                }
                                            }
                                        }

                                        Label {
                                            visible: appState.selectedProfile.capabilityLabels
                                                  && appState.selectedProfile.capabilityLabels.length > 0
                                            text: "Capabilities: " + (appState.selectedProfile.capabilityLabels
                                                ? appState.selectedProfile.capabilityLabels.join(" \u00b7 ") : "")
                                            font.pixelSize: 12; color: th.textDim; wrapMode: Text.Wrap
                                        }
                                    }
                                }
                                Item { height: 8 }
                            }
                        }
                    }

                    // ── Performance ───────────────────────────────────────
                    Item {
                        id: perfPage
                        anchors.fill: parent
                        visible: root.currentTabId === "performance"

                        ScrollView {
                            anchors.fill: parent; contentWidth: availableWidth; clip: true
                            ColumnLayout {
                                width: perfPage.width - 48
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top; anchors.topMargin: 24
                                spacing: 16

                                // Report rate card
                                Rectangle {
                                    visible: appState.selectedProfile.reportRates
                                          && appState.selectedProfile.reportRates.length > 0
                                    Layout.fillWidth: true
                                    color: th.panel; radius: th.radius
                                    border.color: th.border; border.width: 1
                                    implicitHeight: _rrc.implicitHeight + 28

                                    ColumnLayout {
                                        id: _rrc
                                        anchors { left: parent.left; right: parent.right; top: parent.top }
                                        anchors.margins: 16; spacing: 10

                                        Label { text: "POLLING RATE"; font.pixelSize: 10; font.bold: true; color: th.textDim }

                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: appState.selectedProfile.reportRates || []
                                                Button {
                                                    required property int modelData
                                                    property bool isOn: appState.selectedProfile.reportRate === modelData
                                                    text: modelData + " Hz"
                                                    onClicked: appState.setReportRate(
                                                        appState.selectedProfile.objectPath, modelData)
                                                    background: Rectangle {
                                                        radius: th.radiusSm
                                                        color: parent.isOn ? th.accent : (parent.pressed ? th.accentDim : th.optionBg)
                                                        border.color: parent.isOn ? th.accent : "transparent"; border.width: parent.isOn ? 2 : 0
                                                    }
                                                    contentItem: Label {
                                                        text: parent.text; color: parent.isOn ? "white" : th.text
                                                        font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Angle snapping card
                                Rectangle {
                                    visible: appState.selectedProfile.angleSnapping !== null
                                          && appState.selectedProfile.angleSnapping !== undefined
                                    Layout.fillWidth: true
                                    color: th.panel; radius: th.radius
                                    border.color: th.border; border.width: 1
                                    implicitHeight: _asr.implicitHeight + 28

                                    RowLayout {
                                        id: _asr
                                        anchors { left: parent.left; right: parent.right; top: parent.top }
                                        anchors.margins: 16; spacing: 16

                                        ColumnLayout {
                                            spacing: 2
                                            Label { text: "ANGLE SNAPPING"; font.pixelSize: 10; font.bold: true; color: th.textDim }
                                            Label { text: "Straightens diagonal movements"; font.pixelSize: 12; color: th.textMuted }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Switch {
                                            checked: !!appState.selectedProfile.angleSnapping
                                            onClicked: appState.setAngleSnapping(
                                                appState.selectedProfile.objectPath, checked)
                                        }
                                    }
                                }

                                // Debounce card
                                Rectangle {
                                    visible: appState.selectedProfile.debounces
                                          && appState.selectedProfile.debounces.length > 0
                                    Layout.fillWidth: true
                                    color: th.panel; radius: th.radius
                                    border.color: th.border; border.width: 1
                                    implicitHeight: _dbc.implicitHeight + 28

                                    ColumnLayout {
                                        id: _dbc
                                        anchors { left: parent.left; right: parent.right; top: parent.top }
                                        anchors.margins: 16; spacing: 10

                                        Label { text: "DEBOUNCE"; font.pixelSize: 10; font.bold: true; color: th.textDim }

                                        Flow {
                                            Layout.fillWidth: true; spacing: 8
                                            Repeater {
                                                model: appState.selectedProfile.debounces || []
                                                Button {
                                                    required property int modelData
                                                    property bool isOn: appState.selectedProfile.debounce === modelData
                                                    text: modelData + " ms"
                                                    onClicked: appState.setDebounce(
                                                        appState.selectedProfile.objectPath, modelData)
                                                    background: Rectangle {
                                                        radius: th.radiusSm
                                                        color: parent.isOn ? th.accent : (parent.pressed ? th.accentDim : th.optionBg)
                                                        border.color: parent.isOn ? th.accent : "transparent"; border.width: parent.isOn ? 2 : 0
                                                    }
                                                    contentItem: Label {
                                                        text: parent.text; color: parent.isOn ? "white" : th.text
                                                        font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Item { height: 8 }
                            }
                        }
                    }

                    // ── Resolutions ───────────────────────────────────────
                    Item {
                        id: resPage
                        anchors.fill: parent
                        visible: root.currentTabId === "resolutions"

                        ScrollView {
                            anchors.fill: parent; contentWidth: availableWidth; clip: true
                            ColumnLayout {
                                width: resPage.width - 48
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top; anchors.topMargin: 24
                                spacing: 12

                                Repeater {
                                    model: appState.resolutions

                                    Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        color: th.panel; radius: th.radius
                                        border.color: modelData.isActive ? th.accent : th.border
                                        border.width: modelData.isActive ? 2 : 1
                                        implicitHeight: _rcc.implicitHeight + 28

                                        property var sv: modelData.supportedValues || []
                                        property int curDpi: modelData.resolution && modelData.resolution.length > 0
                                            ? modelData.resolution[0] : (sv.length > 0 ? sv[0] : 0)
                                        property int curDpiY: modelData.resolution && modelData.resolution.length > 1
                                            ? modelData.resolution[1] : curDpi
                                        property int sliderIdx: {
                                            var idx = sv.indexOf(curDpi)
                                            return idx >= 0 ? idx : 0
                                        }

                                        ColumnLayout {
                                            id: _rcc
                                            anchors { left: parent.left; right: parent.right; top: parent.top }
                                            anchors.margins: 16; spacing: 12

                                            // Header: slot label + status indicators
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8

                                                Label {
                                                    text: "Slot " + modelData.index
                                                    font.pixelSize: 13; font.bold: true; color: th.text
                                                }
                                                Item { Layout.fillWidth: true }

                                                // Active pill
                                                Rectangle {
                                                    radius: 12
                                                    color: modelData.isActive ? Qt.rgba(th.success.r, th.success.g, th.success.b, 0.15) : "transparent"
                                                    border.color: modelData.isActive ? th.success : th.border; border.width: 1
                                                    implicitWidth: _apl.implicitWidth + 20; implicitHeight: 26
                                                    Label {
                                                        id: _apl; anchors.centerIn: parent
                                                        text: modelData.isActive ? "\u2713  Active" : "Set Active"
                                                        font.pixelSize: 11
                                                        color: modelData.isActive ? th.success : th.textDim
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        enabled: !modelData.isActive
                                                        cursorShape: modelData.isActive ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                        onClicked: appState.activateResolution(modelData.objectPath)
                                                    }
                                                }

                                                // Default pill
                                                Rectangle {
                                                    radius: 12
                                                    color: modelData.isDefault ? Qt.rgba(th.warning.r, th.warning.g, th.warning.b, 0.15) : "transparent"
                                                    border.color: modelData.isDefault ? th.warning : th.border; border.width: 1
                                                    implicitWidth: _dpl.implicitWidth + 20; implicitHeight: 26
                                                    Label {
                                                        id: _dpl; anchors.centerIn: parent
                                                        text: modelData.isDefault ? "\u2605  Default" : "Set Default"
                                                        font.pixelSize: 11
                                                        color: modelData.isDefault ? th.warning : th.textDim
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        enabled: !modelData.isDefault
                                                        cursorShape: modelData.isDefault ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                        onClicked: appState.setDefaultResolution(modelData.objectPath)
                                                    }
                                                }

                                                CheckBox {
                                                    text: "Enabled"
                                                    checked: !modelData.isDisabled
                                                    enabled: modelData.canDisable
                                                    onClicked: appState.setResolutionDisabled(
                                                        modelData.objectPath, !checked)
                                                    contentItem: Label {
                                                        leftPadding: parent.indicator ? parent.indicator.width + parent.spacing : 0
                                                        text: parent.text; color: th.textMuted; font.pixelSize: 12
                                                        verticalAlignment: Text.AlignVCenter
                                                    }
                                                }
                                            }

                                            // DPI slider (when supported values available)
                                            ColumnLayout {
                                                visible: sv.length > 0
                                                Layout.fillWidth: true; spacing: 2

                                                // Slider row (slider + DPI readout)
                                                RowLayout {
                                                    Layout.fillWidth: true; spacing: 12

                                                    ColumnLayout {
                                                        Layout.fillWidth: true; spacing: 0

                                                        Slider {
                                                            id: _ds
                                                            Layout.fillWidth: true
                                                            from: 0; to: Math.max(sv.length - 1, 0)
                                                            stepSize: 1; snapMode: Slider.SnapAlways
                                                            value: sliderIdx
                                                            onPressedChanged: {
                                                                if (!pressed && sv.length > 0) {
                                                                    var dpi = sv[Math.round(value)]
                                                                    appState.setResolutionValue(
                                                                        modelData.objectPath, dpi.toString(), "")
                                                                }
                                                            }
                                                        }

                                                        // Tick markers at common DPI values
                                                        Item {
                                                            Layout.fillWidth: true; height: 18
                                                            visible: sv.length > 1
                                                            Repeater {
                                                                model: root._dpiMarkers(sv)
                                                                delegate: Item {
                                                                    property var _m: modelData
                                                                    x: _ds.handle.width / 2
                                                                        + _m.frac * _ds.availableWidth - 1
                                                                    width: 2; height: parent.height
                                                                    Rectangle {
                                                                        anchors.top: parent.top
                                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                                        width: 2; height: 5; radius: 1
                                                                        color: th.border
                                                                    }
                                                                    Label {
                                                                        anchors.top: parent.top
                                                                        anchors.topMargin: 7
                                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                                        text: _m.label
                                                                        font.pixelSize: 9; color: th.textDim
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }

                                                    Label {
                                                        text: (sv.length > 0 ? sv[Math.round(_ds.value)] : curDpi) + " DPI"
                                                        font.pixelSize: 14; font.bold: true; color: th.text
                                                        Layout.preferredWidth: 96
                                                    }
                                                }
                                            }

                                            // Fallback text inputs when no supported values
                                            RowLayout {
                                                visible: sv.length === 0
                                                spacing: 8
                                                Label { text: "X DPI"; color: th.textMuted; font.pixelSize: 12 }
                                                TextField {
                                                    id: _xdf; Layout.preferredWidth: 100
                                                    text: curDpi.toString()
                                                    onEditingFinished: appState.setResolutionValue(
                                                        modelData.objectPath, text,
                                                        modelData.supportsSeparateXY ? _ydf.text : "")
                                                }
                                                Label {
                                                    visible: modelData.supportsSeparateXY
                                                    text: "Y DPI"; color: th.textMuted; font.pixelSize: 12
                                                }
                                                TextField {
                                                    id: _ydf
                                                    visible: modelData.supportsSeparateXY
                                                    Layout.preferredWidth: 100
                                                    text: curDpiY.toString()
                                                }
                                            }
                                        }
                                    }
                                }

                                Item { height: 8 }
                            }
                        }
                    }

                    // ── Buttons ───────────────────────────────────────────
                    Item {
                        id: btnPage
                        anchors.fill: parent
                        visible: root.currentTabId === "buttons"

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 24; spacing: 16

                            // Button selector pills
                            Flow {
                                Layout.fillWidth: true; spacing: 8
                                Repeater {
                                    model: appState.buttons
                                    Button {
                                        required property var modelData
                                        required property int index
                                        property bool isCur: root.currentButtonIndex === index
                                        text: "Button " + modelData.index
                                        onClicked: root.currentButtonIndex = index
                                        background: Rectangle {
                                            radius: 14
                                            color: parent.isCur ? th.accent : (parent.pressed ? th.accentDim : th.optionBg)
                                            border.color: parent.isCur ? th.accent : "transparent"; border.width: parent.isCur ? 2 : 0
                                        }
                                        contentItem: Label {
                                            text: parent.text
                                            color: parent.isCur ? "white" : th.textMuted
                                            font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter
                                        }
                                    }
                                }
                            }

                            // Button editor card
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                visible: root.currentButton !== null
                                color: th.panel; radius: th.radius
                                border.color: th.border; border.width: 1
                                clip: true

                                ScrollView {
                                    anchors.fill: parent; contentWidth: availableWidth; clip: true

                                    ColumnLayout {
                                        width: Math.min(btnPage.width - 48, 680)
                                        anchors.top: parent.top; anchors.topMargin: 16
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 16

                                        ColumnLayout {
                                            spacing: 4
                                            Label {
                                                text: root.currentButton ? "Button " + root.currentButton.index : ""
                                                font.pixelSize: 16; font.bold: true; color: th.text
                                            }
                                            Label {
                                                text: root.currentButton ? "Current: " + root.currentButton.displayValue : ""
                                                font.pixelSize: 13; color: th.textMuted
                                            }
                                        }

                                        // Action type selector
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            Label { text: "ACTION TYPE"; font.pixelSize: 10; font.bold: true; color: th.textDim }
                                            Flow {
                                                Layout.fillWidth: true; spacing: 8
                                                Repeater {
                                                    model: root.currentButton ? root.currentButton.actionTypeOptions : []
                                                    Button {
                                                        required property var modelData
                                                        property bool isSel: root.selectedActionType === modelData.value
                                                        text: modelData.label
                                                        onClicked: {
                                                            root.selectedActionType = modelData.value
                                                            if (modelData.value === 0)
                                                                appState.disableButton(root.currentButton.objectPath)
                                                        }
                                                        background: Rectangle {
                                                            radius: th.radiusSm
                                                            color: parent.isSel ? th.accent : (parent.pressed ? th.accentDim : th.optionBg)
                                                            border.color: parent.isSel ? th.accent : "transparent"; border.width: parent.isSel ? 2 : 0
                                                        }
                                                        contentItem: Label {
                                                            text: parent.text
                                                            color: parent.isSel ? "white" : th.text
                                                            font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Button remap (type 1)
                                        RowLayout {
                                            visible: root.selectedActionType === 1
                                            spacing: 12
                                            Label { text: "Map to button number"; color: th.textMuted; font.pixelSize: 13 }
                                            SpinBox {
                                                from: 0
                                                to: Math.max(
                                                    (appState.selectedDevice && appState.selectedDevice.buttonCount
                                                        ? appState.selectedDevice.buttonCount : 1) - 1, 0)
                                                value: (root.currentButton && root.currentButton.mappingButton != null)
                                                    ? (root.currentButton.mappingButton || 0) : 0
                                                onValueModified: appState.setButtonTarget(
                                                    root.currentButton.objectPath, value)
                                            }
                                        }

                                        // Special action (type 2)
                                        ColumnLayout {
                                            visible: root.selectedActionType === 2
                                            spacing: 8
                                            Label { text: "Special action"; color: th.textMuted; font.pixelSize: 13 }
                                            ComboBox {
                                                Layout.preferredWidth: 280
                                                model: appState.specialActionOptions
                                                textRole: "label"; valueRole: "value"
                                                currentIndex: root.currentButton && root.currentButton.specialValue !== null
                                                    ? root._optIdx(appState.specialActionOptions,
                                                                   root.currentButton.specialValue)
                                                    : 0
                                                onActivated: appState.setButtonSpecial(
                                                    root.currentButton.objectPath, currentValue)
                                            }
                                        }

                                        // Key (type 3)
                                        ColumnLayout {
                                            visible: root.selectedActionType === 3
                                            spacing: 8
                                            Label { text: "Key name (e.g. KEY_A, BTN_LEFT)"; color: th.textMuted; font.pixelSize: 13 }
                                            TextField {
                                                id: _kf
                                                Layout.preferredWidth: 240
                                                placeholderText: "KEY_A"
                                                text: root.currentButton ? root.currentButton.keyName : ""
                                                onEditingFinished: appState.setButtonKey(
                                                    root.currentButton.objectPath, text)
                                                Connections {
                                                    target: root
                                                    function onCurrentButtonChanged() {
                                                        if (!_kf.activeFocus && root.currentButton)
                                                            _kf.text = root.currentButton.keyName
                                                    }
                                                }
                                            }
                                        }

                                        // Macro (type 4)
                                        ColumnLayout {
                                            visible: root.selectedActionType === 4
                                            Layout.fillWidth: true; spacing: 8
                                            Label { text: "Macro sequence"; color: th.textMuted; font.pixelSize: 13 }
                                            TextArea {
                                                id: _maf
                                                Layout.fillWidth: true; implicitHeight: 100
                                                wrapMode: TextEdit.Wrap
                                                placeholderText: "Example: KEY_A  t200  +KEY_LEFTCTRL  KEY_C"
                                                text: root.currentButton ? root.currentButton.macroText : ""
                                                background: Rectangle {
                                                    color: th.bg; radius: th.radiusSm
                                                    border.color: th.border; border.width: 1
                                                }
                                                color: th.text; font.pixelSize: 13
                                                onEditingFinished: appState.setButtonMacro(
                                                    root.currentButton.objectPath, text)
                                                Connections {
                                                    target: root
                                                    function onCurrentButtonChanged() {
                                                        if (!_maf.activeFocus && root.currentButton)
                                                            _maf.text = root.currentButton.macroText
                                                    }
                                                }
                                            }
                                            Label {
                                                text: "Tokens: KEY_A (press+release) \u00b7 +KEY_A (press) \u00b7 -KEY_A (release) \u00b7 t300 (wait ms)"
                                                font.pixelSize: 11; color: th.textDim; wrapMode: Text.Wrap
                                                Layout.fillWidth: true
                                            }
                                        }

                                        Item { height: 8 }
                                    }
                                }
                            }
                        }
                    }

                    // ── LEDs ──────────────────────────────────────────────
                    Item {
                        id: ledPage
                        anchors.fill: parent
                        visible: root.currentTabId === "leds"

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 24; spacing: 16

                            // LED selector pills
                            Flow {
                                Layout.fillWidth: true; spacing: 8
                                Repeater {
                                    model: appState.leds
                                    Button {
                                        required property var modelData
                                        required property int index
                                        property bool isCur: root.currentLedIndex === index
                                        text: "LED " + modelData.index
                                        onClicked: root.currentLedIndex = index
                                        background: Rectangle {
                                            radius: 14
                                            color: parent.isCur ? th.accent : (parent.pressed ? th.accentDim : th.optionBg)
                                            border.color: parent.isCur ? th.accent : "transparent"; border.width: parent.isCur ? 2 : 0
                                        }
                                        contentItem: Label {
                                            text: parent.text
                                            color: parent.isCur ? "white" : th.textMuted
                                            font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter
                                        }
                                    }
                                }
                            }

                            // LED editor card
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                visible: root.currentLed !== null
                                color: th.panel; radius: th.radius
                                border.color: th.border; border.width: 1
                                clip: true

                                ScrollView {
                                    anchors.fill: parent; contentWidth: availableWidth; clip: true

                                    ColumnLayout {
                                        width: Math.min(ledPage.width - 48, 560)
                                        anchors.top: parent.top; anchors.topMargin: 16
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 16

                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 12
                                            Label {
                                                text: root.currentLed ? "LED " + root.currentLed.index : ""
                                                font.pixelSize: 16; font.bold: true; color: th.text
                                            }
                                            Label {
                                                text: root.currentLed ? root.currentLed.colorDepthLabel : ""
                                                font.pixelSize: 12; color: th.textMuted
                                            }
                                        }

                                        // Mode buttons
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 8
                                            Label { text: "MODE"; font.pixelSize: 10; font.bold: true; color: th.textDim }
                                            Flow {
                                                Layout.fillWidth: true; spacing: 8
                                                Repeater {
                                                    model: root.currentLed ? root.currentLed.modeOptions : []
                                                    Button {
                                                        required property var modelData
                                                        property bool isOn: root.currentLed && root.currentLed.mode === modelData.value
                                                        text: modelData.label
                                                        onClicked: appState.setLedMode(root.currentLed.objectPath, modelData.value)
                                                        background: Rectangle {
                                                            radius: th.radiusSm
                                                            color: parent.isOn ? th.accent : (parent.pressed ? th.accentDim : th.optionBg)
                                                            border.color: parent.isOn ? th.accent : "transparent"; border.width: parent.isOn ? 2 : 0
                                                        }
                                                        contentItem: Label {
                                                            text: parent.text
                                                            color: parent.isOn ? "white" : th.text
                                                            font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Color editor (when mode supports color)
                                        Rectangle {
                                            Layout.fillWidth: true
                                            visible: root.currentLed
                                                  && root.currentLed.mode !== 0
                                            color: th.bg; radius: th.radiusSm
                                            border.color: th.border; border.width: 1
                                            implicitHeight: _ce.implicitHeight + 24

                                            ColorEditor {
                                                id: _ce
                                                anchors { left: parent.left; right: parent.right; top: parent.top }
                                                anchors.margins: 12
                                                currentColor: root.currentLed
                                                    ? Qt.color("#" + root.currentLed.colorHex) : "#ff0000"
                                                onColorCommitted: function(hex) {
                                                    appState.setLedColor(root.currentLed.objectPath, hex)
                                                }
                                                Connections {
                                                    target: appState
                                                    function onStateChanged() {
                                                        if (root.currentLed && !_ce.activeFocus)
                                                            _ce.currentColor = Qt.color("#" + root.currentLed.colorHex)
                                                    }
                                                }
                                            }
                                        }

                                        // Duration
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 16
                                            visible: root.currentLed && (root.currentLed.mode === 2
                                                  || root.currentLed.mode === 3)
                                            ColumnLayout {
                                                spacing: 4
                                                Label { text: "DURATION"; font.pixelSize: 10; font.bold: true; color: th.textDim }
                                                Label {
                                                    text: _durs.value + " ms"
                                                    font.pixelSize: 14; font.bold: true; color: th.text
                                                }
                                            }
                                            Slider {
                                                id: _durs; Layout.fillWidth: true
                                                from: 0; to: 10000; stepSize: 100
                                                value: root.currentLed ? root.currentLed.effectDuration : 0
                                                onPressedChanged: {
                                                    if (!pressed && root.currentLed)
                                                        appState.setLedEffectDuration(
                                                            root.currentLed.objectPath, Math.round(value))
                                                }
                                            }
                                        }

                                        // Brightness
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 16
                                            ColumnLayout {
                                                spacing: 4
                                                Label { text: "BRIGHTNESS"; font.pixelSize: 10; font.bold: true; color: th.textDim }
                                                Label {
                                                    text: Math.round(_brts.value).toString()
                                                    font.pixelSize: 14; font.bold: true; color: th.text
                                                }
                                            }
                                            Slider {
                                                id: _brts; Layout.fillWidth: true
                                                from: 0; to: 255; stepSize: 1
                                                value: root.currentLed ? root.currentLed.brightness : 0
                                                onPressedChanged: {
                                                    if (!pressed && root.currentLed)
                                                        appState.setLedBrightness(
                                                            root.currentLed.objectPath, Math.round(value))
                                                }
                                            }
                                        }

                                        Item { height: 8 }
                                    }
                                }
                            }
                        }
                    }

                    // ── Diagnostics ───────────────────────────────────────
                    Item {
                        id: diagPage
                        anchors.fill: parent
                        visible: root.currentTabId === "diagnostics"

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 24; spacing: 12

                            Label { text: "DIAGNOSTICS"; font.pixelSize: 10; font.bold: true; color: th.textDim }

                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                color: th.bg; radius: th.radius
                                border.color: th.border; border.width: 1
                                clip: true

                                ScrollView {
                                    anchors.fill: parent; anchors.margins: 4
                                    clip: true

                                    TextArea {
                                        readOnly: true
                                        wrapMode: TextEdit.NoWrap
                                        text: appState.diagnosticsText
                                        font.family: "monospace"; font.pixelSize: 12
                                        color: th.text
                                        background: null
                                        selectByMouse: true
                                    }
                                }
                            }
                        }
                    }

                } // pages Item
            } // content ColumnLayout
        } // main RowLayout
    } // root ColumnLayout
}
