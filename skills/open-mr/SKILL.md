---
name: open-mr
description: Open a merge request for the current changes, with a short functional description.
metadata:
  author: Mark F <898517+djmarkoz@users.noreply.github.com>
---

# Open MR

Open a merge request for the current changes.

Pushing: when the user invokes this skill explicitly (`/open-mr` in Claude Code, `$open-mr` in Codex), that counts as explicit permission to push the
current branch for this MR (one regular push, never a force push). If an MR already exists for the branch, push the
new commits and update its description instead of opening a new one. When the skill is not invoked by the user, ask
before pushing as usual.

MR description rules:
- Maximum 10 lines.
- Describe functional changes only: what behavior now differs for users or callers.
- Do not describe code-level changes (files, refactors, implementation details).
- Do not mention what was not changed.
- Do not add follow-ups, open questions or other notes from the conversation; report those to the user instead.
- If there are breaking API changes, describe each one and what callers must update.
- Only mention breaking API changes when they exist. Never state that there are none.
- Apply the unslop rules to the title and description: read `~/.agents/skills/unslop/SKILL.md` and rewrite the draft
  against it before creating or updating the MR.

Passing the description:
- Write the description to a temp file with a quoted heredoc (`<<'EOF'`) and pass it with `--description "$(cat file)"`.
  Never escape backticks (`\``) inside a quoted heredoc: the backslashes end up literally in the MR.
- After creating or updating, check the stored description (`glab mr view <id> -F json | jq -r .description`) for
  stray `\` characters.
