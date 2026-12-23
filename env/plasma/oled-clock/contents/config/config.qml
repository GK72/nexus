import QtQuick

import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Appearance")
        icon: "clock"
        source: "ConfigAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Colors and Pulse")
        icon: "color-management"
        source: "ConfigColors.qml"
    }
    ConfigCategory {
        name: i18n("OLED Protection")
        icon: "video-display"
        source: "ConfigProtection.qml"
    }
}
