---
name: shell-script
description: Write a new shell script of the author's from the Nexus template, or bring an existing one in line with it (header, usage, argument handling, entrypoint). Use when asked for a Bash or shell script, a command-line helper or a wrapper that gets saved in a repository. Not for one-off commands, or for the stages of a CI pipeline.
---

# Shell Script

1. **Read the guidelines**: `~/repos/nexus/guidelines/shell.md` and `code.md` next to it.
2. **New script**: run `~/repos/nexus/tools/new-script.sh -p PROJECT -b BRIEF -l LICENSE FILE`
   (`LICENSE` is the one of the repository), with `--no-inputs` when the script reads no files.
   Write the work in `entrypoint` (and `process` for one file), and replace the sample options.
   Leave the part between `# template: begin` and `# template: end` as it is; remove `--` and
   `FORWARDED` if the script does not need them, which is the only change to `main`.
   **Existing script**: keep its behavior and options, unless the author agrees to a change. If
   options change, update every caller, workflow and page that names them.
3. **Check**: `shellcheck`, `--help`, an unknown option, an option without its value, and a real
   run. Scripts that run on macOS must work with Bash 3.2.
4. **Lint in CI**: add the script to the `lint` stage of the repository's pipeline.
