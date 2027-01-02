# Lime 8.4 test proposals

These proposals use the pinned Lime 8.4.0-rc.1 suite and the guarded tests in
[the shared Lime fixture suite](../test/harness/lime/README.md). The user owns
upstream submission.

## OpenGL extension values

The shared suite checks the public anisotropy extension object on Linux OpenGL
and Chromium WebGL. The release candidate's `OpenGLTest` does not assert its
token values or check that Lime can query the reported limit. Add this case to
the corresponding live context test. An unavailable extension should record an
environment skip with the renderer identified by the existing diagnostics.

```haxe
function testAnisotropicExtensionExposesItsQueryToken():Void
{
    final gl = lime.app.Application.current.window.context.webgl;
    final extension:lime.graphics.opengl.ext.EXT_texture_filter_anisotropic =
        gl.getExtension("EXT_texture_filter_anisotropic");
    if (extension == null)
    {
        Assert.warn("The renderer does not provide anisotropic filtering");
        return;
    }
    Assert.equals(0x84FE, extension.TEXTURE_MAX_ANISOTROPY_EXT);
    Assert.equals(0x84FF, extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT);
    Assert.isTrue(gl.getParameter(extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT) >= 1);
}
```

## OAuth values

No case in the release candidate's unit suite imports `lime.net.oauth`. The
shared eval, native and browser fixtures check access token options and changes
to a client's protocol version. The case needs no OAuth service.

```haxe
function testAccessTokenFieldsAndClientVersion():Void
{
    final consumer = new lime.net.oauth.OAuthConsumer("fixture", "secret");
    final client = new lime.net.oauth.OAuthClient(V1, consumer);
    Assert.equals(consumer, client.consumer);
    Assert.equals("1.0", Std.string(client.version));
    client.version = V2;
    Assert.equals("2.0", Std.string(client.version));
    Assert.isNull(new lime.net.oauth.OAuthToken.OAuth1AccessToken("fixture").secret);
    Assert.equals(900, new lime.net.oauth.OAuthToken.OAuth2AccessToken("fixture", 900).expires);
}
```

## Dependency cloning

The release candidate's tools unit cases cover image and icon preparation.
The shared suite also checks `lime.tools.Dependency.clone()` for a tool's
bundling flags and independent modification after the copy.

```haxe
function testCloningDependenciesKeepsBundlingFlags():Void
{
    final dependency = new lime.tools.Dependency("fixture", "deps/fixture");
    dependency.embed = true;
    dependency.forceLoad = true;
    final clone = dependency.clone();
    Assert.equals(dependency.name, clone.name);
    Assert.equals(dependency.path, clone.path);
    Assert.isTrue(clone.embed);
    Assert.isTrue(clone.forceLoad);
    clone.path = "deps/copy";
    Assert.equals("deps/fixture", dependency.path);
}
```

## Offline installation of CrossByte

The registry archive for `emitter` 2.0.0 and its redirect returned HTTP 404
during the dependency checkout. CrossByte 1.0.1 requires this exact version.
The offline reproduction used a pinned git archive of Emitter `v2.0.0` at
`06b396f584271e24a7dc18dcfadfd020c567cc6a`. Restore the registry artifact or
document the git mirror in Lime's test dependency setup. A CI preflight can
resolve `haxelib path crossbyte:1.0.1` immediately after installation and name
the dependency if resolution fails.

## Chromium timing evidence

In the full stock run, `testAFrameRateOfHalfTheDisplaysUpdatesOnEveryOtherAnimationFrame`
counted 44 updates across 43 animation frames at 30 fps on a reported 60 Hz
display. `testAThreadPoolsJobIsHeardOfWhenItEndsWithAnIdleFrameRate` received
the worker result in 1,253 ms with a 0.5 fps idle rate. The dependent
`testFramesStillComeAfterMadeUpFramesRunInsideARealOne` was skipped. These are
first-run observations from local headless Chromium with the suite running
under shared build load. Repeat isolated before changing the timing assertions.

## Report unavailable test capabilities as skips

In the guarded Linux HashLink run, 82 cases returned a passing utest result
after reporting that their feature could not run. The diagnostics covered
WebView, video decoding, the keyring, font fallback, and display features. For example,
`ui.WebViewTest.testScriptsRunInThePage` returned after reporting that the
host had no web engine. Emit a skipped result with the capability diagnostic
so test counts retain the reason and downstream comparisons can match case
IDs without parsing traces.

## Isolate native collection tests

The guarded Linux hxcpp suite segfaulted in
`net.CURLTest.testCollectingWhileATransferRunsOnAnotherThread`. A second run
with that case excluded segfaulted in
`media.OpenALTest.testDeletedObjectsCollectedLaterLeaveTheNextObjectsAlone`.
Run the two untouched cases in separate child processes and retain each
child's exit status. This would let the suite preserve evidence from other
classes when a native finalizer test terminates the process.

