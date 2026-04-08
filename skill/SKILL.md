---
name: context
description: Audit, optimize, and manage AI context overhead across instructions, skills, MCP, and plugins. The meta-skill for Claude Code context hygiene.
allowed-tools: Read, Edit, Bash, Glob, Grep, Agent
model: sonnet
context: fork
user_invocable: true
argument-hint: "audit | route | compress | plugins | mcp | dmi-scan | optimize"
disable-model-invocation: true
---

# Context Architect

Unified context overhead management for Claude Code. Audits all four overhead sources (CLAUDE.md + rules, skill descriptions, MCP tools, plugins), provides optimization tools, and integrates with the skill router for dynamic context management.

**Note:** Replace `$VAULT_ROOT` throughout this file with your project's absolute path before installing.

## Mode: audit (default)

Unified diagnostic measuring all four overhead sources in one report.

### Step 1 — Measure CLAUDE.md + Rules

```bash
VAULT="$VAULT_ROOT"
# CLAUDE.md
wc -c < "$VAULT/.claude/CLAUDE.md"
# Rule files (all .md in rules/)
for f in "$VAULT/.claude/rules/"*.md; do wc -c < "$f" 2>/dev/null; done | paste -sd+ | bc
```

### Step 2 — Measure Skill Descriptions

For each `.claude/skills/*/SKILL.md`:
1. Extract the `description:` field value (handle `>` / `|` YAML syntax)
2. Separate into budget-consuming (non-DMI) and DMI-excluded
3. Sum character counts for budget-consuming descriptions only
4. Count total skills, budget-consuming count, and DMI count

### Step 3 — Measure MCP Overhead

1. Read `.mcp.json` for active project-level servers
2. Count deferred tools (from session start reminders or estimate: servers × 10 tools avg)
3. Estimate per-tool overhead: ~45 chars for tool name, ~200 chars for full schema
4. Read MCP server instruction blocks (iMessage, Telegram) — count chars

### Step 4 — Measure Plugin Overhead

1. Check `.obsidian/community-plugins.json` for enabled plugins
2. Plugins active in Claude Code sessions: check if any inject context via hooks or system reminders
3. For this vault: Obsidian plugins (Templater, Dataview, Tasks, Kanban, Full Calendar) do NOT inject into Claude Code context — report as 0

### Step 5 — Report

```
══════════════════════════════════════════
  CONTEXT AUDIT — [DATE]
══════════════════════════════════════════
  Model: [model name] ([context window size])
  
  Instructions (CLAUDE.md + rules):  [X] chars  ([Y]%)
    CLAUDE.md:  [X] chars
    Rules ([N] files):  [X] chars
  Skill descriptions ([N] active):   [X] chars  ([Y]%)
    DMI excluded: [N] skills, [X] chars saved
  MCP tools ([N] deferred):          [X] chars  ([Y]%)
    Server instructions: [X] chars
  Plugins:                           [X] chars  ([Y]%)
  ─────────────────────────────────────
  Total fixed overhead:              [X] chars  ([Y]%)
  
  Session headroom: [X] chars available
  Skill density: [N] active  [LOW/MODERATE/HIGH]
  Router active: [YES/NO] ([module list])
══════════════════════════════════════════

  What's next?
  1. /context compress — find instruction redundancy
  2. /context dmi-scan — find more DMI candidates
  3. /context mcp — audit MCP server overhead
  4. /context optimize — auto-apply safe optimizations
```

Context window sizes for percentage calculation:
- Opus 4.6 1M: 4,000,000 chars
- Sonnet 4.6 200K: 800,000 chars
- Haiku 4.5 200K: 800,000 chars
- Default to 4,000,000 if model unknown

---

## Mode: route

Display the current skill router state and effectiveness metrics.

### Step 1 — Read Router State

```bash
cat "$VAULT_ROOT/_frontier-ops/skill-router-state.json" 2>/dev/null || echo "NO_STATE"
```

If no state file: report "Router did not run this session (no state file). The router fires at SessionStart — this may be a fresh session or the router hook is not configured."

### Step 2 — Read Router Config

```bash
cat "$VAULT_ROOT/_frontier-ops/skill-router-config.json" 2>/dev/null
```

