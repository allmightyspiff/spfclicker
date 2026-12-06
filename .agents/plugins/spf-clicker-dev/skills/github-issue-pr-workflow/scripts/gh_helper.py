#!/usr/bin/env python3
"""Zero-dependency GitHub & scoped git helper for the github-issue-pr-workflow skill.

Enforces the `allmightyspiff-robot` identity for all agent git commits, pushes, and
GitHub API calls, loading `GITHUB_TOKEN` from process env,
`~/.config/spf-clicker/github-robot.env`, or `<repo_root>/.env` without ever
exposing secrets or mutating local/global git configuration.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from typing import Any

DEFAULT_REPO = "allmightyspiff/spfclicker"
DEFAULT_ROBOT_USER = "allmightyspiff-robot"
DEFAULT_ROBOT_EMAIL = "allmightyspiff-robot@users.noreply.github.com"
USER_CONFIG_ENV_PATH = os.path.expanduser("~/.config/spf-clicker/github-robot.env")
API_BASE = "https://api.github.com"
API_VERSION = "2022-11-28"
USER_AGENT = "spf-clicker-agent"


def _parse_env_file(path: str) -> dict[str, str]:
	"""Safely parses KEY=VALUE pairs from a dotenv file without printing secrets."""
	parsed: dict[str, str] = {}
	if not path or not os.path.isfile(path):
		return parsed
	try:
		with open(path, "r", encoding="utf-8") as fh:
			for raw_line in fh:
				line = raw_line.strip()
				if not line or line.startswith("#"):
					continue
				if line.startswith("export "):
					line = line[len("export "):].lstrip()
				if "=" not in line:
					continue
				key, val = line.split("=", 1)
				key = key.strip()
				val = val.strip()
				if not key:
					continue
				if len(val) >= 2 and ((val[0] == '"' and val[-1] == '"') or (val[0] == "'" and val[-1] == "'")):
					val = val[1:-1]
				parsed[key] = val
	except OSError:
		return {}
	return parsed


def resolve_repo_root() -> str:
	"""Resolves the current git repository root, falling back to CWD."""
	try:
		proc = subprocess.run(
			["git", "rev-parse", "--show-toplevel"],
			capture_output=True,
			text=True,
			check=False,
		)
		if proc.returncode == 0 and proc.stdout.strip():
			return proc.stdout.strip()
	except OSError:
		pass
	return os.getcwd()


def _repo_dotenv_path() -> str:
	return os.path.join(resolve_repo_root(), ".env")


def resolve_robot_identity() -> tuple[str, str]:
	"""Resolves `(robot_user, robot_email)` from env, user config env, repo .env, or defaults."""
	repo_env = _parse_env_file(_repo_dotenv_path())
	user_env = _parse_env_file(USER_CONFIG_ENV_PATH)

	robot_user = (
		os.environ.get("GITHUB_ROBOT_USER", "").strip()
		or user_env.get("GITHUB_ROBOT_USER", "").strip()
		or repo_env.get("GITHUB_ROBOT_USER", "").strip()
		or DEFAULT_ROBOT_USER
	)
	robot_email = (
		os.environ.get("GITHUB_ROBOT_EMAIL", "").strip()
		or user_env.get("GITHUB_ROBOT_EMAIL", "").strip()
		or repo_env.get("GITHUB_ROBOT_EMAIL", "").strip()
		or f"{robot_user}@users.noreply.github.com"
	)
	return (robot_user, robot_email)


def parse_github_repo(remote_url: str) -> str | None:
	"""Extracts `owner/repo` from an SSH or HTTPS GitHub remote URL."""
	url = remote_url.strip()
	if not url:
		return None
	match = re.match(
		r"^(?:https?://[^/]+/|ssh://[^/]+/|git@[^:]+:)([^/]+/[^/]+?)(?:\.git)?/?$",
		url,
	)
	if match:
		return match.group(1)
	return None


def resolve_repo(explicit_repo: str | None = None) -> str:
	"""Resolves the target GitHub `owner/repo` from CLI arg, git origin, or default."""
	if explicit_repo:
		return explicit_repo.strip()
	try:
		proc = subprocess.run(
			["git", "remote", "get-url", "origin"],
			capture_output=True,
			text=True,
			check=False,
		)
		if proc.returncode == 0:
			parsed = parse_github_repo(proc.stdout)
			if parsed:
				return parsed
	except OSError:
		pass
	return DEFAULT_REPO


def detect_auth_backend() -> tuple[str, str | None, str]:
	"""Returns `(backend, token, token_source)` strictly for the configured robot user."""
	for env_name in ("GITHUB_TOKEN", "GH_TOKEN"):
		token = os.environ.get(env_name, "").strip()
		if token:
			return ("token", token, "env")

	user_env = _parse_env_file(USER_CONFIG_ENV_PATH)
	for env_name in ("GITHUB_TOKEN", "GH_TOKEN"):
		token = user_env.get(env_name, "").strip()
		if token:
			return ("token", token, "~/.config/spf-clicker/github-robot.env")

	repo_env = _parse_env_file(_repo_dotenv_path())
	for env_name in ("GITHUB_TOKEN", "GH_TOKEN"):
		token = repo_env.get(env_name, "").strip()
		if token:
			return ("token", token, ".env")

	robot_user, _ = resolve_robot_identity()
	if shutil.which("gh"):
		try:
			status_proc = subprocess.run(
				["gh", "auth", "status"],
				capture_output=True,
				text=True,
				check=False,
			)
			if status_proc.returncode == 0:
				user_proc = subprocess.run(
					["gh", "api", "user", "--jq", ".login"],
					capture_output=True,
					text=True,
					check=False,
				)
				if user_proc.returncode == 0 and user_proc.stdout.strip() == robot_user:
					return ("gh", None, "gh")
		except OSError:
			pass

	return ("none", None, "none")


def auth_error_message() -> str:
	"""Returns actionable setup instructions without revealing environment values."""
	robot_user, _ = resolve_robot_identity()
	return (
		f"GitHub authentication for '{robot_user}' is not configured.\n"
		"Configure one of the following options and retry:\n"
		"  1. Set GITHUB_TOKEN in <repo_root>/.env or ~/.config/spf-clicker/github-robot.env (chmod 600)\n"
		"  2. Export GITHUB_TOKEN in your environment\n"
		f"  3. Authenticate GitHub CLI (`gh auth login`) specifically as '{robot_user}'\n"
		"     Required permissions: Issues (Read and write), Pull requests (Read and write), "
		"Contents (Read and write)."
	)


def _sanitize_secret(text: str, token: str | None) -> str:
	if token and token in text:
		return text.replace(token, "***REDACTED***")
	return text


def read_body(body: str | None, body_file: str | None) -> str:
	"""Reads body text from `--body` or `--body-file`."""
	if body_file:
		with open(body_file, "r", encoding="utf-8") as fh:
			return fh.read()
	return body or ""


def gh_api_request(
	backend: str,
	token: str | None,
	method: str,
	path: str,
	payload: dict[str, Any] | None = None,
) -> Any:
	"""Executes a GitHub REST API request via `gh api` or `urllib.request`."""
	if backend == "gh":
		cmd = [
			"gh",
			"api",
			"--method",
			method,
			"-H",
			"Accept: application/vnd.github+json",
			"-H",
			f"X-GitHub-Api-Version: {API_VERSION}",
			path,
		]
		stdin_data: str | None = None
		if payload is not None:
			cmd.extend(["--input", "-"])
			stdin_data = json.dumps(payload)

		proc = subprocess.run(
			cmd,
			input=stdin_data,
			capture_output=True,
			text=True,
			check=False,
		)
		if proc.returncode != 0:
			raise RuntimeError(proc.stderr.strip() or proc.stdout.strip() or "gh api failed")
		return json.loads(proc.stdout) if proc.stdout.strip() else {}

	if backend == "token" and token:
		url = f"{API_BASE}{path}"
		data = json.dumps(payload).encode("utf-8") if payload is not None else None
		headers = {
			"Authorization": f"Bearer {token}",
			"Accept": "application/vnd.github+json",
			"X-GitHub-Api-Version": API_VERSION,
			"User-Agent": USER_AGENT,
		}
		if data is not None:
			headers["Content-Type"] = "application/json"
		req = urllib.request.Request(url, data=data, headers=headers, method=method)
		try:
			with urllib.request.urlopen(req, timeout=30) as resp:
				raw = resp.read().decode("utf-8")
				return json.loads(raw) if raw.strip() else {}
		except urllib.error.HTTPError as exc:
			err_body = exc.read().decode("utf-8", errors="replace")
			raise RuntimeError(
				_sanitize_secret(f"GitHub API {method} {path} failed ({exc.code}): {err_body}", token)
			) from exc
		except urllib.error.URLError as exc:
			raise RuntimeError(
				_sanitize_secret(f"GitHub API connection error on {path}: {exc.reason}", token)
			) from exc

	raise RuntimeError(auth_error_message())


def cmd_auth_check(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	robot_user, robot_email = resolve_robot_identity()
	backend, token, token_source = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2

	if getattr(args, "verify_online", False):
		user_info = gh_api_request(backend, token, "GET", "/user")
		actual_login = str(user_info.get("login", ""))
		if actual_login != robot_user:
			raise RuntimeError(
				f"Token authenticated as '{actual_login}', expected '{robot_user}'."
			)

	print(
		json.dumps(
			{
				"authenticated": True,
				"backend": backend,
				"token_source": token_source,
				"robot_user": robot_user,
				"robot_email": robot_email,
				"repo": repo,
			}
		)
	)
	return 0


def cmd_default_branch(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	backend, token, _ = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2
	data = gh_api_request(backend, token, "GET", f"/repos/{repo}")
	print(json.dumps({"default_branch": data.get("default_branch", "main")}))
	return 0


def cmd_issue_create(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	backend, token, _ = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2
	body = read_body(args.body, args.body_file)
	data = gh_api_request(
		backend,
		token,
		"POST",
		f"/repos/{repo}/issues",
		{"title": args.title, "body": body},
	)
	print(json.dumps({"number": data["number"], "url": data["html_url"]}))
	return 0


def cmd_issue_comment(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	backend, token, _ = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2
	body = read_body(args.body, args.body_file)
	data = gh_api_request(
		backend,
		token,
		"POST",
		f"/repos/{repo}/issues/{args.issue_number}/comments",
		{"body": body},
	)
	print(json.dumps({"id": data["id"], "url": data["html_url"]}))
	return 0


def cmd_pr_create(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	backend, token, _ = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2
	body = read_body(args.body, args.body_file)
	data = gh_api_request(
		backend,
		token,
		"POST",
		f"/repos/{repo}/pulls",
		{
			"title": args.title,
			"head": args.head,
			"base": args.base,
			"body": body,
		},
	)
	print(json.dumps({"number": data["number"], "url": data["html_url"]}))
	return 0


def cmd_pr_comment(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	backend, token, _ = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2
	body = read_body(args.body, args.body_file)
	data = gh_api_request(
		backend,
		token,
		"POST",
		f"/repos/{repo}/issues/{args.pr_number}/comments",
		{"body": body},
	)
	print(json.dumps({"id": data["id"], "url": data["html_url"]}))
	return 0


def cmd_pr_view(args: argparse.Namespace) -> int:
	repo = resolve_repo(args.repo)
	backend, token, _ = detect_auth_backend()
	if backend == "none":
		print(auth_error_message(), file=sys.stderr)
		return 2

	pr = gh_api_request(backend, token, "GET", f"/repos/{repo}/pulls/{args.pr_number}")
	files = gh_api_request(backend, token, "GET", f"/repos/{repo}/pulls/{args.pr_number}/files")
	issue_comments = gh_api_request(
		backend, token, "GET", f"/repos/{repo}/issues/{args.pr_number}/comments"
	)
	review_comments = gh_api_request(
		backend, token, "GET", f"/repos/{repo}/pulls/{args.pr_number}/comments"
	)

	out = {
		"number": pr.get("number"),
		"title": pr.get("title"),
		"state": pr.get("state"),
		"body": pr.get("body"),
		"url": pr.get("html_url"),
		"base": (pr.get("base") or {}).get("ref"),
		"head": (pr.get("head") or {}).get("ref"),
		"files": [
			{
				"filename": f.get("filename"),
				"status": f.get("status"),
				"additions": f.get("additions"),
				"deletions": f.get("deletions"),
				"patch": f.get("patch", ""),
			}
			for f in (files or [])
		],
		"comments": [
			{
				"user": (c.get("user") or {}).get("login"),
				"body": c.get("body"),
				"created_at": c.get("created_at"),
			}
			for c in (issue_comments or [])
		],
		"review_comments": [
			{
				"user": (c.get("user") or {}).get("login"),
				"path": c.get("path"),
				"line": c.get("line"),
				"body": c.get("body"),
			}
			for c in (review_comments or [])
		],
	}
	print(json.dumps(out, indent=2))
	return 0


def _validate_commit_files(files: list[str]) -> None:
	if not files:
		raise RuntimeError("At least one explicit file path is required for git-commit.")
	for path in files:
		stripped = path.strip()
		if stripped in (".", "./", "..", "../", "-A", "--all", "*"):
			raise RuntimeError(f"Unsafe wildcard or broad path rejected: '{path}'")
		base = os.path.basename(stripped.rstrip("/"))
		if base == ".env" or base.startswith(".env."):
			raise RuntimeError(f"Refusing to stage dotenv secret file: '{path}'")


def cmd_git_commit(args: argparse.Namespace) -> int:
	_validate_commit_files(args.files)
	robot_user, robot_email = resolve_robot_identity()
	body = read_body(args.body, args.body_file)

	add_proc = subprocess.run(
		["git", "add", "--", *args.files],
		capture_output=True,
		text=True,
		check=False,
	)
	if add_proc.returncode != 0:
		raise RuntimeError(add_proc.stderr.strip() or add_proc.stdout.strip() or "git add failed")

	commit_cmd = [
		"git",
		"-c",
		f"user.name={robot_user}",
		"-c",
		f"user.email={robot_email}",
		"-c",
		"commit.gpgsign=false",
		"commit",
		"-m",
		args.title,
	]
	if body.strip():
		commit_cmd.extend(["-m", body])

	commit_proc = subprocess.run(
		commit_cmd,
		capture_output=True,
		text=True,
		check=False,
	)
	if commit_proc.returncode != 0:
		raise RuntimeError(commit_proc.stderr.strip() or commit_proc.stdout.strip() or "git commit failed")

	sha_proc = subprocess.run(
		["git", "rev-parse", "--short", "HEAD"],
		capture_output=True,
		text=True,
		check=False,
	)
	commit_sha = sha_proc.stdout.strip() if sha_proc.returncode == 0 else ""

	print(
		json.dumps(
			{
				"commit": commit_sha,
				"robot_user": robot_user,
				"robot_email": robot_email,
				"files": args.files,
			}
		)
	)
	return 0


def _resolve_push_token() -> tuple[str, str]:
	robot_user, _ = resolve_robot_identity()
	backend, token, _ = detect_auth_backend()
	if backend == "token" and token:
		return (robot_user, token)
	if backend == "gh":
		proc = subprocess.run(
			["gh", "auth", "token"],
			capture_output=True,
			text=True,
			check=False,
		)
		if proc.returncode == 0 and proc.stdout.strip():
			return (robot_user, proc.stdout.strip())
	raise RuntimeError(auth_error_message())


def cmd_git_push(args: argparse.Namespace) -> int:
	robot_user, token = _resolve_push_token()
	fd, askpass_path = tempfile.mkstemp(prefix="spf_askpass_", suffix=".sh")
	try:
		with os.fdopen(fd, "w", encoding="utf-8") as fh:
			fh.write('#!/bin/sh\nprintf \'%s\\n\' "$SPF_GIT_ROBOT_TOKEN"\n')
		os.chmod(askpass_path, stat.S_IRWXU)

		env = os.environ.copy()
		env["GIT_ASKPASS"] = askpass_path
		env["GIT_TERMINAL_PROMPT"] = "0"
		env["SPF_GIT_ROBOT_TOKEN"] = token

		cmd = [
			"git",
			"-c",
			"credential.helper=",
			"-c",
			f"url.https://{robot_user}@github.com/.insteadOf=git@github.com:",
			"-c",
			f"url.https://{robot_user}@github.com/.insteadOf=https://github.com/",
			"push",
			"-u",
			args.remote,
			args.branch,
		]
		proc = subprocess.run(
			cmd,
			env=env,
			capture_output=True,
			text=True,
			check=False,
		)
		if proc.returncode != 0:
			detail = _sanitize_secret(
				proc.stderr.strip() or proc.stdout.strip() or "git push failed", token
			)
			raise RuntimeError(detail)
	finally:
		if os.path.exists(askpass_path):
			os.remove(askpass_path)

	print(
		json.dumps(
			{
				"pushed": True,
				"remote": args.remote,
				"branch": args.branch,
				"robot_user": robot_user,
			}
		)
	)
	return 0


def build_parser() -> argparse.ArgumentParser:
	parser = argparse.ArgumentParser(description="GitHub & scoped git helper for SPF Clicker workflow")
	parser.add_argument("--repo", help="GitHub owner/repo override", default=None)
	sub = parser.add_subparsers(dest="command", required=True)

	p_auth = sub.add_parser("auth-check", help="Verify GitHub authentication for the robot user")
	p_auth.add_argument(
		"--verify-online",
		action="store_true",
		help="Call GET /user to verify the token belongs to the configured robot user",
	)
	p_auth.set_defaults(func=cmd_auth_check)

	p_def = sub.add_parser("default-branch", help="Get repository default branch")
	p_def.set_defaults(func=cmd_default_branch)

	p_ic = sub.add_parser("issue-create", help="Create a GitHub issue")
	p_ic.add_argument("--title", required=True)
	p_ic.add_argument("--body", default=None)
	p_ic.add_argument("--body-file", default=None)
	p_ic.set_defaults(func=cmd_issue_create)

	p_icom = sub.add_parser("issue-comment", help="Comment on an existing GitHub issue")
	p_icom.add_argument("issue_number", type=int)
	p_icom.add_argument("--body", default=None)
	p_icom.add_argument("--body-file", default=None)
	p_icom.set_defaults(func=cmd_issue_comment)

	p_pc = sub.add_parser("pr-create", help="Create a GitHub pull request")
	p_pc.add_argument("--head", required=True)
	p_pc.add_argument("--base", required=True)
	p_pc.add_argument("--title", required=True)
	p_pc.add_argument("--body", default=None)
	p_pc.add_argument("--body-file", default=None)
	p_pc.set_defaults(func=cmd_pr_create)

	p_pcom = sub.add_parser("pr-comment", help="Comment on an existing GitHub pull request")
	p_pcom.add_argument("pr_number", type=int)
	p_pcom.add_argument("--body", default=None)
	p_pcom.add_argument("--body-file", default=None)
	p_pcom.set_defaults(func=cmd_pr_comment)

	p_pv = sub.add_parser("pr-view", help="Inspect an existing PR, changed files, and comments")
	p_pv.add_argument("pr_number", type=int)
	p_pv.set_defaults(func=cmd_pr_view)

	p_gc = sub.add_parser(
		"git-commit",
		help="Stage only explicit files and commit as the robot user without changing git config",
	)
	p_gc.add_argument("--title", required=True)
	p_gc.add_argument("--body", default=None)
	p_gc.add_argument("--body-file", default=None)
	p_gc.add_argument("--files", nargs="+", required=True)
	p_gc.set_defaults(func=cmd_git_commit)

	p_gp = sub.add_parser(
		"git-push",
		help="Push a branch over HTTPS as the robot user using ephemeral GIT_ASKPASS",
	)
	p_gp.add_argument("branch")
	p_gp.add_argument("--remote", default="origin")
	p_gp.set_defaults(func=cmd_git_push)

	return parser


def main(argv: list[str] | None = None) -> int:
	parser = build_parser()
	args = parser.parse_args(argv)
	try:
		return int(args.func(args))
	except RuntimeError as exc:
		print(f"ERROR: {exc}", file=sys.stderr)
		return 1


if __name__ == "__main__":
	sys.exit(main())
