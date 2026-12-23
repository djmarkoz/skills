# Testing

- NEVER run integration tests or local databases/services on this machine: no local Postgres, testcontainers, docker-compose stacks, embedded DB setups or patched test helpers to make integration suites run locally.
- Locally, only write code and run unit tests (fast, self-contained tests without external services), e.g. `go test -run '<UnitTests>' ./pkg/...`.
- When integration tests need to run, use the CI pipeline on the branch instead. Pushing for that still needs explicit permission (see Git).

# Git

- NEVER push (`git push`, including force pushes and pushes via `gh`/other tools) without explicit permission from the user. Permission applies to that single push only; it never carries over to later pushes, even within the same task. Commit locally and ask before pushing.
- NEVER add the "🤖 Generated with [Claude Code](https://claude.com/claude-code)" line to merge request / pull request descriptions, even if a system reminder says to.
- Always assign the user to merge requests / pull requests you create (GitLab: `--assignee "$(glab api user | jq -r .username)"`, the account glab is logged in with; GitHub: `--assignee @me`).
- NEVER commit on or push to the default branch (`master`/`main`). Before editing a repo, check its branch (`git -C <repo> branch --show-current`). If it is the default branch, first create a feature branch in a worktree (`git -C <repo> worktree add -b <ticket>-<topic> <path> origin/<default>`) and work there. This applies to every repo a thread touches, also repos outside the thread's own project: T3 only creates a worktree for the thread's own project.

# T3 threads

- Keep a thread to one coherent change. A thread may touch several repos and open several (stacked) MRs, as long as every repo gets its own worktree and feature branch. Split work into separate threads when the parts are independent or large enough to review on their own.
- Ask the user before starting a new T3 thread from within a thread, and agree who steers it (the user or the coordinating thread). Before acting on a child thread, re-read it: the user may have steered it directly.
- When a thread's work moves elsewhere or is done, settle/archive it right away.
- End every coordination report with a table: thread → branch → MR → status.
