#!/usr/bin/env python3
"""Join audited legacy uses, declarations and semantic resolutions."""

import argparse
import collections
import csv
import re
from pathlib import Path

STATUSES = (
    "SAME", "MOVED", "RENAMED", "RESHAPED", "SPLIT/MERGED", "PARTIAL", "MISSING", "ADAPTER-LOCAL",
    "BOUND-NEEDS-HOST",
)
WITHOUT_REPLACEMENT = {"MISSING", "ADAPTER-LOCAL"}
TARGETS = {"_hl", "_cpp", "_js"}
MISSING_CONTEXT = {
    "Materials": "The generated ColorScaleBias fields do not expose this legacy math operation.",
    "Sdk": "The generated surface does not expose this SDK renderer or host operation.",
    "_RenderGl": "No generated GL renderer or frame-state equivalent.",
    "_Scene2DGl": "No generated Scene2D GL cache target lifecycle equivalent.",
    "Texture": "The generated Texture, Texture2D, CubeTexture and TextureSource members do not expose this operation.",
}

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("inventory", type=Path)
parser.add_argument("--out", type=Path)
args = parser.parse_args()
root = args.inventory
csv.field_size_limit(4 * 1024 * 1024)

def read(name):
    with (root / name).open(newline="", encoding="utf-8") as file:
        return list(csv.DictReader(file, delimiter="\t"))


def write(name, rows, headers):
    with (root / name).open("w", newline="", encoding="utf-8") as file:
        out = csv.writer(file, delimiter="\t", lineterminator="\n")
        out.writerow(headers)
        out.writerows(rows)


legacy = collections.defaultdict(list)
for row in read('legacy-exports.tsv'):
    legacy[row['symbol']].append(row)
raw = collections.defaultdict(list)
for row in read('v06-exports.tsv'):
    raw[row['symbol']].append(row)
raw_members = collections.defaultdict(list)
for symbol in raw:
    raw_members[symbol.rsplit(".", 1)[-1].casefold()].append(symbol)
current = collections.defaultdict(list)
for symbol, records in raw.items():
    parts = symbol.split(".")
    if parts[1] in TARGETS:
        if len(parts) < 4 or parts[2] == "_fn":
            continue
        root_type = ".".join((parts[0], parts[2]))
        if root_type in raw:
            public_symbol = ".".join([parts[0], *parts[2:]])
            current[public_symbol].extend(records)
    else:
        current[symbol].extend(records)
uses = collections.defaultdict(lambda: collections.defaultdict(set))
for row in read('legacy-uses.tsv'):
    uses[row['symbol']][row['file']].add(int(row['line']))
for path in sorted(root.glob('additional-uses*.tsv')):
    for row in read(path.name):
        uses[row['symbol']][row['file']].add(int(row['line']))
overrides = {}
for path in sorted(root.glob('resolutions*.tsv')):
    for row in read(path.name):
        symbol = row["legacy_symbol"]
        if symbol not in uses:
            raise ValueError(f"Resolution for unused symbol: {symbol} from {path.name}")
        overrides[symbol] = row
same = collections.defaultdict(list)
for symbol in current:
    if symbol.startswith('flight.'):
        same[symbol.rsplit('.',1)[-1].casefold()].append(symbol)

def order(record):
    signature = record["signature"]
    return (signature.startswith("private "), not signature, record["source"])


def signatures(records):
    result = {}
    has_public = any(not item["signature"].startswith("private ") for item in records)
    for row in sorted(records, key=order):
        if has_public and row["signature"].startswith("private "):
            continue
        result.setdefault(row["signature"], set()).add(row["target"])
    if len(result) == 1:
        return next(iter(result))
    return ' | '.join(f"{'/'.join(sorted(targets))}: {sig}" for sig,targets in result.items())


def norm(sig, kind):
    sig = re.sub(r"^static ", "", sig)
    sig = re.sub(r"\bflight(?:\.types)?\.", "", sig)
    sig = re.sub(r"\s+", "", sig)
    if kind == "function":
        sig = re.sub(r"^function\w+", "function", sig)
    return sig

