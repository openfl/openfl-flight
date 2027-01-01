package harness.scenarios;

import openfl.display.LoaderInfo;
import openfl.events.Event;

// The main LoaderInfo's INIT and COMPLETE, as the application template drives them: COMPLETE when the assets are
// loaded (a preloader's listeners), then INIT and COMPLETE once the main class exists, for the listeners it added.
@:access(openfl.display.LoaderInfo)
class MainLoaderInfoScenario {
	public static function run():Dynamic {
		var events:Array<String> = [];
		var info = LoaderInfo.create(null);
		var preloader = function(event:Event):Void events.push("preloader " + event.type);
		info.addEventListener(Event.COMPLETE, preloader);

		info.__complete();
		var afterLoad = events.copy();

		events = [];
		var main = function(event:Event):Void events.push("main " + event.type);
		info.addEventListener(Event.INIT, main);
		info.addEventListener(Event.COMPLETE, main);
		info.__start();
		var afterStart = events.copy();

		events = [];
		var preloaderKept = info.hasEventListener(Event.COMPLETE);
		info.dispatchEvent(new Event(Event.COMPLETE));
		var laterComplete = events.copy();

		events = [];
		info.__complete();
		var completeAgain = events.copy();

		return {
			afterLoad: afterLoad,
			afterStart: afterStart,
			preloaderKept: preloaderKept,
			laterComplete: laterComplete,
			completeAgain: completeAgain,
			bytesLoaded: info.bytesLoaded,
			bytesTotal: info.bytesTotal
		};
	}
}
