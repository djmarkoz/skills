---
name: sol-review-loop
description: Review the current MR/branch in a loop (default 3 passes) with the latest Codex Sol reviewer on high effort, fix agreed findings, and ask about unclear ones.
argument-hint: "[passes] [extra review focus]"
metadata:
  author: Mark F <898517+djmarkoz@users.noreply.github.com>
---

# Sol review loop

Run a review-and-fix loop on the changes in the current MR or branch. A Codex Sol subagent reviews. You (the
orchestrator) verify its findings, implement the fixes you agree with, and ask the user about the rest.

Keep the change small. Make the smallest fix that answers a finding, push back on findings the change does not need,
and do not agree with a finding just to end the loop.

Arguments: an optional leading number sets the maximum number of review passes (default 3, hard cap 5). Any other
text is an extra review focus to add to every pass.

## 1. Scope

- Find the base branch: the MR/PR target (`glab mr view -F json | jq -r .target_branch`, or
  `gh pr view --json baseRefName -q .baseRefName`), else the remote default branch (`origin/HEAD`).
- `git fetch origin <base>` and compute `BASE=$(git merge-base HEAD origin/<base>)`.
- The review scope is everything between `BASE` and the working tree: commits on the branch, staged and unstaged
  changes, and untracked files. If that is empty, say so and stop.
- Run `git status --short`. Do not stash, discard or review uncommitted changes that are not part of this work. If
  they are in separate paths, limit the review to the paths of this change (`git diff <BASE> -- <paths>`). If they
  are mixed into the same files, stop and ask.
- Write down the intent of the change and what is out of scope, in 1-2 sentences.
- Find the project's unit test and lint commands (CLAUDE.md, AGENTS.md, Makefile, package.json, etc.). Only unit
  tests and linters, never integration tests or local services. Run them before pass 1 and fix what this change
  breaks. Note checks that are missing or that already failed on the base branch.
- Find the project's ticket key format in the agent instructions, commits or branch names, for example `PROJ-123`
  (Jira) or `#123` (GitHub or GitLab issues). If the project uses no tickets, leave out every ticket key check below.
- Record the starting diff size with `git diff --shortstat <BASE>`.

## 2. Reviewer

- Call `orchestrator_capabilities` once (search `sol`) and pick the latest Sol model the Codex provider offers
  (`gpt-6.1-sol` at the time of writing), unless the user names a version. If the provider offers no Sol model, tell
  the user and stop. Do not fall back to another model.
- Each pass is a new `delegate_task` (never `t3_thread_send` to a previous reviewer):
  - `target`: `{providerInstanceId: "codex", model: "<sol model>", options: {reasoningEffort: "high"}}`
  - `role: "review"`, `isolation: "shared"`, `title: "sol-review pass <n>"`
  - `mode: "wait"` with `timeoutMs: 1800000`.
- Never poll a running reviewer. Follow its `next`; the result arrives as a notification.
- Do not edit files in the checkout while a reviewer still reviews it, so every reviewer sees one consistent version
  of the code.
- A timeout, an error or a reply without the JSON block is not an approval. Cancel the task (`task_cancel`), and
  start the pass again with the same task and ledger.

Reviewer task (fill in the placeholders; it starts with no context, so the task must be self-contained):

