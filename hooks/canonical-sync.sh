#!/bin/bash
# Canonical Auto-Sync Hook — Phase 5d of AI Context Optimization
# Fires on PostToolUse:Write|Edit targeting .claude/skills/*/SKILL.md
# Auto-copies the edited skill to its canonical directory

VAULT="${CONTEXT_ARCHITECT_VAULT:-$(cd "$(dirname "$0")/../.." && pwd)}"

# Read tool input JSON from stdin
INPUT=$(cat)

# Extract file_path
FILE_PATH=$(echo "$INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('tool_input',{}).get('file_path',''))" 2>/dev/null)

[ -z "$FILE_PATH" ] && exit 0

# Check if this is a skill SKILL.md file (live directory, not canonical)
case "$FILE_PATH" in
  */\.claude/skills/*/SKILL.md)
    ;;
  *)
    exit 0
    ;;
esac

# Don't sync if it's already in the canonical directory
case "$FILE_PATH" in
  */skills-canonical/*)
    exit 0
    ;;
esac

# Extract skill name from path
SKILL_NAME=$(echo "$FILE_PATH" | sed 's|.*/\.claude/skills/||' | sed 's|/SKILL\.md||')

CANONICAL_DIR="$VAULT/.claude/skills-canonical/$SKILL_NAME"

# Only sync if canonical directory exists (skill was previously registered)
if [ -d "$CANONICAL_DIR" ]; then
  cp "$FILE_PATH" "$CANONICAL_DIR/SKILL.md"
fi

exit 0
