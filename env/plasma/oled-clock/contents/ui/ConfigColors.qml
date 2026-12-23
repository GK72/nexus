// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

import "oled.js" as Oled

KCM.SimpleKCM {
    property alias cfg_palette: palette.currentIndex
    property alias cfg_hueFrom: hueFrom.value
    property alias cfg_hueTo: hueTo.value
    property alias cfg_glow: glow.value
    property alias cfg_drift: drift.checked
    property alias cfg_driftPeriod: driftPeriod.value
    property alias cfg_pulseMode: pulseMode.currentIndex
    property alias cfg_pulsePeriod: pulsePeriod.value
    property alias cfg_pulseHour: pulseHour.checked

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Colors")
        }

        QQC2.ComboBox {
            id: palette
            Kirigami.FormData.label: i18n("Palette:")
            model: [i18n("Neon"), i18n("Cold"), i18n("Warm"), i18n("Full color wheel"), i18n("Custom")]
        }

        Rectangle {
            readonly property var hues: Oled.hueRange(palette.currentIndex, hueFrom.value, hueTo.value)

            Kirigami.FormData.label: i18n("Colors used:")
            implicitWidth: Kirigami.Units.gridUnit * 14
            implicitHeight: Kirigami.Units.gridUnit
            color: "transparent"

            Row {
                anchors.fill: parent

                Repeater {
                    model: 48

                    Rectangle {
                        required property int index
                        readonly property var hues: parent.parent.hues

                        width: parent.width / 48
                        height: parent.height
                        color: Qt.hsla(Oled.fraction((hues[0] + (hues[1] - hues[0]) * index / 47) / 360), 1, 0.6, 1)
                    }
                }
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("From hue:")
            enabled: palette.currentIndex === 4

            QQC2.Slider {
                id: hueFrom
                from: 0
                to: 360
                stepSize: 1
            }

            QQC2.Label {
                text: hueFrom.value + "°"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("To hue:")
            enabled: palette.currentIndex === 4

            QQC2.Slider {
                id: hueTo
                from: 0
                to: 720
                stepSize: 1
            }

            QQC2.Label {
                text: hueTo.value + "°"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Glow:")

            QQC2.Slider {
                id: glow
                from: 0
                to: 200
                stepSize: 10
            }

            QQC2.Label {
                text: glow.value + " %"
            }
        }

        QQC2.CheckBox {
            id: drift
            Kirigami.FormData.label: i18n("Color change:")
            text: i18n("Slowly move through the colors")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Full cycle:")
            enabled: drift.checked

            QQC2.SpinBox {
                id: driftPeriod
                from: 5
                to: 1440
            }

            QQC2.Label {
                text: i18n("minutes")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Pulse")
        }

        QQC2.ComboBox {
            id: pulseMode
            Kirigami.FormData.label: i18n("Pulse:")
            model: [i18n("Off"), i18n("Brightness"), i18n("Color"), i18n("Brightness and color")]
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Period:")
            enabled: pulseMode.currentIndex !== 0

            QQC2.SpinBox {
                id: pulsePeriod
                from: 5
                to: 1440
            }

            QQC2.Label {
                text: i18n("minutes")
            }
        }

        QQC2.CheckBox {
            id: pulseHour
            enabled: pulseMode.currentIndex !== 0
            text: i18n("Current hour pulses with the weekday")
        }
    }
}
