import lime.net.oauth.OAuthClient;
import lime.net.oauth.OAuthConsumer;
import lime.net.oauth.OAuthSignatureMethod;
import lime.net.oauth.OAuthToken.AccessToken;
import lime.net.oauth.OAuthToken.OAuth1AccessToken;
import lime.net.oauth.OAuthToken.OAuth2AccessToken;
import lime.net.oauth.OAuthToken.RefreshToken;
import lime.net.oauth.OAuthToken.RequestToken;
import lime.net.oauth.OAuthVersion;

class LimeOAuthProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final consumer = new OAuthConsumer("consumer", "secret");
		final client = new OAuthClient(OAuthVersion.V1, consumer);
		if (client.consumer != consumer || consumer.key != "consumer" || consumer.secret != "secret" || Std.string(client.version) != "1.0")
			throw "OAuth client metadata differs.";
		client.version = OAuthVersion.V2;
		if (Std.string(client.version) != "2.0" || Std.string(OAuthSignatureMethod.HMAC_SHA1) != "HMAC-SHA1")
			throw "OAuth protocol identifiers differ.";
		if (!~/^[0-9a-f]{40}$/.match(client.generateNonce())) throw "The Lime nonce must be a SHA-1 hex string.";

		final request = new RequestToken("request", "request-secret");
		final access:AccessToken = new OAuth1AccessToken("access");
		final refresh = new RefreshToken("refresh");
		if (request.token != "request" || request.secret != "request-secret" || access.token != "access" || refresh.token != "refresh")
			throw "OAuth token values differ.";
		if (new OAuth1AccessToken("one", "one-secret").secret != "one-secret" || new OAuth1AccessToken("one").secret != null
			|| new OAuth2AccessToken("two", 900).expires != 900)
			throw "OAuth access token defaults differ.";
		final omittedExpiry = Std.string(new OAuth2AccessToken("two").expires);

		#if js
		js.Browser.document.body.dataset.oauthExpiry = omittedExpiry;
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println('PASS Lime OAuth metadata, nonce representation and token defaults, omitted expiry $omittedExpiry');
		#end
	}
}
