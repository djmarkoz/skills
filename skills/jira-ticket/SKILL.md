---
name: jira-ticket
description: Print a Jira ticket (title, description, In Scope) for the current work or a described change.
metadata:
  author: Mark F <898517+djmarkoz@users.noreply.github.com>
---

# Jira ticket

Print a Jira ticket for the current work (or the change the user describes), as text in the reply. Do not create
anything in Jira.

Format:

**Title:** <short functional title>

**Description:** <2-3 sentences: the problem or current behaviour, and what changes for users>

**In Scope**
- <functional item>
- ...

Rules:
- Maximum 10 lines in total.
- Write in the user's language, including the Title and Description labels.
- Functional only: what users or callers can do or see differently. No files, refactors or implementation details.
- In Scope: 3-6 short bullets, one behaviour each.
- Avoid `code` formatting (backticks) in the title, description and bullets: write command and flag names as plain
  text (e.g. git push, --force).
- Do not add an Out of Scope section or mention what is not changed, unless the user asks for it.
- Apply the unslop rules to the title, description and bullets: read ~/.agents/skills/unslop/SKILL.md and rewrite the
  draft against it before printing the ticket.
