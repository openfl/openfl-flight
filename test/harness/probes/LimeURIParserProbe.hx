import lime.net.URIParser;

class LimeURIParserProbe
{
	static function main():Void
	{
		final source = "https://user:pass@example.test:8443/path/file.txt?flag&a=one&a=%20#part/1";
		final uri = new URIParser(source);
		final parts = [uri.source, uri.protocol, uri.authority, uri.userInfo, uri.user, uri.password, uri.host, uri.port, uri.relative, uri.path,
			uri.directory, uri.file, uri.query, uri.anchor];
		final expected = [source, "https", "user:pass@example.test:8443", "user:pass", "user", "pass", "example.test", "8443",
			"/path/file.txt?flag&a=one&a=%20#part/1", "/path/file.txt", "/path/", "file.txt", "flag&a=one&a=%20", "part/1"];
		if (parts.join("|") != expected.join("|")) throw "URI components changed.";
		if (uri.queryArray.map(pair -> pair.k + "=" + pair.v).join("&") != "flag=&a=one&a=%20")
			throw "Duplicate query keys, encoded values or flags changed.";
		final relative = new URIParser("../assets/readme.txt");
		if (relative.protocol != null || relative.host != null || relative.directory != "../assets/" || relative.file != "readme.txt")
			throw "Relative URI components changed.";
		#if html5
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime URI components, duplicate query keys and relative paths");
		#end
	}
}
