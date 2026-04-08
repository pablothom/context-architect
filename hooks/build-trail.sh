#!/bin/bash
# Build Trail Hook — Net 2 of Instructional Capture Architecture
# Fires on PostToolUse:Write|Edit to log breadcrumbs of build-related file changes.
# Consumed by /harvest sweep (Net 3) to catch instructional moments missed by Net 1.

# The hook receives the tool result via environment or stdin.
# We check if the file path matches build-related patterns.

TRAIL_FILE="/tmp/apara-build-trail-$(date +%Y-%m-%d).txt"
VAULT="${CONTEXT_ARCHITECT_VAULT:-$(cd "$(dirname "$0")/../.." && pwd)}"

# Read the tool input to get the file path
# Claude Code hooks receive tool_input as JSON on stdin
INPUT=$(cat)

# Extract file_path from the JSON input
FILE_PATH=$(echo "$INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('tool_input',{}).get('file_path',''))" 2>/dev/null)

# If we couldn't parse, exit silently
[ -z "$FILE_PATH" ] && exit 0

# Make path relative to vault for cleaner logging
REL_PATH="${FILE_PATH#$VAULT/}"

# Check if this is a build-related file
case "$REL_PATH" in
  .claude/skills/*|.claude/rules/*|.claude/modules/*|.claude/scripts/*|.claude/hooks/*)
    ;;
  _frontier-ops/*.md)
    ;;
  _frontier-ops/constants.md)
    ;;
  *)
    # Not a build file — exit silently
    exit 0
    ;;
esac

# Determine the tool type from the tool name
TOOL_NAME=$(echo "$INPUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('tool_name','UNKNOWN'))" 2>/dev/null)

# Append breadcrumb
echo "$(date +%Y-%m-%dT%H:%M:%S) ${TOOL_NAME:-EDIT} ${REL_PATH}" >> "$TRAIL_FILE"

exit 0
