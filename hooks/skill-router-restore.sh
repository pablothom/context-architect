#!/bin/bash
# Skill Router Restore — Safety net for the skill routing system
# Restores all SKILL.md files from the canonical directory to the live directory.
# Runs at: SessionStart (crash recovery, before router) and Stop (cleanup after session).
#
# The canonical directory (.claude/skills-canonical/) is the source of truth.
# The live directory (.claude/skills/) is the working copy that the router may modify.
# This script ensures the live directory always returns to canonical state.

VAULT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
CANONICAL="$VAULT_DIR/.claude/skills-canonical"
LIVE="$VAULT_DIR/.claude/skills"
STATE_FILE="$VAULT_DIR/_frontier-ops/skill-router-state.json"

# Exit silently if canonical directory doesn't exist (router not set up yet)
if [ ! -d "$CANONICAL" ]; then
  exit 0
fi

RESTORED=0
SKIPPED=0
ERRORS=0

for canonical_skill in "$CANONICAL"/*/SKILL.md; do
  skill_name=$(basename "$(dirname "$canonical_skill")")
  live_skill="$LIVE/$skill_name/SKILL.md"

  # Skip if live skill doesn't exist (canonical has a stale entry)
  if [ ! -f "$live_skill" ]; then
    SKIPPED=$((SKIPPED + 1))
    continue
  fi

  # Only copy if files differ (avoid unnecessary writes)
  if ! cmp -s "$canonical_skill" "$live_skill"; then
    cp "$canonical_skill" "$live_skill" 2>/dev/null
    if [ $? -eq 0 ]; then
      RESTORED=$((RESTORED + 1))
    else
      ERRORS=$((ERRORS + 1))
    fi
  else
    SKIPPED=$((SKIPPED + 1))
  fi
done

# Clear router state if it exists (session is over or starting fresh)
if [ -f "$STATE_FILE" ]; then
  rm "$STATE_FILE" 2>/dev/null
fi

# Output only if something was restored (Automation Silence Rule)
if [ "$RESTORED" -gt 0 ]; then
  echo "Skill router restore: $RESTORED files restored to canonical state."
fi

if [ "$ERRORS" -gt 0 ]; then
  echo "WARNING: $ERRORS files failed to restore. Check permissions."
fi

exit 0