Display:
- All modules and their activation signals (keywords, days, project names)
- Which modules are currently active and why
- Which modules are dormant (skills DMI'd by router)

### Step 3 — Read Feedback Log

```bash
cat "$VAULT_ROOT/_frontier-ops/skill-router-feedback.log" 2>/dev/null
```

If data exists:
- Total manual overrides (user invoked a router-DMI'd skill)
- Top 3 most overridden skills (keyword candidates)
- Miss rate per session

### Step 4 — Report

```
══════════════════════════════════════════
  CONTEXT ROUTER STATUS
══════════════════════════════════════════
  Active modules: [list] ([N] of [total])
  Dormant modules: [list]
  
  Activation reasons:
  - [module]: [reason — keyword match, day-of-week, project match]
  
  ─── EFFECTIVENESS ─────────────────────
  Total sessions tracked: [N]
  Manual overrides: [N] ([avg]/session)
  Top missed: [skill] ([N]x), [skill] ([N]x)
  
  ─── KEYWORD SUGGESTIONS ───────────────
  [module]: add "[keyword]" (missed [N] times for [skill])
══════════════════════════════════════════

  What's next?
  1. Edit router config → skill-router-config.json
  2. /context audit — full overhead report
  3. /context dmi-scan — find permanent DMI candidates
```

---

## Mode: compress

Identify redundancy between CLAUDE.md rules and SKILL.md content. Find instructions that appear in both places — the SKILL.md body is authoritative, the CLAUDE.md rule is the duplicate.

### Step 1 — Extract CLAUDE.md Rules

Read `$VAULT_ROOT/.claude/CLAUDE.md` and extract all behavioral rules (lines starting with `- **` in the Behavioral Rules section and bullet points in other sections).

### Step 2 — Cross-Reference Against Skills

For each rule, search all SKILL.md files for the same instruction. A rule is redundant if:
- The exact instruction appears in a SKILL.md body
- The rule only applies when that specific skill is invoked
- Moving the rule to the SKILL.md body wouldn't change behavior

### Step 3 — Check Fragment Sizes

```bash
wc -c $VAULT_ROOT/.claude/fragments/*.md
```

Flag any fragment over 4,000 chars as a compression candidate.

### Step 4 — Check Rule File Scoping

For each `.claude/rules/*.md`, check if it has `paths:` or `globs:` frontmatter. Unscoped rules load into every session. Flag domain-specific rules without scoping.

### Step 5 — Report

```
══════════════════════════════════════════
  INSTRUCTION COMPRESSION ANALYSIS
══════════════════════════════════════════
  
  ─── REDUNDANT RULES ──────────────────
  [N] rules duplicated between CLAUDE.md and SKILL.md:
  - "[rule text]" — also in /[skill]/SKILL.md
    → Remove from CLAUDE.md fragment: [fragment name]
    → Savings: [X] chars
  
  ─── UNSCOPED RULES ───────────────────
  [N] rule files without path scoping (load every session):
  - [file.md] ([X] chars) — should scope to: [suggested globs]
  
  ─── LARGE FRAGMENTS ──────────────────
  [N] fragments over 4,000 chars:
  - [fragment.md] ([X] chars)
  
  Total compression potential: [X] chars ([Y]% of instructions)
══════════════════════════════════════════

  What's next?
  1. Auto-apply safe compressions → /context optimize --compress
  2. Manually review flagged rules
  3. /context audit — see updated overhead after changes
```

---

## Mode: plugins

Audit plugin context cost and recommend suppression strategies.

### Step 1 — Detect Installed Plugins

```bash
cat "$VAULT_ROOT/.obsidian/community-plugins.json" 2>/dev/null
```

### Step 2 — Check Claude Code Plugin Config

```bash
cat "$VAULT_ROOT/.claude/plugins.json" 2>/dev/null || echo "NO_PLUGINS_CONFIG"
```

Also check user-level plugins:
```bash
cat ~/.claude/plugins.json 2>/dev/null || echo "NO_USER_PLUGINS"
```

### Step 3 — Identify Context-Injecting Plugins

Some Claude Code plugins inject instructions or tool schemas into the session context. For each plugin:
- Does it add system reminders? (check session start output)
- Does it add tools? (check deferred tool list)
- Does it add rules? (check for plugin-specific rule files)

### Step 4 — Cross-Reference with Projects

For each installed plugin, check if any active project references it. A plugin relevant to no active project is a suppression candidate.

### Step 5 — Report

```
══════════════════════════════════════════
  PLUGIN CONTEXT AUDIT
══════════════════════════════════════════
  
  Obsidian plugins: [N] installed (not injected into Claude Code)
  Claude Code plugins: [N] active
  
  ─── ACTIVE PLUGINS ───────────────────
  [plugin] — [X] chars overhead — used by: [project/module]
  
  ─── SUPPRESSION CANDIDATES ───────────
  [plugin] — [X] chars overhead — no active project uses it
    → Suppress with: claude plugins disable [plugin]
  
  ─── ALREADY SUPPRESSED ───────────────
  [list or "none"]
  
  Total plugin overhead: [X] chars ([Y]% of context)
══════════════════════════════════════════

  What's next?
  1. Suppress candidates → claude plugins disable [name]
  2. /context audit — see updated overhead
```

---

## Mode: mcp

Audit MCP tool context overhead — deferred tool names, server instructions, and on-demand profiles.

### Step 1 — Inventory Active MCP Servers

Read `.mcp.json` in the vault root for project-level servers. Read `~/.claude.json` for user-level servers. Note which are active vs. on-demand (in `.claude/mcp-profiles/`).

### Step 2 — Count Deferred Tools

For each active MCP server, count the deferred tools. Estimate context overhead:
- Each deferred tool name: ~45 chars
- Server instruction blocks (iMessage, Telegram, etc.): estimate chars from known patterns

### Step 3 — Cross-Reference with Module Manifests

Read `.claude/modules/*/manifest.json` and check `mcp_servers` fields:
- **Missing required:** Manifest says required but not configured → error
- **Missing optional:** Manifest says optional but not configured → informational
- **Orphaned:** Configured but not in any manifest → review

### Step 4 — Check Usage (Session Archive)

```bash
python3 ~/Projects/apara-session-archive/archive_query.py search "mcp tool usage" 2>/dev/null
```

If session archive available, flag servers whose tools haven't been used in 30+ days.

### Step 5 — Report

```
══════════════════════════════════════════
  MCP CONTEXT AUDIT
══════════════════════════════════════════
  
  Active servers: [N]
  Deferred tools: [N] (~[X] chars overhead)
  Server instructions: [N] blocks (~[X] chars)
  On-demand profiles: [N] (in .claude/mcp-profiles/)
  
  ─── ACTIVE SERVERS ───────────────────
  [server] — [N] tools — modules: [list] — [X] chars
  
  ─── ON-DEMAND PROFILES ───────────────
  [server] — restore from .claude/mcp-profiles/[name].json
  
  ─── MANIFEST CROSS-CHECK ─────────────
  Missing required: [list or "none"]
  Missing optional: [list]
  Orphaned: [list or "none"]
  
  ─── STALE SERVERS (>30 days unused) ──
  [list or "none — all servers active"]
  
  Total MCP overhead: [X] chars ([Y]% of context)
══════════════════════════════════════════

  What's next?
  1. Move stale server to on-demand → edit .mcp.json
  2. /context audit — see updated overhead
  3. /context route — check router module activation
```

---

## Mode: dmi-scan

Identify skills that should have `disable-model-invocation: true` but don't. Inherited from `/skill-budget`.

### Criteria for DMI Candidacy

A skill is a DMI candidate if ALL of these are true:
1. `user_invocable: true` — the user always invokes it by name
2. No natural language trigger — Claude wouldn't auto-invoke it from conversation
3. The skill name is self-descriptive — users type `/skill-name` directly

**Strong DMI signals:**
- Maintenance/admin tools (vault-health, product-sync, automations)
- Creation/setup tools (skill-forge, setup, compare-vault)
- Skills with explicit modes/subcommands
- Ritual skills (monthly-review, quarterly-review, weekly-shutdown)

**NOT DMI candidates:**
- Skills triggered by natural language ("find me a recipe" → `/recipe`)
- Skills that Claude should auto-invoke during workflows
- Capture skills that respond to implicit context

### Report

```
══════════════════════════════════════════
  DMI SCAN — MIGRATION CANDIDATES
══════════════════════════════════════════
  
  HIGH confidence (always user-initiated):
  + [skill] — [chars] chars — [reason]
  
  MEDIUM confidence (usually user-initiated):
  ? [skill] — [chars] chars — [reason]
  
  Already DMI: [N] skills
  
  Potential savings: [X] chars
══════════════════════════════════════════

  What's next?
  1. Apply all HIGH candidates → /context optimize --dmi
  2. Review MEDIUM candidates individually
  3. /context audit — see updated overhead
```

---

## Mode: optimize

Auto-apply all safe optimizations in one pass.

### Step 1 — Run audit (silent)
### Step 2 — Run dmi-scan (silent)
### Step 3 — Apply HIGH-confidence DMI migrations

For each HIGH-confidence candidate:
- Add `disable-model-invocation: true` to YAML frontmatter
- Report the change

### Step 4 — Fix multiline descriptions

Convert any `>` or `|` YAML folding syntax to single-line strings.

### Step 5 — Apply safe compressions (if `--compress` flag)

Apply instruction compression from the compress analysis — only rules confirmed as duplicates with exact matches in SKILL.md bodies.

### Step 6 — Report

```
══════════════════════════════════════════
  OPTIMIZATION COMPLETE
══════════════════════════════════════════
  
  DMI migrations: [N] skills
  Description fixes: [N] multiline → single-line
  Instruction compressions: [N] redundant rules removed
  
  Overhead: [before] chars → [after] chars ([savings] saved)
  
  Manual action needed:
  - [N] MEDIUM DMI candidates (review with /context dmi-scan)
  - [N] descriptions over 200 chars (compress individually)
  - [N] unscoped rule files (add paths: frontmatter)
══════════════════════════════════════════
```

---

## Constraints

- **Never modify skill functionality** — only descriptions, argument-hints, DMI flags, and instruction rules
- **Preserve trigger accuracy** — if a compressed description loses key trigger words, warn the user
- **Report before modifying** — always show changes and get confirmation before editing
- **Handle YAML carefully** — preserve all other frontmatter fields when editing
- **No fabricated limits** — report actual measurements; do not claim a hard budget ceiling
- **Guided Flow Rule** — every mode ends with a numbered next-steps menu
