# Release signoff

The GitHub release workflow is intentionally blocked until a signoff exists at:

`release/signoffs/<tag>.json`

Test and commit the complete release source first. Copy `signoff-template.json`,
name it after the future immutable release tag, and set `tested_commit` to that
tested source commit. Commit only the signoff file in the next commit, then tag
that signoff-only commit. Every gate requires `"status": "pass"` and concrete
evidence.

The validator requires the tagged commit's sole parent to be `tested_commit`
and rejects the tag if that final commit changes anything except its matching
signoff file. This avoids an impossible self-reference while preserving exact,
auditable source identity.

The signoff is reviewable release evidence; it is not included in the plugin ZIP.
