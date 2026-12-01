package harness.scenarios;

import haxe.io.Bytes;
import openfl.utils.AssetManifest;
import openfl.utils.ByteArray;
import openfl.utils.Function;
import openfl.utils.Future;
import openfl.utils.IDataInput;
import openfl.utils.IDataOutput;
import openfl.utils.Namespace;
import openfl.utils.PerspectiveMatrix3D;
import openfl.utils.Promise;
import openfl.utils.QName;

class UtilsCoreScenario {
	public static function run():Dynamic {
		var invalidPrefix = new Namespace("not valid", "urn:flight");
		var reservedPrefix = new Namespace("XmlReserved", "urn:flight");
		var validPrefix = new Namespace("_valid-1.0", "urn:flight");
		var name = new QName(invalidPrefix, "entry");
		var copied = new QName(name);
		var projection = new PerspectiveMatrix3D();
		projection.orthoOffCenterLH(-2, 6, -1, 3, 2, 10);

		var double:Function = function(value:Int):Int return value * 2;

		var manifest = new AssetManifest();
		manifest.addBytes("data.bin");
		manifest.addText("content.txt", "text");
		var assets:Array<Dynamic> = Reflect.field(manifest, "assets");

		var bytes = new ByteArray(8);
		var output:IDataOutput = cast bytes;
		output.writeShort(-32768);
		output.writeUnsignedInt(0xFEDCBA98);
		bytes.position = 0;
		var input:IDataInput = cast bytes;

		return {
			names: {
				invalidPrefixIsNull: invalidPrefix.prefix == null,
				reservedPrefixIsNull: reservedPrefix.prefix == null,
				validPrefix: validPrefix.prefix,
				uri: copied.uri,
				localName: copied.localName
			},
			projection: [for (index in 0...16) projection.rawData[index]],
			functionResult: Reflect.callMethod(double, double, [21]),
			manifest: [for (asset in assets) {id: asset.id, type: Std.string(asset.type)}],
			data: {
				minimumShort: input.readShort(),
				unsignedIntPreserved: input.readUnsignedInt() == 0xFEDCBA98
			},
			promise: testPromiseResolution(),
			futureChain: testFutureChain(),
			numericFuture: testNumericFuture(),
			byteArrayFuture: testByteArrayFuture()
		};
	}

	private static function testPromiseResolution():Dynamic {
		var promise = new Promise<String>();
		var observedErrors:Array<String> = [];
		var completions:Array<String> = [];
		promise.future.onError(error -> observedErrors.push("early:" + error));
		promise.future.onComplete(value -> completions.push(value));
		promise.error("failed");
		promise.complete("late");
		promise.future.onError(error -> observedErrors.push("late:" + error));

		var completed = new Promise<String>();
		completed.future.onComplete(null).onError(null).onProgress(null);
		completed.progress(1, 1);
		completed.completeWith(Future.withValue("already ready"));

		return {
			errors: observedErrors,
			completions: completions,
			hasFailed: promise.isError && !promise.isComplete,
			resolvedValue: completed.future.result()
		};
	}

	private static function testByteArrayFuture():Dynamic {
		var load = ByteArray.loadFromBytes(Bytes.ofHex("fe19"));
		var callbackLength:Null<Int> = null;
		load.onComplete(bytes -> callbackLength = bytes.length);
		var absent = ByteArray.loadFromBytes(null);
		return {
			completed: load.isComplete && !load.isError,
			callbackLength: callbackLength,
			position: load.result().position,
			nullInputCompletes: absent.isComplete && absent.result() == null
		};
	}

	private static function testNumericFuture():Dynamic {
		var pending = new Promise<Int>();
		var pendingResult:Null<Int> = pending.future.result(0);
		pending.error("failed");
		var failedResult:Null<Int> = pending.future.result(0);
		var zeroResult:Null<Int> = Future.withValue(0).result(0);
		return {pendingIsNull: pendingResult == null, failureIsNull: failedResult == null, zeroIsPresent: zeroResult == 0};
	}

	private static function testFutureChain():Dynamic {
		var first = new Promise<String>();
		var second = new Promise<Int>();
		var input:Null<String> = null;
		var chained = first.future.then(value -> {
			input = value;
			return second.future;
		});
		var progress:Array<String> = [];
		chained.onProgress((value, total) -> progress.push(value + "/" + total));
		first.progress(1, 2);
		first.complete("next");
		var stillPending = !chained.isComplete && !chained.isError;
		second.progress(2, 2);
		second.complete(37);

		var ready = Future.withValue(42);
		var failed = Future.withError("upstream").then(_ -> ready);
		var pendingFailure = new Promise<String>();
		var chainedFailure = pendingFailure.future.then(_ -> ready);
		pendingFailure.error("delayed error");

		return {
			nextInput: input,
			stillPending: stillPending,
			result: chained.result(),
			progress: progress,
			readyIdentity: Future.withValue("ready").then(_ -> ready) == ready,
			immediateError: failed.error,
			delayedError: chainedFailure.error
		};
	}
}
