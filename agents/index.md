# agents/

Architecture records, plans, and project direction for openfl-flight.

Status lives in each document, not here. This index points to where things are;
each file declares its own state.

## Project foundation

- [Intentions](intentions.md) — why this project exists and what success looks like
- [Architecture](architecture.md) — the adapter pattern, the three adaptation layers, package structure
- [Roadmap](roadmap.md) — phased implementation plan from leaf packages to display core
- [Repository layout](repo-layout.md) — openfl/ and lime/ as separate haxelibs in one repository; openfl depends on lime
- [flight-hx proposals](flight-hx-proposals/README.md) — host files offered to flight-hx as patches at the current pin, in three groups (ready first)
- [Host pieces for flight-hx](flight-hx-host-proposal.md) — the 2026-12-18 inventory of host/ for flight-hx (superseded by host-sort.md)

## Flight upstream

- [Flight upstream requests](flight-upstream.md) — gaps and requirements on flight-hx discovered during implementation

## Compatibility harness

- [Pinned C++ triage](pinned-cpp-triage.md) — complete checked-pointer run and source-qualified failure classification
- (planned) `harness.md` — capture/compare architecture, fixture format, scenario authoring

## Package-level records

As implementation proceeds, each package gets an architecture record documenting
its Flight mapping, open questions, and parity status.

- (planned) `packages/geom.md` — geometry adapter: OpenFL ↔ Flight mapping
- [Event model bridge](packages/events.md) — OpenFL event flow over Flight signals and interaction input
- [Display rendering record](packages/display.md) — Flight scene-node ownership and `DisplayObjectRenderer` audit

[Owner-ranked remaining compatibility work](remaining-work.md)
