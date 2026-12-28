#!/usr/bin/env python3
"""Look up classes in the public GIANTS FS25 script documentation (GDN)."""
from __future__ import annotations

import argparse
import html
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

BASE = "https://gdn.giants-software.com/documentation_scripting_fs25.php?version=script"
CACHE = Path(tempfile.gettempdir()) / "fs25-gdn-cache"
LINK = re.compile(r'href="([^"]*class=[^"]*)"[^>]*>\s*([^<]+)')


def fetch(category: str, cls: str) -> str:
    path = CACHE / f"{category}_{cls}.html"
    if not path.is_file():
        url = f"{BASE}&category={category}&class={cls}"
        # curl honours the proxy and CA settings of the environment.
        result = subprocess.run(["curl", "-fsS", "-m", "40", url], capture_output=True, check=True)
        path.write_bytes(result.stdout)
    return path.read_text(encoding="utf-8", errors="replace")


def links(page: str):
    for href, name in LINK.findall(page):
        match = re.search(r"version=script&category=(\d+)&class=(\d+)", html.unescape(href))
        if match:
            yield html.unescape(name).strip(), match[1], match[2]


def load_index() -> dict[str, tuple[str, str]]:
    # Each page only lists the classes of its own category, so open one per category.
    first: dict[str, str] = {}
    for _, category, cls in links(fetch("78", "800")):
        first.setdefault(category, cls)
    with ThreadPoolExecutor(8) as pool:
        pages = list(pool.map(lambda item: fetch(*item), first.items()))
    return {
        name: (category, cls)
        for own, page in zip(first, pages)
        for name, category, cls in links(page)
        if category == own
    }


def to_text(page: str) -> list[str]:
    page = re.sub(r"<br\s*/?>|</(?:tr|p|h\d|div|li)>", "\n", page)
    text = html.unescape(re.sub(r"<[^>]+>", "", page)).replace("\xa0", " ")
    return [line for line in text.split("\n") if line.strip()]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("name", help="class name, or search text with --list")
    parser.add_argument("pattern", nargs="?", help="regex; prints matching lines with context")
    parser.add_argument("--list", action="store_true", help="list class names containing NAME")
    parser.add_argument("-C", "--context", type=int, default=25, help="lines after each match")
    args = parser.parse_args()

    CACHE.mkdir(exist_ok=True)
    try:
        index = load_index()
        if args.list:
            print("\n".join(sorted(n for n in index if args.name.lower() in n.lower())))
            return 0
        if args.name not in index:
            print(f"Class {args.name!r} not found; try --list.", file=sys.stderr)
            return 1
        lines = to_text(fetch(*index[args.name]))
    except subprocess.CalledProcessError as exc:
        print(f"GDN request failed: {exc.stderr.decode(errors='replace')}", file=sys.stderr)
        return 1

    if args.pattern is None:
        print("\n".join(lines))
        return 0
    shown = -1
    for number, line in enumerate(lines):
        # Only code and description lines; the bare names are the page's menu.
        if number > shown and re.search(args.pattern, line) and re.search(r"[ (]", line):
            shown = number + args.context
            print("\n".join(lines[number:shown + 1]) + "\n---")
    return 0 if shown >= 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
