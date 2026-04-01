import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Synchronized color editor: hex + RGB sliders + HSV sliders + live preview swatch.
// currentColor: set this from outside to initialize/sync the editor.
// colorCommitted(hex): emitted when the user finishes a change (slider release, spin change, hex enter).
Item {
    id: root

    implicitHeight: _layout.implicitHeight

    property color currentColor: "#ff0000"
    signal colorCommitted(string hexColor)

    // Adapt label colors to dark/light system theme
    SystemPalette { id: _cePal; colorGroup: SystemPalette.Active }
    readonly property bool  _dark:      _cePal.window.hslLightness < 0.5
    readonly property color _lbl:       _dark ? "#94a3b8" : "#64748b"
    readonly property color _rColor:    _dark ? "#f87171" : "#dc2626"
    readonly property color _gColor:    _dark ? "#4ade80" : "#15803d"
    readonly property color _bColor:    _dark ? "#818cf8" : "#4f46e5"

    // Single internal source of truth
    property color _ic: currentColor
    onCurrentColorChanged: { if (_ic !== currentColor) _ic = currentColor }

    // Derived display values — all read from _ic
    readonly property int _r: Math.round(_ic.r * 255)
    readonly property int _g: Math.round(_ic.g * 255)
    readonly property int _b: Math.round(_ic.b * 255)
    readonly property int _h: Math.max(0, Math.round((_ic.hsvHue < 0 ? 0 : _ic.hsvHue) * 360))
    readonly property int _s: Math.round(_ic.hsvSaturation * 100)
    readonly property int _vv: Math.round(_ic.hsvValue * 100)
    readonly property string _hex: {
        var r = Math.round(_ic.r * 255)
        var g = Math.round(_ic.g * 255)
        var b = Math.round(_ic.b * 255)
        return ("00" + r.toString(16)).slice(-2) +
               ("00" + g.toString(16)).slice(-2) +
               ("00" + b.toString(16)).slice(-2)
    }

    function _applyRGB(r, g, b) { _ic = Qt.rgba(r / 255, g / 255, b / 255, 1) }
    function _applyHSV(h, s, v) { _ic = Qt.hsva(h / 360, s / 100, v / 100, 1) }
    function _applyHex(hex) {
        var stripped = hex.replace(/[^0-9a-fA-F]/g, "")
        if (stripped.length === 6) {
            var c = Qt.color("#" + stripped)
            if (c.valid) _ic = c
        }
    }
    function _commit() { colorCommitted(_hex) }

    ColumnLayout {
        id: _layout
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        // ── Preview swatch + hex input ─────────────────────────────────
        RowLayout {
            spacing: 12

            Rectangle {
                width: 48; height: 48; radius: 6
                color: root._ic
                border.color: Qt.rgba(1, 1, 1, 0.15)
                border.width: 1
            }

            ColumnLayout {
                spacing: 4
                Label {
                    text: "HEX"
                    font.pixelSize: 10; font.bold: true
                    color: root._lbl
                }
                RowLayout {
                    spacing: 4
                    Label { text: "#"; color: root._lbl }
                    TextField {
                        id: _hexField
                        Layout.preferredWidth: 86
                        maximumLength: 6
                        font.family: "monospace"
                        font.pixelSize: 13
                        text: root._hex
                        onEditingFinished: { root._applyHex(text); root._commit() }
                        Connections {
                            target: root
                            function on_IcChanged() {
                                if (!_hexField.activeFocus) _hexField.text = root._hex
                            }
                        }
                    }
                }
            }
        }

        // ── RGB ─────────────────────────────────────────────────────────
        Label { text: "RGB"; font.pixelSize: 10; font.bold: true; color: root._lbl }
        GridLayout {
            columns: 3; columnSpacing: 8; rowSpacing: 6
            Layout.fillWidth: true

            Label { text: "R"; color: root._rColor; font.pixelSize: 12; font.bold: true }
            Slider {
                Layout.fillWidth: true; from: 0; to: 255; stepSize: 1; value: root._r
                onMoved: root._applyRGB(value, root._g, root._b)
                onPressedChanged: if (!pressed) root._commit()
            }
            SpinBox {
                from: 0; to: 255; value: root._r; implicitWidth: 80
                onValueModified: { root._applyRGB(value, root._g, root._b); root._commit() }
            }

            Label { text: "G"; color: root._gColor; font.pixelSize: 12; font.bold: true }
            Slider {
                Layout.fillWidth: true; from: 0; to: 255; stepSize: 1; value: root._g
                onMoved: root._applyRGB(root._r, value, root._b)
                onPressedChanged: if (!pressed) root._commit()
            }
            SpinBox {
                from: 0; to: 255; value: root._g; implicitWidth: 80
                onValueModified: { root._applyRGB(root._r, value, root._b); root._commit() }
            }

            Label { text: "B"; color: root._bColor; font.pixelSize: 12; font.bold: true }
            Slider {
                Layout.fillWidth: true; from: 0; to: 255; stepSize: 1; value: root._b
                onMoved: root._applyRGB(root._r, root._g, value)
                onPressedChanged: if (!pressed) root._commit()
            }
            SpinBox {
                from: 0; to: 255; value: root._b; implicitWidth: 80
                onValueModified: { root._applyRGB(root._r, root._g, value); root._commit() }
            }
        }

        // ── HSV ─────────────────────────────────────────────────────────
        Label { text: "HSV"; font.pixelSize: 10; font.bold: true; color: root._lbl }
        GridLayout {
            columns: 3; columnSpacing: 8; rowSpacing: 6
            Layout.fillWidth: true

            Label { text: "H°"; color: root._lbl; font.pixelSize: 12 }
            Slider {
                Layout.fillWidth: true; from: 0; to: 360; stepSize: 1; value: root._h
                onMoved: root._applyHSV(value, root._s, root._vv)
                onPressedChanged: if (!pressed) root._commit()
            }
            SpinBox {
                from: 0; to: 360; value: root._h; implicitWidth: 80
                onValueModified: { root._applyHSV(value, root._s, root._vv); root._commit() }
            }

            Label { text: "S%"; color: root._lbl; font.pixelSize: 12 }
            Slider {
                Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; value: root._s
                onMoved: root._applyHSV(root._h, value, root._vv)
                onPressedChanged: if (!pressed) root._commit()
            }
            SpinBox {
                from: 0; to: 100; value: root._s; implicitWidth: 80
                onValueModified: { root._applyHSV(root._h, value, root._vv); root._commit() }
            }

            Label { text: "V%"; color: root._lbl; font.pixelSize: 12 }
            Slider {
                Layout.fillWidth: true; from: 0; to: 100; stepSize: 1; value: root._vv
                onMoved: root._applyHSV(root._h, root._s, value)
                onPressedChanged: if (!pressed) root._commit()
            }
            SpinBox {
                from: 0; to: 100; value: root._vv; implicitWidth: 80
                onValueModified: { root._applyHSV(root._h, root._s, value); root._commit() }
            }
        }
    }
}
