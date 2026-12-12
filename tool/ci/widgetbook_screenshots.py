#!/usr/bin/env python3
"""Screenshots of the Widgetbook use cases a pull request adds or changes.

Run by .github/workflows/widgetbook-screenshots.yml, never as a required check.

  paths  Lists the Widgetbook paths to capture: the use cases of changed files
         under lib/widgetbook/use_cases that have an explicit `path:` (the
         repo convention, see .claude/rules/widgetbook-screens.md), or the
         paths passed with --explicit. Use cases without `path:` get a
         generated path this script cannot know, so they are reported as
         skipped.
  shoot  Opens each path of a built Widgetbook web app in headless Chromium
         and saves a PNG per path.

Screenshots are never committed: the workflow uploads them as a build
artifact and links the run from a PR comment.
"""

from __future__ import annotations

import argparse
import functools
import http.server
import json
import re
import subprocess
import sys
import threading
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import quote

USE_CASE_DIR = "lib/widgetbook/use_cases"
_ANNOTATION = re.compile(r"@widgetbook\.UseCase\(")
_PATH = re.compile(r"""\bpath:\s*(['"])((?:\\.|(?!\1).)*)\1""")
_NAME = re.compile(r"""\bname:\s*(['"])((?:\\.|(?!\1).)*)\1""")
_HUNK = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")


@dataclass(frozen=True)
class UseCase:
    """One @widgetbook.UseCase and the lines it spans in its file."""

    file: str
    name: str | None
    path: str | None
    start: int
    end: int

    @property
    def widgetbook_path(self) -> str | None:
        """The path Widgetbook shows, or None when it is generated or the
        annotation could not be read."""
        if self.path is None or self.name is None:
            return None
        return f"{self.path.rstrip('/')}/{self.name}"

    @property
    def label(self) -> str:
        """How a skipped use case is named in the report."""
        return f"{self.file}: {self.name or f'line {self.start}'}"


def _unescape(value: str) -> str:
    """A Dart string literal's value: backslash escapes of one character."""
    return re.sub(r"\\(.)", r"\1", value)


def _annotation_arguments(source: str, open_paren: int) -> str | None:
    """The text between the parentheses that open at `open_paren`. Parentheses
    inside a quoted string do not count. None when they never close."""
    depth = 0
    quote: str | None = None
    index = open_paren
    while index < len(source):
        char = source[index]
        if quote is not None:
            if char == "\\":
                index += 1
            elif char == quote:
                quote = None
        elif char in "'\"":
            quote = char
        elif char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth == 0:
                return source[open_paren + 1 : index]
        index += 1
    return None


def _declaration_end(lines: list[str], annotation_end: int) -> int | None:
    """Last line (1-based) of the function under an annotation, or None.

    The first unindented line after the annotation starts the declaration. A
    block body ends at the next line that is just `}`; an arrow body ends at
    the first line that ends with `;`."""
    start = annotation_end  # 0-based index of the line after the annotation
    while start < len(lines) and not lines[start].strip():
        start += 1
    if start >= len(lines):
        return None
    head = lines[start]
    arrow = head.find("=>")
    brace = head.find("{")
    if arrow != -1 and (brace == -1 or arrow < brace):
        for index in range(start, len(lines)):
            if lines[index].rstrip().endswith(";"):
                return index + 1
        return None
    for index in range(start, len(lines)):
        if lines[index].rstrip() == "}":
            return index + 1
    return None


def find_use_cases(source: str, file: str = "") -> list[UseCase]:
    """Finds the use cases in a Dart file. A use case spans from its
    annotation to the end of the function below it, so a helper written after
    the last use case does not count as touching it."""
    lines = source.split("\n")
    found: list[UseCase] = []
    for match in _ANNOTATION.finditer(source):
        arguments = _annotation_arguments(source, match.end() - 1)
        start = source.count("\n", 0, match.start()) + 1
        if arguments is None:
            found.append(UseCase(file, None, None, start, start))
            continue
        close = source.count("\n", 0, match.end() + len(arguments)) + 1
        name = _NAME.search(arguments)
        path = _PATH.search(arguments)
        end = _declaration_end(lines, close) or close
        found.append(
            UseCase(
                file=file,
                name=_unescape(name.group(2)) if name else None,
                path=_unescape(path.group(2)) if path else None,
                start=start,
                end=end,
            )
        )
    return found


