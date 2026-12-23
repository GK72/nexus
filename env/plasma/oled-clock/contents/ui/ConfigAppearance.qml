// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_ringStyle: ringStyle.currentIndex
    property alias cfg_ringEffect: ringEffect.currentIndex
    property alias cfg_cometLength: cometLength.value
    property alias cfg_numbers: numbers.currentIndex
    property alias cfg_dateFormat: dateFormat.currentIndex
    property alias cfg_weekdayStyle: weekdayStyle.currentIndex
    property alias cfg_datePosition: datePosition.currentIndex
    property alias cfg_fontFamily: fontFamily.family
    property alias cfg_hourLength: hourLength.value
    property alias cfg_hourThickness: hourThickness.value
    property alias cfg_minuteLength: minuteLength.value
    property alias cfg_minuteThickness: minuteThickness.value
    property alias cfg_showSeconds: showSeconds.checked
    property alias cfg_blackFace: blackFace.checked

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Ring")
        }

        QQC2.ComboBox {
            id: ringStyle
            Kirigami.FormData.label: i18n("Marks:")
            model: [i18n("Lines"), i18n("Dots")]
        }

        QQC2.ComboBox {
            id: ringEffect
            Kirigami.FormData.label: i18n("Effect:")
            model: [i18n("Comet"), i18n("Fill up"), i18n("None")]
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Comet length:")
            enabled: ringEffect.currentIndex === 0

            QQC2.SpinBox {
                id: cometLength
                from: 5
                to: 60
            }

            QQC2.Label {
                text: i18n("minutes")
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Numbers and Date")
        }

        QQC2.ComboBox {
            id: numbers
            Kirigami.FormData.label: i18n("Numbers:")
            model: [i18n("All"), i18n("12, 3, 6, 9 and current hour"), i18n("Current hour only"), i18n("None")]
        }

        QQC2.ComboBox {
            id: dateFormat
            Kirigami.FormData.label: i18n("Date:")
            model: [i18n("Day"), i18n("Day and month"), i18n("None")]
        }

        QQC2.ComboBox {
            id: weekdayStyle
            Kirigami.FormData.label: i18n("Weekday:")
            model: [i18n("Letters"), i18n("Dots"), i18n("Bar"), i18n("Curved bar"), i18n("None")]
        }

        QQC2.ComboBox {
            id: datePosition
            Kirigami.FormData.label: i18n("Position:")
            model: [i18n("Center"), i18n("Below the center")]
        }

        QQC2.ComboBox {
            id: fontFamily

            // Not `currentText`: the configured font may not be installed
            property string family

            Kirigami.FormData.label: i18n("Font:")
            model: Qt.fontFamilies()
            currentIndex: model.indexOf(family)
            displayText: family
            onActivated: index => family = model[index]
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Hands")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Hour hand length:")

            QQC2.Slider {
                id: hourLength
                from: 40
                to: 95
                stepSize: 1
            }

            QQC2.Label {
                text: hourLength.value + " %"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Hour hand thickness:")

            QQC2.Slider {
                id: hourThickness
                from: 1
                to: 16
                stepSize: 1
            }

            QQC2.Label {
                text: hourThickness.value + ""
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Minute hand length:")

            QQC2.Slider {
                id: minuteLength
                from: 40
                to: 95
                stepSize: 1
            }

            QQC2.Label {
                text: minuteLength.value + " %"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Minute hand thickness:")

            QQC2.Slider {
                id: minuteThickness
                from: 1
                to: 16
                stepSize: 1
            }

            QQC2.Label {
                text: minuteThickness.value + ""
            }
        }

        QQC2.CheckBox {
            id: showSeconds
            Kirigami.FormData.label: i18n("Seconds:")
            text: i18n("Show as a moving dot")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Background")
        }

        QQC2.CheckBox {
            id: blackFace
            text: i18n("Black dial")
        }
    }
}
