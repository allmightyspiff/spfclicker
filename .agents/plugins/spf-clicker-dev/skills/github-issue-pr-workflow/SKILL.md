---
name: github-issue-pr-workflow
description: >-
  Use this skill automatically in every new SPF Clicker conversation that changes
  repository files (to open a GitHub issue on allmightyspiff/spfclicker, branch
  issues<N>, commit only agent-changed files, open a PR with "Fixes #<N>", and
  update the issue with results) OR when asked to review an existing PR (to
  respond directly in that PR without creating a new issue).
---

# GitHub Issue-to-PR Workflow (`allmightyspiff/spfclicker`)

Automate issue tracking, isolated branching (`issues<N>`), scoped commits (agent-changed files only), pull requests (`Fixes #<N>`), and PR reviews as **`allmightyspiff-robot`** using [gh_helper.py](./scripts/gh_helper.py).

## 0. Mandatory Robot Identity & Secret Hygiene

- **Git & GitHub Identity**: Every agent `git commit`, `git push`, GitHub issue, PR, and comment **MUST** run as **`allmightyspiff-robot`** (`allmightyspiff-robot@users.noreply.github.com`) using `GITHUB_TOKEN` resolved by [gh_helper.py](./scripts/gh_helper.py) (precedence: process env -> `~/.config/spf-clicker/github-robot.env` -> `<repo_root>/.env` -> `gh` CLI only if logged in as `allmightyspiff-robot`).
- **Protect User Git Config & Secrets**:
  - **NEVER** read `.env` into chat, echo `GITHUB_TOKEN`, or print token values.
  - **NEVER** stage or commit `.env`.
  - **NEVER** overwrite `git config user.name`, `git config user.email`, or `remote.origin.url`. Use `gh_helper.py git-commit` and `gh_helper.py git-push`, which inject the robot identity per command and authenticate pushes over HTTPS via an ephemeral `GIT_ASKPASS` script even while `origin` stays on the human user's SSH URL.

## 1. Mode Selection

Determine which mode applies at the start of the conversation:

1. **PR Review Mode**: The user asks to review an existing PR, mentions a PR number (e.g. `PR #12`), or provides a `.../pull/<N>` URL.
   - **NEVER** create a new issue, branch, commit, or new PR.
   - Follow **Section 3 (PR Review Procedure)** and respond directly inside the existing PR.
2. **Pure Q&A / Read-Only Mode**: The user only asks a question requiring zero file edits and no PR review.
   - Answer directly without creating an empty issue, branch, or PR.
3. **Standard Change Mode**: Any conversation where the agent creates, edits, or deletes repository files.
   - Follow **Section 2 (Standard Change Procedure)** end-to-end.

---

## 2. Standard Change Procedure

Run local git/test commands inside the standard sandbox; use `BypassSandbox: true` **only** for the individual `gh_helper.py` network commands (`issue-create`, `issue-comment`, `pr-create`, `pr-comment`, `pr-view`, `default-branch`, `git-push`, `auth-check --verify-online`).

### Step 1: Pre-Flight & Dirty-State Snapshot

Before making any file edits:
1. Record the starting branch and pre-existing dirty files so user changes are never touched or accidentally committed:
   ```bash
   STARTING_BRANCH="$(git branch --show-current)"
   git status --porcelain
   ```
2. Check robot authentication (runs locally without network; add `--verify-online` with `BypassSandbox: true` if you want to confirm the token login online):
   ```bash
   python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py auth-check
   ```
   - Confirm `"robot_user": "allmightyspiff-robot"`.
   - If `auth-check` exits `2`, **do not block local code work silently**. Tell the user to set `GITHUB_TOKEN` for `allmightyspiff-robot` in `~/.config/spf-clicker/github-robot.env` or `.env`.

### Step 2: Open GitHub Issue from User Prompt

Create the issue on `allmightyspiff/spfclicker` using a concise title and the user's prompt verbatim as the body:

```bash
python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py issue-create \
  --title "<concise summary of user request>" \
  --body-file <path-to-prompt-text-file>
```

Record the returned JSON `number` (`ISSUE_NUM`) and `url` (`ISSUE_URL`).

### Step 3: Implement & Verify Changes (Track Exact Paths)

