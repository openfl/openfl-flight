#!/usr/bin/env python3
"""Moves the harness's target-difference records onto re-captured fixtures.

Each record in test/fixtures/target-differences/{observations,flash-divergences}.json names a fixture path and holds
the fixture's value there ("interp") beside the value a target gives ("reference" or "expected"). When fixtures are
re-captured, a record's "interp" must follow the fixture. Run from the repository root:

  python3 test/harness/refresh-target-differences.py <revision with the previous fixtures> [--write]

For every record whose "interp" equals the previous fixture's value, it sets "interp" to the current fixture's value.
A record whose target value now equals the fixture is no longer a difference and is removed. A record whose "interp"
did not match the previous fixture is reported and left alone. Without --write it only reports.
The files keep their layout: records inline (flash-divergences) or one field per line (observations).
"""
import json, re, subprocess, sys

FILES = {"observations": ("reference", "lines"), "flash-divergences": ("expected", "inline")}
ROOT = "test/fixtures/target-differences"


def blocks(text):
	# Each record's own text, by (target, scenario, path), from the file's fixed indentation (2, 4 and 6 spaces)
	found, target, scenario, current = {}, None, None, None
	for line in text.split("\n"):
		match = re.match(r'^( {2}| {4}| {6})"((?:[^"\\]|\\.)*)": (.*)$', line)
		if current is not None:
			current[1].append(line)
			if re.match(r"^ {6}\}", line): found[current[0]] = current[1]; current = None
			continue
		if not match: continue
		indent, key, rest = len(match.group(1)), json.loads('"' + match.group(2) + '"'), match.group(3)
		if indent == 2: target = key
		elif indent == 4: scenario = key
		elif rest.rstrip(",") == "{": current = ((target, scenario, key), [line])
		else: found[(target, scenario, key)] = [line]
	return found


ORIGINAL = {}


def dump(data, layout):
	out = ["{"]
	targets = list(data.items())
	for ti, (target, scenarios) in enumerate(targets):
		out.append(f'  {json.dumps(target)}: {{')
		for si, (scenario, records) in enumerate(scenarios.items()):
			out.append(f'    {json.dumps(scenario)}: {{')
			items = list(records.items())
			for ri, (path, record) in enumerate(items):
				comma = "," if ri < len(items) - 1 else ""
				original = ORIGINAL.get((target, scenario, path))
				if original is not None and json.loads("{" + "\n".join(original).rstrip(",") + "}")[path] == record:
					lines = list(original)
					lines[-1] = lines[-1].rstrip(",") + comma
					out.extend(lines)
				elif layout == "inline" or not isinstance(record, dict):
					out.append(f'      {json.dumps(path)}: {json.dumps(record)}{comma}')
				else:
					out.append(f'      {json.dumps(path)}: {{')
					fields = list(record.items())
					for fi, (key, value) in enumerate(fields):
						out.append(f'        {json.dumps(key)}: {json.dumps(value)}' + ("," if fi < len(fields) - 1 else ""))
					out.append("      }" + comma)
			out.append("    }" + ("," if si < len(scenarios) - 1 else ""))
		out.append("  }" + ("," if ti < len(targets) - 1 else ""))
	out.append("}")
	return "\n".join(out) + "\n"


def lookup(value, path):
	# "fixture.a.b[3].c" against the fixture object
	for part in re.findall(r"\.([^.\[\]]+)|\[(\d+)\]", path[len("fixture"):]):
		key, index = part
		if key:
			if not isinstance(value, dict) or key not in value: return KeyError
			value = value[key]
		else:
			if not isinstance(value, list) or int(index) >= len(value): return KeyError
			value = value[int(index)]
	return value


def read(name, revision):
	if revision is None:
		try: return open(name).read()
		except FileNotFoundError: return None
	result = subprocess.run(["git", "show", f"{revision}:{name}"], capture_output=True, text=True)
	return result.stdout if result.returncode == 0 else None


def fixture(scenario, revision, target):
	# The fixture a target compares against: the base, with that target's overlay's fields over it (FixtureStore.read)
	text = read(f"test/fixtures/{scenario}.json", revision)
	if text is None: return None
	value = json.loads(text, strict=False)
	overlay = read(f"test/fixtures/{scenario}.{'browser' if target == 'browser' else 'native'}.json", revision)
	if overlay is not None: value.update(json.loads(overlay, strict=False))
	return value


def main():
	args = [a for a in sys.argv[1:] if not a.startswith("--")]
	write = "--write" in sys.argv
	check = "--check-layout" in sys.argv
	for name, (field, layout) in FILES.items():
		path = f"{ROOT}/{name}.json"
		text = open(path).read()
		data = json.loads(text)
		ORIGINAL.clear()
		ORIGINAL.update(blocks(text))
		if dump(data, layout) != text:
			sys.exit(f"{path}: the layout is not one this tool writes; nothing changed")
		if check:
			print(f"{path}: layout round-trips")
			continue
		previous = args[0]
		changed = 0
		for target, scenarios in data.items():
			for scenario, records in scenarios.items():
				old, new = fixture(scenario, previous, target), fixture(scenario, None, target)
				for key in list(records):
					record = records[key]
					before, after = lookup(old, key) if old else KeyError, lookup(new, key) if new else KeyError
					if before == after: continue
					if record.get("interp") != before:
						print(f"{name} {target} {scenario} {key}: interp {json.dumps(record.get('interp'))[:60]} was not the previous fixture's {json.dumps(before)[:60] if before is not KeyError else '(absent)'}; left")
						continue
					if after is KeyError:
						print(f"{name} {target} {scenario} {key}: the path is gone from the fixture; left")
						continue
					if record.get(field) == after:
						del records[key]
						print(f"{name} {target} {scenario} {key}: the fixture now has the target's value; removed")
					else:
						record["interp"] = after
						print(f"{name} {target} {scenario} {key}: interp {json.dumps(before)[:40]} -> {json.dumps(after)[:40]}")
					changed += 1
				if not records: print(f"{name} {target} {scenario}: no records remain")
			for scenario in [s for s, r in scenarios.items() if not r]: del scenarios[scenario]
		if write and changed: open(path, "w").write(dump(data, layout))
		print(f"{path}: {changed} record(s) {'updated' if write else 'to update'}")


main()
