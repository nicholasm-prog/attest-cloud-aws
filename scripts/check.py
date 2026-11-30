"""Run every offline check: the same set CI's "Static checks and tests" job runs.

    uv run python scripts/check.py

Needs Terraform on PATH, or its path in the TERRAFORM environment variable.
No AWS account or credentials are used. Exits non-zero if any check fails,
after running all of them.
"""

import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MODULES = sorted(p for p in (ROOT / "modules").iterdir() if p.is_dir())
CONFIGS = [*MODULES, ROOT / "envs" / "dev", ROOT / "bootstrap", ROOT / "compliance" / "drift-scenarios"]


def find_terraform() -> str:
    terraform = os.environ.get("TERRAFORM") or shutil.which("terraform")
    if not terraform:
        sys.exit("Terraform not found: put it on PATH or set TERRAFORM to its path.")
    return terraform


def run(name: str, args: list[str], cwd: Path = ROOT, quiet: bool = False) -> bool:
    print(f"\n== {name}", flush=True)
    started = time.monotonic()
    result = subprocess.run(args, cwd=cwd, capture_output=quiet, text=True)
    ok = result.returncode == 0
    if quiet and not ok:
        print(result.stdout, result.stderr, sep="\n")
    print(f"-- {'ok' if ok else 'FAILED'} ({time.monotonic() - started:.0f}s)", flush=True)
    return ok


def main() -> int:
    tf = find_terraform()
    results: list[tuple[str, bool]] = []

    def check(name: str, args: list[str], **kwargs) -> bool:
        ok = run(name, args, **kwargs)
        results.append((name, ok))
        return ok

    check("terraform fmt", [tf, "fmt", "-check", "-recursive", "-diff"])

    for config in CONFIGS:
        rel = config.relative_to(ROOT).as_posix()
        if not check(f"terraform init {rel}", [tf, f"-chdir={config}", "init", "-backend=false", "-input=false"], quiet=True):
            continue
        check(f"terraform validate {rel}", [tf, f"-chdir={config}", "validate", "-no-color"])
        if (config / "tests").is_dir():
            check(f"terraform test {rel}", [tf, f"-chdir={config}", "test", "-no-color"])

    check("pytest", [sys.executable, "-m", "pytest", "-q"])

    checkov = shutil.which("checkov")
    if checkov:
        check("checkov", [checkov, "--config-file", ".checkov.yaml"])
    else:
        results.append(("checkov (not installed: run through `uv run`)", False))

    failed = [name for name, ok in results if not ok]
    print("\n== Summary")
    for name, ok in results:
        print(f"  {'ok    ' if ok else 'FAILED'}  {name}")
    print(f"\n{len(results) - len(failed)} passed, {len(failed)} failed.")
    print("Secret scanning (gitleaks) runs in CI on every pull request and push.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
