---
paths:
  - "**/*.{sh,py,rb,js,cmake}"
  - "**/*.{h,hpp,cpp}"
---

# Code

## Header

Every file starts with a header. Its tags, their order, values and alignment are those of
`~/repos/nexus/tools/file_headers.py` (its docstring), in the comment syntax of the language.

- `@updated` moves when the code changes, not for a change to the header or a comment.
- `@status` and `@reviewed` are raised by the author only.
- Examples and templates that get copied into other projects carry no header.

## Comments

Only modules, classes and functions are documented, above their definition. There are no comments
inside the code: a part that needs explaining becomes a function with a name that says it, and a
reason that is not obvious goes into the function's documentation.

```bash
# Weak: a comment as the title of a section
# Links to other pages: the page and the section exist
while IFS=: read -r page link; do

# Strong: a function
# Reports every broken link between the pages. Fails if there is one.
check_links() {
```

Directives for tools, such as `# shellcheck disable=`, are not comments in this sense.

What spans several modules or files is documented in the User Guide or the Developer's Manual, not
in one of the files.

## Named values

A value whose meaning is not obvious from where it is used gets a named constant.

```cpp
// Weak
.ui_scale = 0.0f,

// Strong
.ui_scale = gfx::DesktopScale,
```

## Blank lines

Blank lines separate the steps of a function: its setup, each part of its work, and its result.

```bash
# Weak
local first_line start rc secs
first_line=$(( $(wc -l < "${YCI_STAGE_LOG}") + 1 ))
printf '#> step %s\n' "${name}"
start="$(yci::_now)"
set +e
( set -euo pipefail; "$@" )
rc=$?
set -e
secs="$(yci::_elapsed "${start}" "$(yci::_now)")"

# Strong
local first_line start rc secs

first_line=$(( $(wc -l < "${YCI_STAGE_LOG}") + 1 ))
printf '#> step %s\n' "${name}"
start="$(yci::_now)"

set +e
( set -euo pipefail; "$@" )
rc=$?
set -e

secs="$(yci::_elapsed "${start}" "$(yci::_now)")"
```

## Modules

Features are isolated as much as possible into their own files and modules,
especially if they have dependencies (a tool, a library).
