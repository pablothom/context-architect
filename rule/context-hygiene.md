---
description: "Prevents context bloat when adding skills, rules, MCP servers, plugins, or CLAUDE.md content."
---

# Context Hygiene Rules

These rules prevent the fixed context overhead from creeping back up after optimization. Apply when creating or modifying any component that loads into session context.

## New Skills

1. **Description budget:** Keep descriptions under 200 characters. The description's job is trigger matching, not documentation — put details in the SKILL.md body.
2. **DMI by default for explicit-invoke skills:** If the skill is always invoked by `/name` with arguments (rituals, diagnostics, maintenance tools, complex pipelines), add `disable-model-invocation: true` to the frontmatter. Only leave DMI off if Claude should auto-detect the skill from natural language.
3. **Canonical copy required:** After creating or modifying any SKILL.md, copy it to `.claude/skills-canonical/[skill]/SKILL.md`. The skill router restore hook uses canonical as source of truth.
4. **Module assignment required:** Every new skill must be listed in its module's `manifest.json` under `skills:[]`. If it's in a routeable module, also add it to `_frontier-ops/skill-router-config.json` under the appropriate module's `skills:[]` array.
5. **No "Run /skill" rules in CLAUDE.md:** Skill descriptions and SKILL.md bodies handle invocation guidance. CLAUDE.md fragments should only contain trigger conditions ("run X after Y") and workflow sequences ("X then Y"), never skill capability descriptions.

## New Rule Files

1. **Always add path scoping:** Every new `.claude/rules/*.md` file must have `paths:` or `globs:` frontmatter unless it genuinely applies to every session (cross-cutting governance only). Domain-specific rules without scoping load ~500-4,000 chars into every session regardless of relevance.
2. **Prefer SKILL.md over rule files:** If a rule only applies when a specific skill is invoked, put it in that skill's SKILL.md body — not in a rule file. Rule files are for cross-skill governance.

## CLAUDE.md / Fragments

1. **Never edit CLAUDE.md directly.** Edit the fragment in `.claude/fragments/` and run `zsh .claude/scripts/assemble-claude-md.sh` to rebuild. Direct edits get overwritten on next assembly.
2. **No key file paths in fragments:** New paths go in `_frontier-ops/constants.md`. The core fragment points there. Skills read `constants.md` at invocation time.
3. **No YAML convention additions in fragments:** New YAML conventions go in `_frontier-ops/constants.md` § YAML Conventions. The core fragment points there.
4. **Fragment size check:** After editing any fragment, run `wc -c .claude/fragments/*.md` and verify the total stays under 25,000 chars (current: ~21,000). If approaching, audit for accumulated cruft.

## MCP Servers

1. **On-demand by default:** New MCP servers go in `.claude/mcp-profiles/[name].json` as on-demand profiles, not in `.mcp.json`. Only add to `.mcp.json` if the server is needed in >50% of sessions.
2. **Module manifest required:** Declare the server in the appropriate module manifest's `mcp_servers.optional:[]` or `mcp_servers.required:[]`.
3. **Gitignore profiles with credentials:** `.claude/mcp-profiles/` is gitignored. Never put credentials in `.mcp.json` (which is also gitignored, but the convention matters for the product).

## Plugins

1. **Disabled by default in this vault.** The Obsidian vault is a PKM system, not a web project. Plugins that target specific frameworks (Vercel, Remotion, etc.) should be disabled globally and enabled per-project or on-demand.
2. **Document re-enablement:** When disabling a plugin, add a task in the relevant project's `_project.md` reminding to re-enable when that project activates.

## Monitoring

Run `/skill-budget audit` after adding 5+ skills to check description overhead and skill density. Run `/vault-health` to verify Check 11 (Skill Context Health) and Check 12 (MCP Server Health) remain healthy.
