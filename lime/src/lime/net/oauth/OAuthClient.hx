package lime.net.oauth;

import haxe.crypto.Sha1;

class OAuthClient
{
	public var version:OAuthVersion;
	public var consumer:OAuthConsumer;

	public function new(version:OAuthVersion, consumer:OAuthConsumer)
	{
		this.version = version;
		this.consumer = consumer;
	}

	public function generateNonce():String
	{
		return Sha1.encode(Std.string(Math.random()));
	}
}
