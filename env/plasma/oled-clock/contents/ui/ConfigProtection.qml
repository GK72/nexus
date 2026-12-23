// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_pixelShift: pixelShift.checked
    property alias cfg_shiftDistance: shiftDistance.value
    property alias cfg_shiftSpeed: shiftSpeed.value
    property alias cfg_brightness: brightness.value
    property alias cfg_dimLevel: dimLevel.value
    property alias cfg_nightDimming: nightDimming.checked
    property alias cfg_nightBrightness: nightBrightness.value
    property alias cfg_nightStart: nightStart.value
    property alias cfg_nightEnd: nightEnd.value

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Pixel Shift")
        }

        QQC2.CheckBox {
            id: pixelShift
            text: i18n("Slowly move the whole clock")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Farthest from center:")
            enabled: pixelShift.checked

            QQC2.SpinBox {
                id: shiftDistance
                from: 1
                to: 60
            }

            QQC2.Label {
                text: i18n("pixels, at most 10 % of the clock's size")
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Speed:")
            enabled: pixelShift.checked

            QQC2.SpinBox {
                id: shiftSpeed
                from: 1
                to: 60
            }

            QQC2.Label {
                text: i18n("pixels in 15 minutes")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Brightness")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Brightness:")

            QQC2.Slider {
                id: brightness
                from: 10
                to: 100
                stepSize: 5
            }

            QQC2.Label {
                text: brightness.value + " %"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Unlit marks and numbers:")

            QQC2.Slider {
                id: dimLevel
                from: 0
                to: 100
                stepSize: 5
            }

            QQC2.Label {
                text: dimLevel.value + " %"
            }
        }

        QQC2.CheckBox {
            id: nightDimming
            Kirigami.FormData.label: i18n("Night:")
            text: i18n("Dim at night")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Night brightness:")
            enabled: nightDimming.checked

            QQC2.Slider {
                id: nightBrightness
                from: 5
                to: 100
                stepSize: 5
            }

            QQC2.Label {
                text: nightBrightness.value + " %"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("From:")
            enabled: nightDimming.checked

            QQC2.SpinBox {
                id: nightStart
                from: 0
                to: 23
            }

            QQC2.Label {
                text: i18n("o'clock")
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Until:")
            enabled: nightDimming.checked

            QQC2.SpinBox {
                id: nightEnd
                from: 0
                to: 23
            }

            QQC2.Label {
                text: i18n("o'clock")
            }
        }
    }
}
