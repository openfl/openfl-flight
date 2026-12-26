package lime._internal.flight;

#if (hl || cpp)
import sys.thread.Mutex;

/** Process-wide HTTP cookies kept in memory for the native application session. **/
@:noCompletion
class NativeCookieJar
{
	private static inline var MAX_COOKIES = 3000;
	private static final mutex = new Mutex();
	private static final cookies:Array<StoredCookie> = [];

	public static function receive(host:String, requestPath:String, secure:Bool, header:String):Void
	{
		var now = Date.now().getTime();
		var cookie = parse(host, requestPath, secure, header, now);
		if (cookie == null) return;

		mutex.acquire();
		removeExpired(now);
		if (!secure)
		{
			for (previous in cookies)
			{
				if (previous.secure && previous.name == cookie.name && pathMatches(cookie.path, previous.path)
					&& (domainMatches(cookie.domain, previous.domain) || domainMatches(previous.domain, cookie.domain)))
				{
					mutex.release();
					return;
				}
			}
		}

		var index = 0;
		while (index < cookies.length)
		{
			var previous = cookies[index];
			if (previous.name == cookie.name && previous.domain == cookie.domain && previous.path == cookie.path) break;
			index++;
		}
		if (cookie.expiresAt != null && cookie.expiresAt <= now)
		{
			if (index < cookies.length) cookies.splice(index, 1);
		}
		else
		{
			cookies[index] = cookie;
			if (cookies.length > MAX_COOKIES) cookies.shift();
		}
		mutex.release();
	}

	public static function header(host:String, path:String, secure:Bool):Null<String>
	{
		var matches:Array<StoredCookie> = [];
		mutex.acquire();
		removeExpired(Date.now().getTime());
		for (cookie in cookies)
		{
			if ((!cookie.secure || secure) && pathMatches(path, cookie.path)
				&& (cookie.hostOnly ? host == cookie.domain : domainMatches(host, cookie.domain)))
			{
				// Insertion preserves creation order for cookies with equal paths.
				var index = matches.length;
				while (index > 0 && matches[index - 1].path.length < cookie.path.length) index--;
				matches.insert(index, cookie);
			}
		}
		mutex.release();
		if (matches.length == 0) return null;
		return [for (cookie in matches) cookie.name + "=" + cookie.value].join("; ");
	}

	private static function parse(host:String, requestPath:String, secure:Bool, header:String, now:Float):Null<StoredCookie>
	{
		if (header == null || header.length > 4096) return null;
		var parts = header.split(";");
		var pair = parts.shift();
		var separator = pair.indexOf("=");
		if (separator <= 0) return null;
		var name = StringTools.trim(pair.substring(0, separator));
		var value = StringTools.trim(pair.substr(separator + 1));
		if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(name)) return null;

		var quoted = value.length > 1 && value.charAt(0) == '"' && StringTools.endsWith(value, '"');
		var content = quoted ? value.substring(1, value.length - 1) : value;
		if (~/[^\x21\x23-\x2B\x2D-\x3A\x3C-\x5B\x5D-\x7E]/.match(content)) return null;

		var domain = host;
		var hostOnly = true;
		var defaultPath = requestPath.substring(0, requestPath.lastIndexOf("/"));
		if (defaultPath == "") defaultPath = "/";
		var path = defaultPath;
		var explicitRoot = false;
		var secureOnly = false;
		var expiresAt:Null<Float> = null;
		var maxAge:Null<Float> = null;
		for (part in parts)
		{
			var equals = part.indexOf("=");
			var key = StringTools.trim(equals == -1 ? part : part.substring(0, equals)).toLowerCase();
			var attribute = equals == -1 ? "" : StringTools.trim(part.substr(equals + 1));
			switch (key)
			{
				case "domain" if (attribute != ""):
					domain = attribute.toLowerCase();
					if (StringTools.startsWith(domain, ".")) domain = domain.substr(1);
					hostOnly = false;
				case "path":
					path = StringTools.startsWith(attribute, "/") ? attribute : defaultPath;
					explicitRoot = attribute == "/";
				case "secure":
					secureOnly = true;
				case "expires":
					var parsed = parseDate(attribute);
					if (parsed != null) expiresAt = parsed;
				case "max-age":
					if (~/^-?[0-9]+$/.match(attribute)) maxAge = Std.parseFloat(attribute);
				default:
			}
		}