## Cover CURLMulti.poll and CURLMulti.wakeup

Lime 8.4 adds `CURLMulti.poll(timeoutMS)` and `CURLMulti.wakeup()` over
`curl_multi_poll` and `curl_multi_wakeup`, and no test in the 8.4.0-rc.1 suite
calls either. These cases for `net.CURLMultiTest` check what libcurl documents
for them: `poll` waits its whole timeout with no transfers, a `wakeup` from
another thread ends a `poll` under way, and a `wakeup` made before a `poll` ends
the next one at once. They pass on lime-flight on HashLink and hxcpp.

```haxe
#if (lime_cffi && lime_curl && sys && target.threaded && lime >= "8.4.0-rc.1")
// poll() waits its whole timeout with no transfers, where wait() returns at once (curl_multi_poll)
public function testPollWaitsWithNoTransfers():Void
{
	var multi = new CURLMulti();
	var start = Timer.stamp();
	Assert.equals(CURLMultiCode.OK, multi.poll(300));
	var waited = Timer.stamp() - start;
	Assert.isTrue(waited >= 0.25, "poll(300) returned after " + waited + " s");
}

// wakeup() from another thread ends a poll() under way (curl_multi_wakeup)
public function testWakeupFromAnotherThreadEndsAPoll():Void
{
	var multi = new CURLMulti();
	var woken = new Lock();
	Thread.create(function()
	{
		Sys.sleep(0.2);
		multi.wakeup();
		woken.release();
	});
	var start = Timer.stamp();
	Assert.equals(CURLMultiCode.OK, multi.poll(10000));
	var waited = Timer.stamp() - start;
	woken.wait(5);
	Assert.isTrue(waited < 5, "poll(10000) was not woken: it returned after " + waited + " s");
}

// A wakeup() before poll() ends the next one at once
public function testAWakeupEndsTheNextPoll():Void
{
	var multi = new CURLMulti();
	Assert.equals(CURLMultiCode.OK, multi.wakeup());
	var start = Timer.stamp();
	Assert.equals(CURLMultiCode.OK, multi.poll(10000));
	Assert.isTrue(Timer.stamp() - start < 5, "the earlier wakeup() did not end poll()");
}
#end
```

## displaceMap reads outside the map and the source

**Open (2027-01-01).** `ImageDataUtil.displaceMap` in Lime 8.4.0 reads the map at `(x - mapPoint.x, y - mapPoint.y)`
and the source at the displaced `(x + dx, y + dy)` with no bounds check, so a map smaller than the source, a
`mapPoint` other than 0, or a displacement past an edge reads bytes outside `UInt8Array`s. On hxcpp 4.3.2 those reads
returned whatever memory was there. libhxcpp 6.2.2, the C++ toolchain this repo pins, checks every byte-buffer access
(`__hxcpp_memory_at`, with its own `BytesBufferBounds` regression test) and throws `Index Out of Bounds`. HaxeFlixel's
FlxSpriteFilters demo on stock OpenFL 9.6.0 with Lime 8.4.0 then exits 255 within 4 s on C++, every run, from
`ImageDataUtil.displaceMap` (line 119, the unsmoothed map read) under `DisplacementMapFilter.__applyFilter`,
`BitmapData.applyFilter` and `FlxFilterFrames.applyFilter` (a release build with `-DHXCPP_STACK_TRACE
-DHXCPP_STACK_LINE`; a debug build did not reach it in 40 s). HashLink and html5 keep running. openfl-flight's
`DisplacementMapFilter` runs on Flight and does not call it; lime-flight carries the function unchanged, so stock
OpenFL over lime-flight on C++ would throw the same way.
Proposed fix, following Flash's `DisplacementMapFilter`: a target pixel whose map sample falls outside the map is not
displaced (it reads as 0x80 in both components), and a displaced source read outside the source follows the filter's
`mode` (`WRAP`, `CLAMP`, `IGNORE` or `COLOR`), which the function currently does not take. A test would apply a map
smaller than the source, with a nonzero `mapPoint` and a displacement past each edge, on C++ with libhxcpp 6.2.2.
lime-flight carries this fix and that test (`test/harness/lime/flight-cases/graphics/DisplaceMapFlightTest.hx`,
2027-01-02; `agents/flight-gaps.md`), with `mode`, `color` and `alpha` as optional trailing arguments so stock
OpenFL's existing call still compiles; stock OpenFL's `DisplacementMapFilter` would pass `__mode`, `__color` and
`__alpha`, which it stores but does not use ("TODO: not used").

