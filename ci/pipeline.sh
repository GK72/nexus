#!/usr/bin/env bash
#
# Part of Nexus Library
#
# The CI pipeline of Nexus, run with Ystre CI, the `deps/yci` submodule (see its book, `doc/yci`).
# By default in place, on the working tree, where the C++ build is the developer build (`build/debug`).
# The file headers are allowed to fail until the old headers are migrated (`--strict` to enforce).
#
#   ci/pipeline.sh                          everything
#   ci/pipeline.sh --changed                only what the changes since master affect
#   ci/pipeline.sh --only function-test     a group of stages (and what they need)
#   ci/pipeline.sh --clean                  on a fresh clone of HEAD in /tmp/workspace/nexus
#   ci/pipeline.sh --list                   the stages, and what would run
#   ci/pipeline.sh --help                   all options

ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
# shellcheck source=../deps/yci/lib/yci.sh
source "${ROOT}/deps/yci/lib/yci.sh" || { echo "run: git submodule update --init" >&2; exit 2; }

LINT_PATHS='ci/ tools/ci/ tools/tmux.sh tools/new-script.sh tools/skills/ templates/shell/ tests/'
HEADER_CHECKER_PATHS='*.cpp *.hpp *.h .file-headers.toml tools/file_headers.py'
CPP_PATHS='CMakeLists.txt CMakeUserPresets.json *.cmake cmake/ conanfile.txt deps/ libbtx/ liblexy/ libnxs/ heimdall/ btx/ msg-gen/'
TEST_PATHS='tests/common.sh tests/data/ deps/yci'
SCRIPT_TEST_PATHS='tools/rename.sh tools/new-script.sh templates/shell/ deps/yci'
DOC_PATHS='doc/ res/adoc/ tools/doc.sh tools/doc-site.sh tools/asciidoc/'

lint_shell() {
    command -v shellcheck >/dev/null || yci::skip "shellcheck not installed"
    shellcheck --external-sources \
        tools/ci/*.sh \
        tools/tmux.sh \
        tools/new-script.sh \
        tools/skills/*/*.sh \
        templates/shell/*.sh \
        ci/*.sh \
        tests/common.sh \
        tests/function/*.sh \
        tests/doc/*.sh \
        tests/tools/*.sh
}

unit_test() {
    local out="${YCI_STAGE_DIR}/ctest.txt"
    ctest --test-dir build/debug --output-on-failure | tee "${out}"
    yci::note "$(grep -Eo '[0-9]+% tests passed.*' "${out}")"
}

docs() {
    tools/doc-site.sh --working-tree --out "${YCI_ARTIFACTS}/site"
    yci::note "$(find "${YCI_ARTIFACTS}/site" -name '*.html' | wc -l) pages"
}

install() {
    [[ -z "$(git status --porcelain)" ]] || { echo "uncommitted changes: commit before deploying" >&2; return 1; }
    baldr build -b Release -D CMAKE_INSTALL_PREFIX="${HOME}/.local" --target install
}

yci::init nexus
yci::stage  lint-shell    --paths "${LINT_PATHS}" -- lint_shell
yci::stage  file-headers  --paths "${HEADER_CHECKER_PATHS}" --allow-failure   -- python3 tools/file_headers.py --check
yci::stage  tools-test    --paths 'tools/*.py'                                -- python3 tools/file_headers_test.py
yci::stages script-test   --paths "${SCRIPT_TEST_PATHS}"                      -- tests/tools/*.sh
yci::stage  autopilot-test --paths 'tools/autopilot/'                         -- python3 -m unittest discover -s tools/autopilot -p '*_test.py'
yci::stage  build         --paths "${CPP_PATHS}"                              -- baldr build -b Debug
yci::stage  unit-test     --paths "${CPP_PATHS}"               --needs build  -- unit_test
yci::stages function-test --paths "${CPP_PATHS} ${TEST_PATHS}" --needs build  -- tests/function/*.sh
yci::stage  doc-unit-test --paths 'tools/asciidoc/'                           -- ruby tools/asciidoc/lib/diff_test.rb
yci::stages doc-test      --paths "${DOC_PATHS} tests/doc/"                   -- tests/doc/*.sh
yci::stage  docs          --paths "${DOC_PATHS}"                              -- docs
yci::stage  install       --manual --needs 'unit-test function-test'          -- install
yci::main "$@"
