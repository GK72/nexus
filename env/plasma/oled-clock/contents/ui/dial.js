// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

.pragma library

.import "oled.js" as Oled

// Draws the dial on a 2D context, with the origin in the center and a dial radius of 200.
//
// `s` is what to draw, see `ClockFace.scene`. Angles are in turns, clockwise from 12.
// Colors are given by their place in the hue range, 0..1.

const unlit = "#4c4866";

function color(s, place, lightness, alpha) {
    const hue = s.hues[0] + (s.hues[1] - s.hues[0]) * place;
    return Qt.hsla(Oled.fraction(hue / 360), 1, lightness, alpha === undefined ? 1 : alpha);
}

// The ring's color goes back and forth, so it has no seam at 12
function ringColor(s, turn, lightness, alpha) {
    return color(s, Oled.backAndForth(s.drift + turn), lightness, alpha);
}

function polar(radius, turn) {
    const angle = (turn - 0.25) * 2 * Math.PI;
    return Qt.point(radius * Math.cos(angle), radius * Math.sin(angle));
}

// Blur is in device pixels, it isn't affected by the scale of the context
function glow(ctx, s, paint, blur) {
    ctx.shadowColor = paint;
    ctx.shadowBlur = blur * s.glow * s.scale;
}

function noGlow(ctx) {
    ctx.shadowColor = "transparent";
    ctx.shadowBlur = 0;
}

function line(ctx, from, to, turn, width, paint) {
    const start = polar(from, turn);
    const end = polar(to, turn);
    ctx.strokeStyle = paint;
    ctx.lineWidth = width;
    ctx.beginPath();
    ctx.moveTo(start.x, start.y);
    ctx.lineTo(end.x, end.y);
    ctx.stroke();
}

function dot(ctx, x, y, radius, paint) {
    ctx.fillStyle = paint;
    ctx.beginPath();
    ctx.arc(x, y, radius, 0, 2 * Math.PI);
    ctx.fill();
}

// Text centered on a point.
//
// Drawn as a path, because the strokes of a variable font overlap, which `fillText` would cut out: it
// ignores the fill rule. A path, in turn, ignores the alignment. 0.36 is about half of the height of
// the digits and capitals, relative to the font size.
function text(ctx, s, string, x, y, weight, size, paint) {
    ctx.font = weight + " " + size + "px '" + s.font + "'";
    ctx.fillStyle = paint;
    ctx.fillRule = Qt.WindingFill;
    ctx.beginPath();
    ctx.text(string, x - ctx.measureText(string).width / 2, y + 0.36 * size);
    ctx.fill();
}

// How bright the mark of a minute is, 0..1
function markLevel(s, mark) {
    if (s.ringEffect === 0) {
        const age = (s.minute - mark + 60) % 60;
        return Math.pow(Math.max(0, 1 - age / s.cometLength), 1.6);
    }
    return s.ringEffect === 1 && mark <= s.minute ? 1 : 0;
}

function ringMark(ctx, s, mark, paint) {
    const major = mark % 5 === 0;
    if (s.ringStyle === 1) {
        const at = polar(184, mark / 60);
        dot(ctx, at.x, at.y, major ? 4.5 : 2.4, paint);
    } else {
        line(ctx, 164, major ? 190 : 182, mark / 60, 3.4, paint);
    }
}

function ring(ctx, s) {
    for (let mark = 0; mark < 60; ++mark) {
        const level = markLevel(s, mark);
        // Behind the comet only the hours remain
        if (s.dim > 0 && level < 0.3 && (s.ringEffect !== 0 || mark % 5 === 0)) {
            ringMark(ctx, s, mark, ringColor(s, mark / 60, 0.34, s.dim));
        }
        if (level > 0.01) {
            const paint = ringColor(s, mark / 60, 0.63, level);
            if (level > 0.6) {
                glow(ctx, s, paint, 12 * level);
            }
            ringMark(ctx, s, mark, paint);
            noGlow(ctx);
        }
    }
}

