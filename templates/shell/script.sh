#!/usr/bin/env bash
#
# Part of __project__
#
# @brief   __brief__
#
# @author      Gábor Krisztián Girhiny
# @created     __date__
# @updated     __date__
# @status      experimental
# @reviewed    none
# SPDX-License-Identifier: __license__

set -euo pipefail

INPUTS=()                                                                       # inputs
JOBS=1
VERBOSE=0
FORWARDED=()

usage() {
    cat << EOF
Description: __brief__

usage: ${0##*/} [OPTIONS...] [FILE...] [-- ARGS...]

    FILE                            The files to read; stdin when none or '-'   # inputs
                                                                                # inputs
Optional parameters:
    -j | --jobs <INT>               Number of parallel jobs
                                    Default value: 1
    -v | --verbose                  Print more
    -h | --help                     This help
EOF
}

parse_args() {
    while (( $# )); do
        case "$1" in
            -j | --jobs)            need_value "$@"; JOBS="$2";           shift 2 ;;
            -v | --verbose)         VERBOSE=1;                            shift ;;
            -h | --help)            usage;                                exit 0 ;;
            --)                     shift; FORWARDED=("$@");              break ;;
            [!-]* | -)              INPUTS+=("$1");                       shift ;;  # inputs
            *)                      die "unknown argument '$1' (see --help)" ;;
        esac
    done
}

check_args() {
    check_inputs                                                                # inputs
    [[ "${JOBS}" =~ ^[1-9][0-9]*$ ]] || die "not a number of jobs: ${JOBS}"
}

# entrypoint [ARGS...]: what the script does, with the arguments after '--'.
entrypoint() {
    if (( VERBOSE )); then
        echo "running with ${JOBS} jobs, forwarding $# arguments" >&2
    fi
    # inputs: begin

    local file
    for file in "${INPUTS[@]}"; do
        process "${file}" "$@"
    done
    # inputs: end
}

# inputs: begin
# process FILE [ARGS...]: what the script does with one file, '-' for stdin.
process() {
    local file="$1"
    shift
    [[ "${file}" != - ]] || file=/dev/stdin
    echo "${file}: $(wc -l < "${file}") lines"
}
# inputs: end

# template: begin

die() {
    echo "error: $*" >&2
    exit 2
}

# need_value OPTION [VALUE]: stops if the option came without its value.
need_value() {
    (( $# > 1 )) || die "$1 needs a value (see --help)"
}

# inputs: begin
# check_inputs: stdin when no file is given, unless it is a terminal; every file exists.
check_inputs() {
    if (( ${#INPUTS[@]} == 0 )); then
        [[ ! -t 0 ]] || die "no input: give a file or pipe one in (see --help)"
        INPUTS=(-)
    fi

    local file
    for file in "${INPUTS[@]}"; do
        [[ "${file}" == - || -f "${file}" ]] || die "no such file: ${file}"
    done
}
# inputs: end

main() {
    parse_args "$@"
    check_args
    entrypoint ${FORWARDED[@]+"${FORWARDED[@]}"}
}

# template: end

main "$@"
