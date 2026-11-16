# Flight update integration matrix

## Revision provenance

Integration source baseline: `cce9263`. The requested compile migration originally
identified as `2b04818` is already integrated as `0020a4f`: renderer callback casts,
Float color scale/bias literals, and cursor methods. Builder3 confirmed the mapping;
the integration clone contains the corresponding changes. The HTML5 device scale
root transform fix is already integrated at `cce9263`.

Flight SHA tested by this integration session: **none**. Neither `haxe`, `haxelib`,
nor an installed flight-hx checkout is available in the execution environment.
Consequently it is unknown whether Flight HEAD has moved past `81d74a4f`.
`81d74a4f` is the requested reference revision, not a locally verified dependency.

Historical results supplied by review: 102/102 compare on Flight `6de435ab`;
HTML5 conformance 24 pass / 0 fail / 3 xfail / 5 skip at adapter `cce9263`.
The latter report does not identify its Flight SHA. These are historical reports,
not results of the matrix below.

## Current local matrix

All counts are unavailable; blocked targets have not passed or failed scenarios.

| Target | Compiles? | Pass / fail | First blocker |
| --- | --- | --- | --- |
| Interp compare | Unknown | — / — | `haxe` unavailable |
| Neko | Unknown | — / — | `haxe`, `haxelib`, and `neko` unavailable |
| JS | Unknown | — / — | `haxe` unavailable; Node alone cannot compile Haxe |
| C++ | Unknown | — / — | `haxe` and `haxelib` unavailable |
| Lime | Unknown | — / — | `haxe` and `haxelib` unavailable |
| Lime+Cairo | Unknown | — / — | `haxe` and `haxelib` unavailable |
| Timeline navigation | Unknown | — / — | `haxe` unavailable |
| HTML5 conformance | Unknown | — / — | `haxelib` unavailable; samples checkout absent |

## Reproduce once dependencies are available

Resolve the installed Flight checkout with `haxelib path flight`, then record its
full `git rev-parse HEAD` before and after the matrix. Run from the repository root:

```sh
haxe test/harness/compare.hxml
haxe test/harness/compare-neko.hxml
neko build/test/harness-neko.n
haxe test/harness/compare-js.hxml
haxe test/harness/compare-cpp.hxml
./build/test/harness-cpp/Main
haxe test/harness/compare.hxml -lib lime:8.3.2
haxe test/harness/compare.hxml -lib lime:8.3.2 -D lime_cairo
haxe test/harness/timeline-navigation.hxml
bash test/conformance.sh html5
```

`compare-js.hxml` is compile-only (`--no-output`); it supplies no JS runtime parity
count. HTML5 conformance builds samples and supplies no browser runtime parity
count. The conformance script clones samples when absent, so that step needs
network authorization in this workspace.

`haxelib.json` currently uses the project's existing unversioned Flight dependency;
CI likewise installs Flight Git HEAD. No git-ref dependency convention is present,
and no verified full Flight SHA is available here, so no speculative manifest pin
has been added. Before claiming a reproducible tested stack, record a verified full
Flight SHA here and use that checkout for every target. Never recapture fixtures
to resolve a Flight-update failure; classify adapter changes or document upstream
gaps in `flight-gaps.md`.