def input_changes(old, new):
    def arguments(signature):
        start = signature.find('(')
        depth = 0
        since = start + 1
        values = []
        for index in range(start + 1, len(signature)):
            char = signature[index]
            if char in '(<{[':
                depth += 1
            elif char == ')' and not depth:
                values.append(signature[since:index].strip())
                break
            elif char in ')>}]':
                depth -= 1 if signature[index - 1:index + 1] != '->' else 0
            elif char == ',' and not depth:
                values.append(signature[since:index].strip())
                since = index + 1
        return [value for value in values if value]
    before, after = arguments(old), arguments(new)
    old_args = {value.split(':', 1)[0].lstrip('?'): value for value in before}
    new_args = {value.split(':', 1)[0].lstrip('?'): value for value in after}
    result = []
    added = [value for key, value in new_args.items() if key not in old_args]
    removed = [key for key in old_args if key not in new_args]
    changed = [value for key, value in new_args.items()
               if key in old_args and value != old_args[key]]
    if added:
        result.append("Supply " + ", ".join(added) + ".")
    if removed:
        result.append("Replace the old " + ", ".join(removed) + " argument(s) using the shown signature.")
    if changed:
        result.append("Marshal " + ", ".join(changed) + ".")
    if not (added or removed) and list(old_args) != list(new_args):
        result.append("Use the new argument order.")
    return " ".join(result)


def default(symbol, kind, old):
    bare=symbol.rsplit('.',1)[-1]
    owner=symbol.rsplit('.',1)[0]
    if symbol in current:
        target=symbol
    elif symbol.replace('flight.types.','flight.',1) in current:
        target=symbol.replace('flight.types.','flight.',1)
    else:
        choices=[item for item in same[bare.casefold()] if any(r['kind']==kind or kind in ('type','abstract','enum') and r['kind'] in ('type','abstract','enum') for r in current[item])]
        if kind=='function' and len(symbol.split('.'))==3 and (owner in ('flight.Sdk','flight.TextLayout','flight.Render','flight.Materials') or any(item.rsplit('.',1)[0].casefold()==owner.casefold() for item in choices)):
            if len(choices)==1:
                target=choices[0]
            else:
                same_owner=[item for item in choices if item.rsplit('.',1)[0].casefold()==owner.casefold()]
                target=same_owner[0] if len(same_owner)==1 else None
        else:
            target=None
    if target is None:
        context = MISSING_CONTEXT.get(symbol.split(".")[1], "No public equivalent identified for this legacy operation or carrier.")
        return "MISSING", "", f"v06-exports.tsv full owner/member search for {symbol}.", context
    present=current[target]
    destination=target.rsplit('.',1)[-1]
    identical = all(norm(record['signature'], kind) == norm(old, kind)
                    for record in present)
    # A nominal spelling can hide the switch from a Haxe record to an owned FFI value.
    if kind == 'function':
        record_types = re.findall(r'\b[A-Z][A-Za-z0-9_]+\b', old)
        opaque = any(any('cpp.Star<' in item['signature'] or '(hl.Bytes)' in item['signature']
                         for item in raw.get(f'flight._cpp.{name}', []) + raw.get(f'flight._hl.{name}', []))
                     for name in record_types)
        if opaque:
            identical = False
    if identical:
        state = 'SAME' if target==symbol else 'MOVED' if bare==destination else 'RENAMED'
        note = 'Existing operation with the same parameter/result shape.'
    else:
        state='RESHAPED'
        if kind in ('type','abstract','enum'):
            note="Use the root type; verify the generated carrier, available fields and lifetime before calling native bindings."
        elif kind=='field':
            note="Use the generated property accessors and preserve the owning handle's lifetime."
        else:
            differences = sorted({input_changes(old, item['signature']) for item in present} - {''})
            note = " ".join(differences)
            owner, _ = target.rsplit('.', 1)
            if owner == "flight.Geometry":
                if destination.startswith(("create", "clone")):
                    note += " Copy the owned native geometry result and release it with its matching free function."
                elif present[0]["signature"].startswith(f"function {destination}(out:"):
                    note += " Use a separate native value for the writable output and copy it back into the OpenFL value."
                else:
                    note += " Handle the scalar result or mutation using the concrete native geometry carrier in the signature."
            elif owner in ("flight.Path", "flight.Node", "flight.Scene2D"):
                note += " Pass the generated handle for the receiver and release any independently owned result."
            elif 'NativeByteBuffer' in signatures(present):
                note += " Copy the owned byte result and dispose it; any data view expires at disposal."
            elif not note:
                note = "Use the generated free function rather than the facade-class alias and follow the shown result carrier."
            note = note.strip()
    return state,target,'',note

