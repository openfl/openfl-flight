# Targeted verification for 86ea39d1

The 26 delivered commits were replayed from the parcel seed. An independent application of the aggregate diff produced the same tree. See [the tested tree](tested-tree.txt). The Flight and Flight-hx pins match [the preceding full matrix](../proof-f2c547ed/summary.md).

This is the follow-up for the HTML5 Flixel compile failure on f2c547ed and the new browser compile, input, and menu checks. The targeted checks started after the preceding matrix completed.

Review reported that rebasing changed the head to 4931124a. The two delivered aggregate diffs were byte-identical, so the targeted run continued on the verified replay tree.

## Flixel HTML5

The stock OpenFL lane built and ran all 43 demos with lime-flight. Forty-two passed artwork comparison. FlxSpriteFilters showed its existing documented 2.61% divergence. The lane exited 0. The WindowDragDrop compile error from the preceding matrix did not recur. See the [stock OpenFL catalog](flixel-stock-openfl.tsv).

The OpenFL Flight lane also built and ran 43/43. Forty-two matched the artwork checks, and FlxSpriteFilters showed the documented 3.15% divergence within its 4% allowance. Both lanes exited 0. See the [catalog totals](flixel-summary.tsv) and [OpenFL Flight results](flixel-openfl-flight.tsv).

## Browser compile gate

All four exact browser gate variants compiled. Lime832Compile and Lime84Compile each passed in the plain configuration and with `lime-stock-openfl`. See the logs for [8.3.2 plain](logs/lime-8.3.2-api-web.log), [8.3.2 stock OpenFL](logs/lime-8.3.2-api-web-stock.log), [8.4 plain](logs/lime-8.4-api-web.log), and [8.4 stock OpenFL](logs/lime-8.4-api-web-stock.log).

## Offline SDK and native tests

A fresh Linux64 SDK built offline for this tree with stock Stage3D enabled. See the [build log](logs/sdk-build.log) and [SDK manifest](sdk-Linux64.json).

InputEventTest passed 41/41 methods and 69/69 assertions on HashLink SDL, HashLink Winit, and hxcpp SDL. The first Winit-labeled run only set a runtime variable and used SDL's compile-time default. I rebuilt with `--haxedef=openfl_flight_winit`. The verification script initially matched only the bare define, while Lime emits `openfl_flight_winit=1`. The final replay verified that define in the generated HXML and ran the rebuilt binary. See the [compile defines](logs/input-winit-define.txt), [Winit result](logs/lime-input-winit-hl-run.log), and [method counts](lime-summary.tsv).

MenuTest passed all 14 methods and MenuOpenCloseTest all eight on each runtime, matching the README. Each combined run passed 110/110 assertions. The Linux runs report no native menu support and the real context-menu cases are compiled only on Windows. See the [HashLink log](logs/lime-menu-hl-run.log) and [hxcpp log](logs/lime-menu-cpp-run.log).
