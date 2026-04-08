#!/bin/bash
# Skill Router — Dynamic per-session skill context optimization
# Reads context signals, determines which module clusters are relevant,
# and temporarily DMIs skills in inactive modules.
#
# Runs at: SessionStart (after skill-router-restore.sh)
# All skills remain manually invocable via /name regardless of DMI state.
#
# The router ONLY modifies live .claude/skills/ — never the canonical directory.
# The restore hook returns everything to canonical at Stop and next SessionStart.

VAULT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
CONFIG="$VAULT_DIR/_frontier-ops/skill-router-config.json"
CANONICAL="$VAULT_DIR/.claude/skills-canonical"
LIVE="$VAULT_DIR/.claude/skills"
STATE_FILE="$VAULT_DIR/_frontier-ops/skill-router-state.json"
TODAY=$(date +%Y-%m-%d)
DOW=$(date +%u)  # 1=Monday, 7=Sunday

# Exit silently if config or canonical doesn't exist
if [ ! -f "$CONFIG" ] || [ ! -d "$CANONICAL" ]; then
  exit 0
fi

# ── Signal Detection ──────────────────────────────────────────────

DETECTED_KEYWORDS=""

# Signal 1: Day of week (instant)
# DOW is already set above

# Signal 2: Daily note content
DAILY_NOTE="$VAULT_DIR/6. DAILY/$TODAY.md"
if [ -f "$DAILY_NOTE" ]; then
  DAILY_CONTENT=$(head -30 "$DAILY_NOTE" 2>/dev/null | tr '[:upper:]' '[:lower:]')
  DETECTED_KEYWORDS="$DETECTED_KEYWORDS $DAILY_CONTENT"
fi

# Signal 3: Active project folders
PROJECT_NAMES=$(ls -1 "$VAULT_DIR/2. PROJECTS/" 2>/dev/null | tr '[:upper:]' '[:lower:]')
DETECTED_KEYWORDS="$DETECTED_KEYWORDS $PROJECT_NAMES"

# Signal 4: Rhythm overdue items (check last-run dates vs cadences)
RHYTHM_LOG="$VAULT_DIR/_frontier-ops/rhythm-log.md"
if [ -f "$RHYTHM_LOG" ]; then
  # Check if health-review is overdue (>7 days)
  LAST_HEALTH=$(grep "health-review" "$RHYTHM_LOG" | head -1 | grep -o '20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]')
  if [ -n "$LAST_HEALTH" ]; then
    DAYS_SINCE=$(( ( $(date +%s) - $(date -j -f "%Y-%m-%d" "$LAST_HEALTH" +%s 2>/dev/null || echo $(date +%s)) ) / 86400 ))
    if [ "$DAYS_SINCE" -gt 7 ]; then
      DETECTED_KEYWORDS="$DETECTED_KEYWORDS health workout energy"
    fi
  fi
fi

# Signal 5: Execution Data Entry unprocessed items
EDE="$VAULT_DIR/_Dashboard/Execution_Data_Entry.md"
if [ -f "$EDE" ]; then
  # Read just the Unprocessed section (first 10 lines after ## Unprocessed)
  EDE_CONTENT=$(sed -n '/^## Unprocessed/,/^## /{/^## Routed/!p;}' "$EDE" 2>/dev/null | head -10 | tr '[:upper:]' '[:lower:]')
  DETECTED_KEYWORDS="$DETECTED_KEYWORDS $EDE_CONTENT"
fi

