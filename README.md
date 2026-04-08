# Context Architect

**Audit, optimize, and dynamically manage AI context overhead in Claude Code.**

Every Claude Code session loads instructions, skill descriptions, MCP tool schemas, and plugin context into the model's context window *before you type anything*. As your skill library grows past 30 skills, this fixed overhead compounds silently — degrading session quality, reducing trigger accuracy, and wasting tokens.

Context Architect gives you visibility and control.

## What It Does

| Mode | Command | Purpose |
|---|---|---|
| **Audit** | `/context audit` | Unified diagnostic — measures all 4 overhead sources in one report |
| **Route** | `/context route` | Shows skill router state, effectiveness metrics, keyword suggestions |
| **Compress** | `/context compress` | Finds instruction redundancy between CLAUDE.md and SKILL.md files |
| **Plugins** | `/context plugins` | Plugin context cost analysis and suppression recommendations |
| **MCP** | `/context mcp` | MCP server budget, manifest cross-check, stale server detection |
| **DMI Scan** | `/context dmi-scan` | Identifies skills that should be excluded from auto-invocation |
| **Optimize** | `/context optimize` | Auto-applies all safe optimizations in one pass |

## Quick Start

```bash
# 1. Clone this repo
git clone https://github.com/pablothom/context-architect.git

# 2. Copy the skill to your Claude Code skills directory
cp -r context-architect/skill/ .claude/skills/context/

# 3. Copy hooks
cp context-architect/hooks/*.sh .claude/hooks/
chmod +x .claude/hooks/skill-router*.sh .claude/hooks/canonical-sync.sh .claude/hooks/build-trail.sh

# 4. Add hooks to your settings.json (see Installation Guide)

# 5. Run the audit
# In a Claude Code session:
/context audit
```

## Sample Output

```
══════════════════════════════════════════
  CONTEXT AUDIT — 2026-04-08
══════════════════════════════════════════
  Model: claude-opus-4-6 (1M context)

  Instructions (CLAUDE.md + rules):  21,234 chars  (0.53%)
    CLAUDE.md:  21,234 chars
    Rules (4 files):  8,200 chars
  Skill descriptions (44 active):     8,564 chars  (0.21%)
    DMI excluded: 40 skills, 12,400 chars saved
  MCP tools (46 deferred):            2,800 chars  (0.07%)
  Plugins:                                0 chars  (0.00%)
  ─────────────────────────────────────
  Total fixed overhead:              40,798 chars  (1.02%)

  Session headroom: 3,959,202 chars available
  Skill density: 44 active  [MODERATE]
  Router active: YES (foundation + research + content)
══════════════════════════════════════════
```

## Architecture

Context Architect ships as:

- **1 skill** — `/context` with 7 modes (DMI by default — invoke by name only)
- **5 hooks** — router (restore + activate + feedback), canonical sync, build trail
- **1 config** — module-keyword mapping for the skill router
- **1 rule** — context hygiene guidelines (optional)

No external dependencies. No API keys. No Docker. Runs entirely on Claude Code introspection.

## The Skill Router

The optional skill router dynamically manages which skills are loaded into context based on session signals:

- **Day of week** — health skills on Monday, content skills on Wednesday
- **Daily note keywords** — mentions of "workout" activate health module
- **Active project names** — project folder names activate related modules
- **Recent skill usage** — frequently used skills stay active

Skills excluded by the router remain manually invocable (`/skill-name`) — they're just removed from Claude's auto-invocation decision tree. This reduces trigger ambiguity as your library grows.

## Requirements

- Claude Code CLI (any version with hooks support)
- 10+ skills (the module is most useful at scale)
- macOS or Linux (hooks are bash scripts)

## File Structure

```
context-architect/
├── README.md
├── LICENSE
├── INSTALL.md              # Detailed installation guide
├── skill/
│   └── SKILL.md            # The /context skill
├── hooks/
│   ├── skill-router.sh         # SessionStart: detect intent → DMI inactive skills
│   ├── skill-router-restore.sh # SessionStart + Stop: reset to canonical
│   ├── skill-router-feedback.sh # PostToolUse:Skill: log manual overrides
│   ├── canonical-sync.sh       # PostToolUse:Write|Edit: auto-sync canonical
│   └── build-trail.sh          # PostToolUse:Write|Edit: breadcrumb logger
├── config/
│   └── skill-router-config.example.json
└── rule/
    └── context-hygiene.md  # Optional context hygiene rule
```

## For APARA Users

Context Architect is Module 14 in the APARA module system. If you're running an APARA vault:

1. The module manifest is at `.claude/modules/context-architect/manifest.json`
2. `/vault-health` Check 11 (a-d) provides the same metrics in the health audit
3. The skill router integrates with the APARA module manifest system
4. `/context` subsumes the former `/skill-budget` skill

## Contributing

Issues and PRs welcome. The main areas for contribution:

- **Router signal detection** — new signal types beyond keywords and day-of-week
- **Plugin detection** — patterns for identifying context-injecting plugins
- **Cross-platform** — Windows PowerShell equivalents for the bash hooks

## License

MIT
