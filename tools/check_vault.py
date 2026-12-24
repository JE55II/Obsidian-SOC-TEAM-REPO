#!/usr/bin/env python3
"""Self-check of the shared SOC starter vault. Standard library only.

    python check_vault.py [vault folder] [--structure-only]

Without --structure-only it also checks the fake tickets against the results
listed in "Start here" (known matches, overdue, duplicate number).
"""
import re
import sys
from datetime import datetime, timedelta
from pathlib import Path

TEMPLATE = "Obsidian-Templates/templates/- Shared SOC ticket.md"
VERDICTS = {"TBD", "True positive", "False positive"}
FORBIDDEN = ("dataviewjs", "<%", "<script")
BASE_KEYS = {"filters", "formulas", "properties", "summaries", "views"}
# Same example values as the "due:" line of Bases/SOC Tickets shared.base.
DUE_HOURS = {"critical": 1, "high": 4, "medium": 8}
DUE_HOURS_OTHER = 24

# Expected results for the fake data, as listed in "Start here".
REFERENCE_TIME = datetime(2026, 12, 24, 12, 0, 0)
EXPECTED_PAIRS = {
    frozenset({"INC-9003", "INC-9001"}),
    frozenset({"INC-9004", "INC-9002"}),
    frozenset({"INC-9004", "Known INC-9010"}),
    frozenset({"INC-9007", "INC-9002"}),
    frozenset({"12/INC-9008", "11/INC-9008"}),
}
EXPECTED_OVERDUE = {"INC-9003", "INC-9004", "INC-9006", "12/INC-9008"}
EXPECTED_DUPLICATES = {"INC-9008"}

errors = []


def check(ok, message):
    if not ok:
        errors.append(message)


def scalar(text):
    text = text.strip()
    if len(text) >= 2 and text[0] == text[-1] and text[0] in "\"'":
        return text[1:-1]
    return text


def front_matter(path, text):
    """Parse the simple front matter this vault allows: `key: scalar` on one
    line, `key: []`, or `key:` followed by `  - item` lines. Anything else is
    an error, because only this form merges safely between two analysts."""
    lines = text.split("\n")
    if not lines or lines[0].strip() != "---":
        return None
    props, key = {}, None
    for line in lines[1:]:
        if line.strip() == "---":
            return props
        item = re.match(r"^\s+-\s+(.*)$", line)
        if item and key is not None and isinstance(props[key], list):
            props[key].append(scalar(item.group(1)))
            continue
        pair = re.match(r"^([^\s:#][^:]*):\s*(.*)$", line)
        if not pair:
            check(False, f"{path}: front matter line not in the simple form: {line!r}")
            continue
        key, value = pair.group(1), pair.group(2).strip()
        check(key not in props, f"{path}: property {key!r} appears twice")
        props[key] = [] if value in ("", "[]") else scalar(value)
    check(False, f"{path}: front matter is not closed")
    return props


def normalise(indicator):
    return str(indicator).lower().replace("[.]", ".").replace("hxxp", "http").replace(" ", "")