rows = []
searches = []
for symbol, files in sorted(uses.items()):
    records=legacy[symbol]
    if not records:
        raise ValueError(f'Unindexed legacy usage: {symbol}')
    record=sorted(records,key=order)[0]
    old=record['signature']
    kind=record['kind']
    capabilities = []
    if symbol in overrides:
        row=overrides[symbol]
        state,target,evidence,note=[row[key] for key in ('status','v06_symbol','evidence','notes')]
        if row.get("host_capability"):
            capabilities = row["host_capability"].split(" + ")
    else:
        state,target,evidence,note=default(symbol,kind,old)
    note = note.strip()
    names = target.split(" + ") if target else []
    missing = [name for name in names if name not in current]
    if missing:
        raise ValueError(f"Unindexed replacement for {symbol}: {', '.join(missing)}")
    if state not in STATUSES or (state not in WITHOUT_REPLACEMENT) != bool(target) or not note:
        raise ValueError(f"Invalid resolution for {symbol}: {state}, {target}, {note}")
    if (state == "ADAPTER-LOCAL") != symbol.startswith("flight._internal."):
        raise ValueError(f"Expected an explicit adapter-local classification for legacy internal plumbing: {symbol}")
    if (state == "BOUND-NEEDS-HOST") != bool(capabilities) or any(
        name not in current or not any(declaration["kind"] in {"type", "abstract"} for declaration in current[name])
        for name in capabilities
    ):
        raise ValueError(f"Expected an indexed host capability type for {symbol}: {capabilities}")
    if capabilities:
        note = f"Requires {' and '.join(capabilities)}. {note}"
    if names:
        signature = signatures(current[names[0]]) if len(names) == 1 else " || ".join(
            f"{name}: {signatures(current[name])}" for name in names
        )
        sources = []
        for name in names:
            preferred = sorted(current[name], key=lambda row: (row["target"] != "public", row["source"]))
            sources.extend(row["source"] for row in preferred[:1 if len(names) > 1 else 4])
        evidence = "; ".join(filter(None, [", ".join(dict.fromkeys(sources)), evidence]))
    else:
        signature=''
    if state in ('MISSING', 'PARTIAL'):
        normalized = symbol.replace('flight.types.', 'flight.', 1)
        qualified = sorted(name for name in current if name.casefold() == normalized.casefold())
        member = symbol.rsplit(".", 1)[-1].casefold()
        candidates = sorted(same[member])
        raw_candidates = sorted(raw_members[member])
        searches.append((symbol, normalized, ", ".join(qualified), ", ".join(candidates),
                         ", ".join(raw_candidates), target, evidence))
        evidence += f" Full-index search keyed by {symbol} in flight-api-search.tsv."
    sites='; '.join(f'{path} ({len(lines)})' for path,lines in sorted(files.items()))
    rows.append([symbol, kind, signatures(records), sites, state, target, signature, evidence, note])
write(args.out or 'candidate-map.tsv', rows,
      ('legacy_symbol', 'kind', 'legacy_signature', 'used_in', 'status',
       'v06_symbol', 'v06_signature', 'evidence', 'notes'))
write('flight-api-search.tsv', searches,
      ('legacy_symbol', 'normalized_qualified_query', 'qualified_matches',
       'public_same_member_matches', 'raw_same_member_matches', 'candidate_replacement',
       'semantic_evidence'))
counts = collections.Counter(row[4] for row in rows)
print(", ".join(f"{status} {counts[status]}" for status in STATUSES))
