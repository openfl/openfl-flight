::if SET_OPENFL_FLIGHT_ESM_TEMPLATE::::SOURCE_FILE::
::if embeddedLibraries::::foreach embeddedLibraries::
::__current__::::end::::end::
::else::var $lime_init = (function ($hx_exports, $global) { "use strict"; var $hx_script = (function (exports, global) { ::SOURCE_FILE::
});::if false::
/*
	Don't insert or remove any line breaks in the code above this line!

	::SOURCE_FILE:: must start on the first line.

	Breakpoints in debug builds won't work if this file's line numbers don't
	match the .js.map file's expected line numbers exactly.

	Additionally, the }); after ::SOURCE_FILE:: must appear on the next line
	to avoid it getting ignored in a // comment at the end of ::SOURCE_FILE::.
*/
::end::
	if (typeof self !== "undefined" && self.constructor.name.includes("Worker")) {
		// No need for exports in a worker context, just initialize statics.
		$hx_script({}, $global);
	} else {
		$hx_exports.lime = $hx_exports.lime || {};
		$hx_exports.lime.$scripts = $hx_exports.lime.$scripts || {};
		$hx_exports.lime.$scripts["::APP_FILE::"] = $hx_script;
		$hx_exports.lime.embed = function (projectName) {
			var exports = {};
			var script = $hx_exports.lime.$scripts[projectName];
			if (!script) throw Error("Cannot find project name \"" + projectName + "\"");
			script(exports, $global);
			for (var key in exports) $hx_exports[key] = $hx_exports[key] || exports[key];
			var lime = exports.lime || window.lime;
			if (lime && lime.embed && this !== lime.embed) lime.embed.apply(lime, arguments);
			return exports;
		};
	}

	if (typeof define === "function" && define.amd) {
		define([], function () { return $hx_exports.lime; });
		define.__amd = define.amd;
		define.amd = null;
	}
})

$lime_init(typeof exports !== "undefined" ? exports : typeof define === "function" && define.amd ? {} : typeof window !== "undefined" ? window : typeof self !== "undefined" ? self : this,
typeof window !== "undefined" ? window : typeof global !== "undefined" ? global : typeof self !== "undefined" ? self : this);

::if embeddedLibraries::::foreach embeddedLibraries::
::__current__::::end::::end::

if (typeof define === "function" && define.__amd) {
	define.amd = define.__amd;
	delete define.__amd;
}

/*! Lime HTML5 output template
MIT License
===========

Copyright (c) 2013-2025 Joshua Granick and other Lime contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*/
::end::
