#!/usr/bin/env python3
"""Index generated Flight declarations and extract legacy consumer references."""

import argparse
import collections
import csv
import re
from pathlib import Path

TYPE = re.compile(r"(?m)^\s*(?P<mods>(?:(?:private|extern|final|public)\s+)*)"
                  r"(?P<kind>enum\s+abstract|abstract|class|interface|typedef|enum)"
                  r"\s+(?P<name>[A-Za-z_]\w*)")
MEMBER = re.compile(r"(?m)^\s*(?P<mods>(?:(?:public|private|static|inline|extern|override|final|dynamic|macro)\s+)*)"
                    r"(?P<kind>function|var|final)\s+(?P<name>(?!class\b)[A-Za-z_]\w*)")
IMPORT = re.compile(r"(?m)^\s*import\s+(flight(?:\.[A-Za-z_]\w*)+(?:\.\*)?)"
                    r"(?:\s+as\s+(\w+))?\s*;")
CHAIN = re.compile(r"\b[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*")
STRINGS_OR_COMMENTS = re.compile(r'/\*[\s\S]*?\*/|//[^\n]*|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')
SPACES = re.compile(r"\s+")


def scrub(text):
    def blank(match):
        return "".join("\n" if char == "\n" else " " for char in match.group())
    return STRINGS_OR_COMMENTS.sub(blank, text)


def trim(text):
    return SPACES.sub(" ", text.strip())


def region_end(text, depths, start):
    for index in range(start + 1, len(text)):
        if text[index] == "}" and depths[index] == depths[start] + 1:
            return index
    return len(text)


def declaration_end(masked, start, stop_at_value=False):
    depth = angle = braces = 0
    for index in range(start, len(masked)):
        char = masked[index]
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
        elif char == "<":
            angle += 1
        elif char == ">" and angle and masked[index - 1] != "-":
            angle -= 1
        elif char == "{":
            previous = masked[start:index].rstrip()[-1:]
            if depth or angle or previous in {":", "<", ","}:
                braces += 1
            elif not braces:
                return index
        elif char == "}" and braces:
            braces -= 1
        elif not (depth or angle or braces):
            if char in "};\n" or stop_at_value and char == "=" or masked.startswith((" return ", " throw "), index):
                return index
    return len(masked)


def read_module(path, root, target, expand_legacy_typedefs):
    original = path.read_text(encoding="utf-8")
    text = scrub(original)
    module = ".".join(path.relative_to(root).with_suffix("").parts)
    line = lambda i: original.count("\n", 0, i) + 1
    location = lambda i: f"{path.relative_to(root)}:{line(i)}"
    depths = []
    depth = 0
    conditions = []
    for source_line in text.splitlines(keepends=True):
        stripped = source_line.lstrip()
        if stripped.startswith("#if "):
            conditions.append(depth)
        elif stripped.startswith(("#elseif ", "#else")) and conditions:
            depth = conditions[-1]
        elif stripped.startswith("#end") and conditions:
            conditions.pop()
        for char in source_line:
            depths.append(depth)
            depth += (char == "{") - (char == "}")
    # All type declarations are generated as top-level siblings, sometimes
    # repeated across preprocessor branches. Index them independently.
    types = []
    for match in TYPE.finditer(text):
        start = match.start("kind")
        end = declaration_end(text, start)
        kind = match["kind"]
        name = match["name"]
        identifier = module if name == module.rsplit(".", 1)[-1] else f"{module}.{name}"
        binding_kind = "abstract" if "abstract" in kind else ("enum" if kind == "enum" else "type")
        if end < len(text) and text[end] == "{":
            closing = region_end(text, depths, end)
            types.append((end, closing, identifier, kind))
        else:
            closing = None
        stop = closing + 1 if kind == "typedef" and expand_legacy_typedefs and closing is not None else end
        sig = trim(original[start:stop])
        yield identifier, binding_kind, sig, target, location(start)
    for match in MEMBER.finditer(text):
        start = match.start("kind")
        scope = next((item for item in reversed(types) if item[0] < start < item[1]), None)
        if depths[start] != (depths[scope[0]] + 1 if scope else 0):
            continue
        name = match["name"]
        kind = "function" if match["kind"] == "function" else "field"
        mods = match["mods"].split()
        if scope and kind == "field" and (scope[3].startswith("enum") or
                scope[3] == "abstract" and "static" in mods and "inline" in mods and name[0].isupper()):
            kind = "enum"
        symbol = f"{scope[2] if scope else module}.{name}"
        end = text.find("\n", start) if kind == "enum" and match["kind"] != "function" else declaration_end(text, start, kind == "field")
        sig = trim(original[start:end])
        visibility = "private " if "private" in mods else ""
        storage = "static " if "static" in mods else ""
        yield symbol, kind, visibility + storage + sig, target, location(start)
        if kind == "field" and "static" in mods and name[0].isupper() and ":{" in sig:
            for value in re.finditer(r"\bvar\s+([A-Z]\w*):([^;}]+)", sig):
                yield f"{symbol}.{value[1]}", "enum", f"{value[1]}:{value[2].strip()}", target, location(start)
    for start, end, identifier, kind in types:
        if kind == "enum":
            pattern = r"(?m)^\s*([A-Z]\w*)\s*(\([^;\n]*\))?\s*;"
        elif kind == "typedef":
            pattern = r"(?m)(?:\bvar\s+|^\s*\??)([a-zA-Z_]\w*)\s*:"
        else:
            continue
        for field in re.finditer(pattern, text[start + 1:end]):
            offset = start + 1 + field.start(1)
            if depths[offset] != depths[start] + 1:
                continue
            stop = start + 1 + field.end() if kind == "enum" else declaration_end(text, offset)
            signature = trim(original[offset:stop])
            yield f"{identifier}.{field[1]}", "enum" if kind == "enum" else "field", signature, target, location(offset)


