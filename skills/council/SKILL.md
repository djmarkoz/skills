---
name: council
description: Get review or feedback from a council of the latest Gemini Neon, GPT Astra and Claude Fable models and iterate until they are satisfied. Use when the user says "council".
argument-hint: "[members] [request]"
metadata:
  author: Mark F <898517+djmarkoz@users.noreply.github.com>
---

# Council

Based on [t3dotgg/tstack council](https://github.com/t3dotgg/tstack/blob/main/skills/council/SKILL.md).

Three delegates work on the user's request, usually a review or feedback. You (the orchestrator) check their
findings, fix what you agree with, and ask for a fresh review until all delegates are satisfied.

## 1. Prepare

Before a review, address open MR comments, fix known issues, and run the relevant unit tests and linters (never
integration tests or local services). Give the council the updated implementation. Do not hold back known fixes
until the reviews return. If the user wants to drop the implementation and explore new ideas, skip fixes to code that
will be replaced.

Run `git status --short`. Do not stash, discard or review uncommitted changes that are not part of this work. If they
are in separate paths, limit the review to the paths of this change (`git diff <BASE> -- <paths>`). If they are mixed
into the same files, stop and ask.

## 2. Members

If the user names council members, use those. Otherwise use the latest model of each of these families, all on high
effort:

| Member | Search | `target` | Latest at the time of writing |
| --- | --- | --- | --- |
| Gemini Neon | `neon` | `{providerInstanceId: "antigravity", model: "<id>", options: {thought_level: "high"}}` | `gemini-4-neon` |
| GPT Astra | `astra` | `{providerInstanceId: "codex", model: "<id>", options: {reasoningEffort: "high"}}` | `gpt-6.3-astra` |
| Claude Fable | `fable` | `{providerInstanceId: "claudeAgent", model: "<id>", options: {effort: "high"}}` | `claude-fable-5-2` |

Call `orchestrator_capabilities` with `search` set to one family name at a time: a search with several words matches
nothing. Pick the model with the highest version number in each family, and name the models you picked to the user. For
Gemini Neon, pick a `gemini-<version>-neon` model, not the Orchestrator model.
If a family has no model, tell the user and stop. Do not substitute another model.

## 3. Delegates

Start one `delegate_task` per member, all in parallel, with `mode: "async"`, `isolation: "shared"` and a title like
`council <member> round <n>`. For a review, set `role: "review"`. Every round is a new `delegate_task`, never a
`t3_thread_send` to an earlier delegate. Never poll a running delegate. Follow its `next`; results arrive as
notifications.

Delegates start without context, so make each task self-contained: the request, the repository path, the base
commit and how to see the changes (`git diff <BASE> [-- <paths>]` plus untracked files), and the relevant files. For
a review or feedback, start the task with:

```
You are a read-only reviewer. Do not edit files, do not change git state (no commit, stash, checkout, reset), do not
push. You may read files, run git commands that only read, and run unit tests or linters. Never run integration
tests, databases or other services.
```

For a code review, also ask for findings with severity, `file:line` and a suggested fix, and for a score out of 10
for the whole change. From round 2 on, add a ledger of earlier findings (fixed, rejected with reason, or decided by
the user), so delegates verify the fixes and do not repeat rejected findings without new evidence.

## 4. Triage

Do not wait idle. When a result arrives, check its findings against the code right away and decide what to fix while
the other delegates still run. Do not edit files in the checkout while a reviewer still reviews it, so every reviewer
sees one consistent version of the code. If the user marks a delegate as non-blocking, do not wait for it. Treat a
late result as feedback and do not record its score.

Sort each finding into fix, reject (with a one-line reason) or ask. Ask the user, with one question tool call, about
findings that need a product or design decision, change user-visible behavior or a public API, or that you are
unsure of.

Fight scope creep. Repeated reviews tend to grow the change. Reject findings that go beyond the intent of the
request, and say so in the ledger.

## 5. Rounds

Each full review by all members is one round. A fresh review after fixes starts a new round. When you agree with the
recommendations, make the changes, apply the user's answers, run the fast checks, and start a new round. Stop when
all delegates are satisfied, or when the remaining findings are all rejected or repeat earlier decisions. Cancel any
delegate still running (`task_cancel`) before you finish.

Round limit: run at most 3 rounds. If round 3 still leaves findings to fix, do not start round 4 on your own. Report
the state so far and ask the user, with one question tool call, whether to run more rounds. If the user said to
work on your own (for example "full send", "no interruptions", "do it all yourself"), that counts as approval for up
to 5 rounds. Never run more than 5 rounds unless the user explicitly asks for more.

## 6. Report

Summarize the useful findings, disagreements between delegates, what you fixed, what you rejected and why, and the
recommended next steps.

For a code review, record the scores. If a delegate gives no score, write `no score`. Do not invent one.

```markdown
## Council review

Rounds: 2

| Delegate | Round 1 | Round 2 |
| --- | --- | --- |
| Gemini Neon | 7/10 | 9/10 |
| GPT Astra | 8/10 | 10/10 |
| Claude Fable | 7/10 | 9/10 |
```

Put the results in the final reply only. Do not add them to an MR description and do not post them as an MR comment.

Do not commit or push unless the user asks. Pushing still needs explicit permission.
