#!/usr/bin/env bash
#
# Part of Nexus Library
#
# Tests of tools/skills/gui-apps/desktop.py: a program on a desktop of its own gets what the scripted
# mouse and keyboard do, and the screenshots show it.

# shellcheck disable=SC2329  # the cases are called by tap::case
set -euo pipefail
ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
# shellcheck source=../../deps/yci/lib/tap.sh
source "${ROOT}/deps/yci/lib/tap.sh"

DESKTOP="${TAP_ROOT}/tools/skills/gui-apps/desktop.py"
NAME="test-$$"
tap::require "${DESKTOP}"

desktop() {
    local command="$1"
    shift
    "${DESKTOP}" "${command}" --name "${NAME}" "$@"
}

log_of() {
    echo "/tmp/gui-desktop-$(id -u)/${NAME}/logs/$1.log"
}

typed_text_arrives() {
    desktop run zenity --entry --text Name
    desktop use 'type Hello, W0rld! {"a_b"}' 'wait 100' 'key enter' 'wait 400'
    tap::expect_contains "$(log_of zenity)" 'Hello, W0rld! {"a_b"}'
}

steps_from_stdin() {
    desktop run zenity --entry --text Name
    printf '%s\n' '# a comment' 'type abc' 'key shift+left' 'type d' 'key enter' 'wait 400' | desktop use
    tap::expect_contains "$(log_of zenity)" 'abd'
}

screenshot_shows_the_window() {
    local empty="${TAP_CASE_DIR}/empty.png" full="${TAP_CASE_DIR}/full.png"
    desktop use "shot ${empty}"
    desktop run zenity --info --text Hello
    desktop use 'still' "shot ${full}" 'close'
    tap::expect_contains <(file "${full}") 'PNG image data, 800 x 600, 8-bit/color RGB'
    (( $(stat -c %s "${full}") > $(stat -c %s "${empty}") + 2000 ))
}

window_is_resized() {
    desktop run zenity --text-info
    desktop use 'resize 640 410'
    desktop windows > "${TAP_CASE_DIR}/windows"
    tap::expect_contains "${TAP_CASE_DIR}/windows" '640x410'
    desktop use 'close'
}

reports_a_program_that_ends() {
    tap::run "${DESKTOP}" run --name "${NAME}" sh -c 'echo broken; exit 3'
    tap::expect_status 1
    tap::expect_contains "${TAP_STDERR}" 'ended with 3' 'broken'
}

refuses_step() {
    tap::run "${DESKTOP}" use --name "${NAME}" "$1"
    tap::expect_status 1
    tap::expect_contains "${TAP_STDERR}" "step '$1'"
}

hides_the_real_desktop() {
    DISPLAY=:98 WAYLAND_DISPLAY=real DBUS_SESSION_BUS_ADDRESS=unix:path=/real desktop run --wait 0 env
    sleep 0.3
    ! grep -E ':98|real$' "$(log_of env)"
}

stop_leaves_nothing() {
    desktop run zenity --info --text Hello
    desktop stop
    tap::run "${DESKTOP}" windows --name "${NAME}"
    tap::expect_status 1
    ! pgrep -f "gui-${NAME}"
}

if command -v kwin_wayland > /dev/null && command -v zenity > /dev/null; then
    trap 'desktop stop 2> /dev/null || true' EXIT
    desktop start --size 800x600 --limit 3 > /dev/null

    tap::case "typed text arrives"                      typed_text_arrives
    tap::case "reads the steps from stdin"              steps_from_stdin
    tap::case "a screenshot shows the window"           screenshot_shows_the_window
    tap::case "a window is resized"                     window_is_resized
    tap::case "reports a program that ends at once"     reports_a_program_that_ends
    tap::case "refuses an unknown step"                 refuses_step 'jump 1'
    tap::case "refuses a step without its values"       refuses_step 'click 1'
    tap::case "refuses an unknown key"                  refuses_step 'key hyper'
    tap::case "hides the real desktop"                  hides_the_real_desktop
    tap::case "stop leaves nothing running"             stop_leaves_nothing
else
    tap::skip "a desktop of its own" "KWin or zenity not installed"
fi
tap::done