def added_lines(diff_text: str) -> set[int]:
    """Line numbers, in the new file, that a `git diff -U0` adds or changes."""
    lines: set[int] = set()
    for line in diff_text.splitlines():
        hunk = _HUNK.match(line)
        if hunk is None:
            continue
        first = int(hunk.group(1))
        count = int(hunk.group(2)) if hunk.group(2) is not None else 1
        lines.update(range(first, first + count))
    return lines


def touched(use_cases: list[UseCase], lines: set[int]) -> list[UseCase]:
    """The use cases that contain at least one added or changed line."""
    return [
        use_case
        for use_case in use_cases
        if any(use_case.start <= n <= use_case.end for n in lines)
    ]


def _git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], check=True, capture_output=True, text=True
    ).stdout


def changed_use_cases(base: str) -> list[UseCase]:
    names = _git(
        "diff", "--name-only", "--diff-filter=AMR", f"{base}...HEAD",
        "--", USE_CASE_DIR,
    ).split()
    result: list[UseCase] = []
    for name in names:
        if not name.endswith(".dart"):
            continue
        source = Path(name).read_text(encoding="utf-8")
        diff = _git("diff", "-U0", f"{base}...HEAD", "--", name)
        result.extend(touched(find_use_cases(source, name), added_lines(diff)))
    return result


def slug(path: str) -> str:
    return re.sub(r"[^A-Za-z0-9]+", "-", path).strip("-").lower() or "shot"


def cmd_paths(args: argparse.Namespace) -> int:
    explicit = [p.strip() for p in (args.explicit or "").splitlines() if p.strip()]
    skipped: list[str] = []
    if explicit:
        paths = explicit
    else:
        paths = []
        for use_case in changed_use_cases(args.base):
            if use_case.widgetbook_path is None:
                skipped.append(use_case.label)
            elif use_case.widgetbook_path not in paths:
                paths.append(use_case.widgetbook_path)
    over = paths[args.max:]
    paths = paths[: args.max]
    Path(args.out).write_text(
        json.dumps({"paths": paths, "skipped": skipped, "over_limit": over},
                   indent=2),
        encoding="utf-8",
    )
    print(f"{len(paths)} path(s), {len(skipped)} skipped, {len(over)} over limit")
    return 0


def _serve(directory: str, port: int) -> http.server.ThreadingHTTPServer:
    handler = functools.partial(
        http.server.SimpleHTTPRequestHandler, directory=directory
    )
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def cmd_shoot(args: argparse.Namespace) -> int:
    from playwright.sync_api import sync_playwright  # imported lazily

    data = json.loads(Path(args.paths).read_text(encoding="utf-8"))
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    server = _serve(args.dir, args.port)
    failed: list[str] = []
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(
                args=["--use-gl=angle", "--use-angle=swiftshader",
                      "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"]
            )
            page = browser.new_page(
                viewport={"width": args.width, "height": args.height}
            )
            for path in data["paths"]:
                url = f"http://127.0.0.1:{args.port}/?path={quote(path, safe='')}"
                try:
                    page.goto(url, wait_until="load", timeout=60_000)
                    page.wait_for_selector("flt-glass-pane", state="attached", timeout=60_000)
                    page.wait_for_timeout(args.settle_ms)
                    page.screenshot(path=str(out / f"{slug(path)}.png"))
                    print(f"ok  {path}")
                except Exception as error:  # keep going: one bad path is not fatal
                    failed.append(path)
                    print(f"ERR {path}: {error}", file=sys.stderr)
            browser.close()
    finally:
        server.shutdown()
    data["failed"] = failed
    Path(args.paths).write_text(json.dumps(data, indent=2), encoding="utf-8")
    return 1 if data["paths"] and len(failed) == len(data["paths"]) else 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    paths = sub.add_parser("paths")
    paths.add_argument("--base", required=True, help="git ref of the PR base")
    paths.add_argument("--explicit", default="", help="paths, one per line")
    paths.add_argument("--max", type=int, default=12)
    paths.add_argument("--out", default="widgetbook-paths.json")
    paths.set_defaults(func=cmd_paths)

    shoot = sub.add_parser("shoot")
    shoot.add_argument("--dir", default="build/widgetbook")
    shoot.add_argument("--paths", default="widgetbook-paths.json")
    shoot.add_argument("--out", default="widgetbook-shots")
    shoot.add_argument("--port", type=int, default=8123)
    shoot.add_argument("--width", type=int, default=1280)
    shoot.add_argument("--height", type=int, default=900)
    shoot.add_argument("--settle-ms", type=int, default=4000)
    shoot.set_defaults(func=cmd_shoot)

    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
