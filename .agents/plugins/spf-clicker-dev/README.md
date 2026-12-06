# SPF Clicker Godot Developer Plugin (`spf-clicker-dev`)

Workspace plugin for developing **SPF Clicker** in **Godot 4.7.2** using a code-first GDScript workflow tailored to portrait Mobile + Web builds with cel-shaded HD 2D sci-fi visuals.

## Components

- **Subagent**: `agents/godot-dev.md` (`spf-godot-dev`) — Dedicated Godot 4.7 code-first developer agent.
- **Skills**:
  - `skills/godot-code-first/SKILL.md` — Typed GDScript architecture, code-built UI/themes, `.tscn` hygiene, and headless test suites.
  - `skills/godot-portrait-mobile-web/SKILL.md` — `1080×1920` portrait layout, safe-area insets, `gl_compatibility` Web parity, touch ergonomics, and `user://` persistence.
  - `skills/godot-cel-shader-scifi/SKILL.md` — HD sprite filtering (`LINEAR_WITH_MIPMAPS`), WebGL 2 cel-shading & rim/outline `.gdshader` recipes, sci-fi HUD styling, and click juice.
  - `skills/godot-clicker-progression/SKILL.md` — Big-number formatting, geometric bulk-buy math, multiplier pipelines, prestige loops, offline earnings, and versioned saves.
  - `skills/github-issue-pr-workflow/SKILL.md` — Automated GitHub Issue -> `issues<N>` branch -> scoped `allmightyspiff-robot` commit (`gh_helper.py git-commit`) -> push (`gh_helper.py git-push`) -> PR (`Fixes #<N>`) & direct PR review workflow.
- **GitHub Auth Prerequisite (for `github-issue-pr-workflow`)**: Runs as `allmightyspiff-robot` using `GITHUB_TOKEN` from process env, `~/.config/spf-clicker/github-robot.env` (`chmod 600`), or repo `.env` (or `gh auth login` authenticated as `allmightyspiff-robot`).
- **Hook**: `hooks.json` -> `scripts/hook_check_gdscript.sh` — Runs `PostToolUse` after `edit_file` / `write_file` on `.gd`, `.tscn`, or `.gdshader` files to verify compilation via headless Godot 4.7.
- **Manual Verification**:
  ```bash
  .agents/plugins/spf-clicker-dev/scripts/verify_project.sh
  ```
