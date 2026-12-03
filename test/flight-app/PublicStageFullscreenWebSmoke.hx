import js.Browser;
import openfl.display.Application;
import openfl.display.StageDisplayState;
import openfl.events.FullScreenEvent;
import openfl.geom.Rectangle;

class PublicStageFullscreenWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100});
		final stage = window.stage;
		final requestedArea = new Rectangle(5, 8, 80, 50);
		stage.fullScreenSourceRect = requestedArea;
		requestedArea.width = 1;
		if (stage.fullScreenSourceRect.width != 80) throw "Stage retained the caller's fullscreen source rectangle.";

		var transitions = 0;
		stage.addEventListener(FullScreenEvent.FULL_SCREEN, event -> {
			transitions++;
			if (event.bubbles || event.cancelable || !event.interactive
				|| event.fullScreen != (Browser.document.fullscreenElement != null)
				|| window.fullscreen != event.fullScreen)
				throw "Stage dispatched fullscreen before the browser confirmed it.";
			if (transitions == 1 && event.fullScreen)
			{
				if (stage.displayState != StageDisplayState.FULL_SCREEN_INTERACTIVE
					|| stage.stageWidth != 80 || stage.stageHeight != 50)
					throw "Fullscreen did not apply Stage's source rectangle.";
				stage.fullScreenSourceRect = new Rectangle(5, 8, 90, 60);
				if (stage.stageWidth != 90 || stage.stageHeight != 60)
					throw "Updating the active fullscreen source rectangle did not resize Stage.";
				Browser.document.body.dataset.fullscreen = "entered";
			}
			else if (transitions == 2 && !event.fullScreen)
			{
				if (stage.displayState != StageDisplayState.NORMAL || stage.stageWidth != 160 || stage.stageHeight != 100)
					throw "Browser fullscreen exit did not restore Stage dimensions.";
				Browser.document.body.dataset.fullscreen = "pass";
				window.close();
			}
			else throw "Stage dispatched a repeated fullscreen transition.";
		});

		final button = Browser.document.createButtonElement();
		button.id = "fullscreen-button";
		button.style.cssText = "position:absolute;left:12px;top:12px;z-index:1";
		button.textContent = "Enter fullscreen";
		button.onclick = _ -> stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE;
		Browser.document.body.appendChild(button);
	}
}
