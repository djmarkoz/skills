#!/usr/bin/env bash
# Link the skills and global agent instructions in this repo into $HOME.
#
# Safe to run again. A link that already points to the right place stays.
# Anything else at a link path moves to <path>.bak.<timestamp>.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
claude_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
codex_dir="${CODEX_HOME:-$HOME/.codex}"
gemini_config_dir="${GEMINI_CONFIG_DIR:-$HOME/.gemini/config}"
agents_skills="$HOME/.agents/skills"
stamp="$(date +%Y%m%d%H%M%S)"

# backup PATH moves PATH to PATH.bak.<timestamp>, adding .1, .2 and so on when
# that name is taken, so an earlier backup is never overwritten.
backup() {
  local path="$1" dest="$1.bak.$stamp" n=1
  while [ -e "$dest" ] || [ -L "$dest" ]; do
    dest="$path.bak.$stamp.$n"
    n=$((n + 1))
  done
  mv "$path" "$dest"
  echo "moved $path to $dest"
}

# under A B succeeds when path A is B or lies inside B.
under() {
  case "$1/" in
    "$2"/*) return 0 ;;
  esac
  return 1
}

# link TARGET PATH makes PATH a symlink to TARGET.
link() {
  local target="$1" path="$2" parent dest
  if [ -L "$path" ] && [ "$(readlink "$path")" = "$target" ]; then
    return
  fi
  mkdir -p "$(dirname "$path")"
  # The backup below must not move the repo's own files. That happens when
  # PATH, through a linked parent directory, lies inside the repo, or when
  # the repo was cloned inside PATH, for example into ~/.agents/skills.
  parent="$(cd "$(dirname "$path")" && pwd -P)"
  dest="$parent/$(basename "$path")"
  if under "$parent" "$repo" || under "$repo" "$dest"; then
    echo "refusing to link $path: it is inside $repo or contains it" >&2
    exit 1
  fi
  if [ -e "$path" ] || [ -L "$path" ]; then
    backup "$path"
  fi
  ln -s "$target" "$path"
  echo "linked $path -> $target"
}

# Codex reads ~/.agents/skills and Antigravity reads ~/.gemini/config/skills,
# so both directories point into the repo.
link "$repo/skills" "$agents_skills"
link "$repo/skills" "$gemini_config_dir/skills"

# Claude Code keeps its own synced skills in ~/.claude/skills, so it gets one
# link per skill instead. That needs a real directory: if ~/.claude/skills is
# a link, for example to ~/.agents/skills, the per-skill links would land in
# the directory it points to.
if [ -L "$claude_dir/skills" ]; then
  backup "$claude_dir/skills"
fi
for dir in "$repo"/skills/*/; do
  name="$(basename "$dir")"
  link "$agents_skills/$name" "$claude_dir/skills/$name"
done

# Remove Claude Code links to skills that were deleted from the repo.
for path in "$claude_dir"/skills/*; do
  [ -L "$path" ] || continue
  case "$(readlink "$path")" in
    "$agents_skills"/*)
      if [ ! -e "$path" ]; then
        rm "$path"
        echo "removed $path, its skill is gone"
      fi
      ;;
  esac
done

link "$repo/global/AGENTS.md" "$claude_dir/CLAUDE.md"
link "$repo/global/AGENTS.md" "$codex_dir/AGENTS.md"
link "$repo/global/AGENTS.md" "$gemini_config_dir/AGENTS.md"

# Turn on .githooks/pre-commit, which scans changed skills before each commit.
if [ "$(git -C "$repo" config core.hooksPath || true)" != .githooks ]; then
  git -C "$repo" config core.hooksPath .githooks
  echo "set core.hooksPath to .githooks in $repo"
fi
