# Skills

Reusable agent skills compatible with [deepagents](https://github.com/deepagents), Claude Code, and Codex.

## Skills

| Skill | Description |
|-------|-------------|
| [rebase-after-squash-merge](.agents/skills/rebase-after-squash-merge/SKILL.md) | Rebase a PR stack after a parent branch is squash-merged |

## Structure

Skills live in `.agents/skills/` (the shared convention). Symlinks at `.deepagents/skills/` and `.claude/skills/` point there for tool-specific compatibility.

```
.agents/skills/
├── my-skill/
│   ├── SKILL.md          # required — YAML frontmatter + markdown instructions
│   ├── scripts/           # optional — executable code
│   ├── references/        # optional — docs loaded on demand
│   └── assets/            # optional — files used in output
```

### SKILL.md format

Each skill needs a `SKILL.md` with YAML frontmatter (`name`, `description`) and a markdown body:

```markdown
---
name: my-skill
description: "Brief description of what this skill does and when to use it."
---

# My Skill

Instructions for the agent go here.
```

### Compatibility

The `.agents/skills/` directory is the shared convention across tools. Symlinks handle tool-specific paths:

| Tool | Skill directory | How |
|------|----------------|-----|
| deepagents | `.deepagents/skills/` | Symlink → `.agents/skills/` |
| Claude Code | `.claude/skills/` | Symlink → `.agents/skills/` |
| Codex | `.agents/skills/` | Native |

## Installing skills globally

Skills in this repo are scoped to the project by default. To make them available globally (across all projects), symlink the skills directory into your home directory.

### Setup

```bash
# Clone the repo
git clone <repo-url> ~/code/skills

# Symlink into ~/.agents/skills (the shared convention)
mkdir -p ~/.agents
ln -s ~/code/skills/.agents/skills ~/.agents/skills

# Add tool-specific symlinks
ln -s ~/.agents/skills ~/.deepagents/agent/skills
ln -s ~/.agents/skills ~/.claude/skills
```

New skills added to the repo are picked up automatically since the symlink points to the directory.

### Notes

- If `~/.agents/skills/` already exists as a real directory, move its contents into the repo first, then replace it with the symlink.
- The tool-specific symlinks (`~/.deepagents/agent/skills`, `~/.claude/skills`) point to `~/.agents/skills`, so you only need to manage one source of truth.
- Skills installed globally (user-level) are overridden by project-level skills of the same name.
