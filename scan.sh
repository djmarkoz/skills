#!/usr/bin/env bash
# Scan skills with NVIDIA SkillSpector (https://github.com/NVIDIA/SkillSpector).
#
#   ./scan.sh                     scan every skill in skills/
#   ./scan.sh TARGET...           scan skill directories, SKILL.md files, git URLs or zips
#   ./scan.sh --llm [TARGET...]   add the LLM checks, run through the local claude CLI
#
# Without --llm the scan is static and fails on any finding that
# .skillspector-baseline.yaml does not accept, and when SkillSpector could not
# analyze the whole skill. It prints the full report only for targets that fail. With --llm it prints every report and fails only on a
# risk score above 50, because LLM findings differ between runs.
set -euo pipefail

# SkillSpector v2.13.3, pinned to its commit so every machine and CI run the
# same rules. Fingerprints in a baseline only match the version that made them.
version=38a1dfe93325d2f8bfcd4f8d0241eed706334915
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
baseline="$repo/.skillspector-baseline.yaml"

llm=false
if [ "${1:-}" = "--llm" ]; then
  llm=true
  shift
fi
if [ $# -eq 0 ]; then
  set -- "$repo"/skills/*/
fi

# Check that uvx runs, not only that it is on the PATH: a mise shim for uvx
# exists but fails when uv is not in the global mise config.
if uvx --version >/dev/null 2>&1; then
  uvx=(uvx)
elif mise exec uv -- uvx --version >/dev/null 2>&1; then
  uvx=(mise exec uv -- uvx)
else
  echo "scan.sh needs uv. Install it with: mise use -g uv" >&2
  exit 2
fi
skillspector=("${uvx[@]}" --quiet --from "git+https://github.com/NVIDIA/skillspector.git@$version" skillspector)

status=0
for target in "$@"; do
  name="${target%/}"
  name="${name#"$repo"/}"
  if $llm; then
    SKILLSPECTOR_PROVIDER=claude_cli "${skillspector[@]}" scan "$target" --baseline "$baseline" || status=1
    continue
  fi
  rc=0
  out="$("${skillspector[@]}" scan "$target" --no-llm --baseline "$baseline" --fail-on-findings --fail-on-incomplete 2>&1)" || rc=$?
  case $rc in
    0) echo "ok      $name" ;;
    1) printf '%s\n' "$out"; echo "FAILED  $name has findings or an incomplete scan"; status=1 ;;
    *) printf '%s\n' "$out"; echo "ERROR   $name could not be scanned (exit $rc)"; status=1 ;;
  esac
done
exit $status
