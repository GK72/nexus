// Part of Nexus Library
//
// The dial and the hands, without any Plasma dependency.
//
// SPDX-License-Identifier: Unlicense

import QtQuick

import "dial.js" as Dial
import "oled.js" as Oled

Item {
    id: face

    property date time: new Date()
    // The entries of config/main.xml
    required property var config
    property real brightness: config.brightness / 100

    readonly property int minutes: Oled.localMinutes(time)
    readonly property real size: Math.min(width, height)
    // On a small clock, e.g., in a panel, the configured distance would be too much
    readonly property real shiftDistance: config.pixelShift ? Math.min(config.shiftDistance, size * 0.1) : 0

    // What to draw. Follows the minutes and not `time`, so a second doesn't cause a repaint.
    readonly property var scene: {
        const now = new Date((minutes + time.getTimezoneOffset()) * 60000);
        const locale = Qt.locale();
        const firstDay = locale.firstDayOfWeek % 7;
        const dateFormat = ["d", "d MMM", ""][config.dateFormat];

        return {
            scale: dial.width / 400,
            hour: now.getHours() % 12,
            minute: now.getMinutes(),
            date: dateFormat ? locale.toString(now, dateFormat) : "",
            weekday: (now.getDay() - firstDay + 7) % 7,
            weekdayNames: [0, 1, 2, 3, 4, 5, 6].map(
                day => locale.standaloneDayName((firstDay + day) % 7, Locale.NarrowFormat)),
            hues: Oled.hueRange(config.palette, config.hueFrom, config.hueTo),
            drift: config.drift ? Oled.fraction(minutes / config.driftPeriod) : 0,
            pulse: Oled.pulse(minutes, config.pulsePeriod),
            pulseMode: config.pulseMode,
            pulseHour: config.pulseHour,
            ringStyle: config.ringStyle,
            ringEffect: config.ringEffect,
            cometLength: config.cometLength,
            numbers: config.numbers,
            datePosition: config.datePosition,
            weekdayStyle: config.weekdayStyle,
            font: config.fontFamily,
            glow: config.glow / 100,
            dim: config.dimLevel / 100,
            hourLength: config.hourLength * 2,
            hourThickness: config.hourThickness,
            minuteLength: config.minuteLength * 2,
            minuteThickness: config.minuteThickness
        };
    }

    Item {
        id: dial

        readonly property point offset: Oled.shift(face.minutes, face.shiftDistance, face.config.shiftSpeed)

        x: (face.width - width) / 2 + offset.x
        y: (face.height - height) / 2 + offset.y
        width: Math.max(0, face.size - 2 * face.shiftDistance)
        height: width

        Rectangle {
            anchors.fill: parent
            visible: face.config.blackFace
            radius: width / 2
            color: "black"
            antialiasing: true
        }

        Canvas {
            id: canvas

            readonly property var scene: face.scene

            anchors.fill: parent
            opacity: face.brightness

            onSceneChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.translate(width / 2, height / 2);
                ctx.scale(scene.scale, scene.scale);
                Dial.draw(ctx, scene);
            }
        }

        // Seconds are a dot running around, inside the ring. Not on the canvas, as moving it is cheap.
        Item {
            anchors.centerIn: parent
            visible: face.config.showSeconds
            opacity: face.brightness
            rotation: face.time.getSeconds() * 6

            Rectangle {
                x: -width / 2
                y: -dial.width * 0.39 - height / 2
                width: Math.max(2, dial.width * 0.014)
                height: width
                radius: width / 2
                color: Dial.ringColor(face.scene, 0.25, 0.7)
                antialiasing: true
            }
        }
    }
}
