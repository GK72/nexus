#!/usr/bin/env bash
#
# Part of Nexus Library
#
# @brief   Writes a new shell script from the Nexus template, with or without input files.
#
# The template marks the input handling with `# inputs` at the end of a line and with
# `# inputs: begin` and `# inputs: end` around blocks. With inputs the markers go; without, the
# marked lines go with them, and so does `[FILE...]` in the usage. The `# template:` markers stay:
# they show which part of the script is the template's.
#
# @author      Gábor Krisztián Girhiny
# @created     2026-12-23
# @updated     2026-12-23
# @status      experimental
# @reviewed    read
# SPDX-License-Identifier: BSL-1.0

set -euo pipefail

ROOT="$(git -C "$(dirname "$(realpath "$0")")" rev-parse --show-toplevel)"
TEMPLATE="${ROOT}/templates/shell/script.sh"

OUT=""
INPUTS=1
PROJECT=""
BRIEF=""
LICENSE=""

usage() {
    cat << EOF
Description: Writes a new shell script from the Nexus template, with or without input files.

usage: ${0##*/} [OPTIONS...] <FILE>

    FILE                            The script to write; must not exist

Optional parameters:
    -n | --no-inputs                A script without input files: it takes no positional arguments
    -p | --project <NAME>           The project in the header
    -b | --brief <TEXT>             The one-sentence summary in the header and the usage
    -l | --license <ID>             The SPDX license identifier of the repository
                                    A value not given stays a __placeholder__ to fill in.
    -h | --help                     This help
EOF
}

parse_args() {
    while (( $# )); do
        case "$1" in
            -n | --no-inputs)       INPUTS=0;                             shift ;;
            -p | --project)         need_value "$@"; PROJECT="$2";        shift 2 ;;
            -b | --brief)           need_value "$@"; BRIEF="$2";          shift 2 ;;
            -l | --license)         need_value "$@"; LICENSE="$2";        shift 2 ;;
            -h | --help)            usage;                                exit 0 ;;
            [!-]*)                  [[ -z "${OUT}" ]] || die "more than one file: $1"
                                    OUT="$1";                             shift ;;
            *)                      die "unknown argument '$1' (see --help)" ;;
        esac
    done
}

check_args() {
    [[ -n "${OUT}" ]] || die "no file given (see --help)"
    [[ ! -e "${OUT}" ]] || die "already exists: ${OUT}"
    [[ -d "$(dirname "${OUT}")" ]] || die "no such directory: $(dirname "${OUT}")"
}

# render: the template with the input handling kept or cut, and the placeholders filled in.
render() {
    PROJECT="${PROJECT}" BRIEF="${BRIEF}" LICENSE="${LICENSE}" DATE="$(date +%F)" \
        awk -v inputs="${INPUTS}" '
            function fill(line, name, value,    at, out) {
                if (value == "") return line
                out = ""
                while ((at = index(line, name)) > 0) {
                    out = out substr(line, 1, at - 1) value
                    line = substr(line, at + length(name))
                }
                return out line
            }
            /^[[:space:]]*# inputs: begin$/ { cut = !inputs; next }
            /^[[:space:]]*# inputs: end$/   { cut = 0; next }
            cut { next }
            /(^|[[:space:]])# inputs$/ {
                if (!inputs) next
                sub(/[[:space:]]*# inputs$/, "")
            }
            !inputs { gsub(/ \[FILE\.\.\.\]/, "") }
            {
                $0 = fill($0, "__project__", ENVIRON["PROJECT"])
                $0 = fill($0, "__brief__",   ENVIRON["BRIEF"])
                $0 = fill($0, "__license__", ENVIRON["LICENSE"])
                $0 = fill($0, "__date__",    ENVIRON["DATE"])
                print
            }
        ' "${TEMPLATE}"
}

entrypoint() {
    render > "${OUT}"
    chmod +x "${OUT}"
    echo "${OUT}"
}

# template: begin

die() {
    echo "error: $*" >&2
    exit 2
}

# need_value OPTION [VALUE]: stops if the option came without its value.
need_value() {
    (( $# > 1 )) || die "$1 needs a value (see --help)"
}

main() {
    parse_args "$@"
    check_args
    entrypoint
}

# template: end

main "$@"
