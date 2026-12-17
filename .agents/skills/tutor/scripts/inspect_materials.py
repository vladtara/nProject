"""Audit course sources, or print one lesson with line and page references."""

import argparse
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

SKILL = Path(__file__).resolve().parents[1]
COURSE = SKILL.parents[2] / "docs/course-resources"
TEXT_ONLY = {"2.5", "3.5", "4.6", "5.5", "6.5", "7.4"}
EXTRAS = {
    2: ["workshop-1.txt", "workshop-2.txt", "AI_Enablement-prom-1.pdf"],
    3: ["workshop-1.txt"],
    4: ["workshop-1.txt"],
}


def read_pages(path):
    if path.suffix == ".txt":
        return [path.read_text(encoding="utf-8-sig")]
    with path.open("rb") as stream:
        if stream.read(5) != b"%PDF-":
            raise ValueError("invalid PDF header")
    try:
        result = subprocess.run(
            ["pdftotext", "-enc", "UTF-8", str(path), "-"],
            capture_output=True, check=True, encoding="utf-8", timeout=30,
        )
    except FileNotFoundError as exc:
        raise ValueError("install pdftotext (Poppler) to read PDFs") from exc
    return result.stdout.removesuffix("\f").split("\f")


def outline_warnings(text):
    previous = -1
    for line, value in enumerate(text.splitlines(), 1):
        match = re.match(r"^(\d+):(\d\d)\s+", value)
        if match:
            seconds = int(match[1]) * 60 + int(match[2])
            if seconds < previous:
                yield f"outline times out of order at L{line}"
            previous = seconds
    if not re.search(r"^\d+:\d\d\d+ (?:minute|second)", text, re.M):
        yield "no timed transcript detected"


def lesson_files(lesson):
    _, number = lesson.split(".")
    yield f"{number}.txt"
    if lesson == "1.7":
        yield "conspect-7.1"
        yield "conspect-7.2"
    elif lesson not in TEXT_ONLY:
        yield f"conspect-{number}.pdf"


def inspect(root, selected=None):
    if not root.is_dir():
        sys.exit(f"Course directory missing: {root}")
    counts = Counter()
    errors = []
    lessons = []
    expected = set()
    for week in range(1, 11):
        guide = SKILL / f"references/weeks/week-{week:02}.md"
        ids = re.findall(r"^\| (\d+\.\d+) \|", guide.read_text(encoding="utf-8"), re.M)
        if not ids or ids != [f"{week}.{i}" for i in range(1, len(ids) + 1)]:
            sys.exit(f"Invalid lesson order in {guide}")
        lessons.extend(ids)
        folder = root / f"week{week}"
        paths = [] if selected else ["info.txt", *EXTRAS.get(week, [])]
        for lesson in ids:
            if selected and lesson != selected:
                continue
            paths.extend(lesson_files(lesson))
            if lesson in TEXT_ONLY:
                print(f"{lesson}: no paired PDF in the course index")
        for name in paths:
            path = folder / name
            expected.add(path)
            label = path.relative_to(root)
            try:
                pages = read_pages(path)
                if not any(page.strip() for page in pages):
                    raise ValueError("no extractable text")
            except (OSError, ValueError, subprocess.SubprocessError) as exc:
                errors.append(f"{label}: {exc}")
                continue
            if name.endswith(".txt"):
                lines = pages[0].splitlines()
                counts["text"] += 1
                print(f"{label} ({len(lines)} lines)")
                if path.stem.isdigit():
                    for warning in outline_warnings(pages[0]):
                        print(f"  Warning: {warning}")
                if selected:
                    for n, line in enumerate(lines, 1):
                        print(f"L{n} {line}")
            else:
                counts["pdf"] += 1
                print(f"{label} ({len(pages)} pages)")
                for n, page in enumerate(pages, 1):
                    if not page.strip():
                        print(f"  Warning: inspect page {n} visually")
                    if selected:
                        print(f"--- {label} p. {n} ---\n{page}")
    if selected:
        if selected not in lessons:
            sys.exit(f"Unknown lesson {selected}. See references/curriculum.md")
    else:
        for path in sorted(root.rglob("*")):
            if path.is_file() and path.name != ".DS_Store" and path not in expected:
                errors.append(f"Unmapped source: {path.relative_to(root)}")
        print(f"{len(lessons)} lessons, {counts['text']} text files, {counts['pdf']} PDFs")
    if errors:
        sys.exit("\n".join(errors))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lesson", help="print sources for a lesson, e.g. 4.2")
    parser.add_argument("--root", type=Path, default=COURSE, help="course directory")
    args = parser.parse_args()
    inspect(args.root, args.lesson)
