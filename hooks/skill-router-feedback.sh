#!/bin/bash
# Skill Router Feedback — Logs when a router-DMI'd skill is manually invoked
# Fires on PostToolUse:Skill. Reads the tool input from stdin to detect the skill name.
# If the invoked skill was DMI'd by the router (not permanently DMI'd), log the miss.
#
# Over time this data refines the router's keyword mappings.
# Log file: _frontier-ops/skill-router-feedback.log

VAULT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
STATE_FILE="$VAULT_DIR/_frontier-ops/skill-router-state.json"
FEEDBACK_LOG="$VAULT_DIR/_frontier-ops/skill-router-feedback.log"
CONFIG="$VAULT_DIR/_frontier-ops/skill-router-config.json"

# Exit if router didn't run this session (no state file)
if [ ! -f "$STATE_FILE" ]; then
  exit 0
fi

# Read hook input from stdin — contains tool_name and tool_input
HOOK_INPUT=$(cat)

# Extract the skill name from hook input
SKILL_NAME=$(echo "$HOOK_INPUT" | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    # The Skill tool input has a 'skill' field
    skill = data.get('tool_input', {}).get('skill', '')
    # Strip any prefix like 'skill-creator:' for plugin skills
    print(skill.split(':')[-1] if skill else '')
except:
    print('')
" 2>/dev/null)

# Exit if we couldn't extract a skill name
if [ -z "$SKILL_NAME" ]; then
  exit 0
fi

# Check if this skill was DMI'd by the router (in an inactive module)
python3 -c "
import json, sys, os
from datetime import datetime

skill = '$SKILL_NAME'
state_path = '$STATE_FILE'
config_path = '$CONFIG'
log_path = '$FEEDBACK_LOG'

try:
    with open(state_path) as f:
        state = json.load(f)
    with open(config_path) as f:
        config = json.load(f)
except:
    sys.exit(0)

active_modules = set(state.get('active_modules', []))

# Find which module this skill belongs to
skill_module = None
for mod_name, mod in config.get('modules', {}).items():
    if skill in mod.get('skills', []):
        skill_module = mod_name
        break

# If the skill is in an inactive module, it was router-DMI'd — log the miss
if skill_module and skill_module not in active_modules:
    entry = {
        'timestamp': datetime.now().strftime('%Y-%m-%d %H:%M'),
        'skill': skill,
        'module': skill_module,
        'active_modules': sorted(active_modules),
        'action': 'manual_invoke_of_routed_skill'
    }
    with open(log_path, 'a') as f:
        f.write(json.dumps(entry) + '\n')
" 2>/dev/null

exit 0
