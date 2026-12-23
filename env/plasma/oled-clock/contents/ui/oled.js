// Part of Nexus Library
// SPDX-License-Identifier: Unlicense

.pragma library

// Everything here depends only on the time, so there's no state to keep.

// Hue ranges in degrees; the custom palette comes after these
const palettes = [
    [186, 330],     // Neon: cyan, violet, pink
    [186, 275],     // Cold: cyan to violet
    [262, 395],     // Warm: violet, pink, orange
    [0, 360]        // The full wheel
];

function hueRange(palette, customFrom, customTo) {
    return palette < palettes.length ? palettes[palette] : [customFrom, customTo];
}

// Minutes since the epoch in local time, so that periods of an hour start on the hour.
function localMinutes(time) {
    return Math.floor(time.getTime() / 60000) - time.getTimezoneOffset();
}

function fraction(x) {
    return x - Math.floor(x);
}

// 0 -> 1 -> 0 while `x` goes from one integer to the next
function backAndForth(x) {
    return 1 - Math.abs(2 * fraction(x) - 1);
}

// 0 at the start of the period, 1 halfway, with a smooth turn
function pulse(minutes, period) {
    return 0.5 - 0.5 * Math.cos(2 * Math.PI * fraction(minutes / period));
}

// Offset of the dial from the center, at most `distance` in each direction.
//
// The two directions swing at different, unrelated speeds, so the path covers the whole square
// instead of repeating a circle. `speed` is the typical movement in 15 minutes.
function shift(minutes, distance, speed) {
    if (distance <= 0) {
        return Qt.point(0, 0);
    }
    const step = speed / (15 * distance);
    return Qt.point(distance * Math.sin(minutes * step), distance * Math.sin(minutes * step * 0.7861));
}

// Whether `hour` is in [start, end), which may wrap around midnight.
function isNight(hour, start, end) {
    return start <= end
        ? hour >= start && hour < end
        : hour >= start || hour < end;
}