1. Perform the requested edits while maintaining an explicit list of every file path created or modified by the agent (`AGENT_FILES`).
2. If any file in `AGENT_FILES` already had unstaged user edits in the Step 1 snapshot, warn the user before committing rather than blindly staging user edits.
3. Run Godot verification and tests when `.gd`, `.tscn`, `.gdshader`, `.tres`, or `data/*.json` files changed:
   ```bash
   .agents/plugins/spf-clicker-dev/scripts/verify_project.sh
   ./tests/run_tests.sh
   ```

### Step 4: Checkout Branch `issues<N>`

Create or switch to the branch named strictly `issues<ISSUE_NUM>` (for example, issue `#10` -> `issues10`):

```bash
git checkout -b "issues${ISSUE_NUM}"
```
(If `issues<ISSUE_NUM>` already exists locally, run `git checkout "issues${ISSUE_NUM}"`.)

Determine `BASE_BRANCH` for the PR:
- Use `STARTING_BRANCH` if it exists on `origin` (`git show-ref --verify --quiet "refs/remotes/origin/${STARTING_BRANCH}"`).
- Otherwise query `gh_helper.py default-branch` (fallback `main`).

### Step 5: Scoped Commit as `allmightyspiff-robot` (Agent Files Only)

**NEVER** run `git add .`, `git add -A`, or `git commit -a`, and **NEVER** pass `.env`.

Use `gh_helper.py git-commit`, which stages **only** the explicit `--files` paths and commits with `-c user.name="allmightyspiff-robot" -c user.email="allmightyspiff-robot@users.noreply.github.com"`. The commit body must reference `#<ISSUE_NUM>` and stay **2–4 sentences maximum**:

```bash
python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py git-commit \
  --title "<Short summary> (#${ISSUE_NUM})" \
  --body "<2-4 sentences max describing what changed, why, and verification results.>

Refs #${ISSUE_NUM}" \
  --files <file1> <file2> ...
```

### Step 6: Push Branch as `allmightyspiff-robot`, Open PR, and Comment `Fixes #<N>`

1. Push the branch using `gh_helper.py git-push` (`BypassSandbox: true`, never touches `remote.origin.url`):
   ```bash
   python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py git-push "issues${ISSUE_NUM}"
   ```
2. Open the pull request against `BASE_BRANCH`:
   ```bash
   python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py pr-create \
     --head "issues${ISSUE_NUM}" \
     --base "${BASE_BRANCH}" \
     --title "<Short summary> (#${ISSUE_NUM})" \
     --body "<Brief 2-4 sentence summary>

   Fixes #${ISSUE_NUM}"
   ```
3. Post an explicit comment on the PR stating `Fixes #<ISSUE_NUM>`:
   ```bash
   python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py pr-comment "${PR_NUM}" \
     --body "Fixes #${ISSUE_NUM}"
   ```

### Step 7: Update Original Issue with Results

Post a summary comment on `#<ISSUE_NUM>` detailing what was implemented, the exact files changed, verification/test output, commit SHA, and PR link (`#<PR_NUM>`):

```bash
python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py issue-comment "${ISSUE_NUM}" \
  --body-file <path-to-results-summary>
```

---

## 3. PR Review Procedure

When asked to review an existing PR (e.g., `PR #12` or `.../pull/12`):

1. **Do NOT** run `issue-create`, `git checkout -b`, `git-commit`, or `pr-create`.
2. Fetch PR metadata, changed files/patches, and existing comments:
   ```bash
   python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py pr-view <PR_NUM>
   ```
3. Review the diff against [AGENTS.md](../../../../../AGENTS.md) rules:
   - Strict static typing, tab indentation, canonical member order, `Call Down, Signal Up`, `_exit_tree()` autoload signal cleanup.
   - Portrait `1080×1920` Mobile + Web (`gl_compatibility`) parity, safe areas, >=48dp touch targets, `user://`-only saves.
   - Cel-shaded HD 2D sprites (`TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`, never `NEAREST`), pooled VFX, headless tests/CI passing.
4. Post the review directly in the existing PR as `allmightyspiff-robot`:
   ```bash
   python3 .agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/scripts/gh_helper.py pr-comment <PR_NUM> \
     --body-file <path-to-review-markdown>
   ```
