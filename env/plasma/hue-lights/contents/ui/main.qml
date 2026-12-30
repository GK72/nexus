// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

import QtQuick

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    // Run by `sh`. Plasma doesn't have HUE_USER and HUE_ADDRESS, these come from ~/.tenv.
    readonly property string script: '. "$HOME/.tenv" && "$HOME/nxs/tools/hue.py"'

    // The ids are from LIGHT_MAP of hue.py
    readonly property var lights: [
        { name: "strip", id: 5 },
        { name: "go", id: 8 },
        { name: "desk", id: 2 }
    ]

    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        || Plasmoid.formFactor === PlasmaCore.Types.Vertical

    property var isOn: ({})     // Light id -> bool, empty until the first answer
    property var running: ({})  // Command -> name of the light
    property string listCommand // The latest `list`, answers of the earlier ones are outdated
    property int runs: 0
    property string error

    function run(argument: string): string {
        // The number makes each command different, the data source runs equal ones only once
        const command = `${script} ${argument} # ${++runs}`;
        shell.connectSource(command);
        return command;
    }

    function refresh() {
        listCommand = run("list");
    }

    function toggle(name: string) {
        error = "";
        const command = run(name);
        running = Object.assign({}, running, { [command]: name });
    }

    function isBusy(name: string): bool {
        return Object.values(running).includes(name);
    }

    // Python's connection errors contain the URL, with HUE_USER and HUE_ADDRESS in it
    function withoutSecrets(message: string): string {
        return message.replace(/\/api\/[^\/\s]+/g, "/api/...").replace(/(host[= ]'|\/\/)[^'\/]+/gi, "$1...");
    }

    function finished(command: string, exitCode: int, stdout: string, stderr: string) {
        if (exitCode !== 0) {
            error = withoutSecrets(stderr.trim().split("\n").pop()) || i18n("Exit code %1", exitCode);
            errorTimer.restart();
        }

        if (command in running) {
            const others = Object.assign({}, running);
            delete others[command];
            running = others;
            if (exitCode === 0) {
                refresh();
            }
        } else if (command === listCommand) {
            // Lines like: 5 ('Name', True)
            const states = {};
            for (const line of stdout.split("\n")) {
                const match = line.match(/^(\d+) .* (True|False)\)$/);
                if (match) {
                    states[match[1]] = match[2] === "True";
                }
            }
            isOn = states;
        }
    }

    Plasmoid.icon: "games-hint"
    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation

    onExpandedChanged: {
        if (inPanel && expanded) {
            refresh();
        }
    }
    Component.onCompleted: {
        if (!inPanel) {
            refresh();
        }
    }

    Plasma5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (command, data) => {
            disconnectSource(command);
            root.finished(command, data["exit code"], data["stdout"], data["stderr"]);
        }
    }

    Timer {
        id: errorTimer
        interval: 8000
        onTriggered: root.error = ""
    }

    compactRepresentation: Kirigami.Icon {
        source: Plasmoid.icon
        active: mouse.containsMouse

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: LightButtons {
        widget: root
    }
}
