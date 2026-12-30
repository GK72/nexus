// Part of Nexus Library
//
// A button for each light, and the last error.
//
// SPDX-License-Identifier: Unlicense

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

ColumnLayout {
    id: buttons

    required property var widget

    Layout.minimumWidth: Kirigami.Units.gridUnit * 12
    Layout.minimumHeight: implicitHeight
    Layout.preferredWidth: Layout.minimumWidth
    Layout.preferredHeight: implicitHeight

    spacing: Kirigami.Units.smallSpacing

    Repeater {
        model: buttons.widget.lights

        PlasmaComponents.Button {
            required property var modelData
            readonly property var on: buttons.widget.isOn[modelData.id] // undefined if not known

            Layout.fillWidth: true
            text: modelData.name
            icon.name: on === false ? "redshift-status-off" : "games-hint"
            enabled: !buttons.widget.isBusy(modelData.name)
            checkable: true
            checked: on === true
            onClicked: {
                // A click checks the button by itself, but only the bridge knows the state
                checked = Qt.binding(() => on === true);
                buttons.widget.toggle(modelData.name);
            }
        }
    }

    PlasmaComponents.Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: buttons.widget.error
        textFormat: Text.PlainText
        color: Kirigami.Theme.negativeTextColor
        wrapMode: Text.Wrap
        maximumLineCount: 4
        elide: Text.ElideRight
    }

    Item {
        Layout.fillHeight: true
    }
}
