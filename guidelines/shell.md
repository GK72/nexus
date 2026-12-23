---
paths:
  - "**/*.sh"
---

# Shell

## Structure

A new script is written by `~/repos/nexus/tools/new-script.sh` from the template
`~/repos/nexus/templates/shell/script.sh`, with `--no-inputs` for a script without input files.

- Everything after the constants and the defaults of the options is in functions. The last line is
  `main "$@"`.
- The script's own work starts in `entrypoint`, which reads as the summary of the script. It gets
  the arguments after `--`.
- The functions between `# template: begin` and `# template: end` are the template's: `die`,
  `need_value`, `check_inputs` and `main`, which parses, checks and calls `entrypoint`. They are not
  edited, except `main` in a script without `--`.
- `parse_args` holds one aligned `case` line per option, short and long: `-o | --out)`. An option
  that takes a value fails without one.
- `usage` lists the required options first, then the optional ones with their default values.

A sourced library has functions only, no `main`, and `# shellcheck shell=bash` in place of the
shebang.

## Inputs

The files a script works on are positional operands, as in `cat` or `grep`: `script [OPTIONS...]
[FILE...]`. With no file, or with `-`, it reads stdin, and it stops with an error when stdin is a
terminal, so that it does not wait for input nobody sends.

```bash
# Weak: one file only, and no pipe
script.sh -i build.log

# Strong
script.sh build.log test.log
make 2>&1 | script.sh
```

- A script that needs a real path, to read a file twice, edit it in place or pass it to another
  tool, takes `FILE` without the stdin fallback, and its usage says so.
- An input with a role of its own, such as `--config` or `--schema`, is a named option with a
  default.
- A script without input files takes no positional arguments: one is an error.

## Paths

`$0` is the script that was started, `${BASH_SOURCE[0]}` the file that contains the line. A script
finds its neighbors with `$0`, a sourced file with `${BASH_SOURCE[0]}`.

Files elsewhere in the repository are found from its root, not with `..`, so that a script can move:

```bash
# Weak
source "$(dirname "$0")/../lib/feature.sh"

# Strong
ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
source "${ROOT}/lib/feature.sh"
```

## Formatting

A command with many options gets one option per line. So does each command in a `{ }` block.

```bash
# Weak
docker build --quiet --build-arg "BASH_TAG=${version}" --tag "${image}" "${ROOT}/tests/docker"

# Strong
docker build --quiet \
    --build-arg "BASH_TAG=${version}" \
    --tag "${image}" \
    "${ROOT}/tests/docker"
```

## Errexit

`set -e` is off in everything that runs as part of `if`, `while`, `&&` or `||`, functions and
subshells included, even if they turn it on again. Code that must stop at its first failure runs as a
plain command, and its exit code is read from `$?`.

```bash
# Weak: the stage goes on after its first failure
run_stage || rc=$?

# Strong
run_stage
rc=$?
```
