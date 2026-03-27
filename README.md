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

## Installing skills globally with GNU Stow

Skills in this repo are scoped to the project by default. To make them available globally (across all projects), use [GNU Stow](https://www.gnu.org/software/stow/) to symlink them into your home directory.

### Install stow

```bash
# macOS
brew install stow

# Ubuntu/Debian
sudo apt install stow

# Arch
sudo pacman -S stow
```

### How it works

Stow creates symlinks from a source directory into a target directory, mirroring the directory structure. By treating this repo as a stow package and targeting `$HOME`, the `.agents/skills/` tree gets symlinked into `~/.agents/skills/` — which is where deepagents, Claude Code, and Codex look for user-level skills.

### Usage

```bash
# Clone the repo
git clone <repo-url> ~/code/skills
cd ~/code/skills

# Stow the .agents directory into $HOME
stow -t ~ -d . .agents

# This creates:
#   ~/.agents/skills/rebase-after-squash-merge -> ~/code/skills/.agents/skills/rebase-after-squash-merge
#   ... (one symlink per skill)
```

To remove the symlinks:

```bash
stow -t ~ -d . -D .agents
```

### Notes

- Stow requires the target directories to not already exist as real directories. If `~/.agents/skills/` already has files, move them first or use `--adopt` (which replaces target files with symlinks and moves originals into the source tree).
- For tool-specific directories (`~/.deepagents/agent/skills/`, `~/.claude/skills/`), you can create additional symlinks manually:
  ```bash
  ln -s ~/.agents/skills ~/.deepagents/agent/skills
  ln -s ~/.agents/skills ~/.claude/skills
  ```
- Adding a new skill to the repo and re-running `stow` will pick it up automatically.
- Skills installed globally (user-level) are overridden by project-level skills of the same name.