function numbers(ctx, s) {
    for (let hour = 0; hour < 12; ++hour) {
        const at = polar(138, hour / 12);
        if (hour === s.hour) {
            const place = Oled.backAndForth(s.drift + 0.5);
            const paint = s.pulseHour ? pulseColor(s, place) : color(s, place, 0.68);
            glow(ctx, s, paint, 18);
            text(ctx, s, hour || 12, at.x, at.y, 700, 38, paint);
            noGlow(ctx);
        } else if (s.dim > 0 && (s.numbers === 0 || s.numbers === 1 && hour % 3 === 0)) {
            ctx.globalAlpha = s.dim;
            text(ctx, s, hour || 12, at.x, at.y, 300, 23, unlit);
            ctx.globalAlpha = 1;
        }
    }
}

// A color pulse runs through the hue range, a brightness pulse fades down to a third
function pulseColor(s, place) {
    return color(s, s.pulseMode & 2 ? s.pulse : place, 0.66, s.pulseMode & 1 ? 0.35 + 0.65 * s.pulse : 1);
}

function weekday(ctx, s, y) {
    const paint = pulseColor(s, Oled.backAndForth(s.drift + 0.5));
    for (let day = 0; day < 7; ++day) {
        const lit = day === s.weekday;
        const x = (day - 3) * 15;
        ctx.globalAlpha = lit ? 1 : Math.min(1, 1.4 * s.dim);
        if (lit) {
            glow(ctx, s, paint, s.pulseMode & 1 ? 5 + 13 * s.pulse : 14);
        }
        const fill = lit ? paint : unlit;
        switch (s.weekdayStyle) {
        case 0:
            text(ctx, s, s.weekdayNames[day], x, y, lit ? 700 : 400, 13, fill);
            break;
        case 1:
            dot(ctx, x, y, lit ? 4.2 : 2.6, fill);
            break;
        case 2:
            ctx.fillStyle = fill;
            ctx.fillRect(x - 5.5, y - 2, 11, 4);
            break;
        case 3: {
            const middle = 0.25 - (day - 3) * 0.04;
            ctx.lineCap = "butt";
            ctx.strokeStyle = fill;
            ctx.lineWidth = lit ? 5 : 3.5;
            ctx.beginPath();
            ctx.arc(0, 0, 112, (middle - 0.016) * 2 * Math.PI, (middle + 0.016) * 2 * Math.PI);
            ctx.stroke();
            ctx.lineCap = "round";
            break;
        }
        }
        noGlow(ctx);
    }
    ctx.globalAlpha = 1;
}

function date(ctx, s, y, size) {
    const paint = ctx.createLinearGradient(-size / 2, y - size / 2, size / 2, y + size / 2);
    paint.addColorStop(0, ringColor(s, 0, 0.65));
    paint.addColorStop(1, ringColor(s, 0.3, 0.7));
    text(ctx, s, s.date, 0, y, 200, size, paint);
}

function hand(ctx, s, turn, from, length, thickness, place) {
    const to = Math.max(from + 12, length);
    const paint = color(s, place, 0.6);
    line(ctx, from, to, turn, thickness + 6, "black");
    glow(ctx, s, paint, 18);
    line(ctx, from, to, turn, thickness, paint);
    noGlow(ctx);
}

function draw(ctx, s) {
    const long = s.date.length > 2;
    const straightDays = s.weekdayStyle < 3;
    const center = s.datePosition === 0;
    const centerFree = !center || (s.date === "" && !straightDays);

    ctx.textAlign = "left";
    ctx.textBaseline = "alphabetic";
    ctx.lineCap = "round";

    ring(ctx, s);
    if (s.numbers !== 3) {
        numbers(ctx, s);
    }
    if (s.date !== "") {
        date(ctx, s, center ? (straightDays ? -6 : 0) : 52, long ? 27 : center ? 52 : 38);
    }
    if (s.weekdayStyle !== 4) {
        weekday(ctx, s, !center ? 80 : s.date === "" ? 0 : long ? 20 : 32);
    }

    // The hands keep to the two ends of the hue range, so their colors never meet
    const wander = 0.4 * Oled.backAndForth(s.drift);
    const from = centerFree ? 16 : 66;
    hand(ctx, s, (s.hour + s.minute / 60) / 12, from, s.hourLength, s.hourThickness, wander);
    hand(ctx, s, s.minute / 60, from, s.minuteLength, s.minuteThickness, 0.6 + wander);
}
