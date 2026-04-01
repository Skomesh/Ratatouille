import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    required property QtObject appState
    width: 1600
    height: 980
    visible: true
    title: "Ratatouille"

    property int currentButtonIndex: 0
    property int currentLedIndex: 0
    property var currentButton: buttonByIndex(currentButtonIndex)
    property var currentLed: ledByIndex(currentLedIndex)

    function optionIndex(options, value) {
        if (!options) {
            return 0
        }
        for (let index = 0; index < options.length; ++index) {
            if (options[index].value === value) {
                return index
            }
        }
        return 0
    }

    function ensureButtonIndex() {
        if (!appState || !root.appState.buttons || root.appState.buttons.length === 0) {
            currentButtonIndex = 0
        } else if (currentButtonIndex >= root.appState.buttons.length || currentButtonIndex < 0) {
            currentButtonIndex = 0
        }
    }

    function ensureLedIndex() {
        if (!appState || !root.appState.leds || root.appState.leds.length === 0) {
            currentLedIndex = 0
        } else if (currentLedIndex >= root.appState.leds.length || currentLedIndex < 0) {
            currentLedIndex = 0
        }
    }

    function buttonByIndex(index) {
        ensureButtonIndex()
        if (!appState || !root.appState.buttons || root.appState.buttons.length === 0 || index >= root.appState.buttons.length) {
            return null
        }
        return root.appState.buttons[index]
    }

    function ledByIndex(index) {
        ensureLedIndex()
        if (!appState || !root.appState.leds || root.appState.leds.length === 0 || index >= root.appState.leds.length) {
            return null
        }
        return root.appState.leds[index]
    }

    header: ToolBar {
        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            Label {
                text: "Ratatouille"
                font.pixelSize: 22
                font.bold: true
            }

            Rectangle {
                radius: 6
                color: root.appState.available ? "#2e7d32" : "#7b1f1f"
                Layout.preferredHeight: 28
                Layout.preferredWidth: 200

                Label {
                    anchors.centerIn: parent
                    color: "white"
                    text: root.appState.available
                        ? "ratbagd connected (API " + root.appState.apiVersion + ")"
                        : "ratbagd unavailable"
                }
            }

            Rectangle {
                radius: 6
                color: root.appState.incompatible ? "#b26a00" : "#34495e"
                visible: root.appState.incompatible
                Layout.preferredHeight: 28
                Layout.preferredWidth: 220

                Label {
                    anchors.centerIn: parent
                    color: "white"
                    text: "Expected API " + root.appState.expectedApiVersion
                }
            }

            Item { Layout.fillWidth: true }

            Button {
                text: "Refresh"
                onClicked: root.appState.refresh()
            }

            Button {
                text: "Commit staged changes"
                enabled: root.appState.commitEnabled
                onClicked: root.appState.commitSelectedDevice()
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        Pane {
            Layout.fillWidth: true
            visible: root.appState.errorMessage.length > 0
            background: Rectangle {
                color: root.appState.available ? "#1f2937" : "#3f1d20"
                radius: 8
            }

            Label {
                width: parent.width
                wrapMode: Text.Wrap
                color: "white"
                text: root.appState.errorMessage
            }
        }

        Pane {
            Layout.fillWidth: true
            background: Rectangle {
                color: "#1f2937"
                radius: 8
            }

            Label {
                width: parent.width
                wrapMode: Text.Wrap
                color: "#dce3ea"
                text: root.appState.statusMessage
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Frame {
                Layout.preferredWidth: 320
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12

                    GroupBox {
                        title: "Devices"
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ListView {
                            anchors.fill: parent
                            model: root.appState.devices
                            clip: true
                            delegate: ItemDelegate {
                                required property var modelData
                                width: ListView.view.width
                                highlighted: root.appState.selectedDevice.objectPath === modelData.objectPath
                                onClicked: root.appState.selectDevice(modelData.objectPath)

                                contentItem: Column {
                                    spacing: 3
                                    Label {
                                        text: modelData.name
                                        font.bold: true
                                    }
                                    Label {
                                        text: modelData.model
                                        color: "#7c8695"
                                    }
                                    Label {
                                        text: modelData.hasDirtyProfiles ? "Staged changes pending" : modelData.deviceTypeLabel
                                        color: modelData.hasDirtyProfiles ? "#e6a700" : "#4b5563"
                                    }
                                }
                            }
                        }
                    }

                    GroupBox {
                        title: "Profiles"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 260

                        ListView {
                            anchors.fill: parent
                            model: root.appState.profiles
                            clip: true
                            delegate: ItemDelegate {
                                required property var modelData
                                width: ListView.view.width
                                highlighted: root.appState.selectedProfile.objectPath === modelData.objectPath
                                onClicked: root.appState.selectProfile(modelData.objectPath)

                                contentItem: Column {
                                    spacing: 3
                                    Label {
                                        text: modelData.label
                                        font.bold: modelData.isActive
                                    }
                                    Label {
                                        text: modelData.name.length > 0 ? modelData.name : "Unnamed profile"
                                        color: "#7c8695"
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ColumnLayout {
                    width: root.width - 380
                    spacing: 16

                    GroupBox {
                        title: "Device overview"
                        Layout.fillWidth: true

                        GridLayout {
                            width: parent.width
                            columns: 2
                            columnSpacing: 16
                            rowSpacing: 8

                            Label { text: "Name" }
                            Label { text: root.appState.selectedDevice.name || "No device selected" }

                            Label { text: "Model" }
                            Label { text: root.appState.selectedDevice.model || "-" }

                            Label { text: "Type" }
                            Label { text: root.appState.selectedDevice.deviceTypeLabel || "-" }

                            Label { text: "Firmware" }
                            Label { text: root.appState.selectedDevice.firmwareVersion || "n/a" }

                            Label { text: "Profiles" }
                            Label { text: root.appState.selectedDevice.profileCount || 0 }

                            Label { text: "Buttons" }
                            Label { text: root.appState.selectedDevice.buttonCount || 0 }

                            Label { text: "LEDs" }
                            Label { text: root.appState.selectedDevice.ledCount || 0 }
                        }
                    }

                    GroupBox {
                        title: "Profile"
                        Layout.fillWidth: true
                        visible: !!root.appState.selectedProfile.objectPath

                        ColumnLayout {
                            width: parent.width
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                TextField {
                                    id: profileNameField
                                    Layout.fillWidth: true
                                    placeholderText: "Profile name"
                                    text: root.appState.selectedProfile.name || ""
                                    enabled: root.appState.selectedProfile.canRename
                                }

                                Button {
                                    text: "Stage name"
                                    enabled: root.appState.selectedProfile.canRename
                                    onClicked: root.appState.setProfileName(root.appState.selectedProfile.objectPath, profileNameField.text)
                                }

                                Button {
                                    text: "Set active"
                                    enabled: !root.appState.selectedProfile.isActive
                                    onClicked: root.appState.activateProfile(root.appState.selectedProfile.objectPath)
                                }
                            }

                            RowLayout {
                                spacing: 16
                                CheckBox {
                                    text: "Profile enabled"
                                    checked: root.appState.selectedProfile ? !root.appState.selectedProfile.disabled : false
                                    onClicked: root.appState.setProfileDisabled(root.appState.selectedProfile.objectPath, !checked)
                                }
                                Label {
                                    text: root.appState.selectedProfile.isDirty ? "Profile has staged changes" : "Profile is clean"
                                    color: root.appState.selectedProfile.isDirty ? "#e6a700" : "#4b5563"
                                }
                            }

                            Label {
                                text: root.appState.selectedProfile.capabilityLabels && root.appState.selectedProfile.capabilityLabels.length > 0
                                    ? "Capabilities: " + root.appState.selectedProfile.capabilityLabels.join(", ")
                                    : "Capabilities: none reported"
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    GroupBox {
                        title: "Performance and sensor controls"
                        Layout.fillWidth: true
                        visible: !!root.appState.selectedProfile.objectPath

                        ColumnLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                visible: root.appState.selectedProfile.reportRates && root.appState.selectedProfile.reportRates.length > 0
                                spacing: 6
                                Label { text: "Report rate" }
                                Flow {
                                    width: parent.width
                                    spacing: 8
                                    Repeater {
                                        model: root.appState.selectedProfile.reportRates || []
                                        Button {
                                            required property int modelData
                                            highlighted: root.appState.selectedProfile.reportRate === modelData
                                            text: modelData + " Hz"
                                            onClicked: root.appState.setReportRate(root.appState.selectedProfile.objectPath, modelData)
                                        }
                                    }
                                }
                            }

                                RowLayout {
                                    visible: root.appState.selectedProfile.angleSnapping !== null && root.appState.selectedProfile.angleSnapping !== undefined
                                    spacing: 12
                                    Label { text: "Angle snapping" }
                                    Switch {
                                        checked: !!root.appState.selectedProfile.angleSnapping
                                        onClicked: root.appState.setAngleSnapping(root.appState.selectedProfile.objectPath, checked)
                                    }
                                }

                            ColumnLayout {
                                visible: root.appState.selectedProfile.debounces && root.appState.selectedProfile.debounces.length > 0
                                spacing: 6
                                Label { text: "Debounce" }
                                Flow {
                                    width: parent.width
                                    spacing: 8
                                    Repeater {
                                        model: root.appState.selectedProfile.debounces || []
                                        Button {
                                            required property int modelData
                                            highlighted: root.appState.selectedProfile.debounce === modelData
                                            text: modelData + " ms"
                                            onClicked: root.appState.setDebounce(root.appState.selectedProfile.objectPath, modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    GroupBox {
                        title: "Resolutions and DPI"
                        Layout.fillWidth: true
                        visible: root.appState.resolutions.length > 0

                        ColumnLayout {
                            width: parent.width
                            spacing: 12

                            Repeater {
                                model: root.appState.resolutions

                                Frame {
                                    required property var modelData
                                    Layout.fillWidth: true

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Label {
                                                text: modelData.label
                                                font.bold: true
                                            }
                                            Item { Layout.fillWidth: true }
                                            Label {
                                                text: modelData.capabilityLabels.length > 0
                                                    ? modelData.capabilityLabels.join(", ")
                                                    : ""
                                                color: "#6b7280"
                                            }
                                        }

                                        RowLayout {
                                            spacing: 16
                                            Label { text: modelData.isActive ? "Active" : "Inactive" }
                                            Label { text: modelData.isDefault ? "Default" : "Not default" }
                                            Label { text: modelData.isDisabled ? "Disabled" : "Enabled" }
                                        }

                                        RowLayout {
                                            spacing: 8

                                            TextField {
                                                id: xValueField
                                                Layout.preferredWidth: 120
                                                text: modelData.resolution.length > 0 ? modelData.resolution[0].toString() : ""
                                                placeholderText: "X DPI"
                                            }

                                            TextField {
                                                id: yValueField
                                                visible: modelData.supportsSeparateXY
                                                Layout.preferredWidth: 120
                                                text: modelData.resolution.length > 1 ? modelData.resolution[1].toString() : ""
                                                placeholderText: "Y DPI"
                                            }

                                            Button {
                                                text: "Stage DPI"
                                                onClicked: root.appState.setResolutionValue(modelData.objectPath, xValueField.text, modelData.supportsSeparateXY ? yValueField.text : "")
                                            }

                                            Button {
                                                text: "Set active"
                                                onClicked: root.appState.activateResolution(modelData.objectPath)
                                            }

                                            Button {
                                                text: "Set default"
                                                onClicked: root.appState.setDefaultResolution(modelData.objectPath)
                                            }

                                            CheckBox {
                                                text: "Enabled"
                                                checked: !modelData.isDisabled
                                                enabled: modelData.canDisable
                                                onClicked: root.appState.setResolutionDisabled(modelData.objectPath, !checked)
                                            }
                                        }

                                        Label {
                                            text: modelData.supportedValues.length > 0
                                                ? "Supported DPI values: " + modelData.supportedValues.join(", ")
                                                : "Supported DPI values not reported"
                                            wrapMode: Text.Wrap
                                            color: "#6b7280"
                                        }
                                    }
                                }
                            }
                        }
                    }

                    GroupBox {
                        title: "Buttons"
                        Layout.fillWidth: true
                        visible: root.appState.buttons.length > 0

                        ColumnLayout {
                            width: parent.width
                            spacing: 10

                            ComboBox {
                                id: buttonSelector
                                Layout.fillWidth: true
                                model: root.appState.buttons
                                textRole: "label"
                                currentIndex: root.currentButtonIndex
                                onCurrentIndexChanged: root.currentButtonIndex = currentIndex
                            }

                            Frame {
                                Layout.fillWidth: true
                                visible: root.currentButton !== null

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 10

                                    Label {
                                        text: root.currentButton ? "Current mapping: " + root.currentButton.displayValue : ""
                                        font.bold: true
                                    }

                                    Label {
                                        text: root.currentButton && root.currentButton.actionTypeOptions.length > 0
                                            ? "Supported actions: " + root.currentButton.actionTypeOptions.map(function(option) { return option.label }).join(", ")
                                            : ""
                                        wrapMode: Text.Wrap
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Button {
                                            text: "Disable button"
                                            enabled: root.currentButton !== null
                                            onClicked: root.appState.disableButton(root.currentButton.objectPath)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Map to button" }
                                        SpinBox {
                                            id: buttonTargetSpin
                                            from: 0
                                            to: Math.max((root.appState.selectedDevice && root.appState.selectedDevice.buttonCount ? root.appState.selectedDevice.buttonCount : 1) - 1, 0)
                                            value: root.currentButton && root.currentButton.mappingButton !== null ? root.currentButton.mappingButton : 0
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setButtonTarget(root.currentButton.objectPath, buttonTargetSpin.value)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Special action" }
                                        ComboBox {
                                            id: specialSelector
                                            Layout.fillWidth: true
                                            model: root.appState.specialActionOptions
                                            textRole: "label"
                                            valueRole: "value"
                                            currentIndex: root.currentButton && root.currentButton.specialValue !== null
                                                ? root.optionIndex(root.appState.specialActionOptions, root.currentButton.specialValue)
                                                : 0
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setButtonSpecial(root.currentButton.objectPath, specialSelector.currentValue)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Key name" }
                                        TextField {
                                            id: keyNameField
                                            Layout.fillWidth: true
                                            placeholderText: "KEY_A or BTN_LEFT"
                                            text: root.currentButton ? root.currentButton.keyName : ""
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setButtonKey(root.currentButton.objectPath, keyNameField.text)
                                        }
                                    }

                                    ColumnLayout {
                                        spacing: 6
                                        Label { text: "Macro tokens" }
                                        TextArea {
                                            id: macroEditor
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 100
                                            wrapMode: TextEdit.Wrap
                                            placeholderText: "Example: KEY_A t200 +KEY_LEFTCTRL KEY_C"
                                            text: root.currentButton ? root.currentButton.macroText : ""
                                        }
                                        Label {
                                            text: "Syntax: KEY_A, +KEY_A, -KEY_A, t300"
                                            color: "#6b7280"
                                        }
                                        Button {
                                            text: "Stage macro"
                                            onClicked: root.appState.setButtonMacro(root.currentButton.objectPath, macroEditor.text)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    GroupBox {
                        title: "LEDs"
                        Layout.fillWidth: true
                        visible: root.appState.leds.length > 0

                        ColumnLayout {
                            width: parent.width
                            spacing: 10

                            ComboBox {
                                id: ledSelector
                                Layout.fillWidth: true
                                model: root.appState.leds
                                textRole: "label"
                                currentIndex: root.currentLedIndex
                                onCurrentIndexChanged: root.currentLedIndex = currentIndex
                            }

                            Frame {
                                Layout.fillWidth: true
                                visible: root.currentLed !== null

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 10

                                    Label {
                                        text: root.currentLed ? "Color depth: " + root.currentLed.colorDepthLabel : ""
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Mode" }
                                        ComboBox {
                                            id: ledModeSelector
                                            Layout.fillWidth: true
                                            model: root.currentLed ? root.currentLed.modeOptions : []
                                            textRole: "label"
                                            valueRole: "value"
                                            currentIndex: root.currentLed
                                                ? root.optionIndex(root.currentLed.modeOptions, root.currentLed.mode)
                                                : 0
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setLedMode(root.currentLed.objectPath, ledModeSelector.currentValue)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Color" }
                                        TextField {
                                            id: ledColorField
                                            Layout.fillWidth: true
                                            placeholderText: "ff00aa"
                                            text: root.currentLed ? root.currentLed.colorHex : ""
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setLedColor(root.currentLed.objectPath, ledColorField.text)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Duration (ms)" }
                                        SpinBox {
                                            id: ledDurationSpin
                                            from: 0
                                            to: 10000
                                            value: root.currentLed ? root.currentLed.effectDuration : 0
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setLedEffectDuration(root.currentLed.objectPath, ledDurationSpin.value)
                                        }
                                    }

                                    RowLayout {
                                        spacing: 8
                                        Label { text: "Brightness" }
                                        Slider {
                                            id: ledBrightnessSlider
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 255
                                            value: root.currentLed ? root.currentLed.brightness : 0
                                        }
                                        Label {
                                            text: Math.round(ledBrightnessSlider.value).toString()
                                        }
                                        Button {
                                            text: "Stage"
                                            onClicked: root.appState.setLedBrightness(root.currentLed.objectPath, Math.round(ledBrightnessSlider.value))
                                        }
                                    }
                                }
                            }
                        }
                    }

                    GroupBox {
                        title: "Diagnostics"
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextArea {
                            width: parent.width
                            height: 260
                            readOnly: true
                            wrapMode: TextEdit.NoWrap
                            text: root.appState.diagnosticsText
                            font.family: "monospace"
                        }
                    }
                }
            }
        }
    }
}
