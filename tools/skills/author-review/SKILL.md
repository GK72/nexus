---
name: author-review
description: Go through code or scripts together with the author, who comments while Claude fixes, and turn the comments into guidelines. Use when the author says they are reviewing something ("let's review", "I'm starting with X"), gives review comments on a file, or points to a review commit. Not for Claude finding bugs by itself (code-review).
---

# Author Review

The author reads and comments; Claude fixes, and keeps what can be reused.

1. **Read the guidelines**: `review.md`, `code.md` and the one of the file's language or topic, in
   `~/repos/nexus/guidelines/`. For `.adoc`, use the `documenting` skill.
2. **Agree on the file.** One at a time, in the order the author picks.
3. **Handle each comment** as `review.md` says. A question gets an answer, not a change.
4. **Verify**: run the project's pipeline (`ci/pipeline.sh`) or its tests after the fixes.
5. **Report**: what changed, where else it applied, and the proposed rules in a list to accept or
   reject. Then ask whether to raise `@status` and `@reviewed`.
