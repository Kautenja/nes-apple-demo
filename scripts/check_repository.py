"""Check repository documentation and Apple metadata without running Xcode."""

import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
LINK = re.compile(r"\]\(([^)\s]+)\)")


def check_markdown(path):
    text = path.read_text(encoding="utf-8")
    if not text.endswith("\n"):
        yield "missing final newline"
    in_code = False
    for number, line in enumerate(text.splitlines(), 1):
        if line.rstrip() != line:
            yield f"line {number}: trailing whitespace"
        if line.lstrip().startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        for target in LINK.findall(line):
            url = urlsplit(target)
            if url.scheme or url.netloc or not url.path:
                continue
            destination = (path.parent / unquote(url.path)).resolve()
            if not destination.is_relative_to(ROOT) or not destination.exists():
                yield f"line {number}: invalid local link {target}"
    if in_code:
        yield "unclosed code fence"


def main():
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=ROOT,
    )
    errors = []
    for name in files.decode().split("\0"):
        path = ROOT / name
        if not path.is_file():
            continue
        try:
            if path.suffix == ".md":
                errors.extend(f"{name}: {error}" for error in check_markdown(path))
            elif path.name == "Contents.json":
                json.loads(path.read_bytes())
            elif path.suffix == ".plist":
                plistlib.loads(path.read_bytes())
        except (OSError, ValueError, plistlib.InvalidFileException) as error:
            errors.append(f"{name}: {error}")
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print("Repository checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