		if (!hostOnly && (!~/^[a-z0-9_-]+(\.[a-z0-9_-]+)*$/.match(domain) || !domainMatches(host, domain))) return null;
		if (secureOnly && !secure) return null;
		if (StringTools.startsWith(name, "__Secure-") && !secureOnly) return null;
		if (StringTools.startsWith(name, "__Host-") && (!secureOnly || !hostOnly || !explicitRoot)) return null;
		if (!hostOnly && PublicSuffixList.isPublicSuffix(domain))
		{
			if (domain != host) return null;
			hostOnly = true;
		}
		if (maxAge != null) expiresAt = now + Math.min(maxAge, 253402300799.0) * 1000;
		return {name: name, value: value, domain: domain, hostOnly: hostOnly, path: path, secure: secureOnly, expiresAt: expiresAt};
	}

	private static function domainMatches(host:String, domain:String):Bool
	{
		return host == domain || (domain.indexOf(".") != -1 && !~/^[0-9.]+$/.match(host) && StringTools.endsWith(host, "." + domain));
	}

	private static function pathMatches(request:String, cookie:String):Bool
	{
		return request == cookie || (StringTools.startsWith(request, cookie)
			&& (StringTools.endsWith(cookie, "/") || request.charAt(cookie.length) == "/"));
	}

	private static function removeExpired(now:Float):Void
	{
		var index = cookies.length;
		while (index > 0)
		{
			var cookie = cookies[--index];
			if (cookie.expiresAt != null && cookie.expiresAt <= now) cookies.splice(index, 1);
		}
	}

	// HTTP cookie dates use UTC and allow the older HTTP date spellings.
	private static function parseDate(value:String):Null<Float>
	{
		var hour = -1;
		var minute = -1;
		var second = -1;
		var day = -1;
		var month = -1;
		var year = -1;
		var time = ~/^([0-9]{1,2}):([0-9]{1,2}):([0-9]{1,2})$/;
		var months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
		for (token in ~/[\x09\x20-\x2F\x3B-\x40\x5B-\x60\x7B-\x7E]+/g.split(value.toLowerCase()))
		{
			if (hour == -1 && time.match(token))
			{
				hour = Std.parseInt(time.matched(1));
				minute = Std.parseInt(time.matched(2));
				second = Std.parseInt(time.matched(3));
			}
			else if (day == -1 && ~/^[0-9]{1,2}$/.match(token))
			{
				day = Std.parseInt(token);
			}
			else if (month == -1 && token.length >= 3 && months.contains(token.substr(0, 3)))
			{
				month = months.indexOf(token.substr(0, 3));
			}
			else if (year == -1 && ~/^[0-9]{2,4}$/.match(token))
			{
				year = Std.parseInt(token);
			}
		}

		if (year >= 70 && year <= 99) year += 1900;
		if (year >= 0 && year <= 69) year += 2000;
		if (year < 1601 || month == -1 || day < 1 || hour < 0 || hour > 23 || minute > 59 || second > 59) return null;
		var daysInMonth = [31, leapYears(year) > leapYears(year - 1) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
		if (day > daysInMonth[month]) return null;
		var days = 365.0 * (year - 1970) + leapYears(year - 1) - leapYears(1969) + day - 1;
		for (index in 0...month) days += daysInMonth[index];
		return (((days * 24 + hour) * 60 + minute) * 60 + second) * 1000;
	}

	private static function leapYears(year:Int):Int
	{
		return Std.int(year / 4) - Std.int(year / 100) + Std.int(year / 400);
	}
}

private typedef StoredCookie =
{
	var name:String;
	var value:String;
	var domain:String;
	var hostOnly:Bool;
	var path:String;
	var secure:Bool;
	var expiresAt:Null<Float>;
}
#end