## StackBlur blurs the unclipped rectangle after copyPixels

**Fixed in Lime 8.4.0** (c67774fe, "Blur only the part of the source rect inside both
images"): `gaussianBlur` now clips the rectangle before calling StackBlur, and lime-flight
carries 8.4.0's `gaussianBlur` and `StackBlur` unchanged. The record below is kept for history.

In Lime 8.4.0-rc.1, `Image.copyPixels` clips a copy of `sourceRect` and leaves
the caller's rectangle alone. `StackBlur.blur` and `StackBlur.blurAlpha` still
call `dest.copyPixels(source, sourceRect, destPoint)` and then blur
`Std.int(sourceRect.width)` by `Std.int(sourceRect.height)`. In 8.3.2 that size
was the clipped one, because `copyPixels` clipped `sourceRect` in place. In
8.4, when the rectangle extends past the source or the destination, the blur
covers more than was copied, and its row stride no longer matches the image.
OpenFL 9.5.2's `BlurFilter`, `GlowFilter` and `DropShadowFilter` reach it
through `ImageDataUtil.gaussianBlur`. HaxeFlixel's FlxSpriteFilters demo on
stock OpenFL over lime-flight moved from 0.72% to 2.61% against the Lime 8.3.2
reference. Against the real Lime 8.4.0-rc.1 reference, with lime-flight carrying
8.4's `ImageDataUtil`, the row is 0.72% with the bug reproduced in lime-flight and
2.61% with it fixed; the check records it as a known divergence
(`test/display-smoke/haxeflixel-demos.json`). Proposed fix: blur the size that
was copied, clipped as `copyPixels` clips it. lime-flight works out that size in
`StackBlur` for both `blur` and `blurAlpha`.
A test would apply `ImageDataUtil.gaussianBlur` with a `sourceRect` wider than
the destination and compare the result with the same blur on a fitting
rectangle.

## OpenGLTest's collection test crashes hxcpp 4.3.2 itself

**Fixed in libhxcpp 6.2.x (2026-12-31, review-a14d081e).** On libhxcpp 6.2.2, the C++ toolchain pinned since
2026-12-31 (README, "The C++ toolchain"), `graphics.OpenGLTest` run alone in release passes this case in 10 of 10
runs on stock Lime 8.4.0 and 10 of 10 on lime-flight, and the program with no Lime below exits cleanly 10 of 10
with three threads and 10 of 10 with two, where hxcpp 4.3.2 crashes 10 of 10 with each (`evidence/libhxcpp-gc-retest`
beside the repo). libhxcpp 6.2.0 and 6.2.1 fix collector crashes with threads. The gate's rerun rule for this case
is removed: on hxcpp, a crash in it fails the gate like any other. Nothing is left to file with hxcpp; the record
below is kept as history.

`graphics.OpenGLTest.testGLObjectsStayRegisteredWhileOtherThreadsCollect`
starts three threads that loop on `cpp.vm.Gc.run(true)` while the main thread
makes and deletes GL objects. On Linux with hxcpp 4.3.2 it ends in a
segmentation fault in `GlobalAllocator::MarkAll`, inside `hx::InternalCollect`
on one of those threads, for stock Lime 8.4.0-rc.1 and lime-flight alike, and
more often on a loaded machine. A program with no Lime and no GL (three threads
forcing full collections while the main thread allocates) crashes in the same
frame 10 times out of 10 (`evidence/opengl-b30/hxcpp-gc-repro` beside the repo). So the case
tests hxcpp's concurrent forced collection rather than Lime's GL objects, and
it ends the suite on hxcpp. Proposal: on hxcpp, let one thread force the
collections, or run the case in its own child process as proposed under
"Isolate native collection tests", until hxcpp collects safely from several
threads at once.

Rechecked on 2026-12-29 (review-f0cab074), with `graphics.OpenGLTest` run alone in release:

- Stock Lime 8.4.0 (final) crashes in this case 2 times out of 2, as lime-flight does, 3 times out of 3.
- A release build with `-D HXCPP_GC_VERIFY` crashes the same way and reports nothing first. Debug builds, and
  release builds with `HXCPP_STACK_TRACE`/`HXCPP_STACK_LINE`, pass: they change the timing.
- With no GL in the main loop (allocations only), lime-flight still crashes. With one collecting thread, the
  whole class passes.
- The program with no Lime (`evidence/hxcpp-gc-run-threads/Main.hx` beside the repo, Haxe 4.3.7,
  hxcpp 4.3.2) crashes 3 of 3 runs with three threads and 3 of 3 with two, with or without
  `HXCPP_GC_GENERATIONAL` and with `HXCPP_GC_VERIFY`; with one thread, 2 of 2 runs end cleanly.
- In a full suite run the case usually passes, because the earlier classes leave a different heap and timing.
  The gate keeps the case on that basis and does not run the class alone on hxcpp until hxcpp is fixed.
- Until hxcpp is fixed, when the gate's hxcpp suite ends in a segmentation fault with this case running, `gate-unit.sh` reruns
  the suite once without the case and reports it as not run on hxcpp for that gate run (review-31d43c3c).

### For hxcpp: forced collections from several threads at once crash

To file with HaxeFoundation/hxcpp as is. Haxe 4.3.7, hxcpp 4.3.2, Linux x86_64, release build
(`haxe -main Main -cpp out`, then `./out/Main <threads>`). Each of N threads loops on `cpp.vm.Gc.run(true)`
while the main thread allocates small objects for 2 seconds.

| Threads | Build | Result |
| ---: | --- | --- |
| 3 | default | segmentation fault, 3 of 3 runs |
| 2 | default | segmentation fault, 3 of 3 runs |
| 1 | default | clean exit, 2 of 2 runs (about 2 million objects, 34,000 to 39,000 collections) |
| 3 | `-D HXCPP_GC_GENERATIONAL` | segmentation fault, 3 of 3 runs |
| 3 | `-D HXCPP_GC_VERIFY` | segmentation fault, 1 of 1 run, nothing reported first |

The crash frame seen earlier is `GlobalAllocator::MarkAll` inside `hx::InternalCollect`, on one of the collecting
threads. Debug builds, and release builds with `HXCPP_STACK_TRACE` and `HXCPP_STACK_LINE`, did not crash.

```haxe
import sys.thread.Deque;
import sys.thread.Thread;

// Three threads run a full collection over and over while the main thread allocates, as Lime 8.4.0's
// OpenGLTest.testGLObjectsStayRegisteredWhileOtherThreadsCollect does, with no Lime and no GL
class Main
{
	static function main()
	{
		var threads = Std.parseInt(Sys.args()[0] ?? "3");
		var running = [true];
		var finished = new Deque<Int>();
		for (i in 0...threads)
		{
			Thread.create(function()
			{
				var collections = 0;
				while (running[0])
				{
					var garbage = [for (j in 0...500) [j, j + 1, j + 2]];
					garbage = null;
					cpp.vm.Gc.run(true);
					collections++;
				}
				finished.add(collections);
			});
		}
		var live:Array<{a:Array<Int>, b:String}> = [];
		var made = 0;
		var end = haxe.Timer.stamp() + 2;
		while (haxe.Timer.stamp() < end)
		{
			for (i in 0...16)
			{
				var a = [made, made + 1, made + 2];
				var b = "object " + made;
				made++;
				if (i % 4 == 0) live.push({a: a, b: b});
			}
			while (live.length > 96) live.shift();
		}
		running[0] = false;
		var stopped = 0, collections = 0;
		var deadline = haxe.Timer.stamp() + 5;
		while (stopped < threads && haxe.Timer.stamp() < deadline)
		{
			var count:Null<Int> = finished.pop(false);
			if (count != null) { collections += count; stopped++; } else Sys.sleep(0.01);
		}
		Sys.println('made $made, $stopped of $threads threads stopped after $collections collections');
	}
}
```

## Stock Lime 8.4.0's suite stops on hxcpp

On Linux with hxcpp, stock Lime 8.4.0's own suite ends in a segmentation fault
in two cases, each time it reaches them (2026-12-28, SDL's dummy audio output
and OpenAL Soft's null output, as `test/harness/lime/README.md` runs it):

- `net.CURLTest.testCollectingWhileATransferRunsOnAnotherThread`
- `media.OpenALTest.testDeletedObjectsCollectedLaterLeaveTheNextObjectsAlone`

Others stop it another way. `graphics.ImageFlatPrimTest` gives no further
result for 86 minutes in `testUnmultiplyAlphaGivesWhatTheObjectPrimGives`; with
that case excluded it stalls in `testThresholdGivesWhatTheObjectPrimGives`, and
with both excluded in `testSetPixelsGivesWhatTheObjectPrimGives`.
`net.CURLEasyTest.testPostFieldsLastUntilTheTransfer` ends the run with
"Memory exhausted" in its forced collections. The reference run leaves out the
three cases and the image class.

The two segfaulting cases pass on stock HashLink. Both involve collection: a transfer on another
thread while the collector runs, and OpenAL objects deleted and then finalized
later. No backtrace was taken (no debugger on this machine), so the crashing
frame is unknown. The gate's reference run excludes them
(`check-unit.py prepare --exclude`), so the hxcpp suite reaches the cases after
them. Proposal: run each in its own child process, as proposed under "Isolate
native collection tests", and look at the finalizers both rely on.
