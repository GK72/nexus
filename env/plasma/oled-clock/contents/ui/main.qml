// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.clock
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "oled.js" as Oled

PlasmoidItem {
    id: root

    readonly property var config: Plasmoid.configuration
    readonly property bool night: config.nightDimming
        && Oled.isNight(clock.dateTime.getHours(), config.nightStart, config.nightEnd)

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    toolTipMainText: Qt.formatTime(clock.dateTime, Qt.locale().timeFormat(Locale.ShortFormat))
    toolTipSubText: Qt.formatDate(clock.dateTime, Qt.locale().dateFormat(Locale.LongFormat))

    Clock {
        id: clock
        trackSeconds: root.config.showSeconds
    }

    fullRepresentation: ClockFace {
        readonly property bool horizontalPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical

        // In a panel, the clock is a square as thick as the panel
        Layout.minimumWidth: horizontalPanel ? height : 24
        Layout.minimumHeight: verticalPanel ? width : 24
        Layout.maximumWidth: horizontalPanel ? height : Infinity
        Layout.maximumHeight: verticalPanel ? width : Infinity
        Layout.preferredWidth: horizontalPanel ? height : 360
        Layout.preferredHeight: verticalPanel ? width : 360

        time: clock.dateTime
        config: root.config
        brightness: (root.night ? root.config.nightBrightness : root.config.brightness) / 100

        Behavior on brightness {
            NumberAnimation { duration: 2000 }
        }
    }
}