# Signal 6: Session archive — recent skill usage (last 5 sessions)
SESSION_DB="$HOME/Projects/apara-session-archive/session_archive.db"
if [ -f "$SESSION_DB" ]; then
  RECENT_SKILLS=$(python3 -c "
import sqlite3, json, os
db = sqlite3.connect(os.path.expanduser('~/Projects/apara-session-archive/session_archive.db'))
rows = db.execute('''
    SELECT skills_invoked FROM sessions
    WHERE skills_invoked IS NOT NULL AND skills_invoked != '' AND skills_invoked != '[]'
    ORDER BY started_at DESC LIMIT 5
''').fetchall()
skills = set()
for r in rows:
    try:
        parsed = json.loads(r[0]) if r[0].startswith('[') else [r[0]]
        for s in parsed:
            skills.add(s.lstrip('/').lower())
    except:
        pass
print(' '.join(skills))
db.close()
" 2>/dev/null)
  DETECTED_KEYWORDS="$DETECTED_KEYWORDS $RECENT_SKILLS"
fi

# ── Module Activation Decision ────────────────────────────────────

# Use Python for JSON parsing and decision logic
ACTIVE_MODULES=$(python3 << 'PYEOF'
import json, sys, os

vault = os.environ.get("VAULT_DIR", "")
config_path = os.environ.get("CONFIG", "")
detected = os.environ.get("DETECTED_KEYWORDS", "").lower()
dow = int(os.environ.get("DOW", "0"))

try:
    with open(config_path) as f:
        config = json.load(f)
except:
    print("foundation")
    sys.exit(0)

always = set(config.get("always_active", ["foundation"]))
active = set(always)

for mod_name, mod in config.get("modules", {}).items():
    if mod_name in always:
        continue

    activated = False
    reason = []

    # Check day-of-week trigger
    days = mod.get("days", [])
    if days and dow in days:
        activated = True
        reason.append(f"dow={dow}")

    # Check keyword matches
    keywords = mod.get("keywords", [])
    for kw in keywords:
        if kw.lower() in detected:
            activated = True
            reason.append(f"kw={kw}")
            break  # One match is enough

    # Check project folder matches
    projects = mod.get("projects", [])
    for proj in projects:
        if proj.lower() in detected:
            activated = True
            reason.append(f"proj={proj}")
            break

    if activated:
        active.add(mod_name)

# Output: space-separated active module names
print(" ".join(sorted(active)))
PYEOF
)

# Export for Python subprocess
export VAULT_DIR CONFIG DETECTED_KEYWORDS DOW

# Re-run with exports
ACTIVE_MODULES=$(VAULT_DIR="$VAULT_DIR" CONFIG="$CONFIG" DETECTED_KEYWORDS="$DETECTED_KEYWORDS" DOW="$DOW" python3 << 'PYEOF'
import json, sys, os

vault = os.environ.get("VAULT_DIR", "")
config_path = os.environ.get("CONFIG", "")
detected = os.environ.get("DETECTED_KEYWORDS", "").lower()
dow = int(os.environ.get("DOW", "0"))

try:
    with open(config_path) as f:
        config = json.load(f)
except:
    print("foundation")
    sys.exit(0)

always = set(config.get("always_active", ["foundation"]))
active = set(always)
reasons = {}

for mod_name, mod in config.get("modules", {}).items():
    if mod_name in always:
        continue

    activated = False
    mod_reasons = []

    days = mod.get("days", [])
    if days and dow in days:
        activated = True
        mod_reasons.append(f"dow={dow}")

    keywords = mod.get("keywords", [])
    for kw in keywords:
        if kw.lower() in detected:
            activated = True
            mod_reasons.append(f"kw={kw}")
            break

    projects = mod.get("projects", [])
    for proj in projects:
        if proj.lower() in detected:
            activated = True
            mod_reasons.append(f"proj={proj}")
            break

    if activated:
        active.add(mod_name)
        reasons[mod_name] = mod_reasons

print(" ".join(sorted(active)))

# Write state file
state = {
    "timestamp": os.environ.get("TODAY", ""),
    "dow": dow,
    "active_modules": sorted(active),
    "reasons": reasons,
    "all_modules": sorted(config.get("modules", {}).keys())
}
state_path = os.path.join(vault, "_frontier-ops", "skill-router-state.json")
try:
    with open(state_path, "w") as f:
        json.dump(state, f, indent=2)
except:
    pass
PYEOF
)

# ── Apply DMI to Inactive Module Skills ───────────────────────────

# Get list of skills that should be DMI'd (in inactive modules, currently non-DMI)
SKILLS_TO_DMI=$(VAULT_DIR="$VAULT_DIR" CONFIG="$CONFIG" ACTIVE_MODULES="$ACTIVE_MODULES" python3 << 'PYEOF'
import json, os

config_path = os.environ.get("CONFIG", "")
active_str = os.environ.get("ACTIVE_MODULES", "foundation")
active = set(active_str.split())

try:
    with open(config_path) as f:
        config = json.load(f)
except:
    sys.exit(0)

to_dmi = []
for mod_name, mod in config.get("modules", {}).items():
    if mod_name not in active:
        for skill in mod.get("skills", []):
            to_dmi.append(skill)

# Output one skill per line
print("\n".join(to_dmi))
PYEOF
)

DMI_COUNT=0
if [ -n "$SKILLS_TO_DMI" ]; then
  while IFS= read -r skill; do
    SKILL_FILE="$LIVE/$skill/SKILL.md"
    if [ ! -f "$SKILL_FILE" ]; then
      continue
    fi

    # Skip if already DMI'd (permanent DMI, not router-managed)
    if grep -q "disable-model-invocation: true" "$SKILL_FILE" 2>/dev/null; then
      continue
    fi

    # Add DMI flag before the closing --- of frontmatter
    python3 -c "
with open('$SKILL_FILE', 'r') as f:
    content = f.read()
parts = content.split('---', 2)
if len(parts) >= 3 and 'disable-model-invocation' not in parts[1]:
    parts[1] = parts[1].rstrip('\n') + '\ndisable-model-invocation: true\n'
    with open('$SKILL_FILE', 'w') as f:
        f.write('---'.join(parts))
" 2>/dev/null

    DMI_COUNT=$((DMI_COUNT + 1))
  done <<< "$SKILLS_TO_DMI"
fi

# ── Output Summary ────────────────────────────────────────────────

# Count active non-DMI skills for the summary
ACTIVE_SKILL_COUNT=$(echo "$ACTIVE_MODULES" | tr ' ' '\n' | while read mod; do
  VAULT_DIR="$VAULT_DIR" CONFIG="$CONFIG" MOD="$mod" python3 -c "
import json, os
config_path = os.environ.get('CONFIG', '')
mod = os.environ.get('MOD', '')
try:
    with open(config_path) as f:
        config = json.load(f)
    skills = config.get('modules', {}).get(mod, {}).get('skills', [])
    print(len(skills))
except:
    print(0)
" 2>/dev/null
done | paste -sd+ - | bc 2>/dev/null || echo "?")

# Only output if the router actually did something (Automation Silence Rule)
if [ "$DMI_COUNT" -gt 0 ]; then
  MODULES_DISPLAY=$(echo "$ACTIVE_MODULES" | tr ' ' ', ')
  echo "Skill router: $MODULES_DISPLAY active ($ACTIVE_SKILL_COUNT skills in context, $DMI_COUNT DMI'd for this session)"
fi

exit 0