```
You are a read-only code reviewer. Do not edit files, do not change git state (no commit, stash, checkout, reset),
do not push, do not comment on the MR or PR, and do not start subagents or other reviewers. You may read files, run
git commands that only read, and run unit tests or linters. Never run integration tests, databases or other services.

Repository: <absolute path>. Review the changes since merge base <BASE> (base branch <base>):
`git diff <BASE> [-- <paths>]` (includes uncommitted changes) plus these untracked files: <list or "none">.
Intent: <intent>. Out of scope: <out of scope>.
Checks: <commands and results, including missing checks and checks that already failed on the base branch>.

Focus on new and changed code. Read surrounding code, callers and related files as needed to judge the change, but
only report problems that the change introduces, exposes or should have handled. Hold the change to what its intent
needs: report code, tests or guards that the intent does not need. Check:
1. Security: injection (SQL, shell, template, path), authn/authz gaps and missing permission checks, secrets in
   code, logs or errors, unsafe deserialization, SSRF, missing input validation at trust boundaries, insecure
   defaults, weakened TLS/crypto, new dependencies with known risk.
2. Unintended functional changes: behavior that changed but does not look intended by the rest of the diff,
   changed defaults, renamed or removed fields/flags/endpoints, changed error semantics, ordering, nil/empty
   handling, backward compatibility of APIs, configs, stored data and wire formats.
3. Missed related sections: other call sites, sibling implementations, switch/case branches, interfaces,
   config/schema/migration files, docs, CLI help, feature flags, and tests that should have changed together with
   this change but did not.
4. Correctness: logic errors, edge cases, error handling, resource leaks, concurrency and race issues.
5. Code quality: duplication of existing helpers, dead code, unclear naming, code that does not match the
   surrounding conventions, missing or weak tests for new behavior.
6. Comments on added or changed lines. A good function or variable name should replace most comments. Report:
   - comments that say what the code does, where extracting a well-named function or renaming a variable would
     say the same; suggest the name;
   - comments that refer to the development session: a chat, thread, review, reviewer, agent, pass or finding,
     "as discussed", "per review", "the user asked";
   - comments about bugs hit during development or about past or current state: "fixed the bug where",
     "previously", "used to", "now we", "for now", "currently broken". That belongs in the commit message or MR;
   - doc comments (Javadoc, KDoc, godoc, docstrings) on functions that are not complex, where the name and
     signature already say what the function does;
   - any TODO, FIXME, XXX or HACK without a ticket key (<ticket key format>) on the same line.
   A doc comment may stay on a complex function when it says more than the name and signature, or when the
   project's linter requires it. An inline comment may stay only when it explains an edge case that a reader would
   not see from the code, including a short note that names a known edge case and why it is not handled. Comment
   findings are not style nits. Severity: medium for a TODO without a ticket key and for comments about the
   development session, low for the rest. Group the comment findings for one file into one finding and list the
   lines in details.
<extra focus from the user, if any>

Rate severity by impact on the intended use. A rare edge case, another code path, a small performance cost or extra
compatibility is low, unless it causes a security issue, data loss or corruption that is hard to notice. For an edge
case, say in details how likely it is, what goes wrong, and how someone would notice it. For every finding, name in
details the real caller or input that triggers it. If you cannot name one, say so and set confidence to low.

<For pass 2+ only:>
Previous passes: the ledger below lists findings that were fixed, rejected (with reason), accepted as a known risk
(with reason) or decided by the user. Review only the code changed since the last pass and the findings still open.
Verify that each "fixed" item is actually fixed and that the fix introduced no new problem. Do not re-report
rejected, accepted or user-decided items unless you have new evidence; then say what is new. Changed since the last
pass: <files or `git diff` command>.
<ledger>

Output only a JSON object in a fenced json code block:
{"findings": [{"id": "P<pass>-<n>", "severity": "critical|high|medium|low",
  "category": "security|unintended-change|missed-related|correctness|quality|tests|comments",
  "file": "path", "line": 123, "title": "short claim", "details": "what goes wrong and when, concrete scenario",
  "suggested_fix": "concrete change", "confidence": "high|medium|low"}],
 "fix_verification": [{"id": "<earlier id>", "status": "ok|incomplete|regressed", "note": "..."}]}
Report at most 15 findings, most severe first. Skip pure style nits that a linter or formatter would catch.
Empty findings is a valid answer.
```

## 3. Triage each pass

Check every finding and its severity against the code yourself before acting. Do not trust the reviewer blindly. A
rare edge case, another code path or a small cost is low, whatever severity the reviewer gave it.

Question each finding as a skeptic before you sort it. For every finding, answer these from the code, not from the
reviewer's text:

- **Reachable?** Trace a real path from an entry point (request, CLI flag, job, caller) to the problem line. Who
  calls this code, with what input? Is the bad input possible, or already blocked by validation, types, the caller
  or the framework?
- **Concrete?** Can you write down the exact steps or input that trigger it, and what the user or system would see?
  "Could in theory", "if someone later", "a malicious caller might" without a real caller is not concrete.
- **Real impact?** What breaks in practice: wrong data, a crash, a security hole, or only a log line or a slower
  path? Does it happen in the way this code is actually deployed and used?
- **Already handled?** Look for the guard elsewhere: middleware, the database, a retry, a test, a config default.

