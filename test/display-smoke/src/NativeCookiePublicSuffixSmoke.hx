import openfl.net._internal.NativeCookieJar;

class NativeCookiePublicSuffixSmoke
{
	static function main():Void
	{
		reject("tenant.co.uk", "co.uk");
		reject("tenant.github.io", "github.io");
		reject("tenant.blogspot.com", "blogspot.com");
		reject("shop.alice.ck", "alice.ck");
		reject("shop.kyoto.kawasaki.jp", "kyoto.kawasaki.jp");
		reject("site.xn--p1ai", "xn--p1ai");

		accept("www.example.co.uk", "example.co.uk", "shop.example.co.uk");
		accept("www.example.github.io", "example.github.io", "shop.example.github.io");
		accept("x.www.ck", "www.ck", "y.www.ck");
		accept("x.city.kawasaki.jp", "city.kawasaki.jp", "y.city.kawasaki.jp");

		NativeCookieJar.receive("github.io", "/", true, "direct=value; Domain=github.io");
		if (NativeCookieJar.header("github.io", "/", true) != "direct=value") throw "A cookie on the exact public-suffix host should be host-only.";
		if (NativeCookieJar.header("unrelated.github.io", "/", true) != null) throw "A host-only cookie leaked to a subdomain.";
		Sys.println("PASS native cookie domain scoping with ICANN, private, wildcard, exception and A-label rules");
	}

	static function reject(origin:String, domain:String):Void
	{
		NativeCookieJar.receive(origin, "/", true, 'rejected=value; Domain=$domain');
		if (NativeCookieJar.header(origin, "/", true) != null) throw 'Accepted a public-suffix domain cookie for $domain';
	}

	static function accept(origin:String, domain:String, receiver:String):Void
	{
		NativeCookieJar.receive(origin, "/", true, 'accepted=value; Domain=$domain');
		if (NativeCookieJar.header(receiver, "/", true) != "accepted=value") throw 'Lost a domain cookie for $domain';
	}
}
