# skills

My agent skills and global agent instructions for Claude Code, Codex, and Antigravity. Clone this repo on every machine, and `install.sh` links the files into the home directory, so all machines read the same files.

## What it links

| In the repo | Linked from | Read by |
| --- | --- | --- |
| `skills/` | `~/.agents/skills` and `~/.gemini/config/skills` | Codex and Antigravity |
| `skills/<name>/` | `~/.claude/skills/<name>`, one link per skill | Claude Code |
| `global/AGENTS.md` | `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, and `~/.gemini/config/AGENTS.md` | Claude Code, Codex, and Antigravity |

Claude Code gets one link per skill because `~/.claude/skills/synced` holds the skills that claude.ai syncs.

The skills:

- `council` asks the latest Gemini Neon, GPT Astra and Claude Fable models for a review or feedback in parallel, fixes the findings it agrees with, and repeats until all three are satisfied, for at most 3 rounds unless the user allows more (up to 5 when told to work on its own). Based on [t3dotgg/tstack](https://github.com/t3dotgg/tstack/blob/main/skills/council/SKILL.md).
- `jira-ticket` prints a Jira ticket with a title, description and In Scope list for the current work.
- `open-mr` pushes the branch and opens or updates a GitLab merge request with a short functional description.
- `sol-review-loop` runs up to 5 review passes with the latest Codex Sol reviewer and makes the smallest fix for each finding it agrees with. It leaves rare, low-impact edge cases as accepted risks instead of adding code for them. It also flags comments that a better name could replace, and TODOs without a ticket key.
- `unslop` lists AI writing patterns and how to rewrite them. `jira-ticket` and `open-mr` apply it to their output. Based on [pstack](https://github.com/cursor/plugins/tree/main/pstack/skills/unslop).

`council` and `sol-review-loop` start their reviewers with T3 Code's `delegate_task` tool, so they only work in [T3 Code](https://github.com/pingdotgg/t3code).

## Install

```sh
git clone https://github.com/djmarkoz/skills.git ~/workspace/skills
~/workspace/skills/install.sh
```

`install.sh` also links `global/AGENTS.md`, which holds my own working rules, such as never pushing without permission. Read it first. To change skills or instructions for yourself, fork the repo and clone your fork instead.

The clone can live anywhere except inside a path that `install.sh` links, such as `~/.agents/skills`. The script refuses that, because it would move the clone aside. It links to the directory it runs from, and it uses `CLAUDE_CONFIG_DIR`, `CODEX_HOME`, and `GEMINI_CONFIG_DIR` when they are set.

You can run `install.sh` again at any time. It skips links that already point to the right place. If a real file or another link is in the way, it moves that to `<path>.bak.<timestamp>` and prints the new name. Copy anything you still need from the backup into the repo, then delete the backup. A `~/.claude/skills` that is a link gets the same treatment and becomes a real directory. Claude Code then downloads its claude.ai skills into `~/.claude/skills/synced` again.

## Use

Call a skill with `/<name>` in Claude Code and Antigravity, or `$<name>` in Codex, for example `/open-mr`. Claude Code only runs `unslop` when you type `/unslop`, because its `SKILL.md` sets `disable-model-invocation: true`.

The links point into the repo, so editing a file here changes it for all agents. A new session loads the new version.

To add a skill:

```sh
mkdir skills/my-skill
$EDITOR skills/my-skill/SKILL.md
./scan.sh skills/my-skill
./install.sh
```

Codex and Antigravity see a new skill right away. Claude Code needs the link that `install.sh` adds.

## Security scan

`scan.sh` checks skills with [SkillSpector](https://github.com/NVIDIA/SkillSpector), NVIDIA's security scanner for agent skills. It looks for patterns such as prompt injection, credential access, data exfiltration and persistence. The script runs a pinned SkillSpector commit through `uvx`, so you only need `uv`. Without `uv` on the PATH it uses `mise exec uv`.

```sh
./scan.sh                                    # every skill in skills/
./scan.sh skills/open-mr                     # one skill
./scan.sh https://github.com/someone/skill   # a skill before you copy it in
./scan.sh --llm skills/open-mr               # add the LLM checks
```

The default scan is static. It fails on any finding that `.skillspector-baseline.yaml` does not accept, and when SkillSpector could not analyze the whole skill (an incomplete scan). It prints the full report only for skills that fail.

`--llm` adds checks where a model compares what a skill says with what it does. They run through your local `claude` login, so they need no API key but use your Claude quota. LLM findings differ between runs, which the baseline cannot match reliably. With `--llm`, the script prints every report and fails only on a risk score above 50, so read the reports yourself.

The static scan can run in three places:

- `.githooks/pre-commit` scans the skills that a commit changes, and every skill when `scan.sh` or the baseline changes. The hook is off by default, see below. Skip it once with `git commit --no-verify`.
- The `skillspector` job in `.github/workflows/skill-checks.yml` scans every skill on pull requests and on `main`.
- You run `scan.sh` by hand on a skill from someone else before you add it to `skills/`.

If you commit to this repo, you can turn the hook on in your clone:

```sh
git config core.hooksPath .githooks
```

Git then runs any hook in `.githooks` of the branch you have checked out, so do not check out branches you do not trust while it is on. Turn it off with `git config --unset core.hooksPath`.

The `skill-evaluation` job in the same workflow calls NVIDIA's [SkillEvaluator](https://github.com/NVIDIA/SkillEvaluator) workflow. It runs Tier 1 on pull requests, on `main` and when you start it by hand. In a pull request it checks only the skills that changed. Tier 1 runs SkillSpector again, but blocks only on high and critical findings and on an incomplete scan. It also checks the frontmatter, looks for secrets, PII and hidden Unicode, and requires a quality score of at least 70. The job uploads its reports as an artifact.

Tier 1 fails a skill without `metadata.author` in its frontmatter or a `# Title` heading at the top of its body, so give every new skill both:

```markdown
---
name: my-skill
description: What it does and when to use it.
metadata:
  author: Your Name <you@example.com>
---

# My skill
```

To run the same check locally before you push:

```sh
mise exec uv -- uvx --from 'skillevaluator[security] @ git+https://github.com/NVIDIA/SkillEvaluator.git@v0.7.2' \
  --with semgrep skillevaluator tier1 skills/my-skill --no-llm --profile external --min-score 70 -r cli
```

To accept a finding, add a rule with a `reason` to `.skillspector-baseline.yaml`. Match on `id` and `message` so the rule stays narrow, because a broad rule also hides new findings. The [suppression docs](https://github.com/NVIDIA/SkillSpector/blob/main/docs/SUPPRESSION.md) list every field.

## Sync between machines

Commit and push changes from the machine where you made them. Then run this on every other machine:

```sh
git -C ~/workspace/skills pull --ff-only && ~/workspace/skills/install.sh
```

`install.sh` adds links for new skills and removes links to deleted ones. After a pull that only changed existing files, it does nothing.

Never commit credentials. `~/.claude/.credentials.json`, `~/.codex/auth.json` and the `glab` and `gh` configs stay on each machine.

## License

[MIT](LICENSE). `council` and `unslop` are based on other MIT-licensed work, see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