def check_base(path, text):
    """Returns the view names. Full YAML parse when PyYAML is installed,
    otherwise a careful line check."""
    defined = set(re.findall(r"^  (\w+): ", text.split("\nformulas:\n", 1)[1].split("\nproperties:")[0], re.M)) \
        if "\nformulas:\n" in text else set()
    for used in set(re.findall(r"formula\.(\w+)", text)):
        check(used in defined, f"{path}: formula.{used} is used but not defined")
    try:
        import yaml
    except ImportError:
        check("\t" not in text, f"{path}: contains a tab")
        for number, line in enumerate(text.split("\n"), 1):
            if line.lstrip().startswith("#"):
                continue
            check(line.count("'") % 2 == 0, f"{path}:{number}: odd number of single quotes")
            if line and not line[0].isspace():
                check(line.split(":")[0] in BASE_KEYS, f"{path}:{number}: unknown top-level key")
        return set(m.strip().strip("\"'") for m in re.findall(r"^\s+name: (.+)$", text, re.M))
    try:
        data = yaml.safe_load(text)
    except yaml.YAMLError as problem:
        check(False, f"{path}: not valid YAML: {problem}")
        return set()
    check(isinstance(data, dict) and set(data) <= BASE_KEYS, f"{path}: unexpected top-level keys")
    views = data.get("views", []) if isinstance(data, dict) else []
    for view in views:
        check(view.get("type") in {"table", "cards", "list", "map", "kanban"}, f"{path}: bad view type")
        for sort in view.get("sort", []):
            check(sort.get("direction") in {"ASC", "DESC"}, f"{path}: sort direction must be ASC or DESC")
    return {view.get("name") for view in views}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    structure_only = "--structure-only" in sys.argv
    vault = Path(args[0]) if args else Path(__file__).resolve().parent.parent / "starter-vault"
    if not (vault / TEMPLATE).is_file():
        sys.exit(f"Not a starter vault (no {TEMPLATE}): {vault}")

    notes, views, texts = {}, {}, {}
    for path in sorted(vault.rglob("*")):
        rel = path.relative_to(vault)
        check(len(rel.parts) - 1 <= 6, f"{rel}: more than 6 folder levels")
        check(len(rel.as_posix()) <= 512, f"{rel}: path longer than 512 characters")
        if not path.is_file() or path.suffix not in {".md", ".base", ".json"}:
            continue
        text = path.read_text(encoding="utf-8")
        texts[rel] = text
        for bad in FORBIDDEN:
            check(bad not in text.lower(), f"{rel}: contains {bad!r}")
        if path.suffix == ".base":
            views[path.name] = check_base(rel, text)
        elif path.suffix == ".md":
            props = front_matter(rel, text)
            if props is not None:
                notes[rel] = props
    check((vault / ".obsidian" / "community-plugins.json").exists() is False
          and not (vault / ".obsidian" / "plugins").exists(), ".obsidian: community plugins present")

    # Every embedded base view exists.
    for rel, text in texts.items():
        for base, view in re.findall(r"!\[\[([^\]#|]+\.base)#([^\]|]+)\]\]", text):
            check(view in views.get(base, ()), f"{rel}: embeds missing view {base}#{view}")

    template_keys = list(notes[Path(TEMPLATE)])
    in_templates = lambda rel: rel.parts[0] == "Obsidian-Templates"
    tickets = {rel: p for rel, p in notes.items() if p.get("type") == "ticket" and not in_templates(rel)}
    known = {rel: p for rel, p in notes.items() if p.get("type") == "known positive" and not in_templates(rel)}

    for rel, props in tickets.items():
        check(list(props) == template_keys, f"{rel}: properties differ from the ticket template: {list(props)}")
        check(rel.stem == props.get("ticket"), f"{rel}: file name and ticket property differ")
        check(re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d", str(props.get("date"))) is not None, f"{rel}: bad date")
    for rel, props in {**tickets, **known}.items():
        check(props.get("verdict") in VERDICTS, f"{rel}: verdict {props.get('verdict')!r} is not allowed")

    # Short names: the file name, or "month/file name" when the name is used twice.
    stems = [rel.stem for rel in tickets]
    name = lambda rel: rel.stem if stems.count(rel.stem) <= 1 else f"{rel.parent.name}/{rel.stem}"

    # Duplicate ticket numbers.
    numbers = [p.get("ticket") for p in tickets.values()]
    duplicates = {n for n in numbers if numbers.count(n) > 1}

    # Known-match rule, as in Bases/Known matches.base.
    def matches(a, b):
        title = bool(a.get("Alert name")) and str(a.get("Alert name")).lower().strip() == str(b.get("Alert name")).lower().strip()
        shared = {normalise(i) for i in a.get("indicators") or []} & {normalise(i) for i in b.get("indicators") or []}
        return title or bool(shared)

    pairs = set()
    everything = list(tickets.items()) + list(known.items())
    for rel_a, a in tickets.items():
        for rel_b, b in everything:
            if rel_a == rel_b or (b.get("type") == "known positive" and b.get("ticket") == a.get("ticket")):
                continue
            if matches(a, b):
                pairs.add(frozenset({name(rel_a), name(rel_b)}))

    # Due-time rule, as in Bases/SOC Tickets shared.base.
    def overdue_at(moment):
        late = set()
        for rel, p in tickets.items():
            try:
                opened = datetime.fromisoformat(str(p.get("date")))
            except ValueError:
                continue
            due = opened + timedelta(hours=DUE_HOURS.get(p.get("severity"), DUE_HOURS_OTHER))
            if p.get("status") != "closed" and due < moment:
                late.add(name(rel))
        return late

    if structure_only:
        check(not duplicates, f"ticket numbers used more than once: {sorted(duplicates)}")
    else:
        show = lambda ps: sorted(" + ".join(sorted(p)) for p in ps)
        check(pairs == EXPECTED_PAIRS, f"known matches differ. Missing: {show(EXPECTED_PAIRS - pairs)}. Extra: {show(pairs - EXPECTED_PAIRS)}")
        late = overdue_at(REFERENCE_TIME)
        check(late == EXPECTED_OVERDUE, f"overdue at {REFERENCE_TIME} differs: {sorted(late)}")
        check(duplicates == EXPECTED_DUPLICATES, f"duplicate numbers differ: {sorted(duplicates)}")

    print(f"Vault: {vault}")
    print(f"Files read: {len(texts)}  notes with properties: {len(notes)}  tickets: {len(tickets)}  "
          f"known positives: {len(known)}  bases: {len(views)}")
    print(f"Known-match pairs: {len(pairs)}  overdue now: {len(overdue_at(datetime.now()))}  "
          f"duplicate numbers: {sorted(duplicates)}")
    for message in errors:
        print("FAIL", message)
    print("RESULT:", "FAILED, %d problem(s)" % len(errors) if errors else "all checks passed")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