def catalog(root, layout):
    sources = [root / "generated", root / "src"] if layout == "legacy" else [root / "generated/externs", root / "lib"]
    rows = set()
    for source in sources:
        if not (source / "flight").is_dir():
            continue
        for path in sorted((source / "flight").rglob("*.hx")):
            parts = path.relative_to(source).parts
            tag = parts[1] if layout == "v06" and parts[1] in {"_hl", "_cpp", "_js"} else "public"
            rows.update(read_module(path, source, tag, layout == "legacy"))
    return sorted(rows)


def write(path, headers, rows):
    with path.open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file, delimiter="\t", lineterminator="\n")
        writer.writerow(headers)
        writer.writerows(rows)


def references(adapter, legacy, current):
    by_symbol = collections.defaultdict(list)
    for item in legacy:
        by_symbol[item[0]].append(item)
    generated_free_functions = {
        row[0] for row in current
        if row[1] == "function" and row[3] == "public" and row[0].count(".") == 2
    }
    paths = sorted(path for src in ("src/openfl", "test/harness") for path in (adapter / src).rglob("*.hx"))
    for path in paths:
        original = path.read_text(encoding="utf-8")
        text = scrub(original)
        imports = collections.defaultdict(set)
        wildcards = []
        opened_modules = []
        import_ranges = []
        for match in IMPORT.finditer(text):
            name, alias = match.groups()
            import_ranges.append(match.span())
            if name.endswith(".*"):
                wildcards.append(name[:-2])
            else:
                imports[alias or name.rsplit(".", 1)[-1]].add(name)
                if alias is None and name.count(".") == 1:
                    opened_modules.append(name)
        declarations = {match["name"] for match in MEMBER.finditer(text)}
        bindings = collections.defaultdict(list)
        annotation_offsets = set()
        for match in re.finditer(r"(?:\b(?:var|final)\s+|[,(]\s*)"
                                 r"([A-Za-z_]\w*)\s*:\s*(\w+(?:\.\w+)*)", text):
            variable, type_name = match.groups()
            bindings[variable].append((match.start(), imports.get(type_name, {type_name})))
            annotation_offsets.add(match.start(2))
        for match in re.finditer(r"\b(?:var|final)\s+(\w+)\s*=\s*new\s+(\w+(?:\.\w+)*)", text):
            variable, type_name = match.groups()
            bindings[variable].append((match.start(), imports.get(type_name, {type_name})))
        for locations in bindings.values():
            locations.sort()
        for match in CHAIN.finditer(text):
            if any(start <= match.start() < end for start, end in import_ranges):
                continue
            chain = match.group()
            pieces = chain.split(".")
            candidates = set()
            if pieces[0] == "flight":
                candidates.add(chain)
            if pieces[0] in imports:
                suffix = "." + ".".join(pieces[1:]) if len(pieces) > 1 else ""
                candidates.update(imported + suffix for imported in imports[pieces[0]])
            if len(pieces) > 1 and pieces[0] in bindings:
                for offset, names in reversed(bindings[pieces[0]]):
                    if offset <= match.start():
                        candidates.update(name + "." + ".".join(pieces[1:]) for name in names if name.startswith("flight."))
                        break
            elif pieces[0] not in declarations and match.start() and text[match.start() - 1] != ".":
                candidates.update(f"{wildcard}.{chain}" for wildcard in wildcards
                                  if f"{wildcard}.{pieces[0]}" in by_symbol)
                candidates.update(f"{module}.{chain}" for module in opened_modules
                                  if f"{module}.{pieces[0]}" in generated_free_functions)
            for candidate in candidates:
                if match.start() in annotation_offsets and candidate in by_symbol:
                    if all(row[1] not in {"type", "abstract", "enum"} for row in by_symbol[candidate]):
                        continue
                # Also count referenced types in declarations and enum chains.
                while "." in candidate:
                    if candidate in by_symbol and candidate not in wildcards:
                        file = path.relative_to(adapter).as_posix()
                        line = original.count("\n", 0, match.start()) + 1
                        yield candidate, file, line, chain
                        constructor = f"{candidate}.new"
                        if constructor in by_symbol and re.search(r"\bnew\s*$", text[max(0, match.start() - 24):match.start()]):
                            yield constructor, file, line, chain
                        break
                    candidate = candidate.rsplit(".", 1)[0]
        # The import identifies the structural type or static member even when
        # a macro or a string-based reference supplies the only use.
        for match in IMPORT.finditer(text):
            name = match[1]
            if name in by_symbol and (not any(key.startswith(name + ".") for key in by_symbol)
                                      or name.startswith(("flight.types.", "flight._internal."))):
                yield name, path.relative_to(adapter).as_posix(), original.count("\n", 0, match.start(1)) + 1, "import"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--legacy", required=True, type=Path)
    parser.add_argument("--current", required=True, type=Path)
    parser.add_argument("--adapter", type=Path, default=Path.cwd())
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--typed", action="append", type=Path, default=[])
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    legacy = catalog(args.legacy, "legacy")
    current = catalog(args.current, "v06")
    usage = set(references(args.adapter, legacy, current))
    catalog_names = {row[0] for row in legacy}
    unresolved = set()
    for filename in args.typed:
        for line in filename.read_text().splitlines():
            if not line:
                continue
            symbol, file, number = line.split("\t")
            symbol = re.sub(r"^flight\.types\._(\w+)\.Flight\w+\.", r"flight.types.\1.", symbol)
            symbol = re.sub(r"^flight\._internal\.__(\w+)\._\1_Impl_\._new$", r"flight._internal._\1.new", symbol)
            target = usage if symbol in catalog_names else unresolved
            target.add((symbol, file, int(number), "typed"))
    headers = ("symbol", "kind", "signature", "target", "source")
    write(args.out / "legacy-exports.tsv", headers, legacy)
    write(args.out / "v06-exports.tsv", headers, current)
    write(args.out / "legacy-uses.tsv", ("symbol", "file", "line", "token"), sorted(usage))
    write(args.out / "unresolved-uses.tsv", ("symbol", "file", "line", "token"), sorted(unresolved))
    print(f"{len(legacy)} legacy declarations, {len(current)} v0.6 declarations, "
          f"{len({row[0] for row in usage})} legacy symbols, {len(usage)} observations, "
          f"{len(unresolved)} typed observations without a source declaration")


if __name__ == "__main__":
    main()