Outcome:
- Real and concrete: a finding you can trace end to end. Sort it as below.
- Only theoretical: no real caller, input or deployment hits it. **Reject** it with the reason ("no caller passes
  X", "validated in Y"), or **Accept risk** when it may become real later. Do not fix theoretical findings.
- Unsure: you cannot confirm or rule it out from the code, for example because it depends on how the system is
  used, on production data, on other services or on intent you cannot see. Do not guess and do not fix it to be
  safe: make it an **Ask** item.

Sort each into:

- **Fix**: you agree, the fix is clear, and it stays within the intent of the MR.
- **Accept risk**: a real edge case that is not worth fixing now. All of these hold: it is unlikely, the impact is
  small, it is easy to notice and fix later, and the fix adds more code or complexity than the risk is worth. Never
  use this for security issues, data loss, or corruption that is hard to notice; those are **Fix** or **Ask**.
- **Reject**: wrong, already handled, out of scope, or not worth the churn. Record a one-line reason.
- **Ask**: the issue looks real but the fix needs a product or design decision, changes user-visible behavior or a
  public API, has several valid options, or you are unsure whether the finding is real or only theoretical, or
  whether to accept the risk.

Make the smallest fix. Prefer deleting or narrowing code over adding a lock, cache, helper or option. Fix the case
the finding describes, not every similar case. Add one focused test that fails without the fix, when the intent
needs it.

For an accepted risk, add a short comment at the code only when a reader would otherwise take the gap for a bug or
add the same fix again. The comment names the case and why it is not handled, for example
`// A name over 255 bytes is truncated; the API never sends one.` It never mentions the review, and it is never a
TODO. Record the item in the ledger as accepted, with the reason.

Fix a comment finding by deleting the comment, or by extracting or renaming code so the comment is no longer
needed. A TODO without a ticket key that is still needed is an **Ask** item: ask for the ticket number or whether to
drop the TODO. Never make up a ticket number.

## 4. Order of work per pass

1. Implement all **Fix** items and the comments for **Accept risk** items. Keep fixes minimal and in the style of
   the surrounding code. Check 6 of the reviewer task applies to your own changes too: do not add comments that
   explain a fix or mention the review, a pass or a finding id.
2. Run the relevant fast checks (formatter, linter, unit tests for touched packages). Run slow ones in the
   background. Fix what they break. Also list added TODOs without a ticket:
   `git diff <BASE> | rg '^\+' | rg -w 'TODO|FIXME|XXX|HACK' | rg -v '<ticket key regex>'`, and the same `rg` filter over
   the untracked files. Treat each hit as a comment finding.
3. Compare `git diff --shortstat <BASE>` with the starting size. If the review grew the diff, look for fixes that
   can be smaller or dropped before you go on.
4. Ask the user about all **Ask** items as a questionnaire: one question tool call (AskUserQuestion in Claude
   Code), never open questions in chat text. Group related findings into one question, at most 4 questions per call
   (use another call for more), 2-4 options each with the recommended option first and labeled "(Recommended)".
   Write the questions, headers and options in the user's language, in simple words that someone who does not know the code
   understands. Code names, file paths and technical terms stay as they are. Each question must stand on its own and
   say, in short sentences:
   - where: the file (and function);
   - what could go wrong, as a concrete example ("If a user does X, then Y happens");
   - why you are unsure, when that is the reason to ask ("I see no caller that does this, but I do
     not know whether other services use this endpoint");
   - what each option means in practice: fix it (and how big the change is), accept the risk, or ignore it.

   Example question: "In the function `cancelOrder`, an order can be cancelled twice if two requests arrive at the
   same time. The customer then gets their money back twice. I do not know whether that happens in practice: the
   frontend disables the button after one click. What do you want?" Options: "Block it in the database
   (Recommended)", "Accept the risk", "Ignore, cannot happen".
5. Apply the answers, then start the next pass if section 5 does not stop the loop.

## 5. Stop conditions

Stop when any of these holds:
- the pass limit is reached;
- a pass returns no findings of severity medium or higher, and no fix verification failed;
- all remaining findings are rejected, accepted or repeat earlier decisions;
- the fixes since the last pass only touched comments, docs or formatting. Do a self-check of those changes instead
  of a new pass.

When you and the reviewer still disagree about a finding after two passes, stop arguing it. Show both sides in 2-3
lines each and let the user decide.

If the last allowed pass produced fixes, do one final self-check of those changes (re-read the diff, run the fast
checks) instead of starting another pass. Reaching the pass limit with findings still open is not an approval; list
them as open. Cancel any reviewer still running (`task_cancel`) before you finish.

## 6. Report

Do not commit or push; leave the changes in the working tree unless the user asks otherwise. End with a short
summary:
- the Sol model and the number of passes;
- per pass: number of findings, fixed, accepted, rejected, asked;
- diff size before and after the loop (`git diff --shortstat <BASE>`);
- fixed items (one line each, with `file:line`);
- accepted risks with the reason, and whether you added a comment;
- rejected items with the reason;
- user decisions;
- open items and checks that failed or were skipped.
