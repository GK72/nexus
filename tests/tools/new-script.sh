#!/usr/bin/env bash
#
# Part of Nexus Library
#
# Tests of tools/new-script.sh: the scripts it writes, with and without input files.

# shellcheck disable=SC2329  # the cases are called by tap::case
set -euo pipefail
ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
# shellcheck source=../../deps/yci/lib/tap.sh
source "${ROOT}/deps/yci/lib/tap.sh"

NEW_SCRIPT="${TAP_ROOT}/tools/new-script.sh"
tap::require "${NEW_SCRIPT}"

# generate [OPTION...]: writes script.sh in the case's directory; SCRIPT is its path.
generate() {
    SCRIPT="${TAP_CASE_DIR}/script.sh"
    tap::run "${NEW_SCRIPT}" "$@" "${SCRIPT}"
    tap::expect_status 0
    [[ -x "${SCRIPT}" ]]
}

# lacks FILE PATTERN...: no line of FILE matches a PATTERN (grep -e); prints the ones that do.
lacks() {
    local file="$1"
    shift

    local patterns=() pattern
    for pattern in "$@"; do
        patterns+=(-e "${pattern}")
    done
    if grep -n "${patterns[@]}" "${file}"; then
        return 1
    fi
}

no_markers() {
    generate
    lacks "${SCRIPT}" '# inputs'

    rm "${SCRIPT}"
    generate --no-inputs
    lacks "${SCRIPT}" '# inputs' 'INPUTS' 'FILE'
    grep -q '^# template: begin$' "${SCRIPT}"
}

placeholders() {
    generate -p Nexus -b 'Counts & sorts a/b.' -l BSL-1.0
    tap::expect_contains "${SCRIPT}" '# Part of Nexus' '# @brief   Counts & sorts a/b.' \
        "# @created     $(date +%F)" '# SPDX-License-Identifier: BSL-1.0'
    lacks "${SCRIPT}" '__[a-z]*__'
}

lints() {
    generate
    shellcheck "${SCRIPT}"

    rm "${SCRIPT}"
    generate --no-inputs
    shellcheck "${SCRIPT}"
}

reads_files() {
    generate
    printf '1\n2\n' > "${TAP_CASE_DIR}/two"
    tap::run "${SCRIPT}" "${TAP_CASE_DIR}/two" -- forwarded
    tap::expect_status 0
    tap::expect_stdout "${TAP_CASE_DIR}/two: 2 lines"
}

reads_stdin() {
    generate
    tap::expect_eq "$(printf '1\n2\n3\n' | "${SCRIPT}")" "/dev/stdin: 3 lines"
    tap::expect_eq "$(printf '1\n' | "${SCRIPT}" -)" "/dev/stdin: 1 lines"
}

refuses_terminal() {
    generate
    tap::run script -qc "${SCRIPT}" /dev/null
    tap::expect_contains "${TAP_OUTPUT}" "no input: give a file or pipe one in"
}

refuses_missing_file() {
    generate
    tap::run "${SCRIPT}" "${TAP_CASE_DIR}/missing"
    tap::expect_status 2
}

without_inputs() {
    generate --no-inputs
    tap::run "${SCRIPT}" -v -- a b
    tap::expect_status 0

    tap::run "${SCRIPT}" stray
    tap::expect_status 2
    tap::expect_contains "${TAP_STDERR}" "unknown argument 'stray'"
}

# refuses ARG...: new-script.sh exits with 2.
refuses() {
    touch "${TAP_CASE_DIR}/exists"
    cd "${TAP_CASE_DIR}"
    tap::run "${NEW_SCRIPT}" "$@"
    tap::expect_status 2
}

tap::case "no input markers are left"            no_markers
tap::case "fills in the placeholders"            placeholders

if command -v shellcheck > /dev/null; then
    tap::case "both variants pass shellcheck"    lints
else
    tap::skip "both variants pass shellcheck"    "shellcheck not installed"
fi

tap::case "reads the files given"                reads_files
tap::case "reads stdin without files or with -"  reads_stdin

if command -v script > /dev/null; then
    tap::case "refuses stdin from a terminal"    refuses_terminal
else
    tap::skip "refuses stdin from a terminal"    "script (util-linux) not installed"
fi

tap::case "refuses a missing file"               refuses_missing_file
tap::case "without inputs, refuses a file"       without_inputs
tap::case "refuses an existing file"             refuses exists
tap::case "refuses no file"                      refuses
tap::case "refuses two files"                    refuses a.sh b.sh
tap::case "refuses an option without value"      refuses x.sh --brief
tap::done
