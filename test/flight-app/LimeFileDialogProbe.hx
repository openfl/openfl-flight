import haxe.io.Bytes;
import lime.ui.FileDialog;
import lime.ui.FileDialogType;
import lime.utils.Resource;

class LimeFileDialogProbe
{
	static function main():Void
	{
		#if lime_dialog_reference
		harness.CaptureProvenance.requireReference();
		#end
		final bytes:Resource = "dialog payload: æ";
		if ((bytes : String) != "dialog payload: æ" || (new Resource(2) : Bytes).length != 2)
			throw "Resource conversions differ.";
		#if sys
		final root = Sys.getEnv("LIME_DIALOG_PROBE_DIR");
		final firstName = Sys.getEnv("LIME_DIALOG_PROBE_FIRST") ?? "first-é.txt";
		final first = root + "/" + firstName;
		final second = root + "/second.txt";
		final save = root + "/saved.txt";
		sys.io.File.saveBytes(first, bytes);
		sys.io.File.saveContent(second, "second");
		final app = new lime.app.Application();
		final window = app.createWindow({title: "Lime FileDialog probe", width: 150, height: 100});
		final dialog = new FileDialog();
		var step = 0;
		dialog.onSelect.add(path -> {
			if (step++ != 0 || path != root) throw 'Unexpected directory: $path';
			if (!dialog.browse(OPEN_MULTIPLE, "txt", root, "Multiple Probe")) throw "Unsupported multi-select.";
		});
		dialog.onSelectMultiple.add(paths -> {
			if (step++ != 1 || paths.length != 2 || paths[0] != first || paths[1] != second)
				throw 'Unexpected files: $paths';
			if (!dialog.open("txt", first, "Open Probe")) throw "Unsupported open.";
		});
		dialog.onOpen.add(data -> {
			if (step++ != 2 || (data : String) != (bytes : String)) throw "Open did not return the file contents.";
			if (!dialog.save(data, "txt", save, "Save Probe")) throw "Unsupported save.";
		});
		dialog.onSave.add(path -> {
			if (step++ != 3 || path != save || sys.io.File.getContent(path) != (bytes : String)) throw "Save changed the file contents.";
			if (!dialog.browse(null, null, root, "Cancel Probe")) throw "Unsupported browse.";
		});
		dialog.onCancel.add(() -> {
			if (step++ != 4) throw "The dialog canceled before the final request.";
			Sys.println("Lime native FileDialog passed");
			window.close();
		});
		var requested = false;
		final deadline = Sys.time() + 12;
		app.onUpdate.add(_ -> {
			if (Sys.time() > deadline) throw 'The dialog sequence stalled at step $step.';
			if (requested) return;
			requested = true;
			if (!dialog.browse(OPEN_DIRECTORY, null, root, "Directory Probe")) throw "Unsupported directory selection.";
		});
		app.exec();
		if (step != 5) throw 'The dialog sequence ended at step $step.';
		#elseif (js && html5)
		final dialog = new FileDialog();
		var cancellations = 0;
		var saved:String = null;
		dialog.onCancel.add(() -> cancellations++);
		dialog.onSave.add(path -> saved = path);
		if (dialog.browse() || dialog.open() || dialog.save(null) || cancellations != 3) throw "Unsupported requests must cancel.";
		final button = js.Browser.document.createButtonElement();
		button.textContent = "Save probe";
		button.onclick = _ -> {
			if (!dialog.save(bytes, null, "folder/dialog.txt", null, "text/plain") || saved != "dialog.txt") throw "Web download did not complete.";
			js.Browser.document.body.dataset.result = "passed";
		};
		js.Browser.document.body.appendChild(button);
		#end
	}
}
