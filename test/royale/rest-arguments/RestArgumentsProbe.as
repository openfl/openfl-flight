package {
    import flash.display.MovieClip;
    import flash.events.Event;
    import flash.events.EventDispatcher;
    import flash.events.NetStatusEvent;
    import flash.external.ExternalInterface;
    import flash.net.NetConnection;
    import flash.net.NetStream;
    import flash.net.SharedObject;
    import flash.system.Security;
    import flash.utils.clearInterval;
    import flash.utils.clearTimeout;
    import flash.utils.setInterval;
    import flash.utils.setTimeout;
    import OpenVector = openfl.Vector;

    public class RestArgumentsProbe {
        public function RestArgumentsProbe(host:Object) {
            var payload:Array = ["nested"];
            probeCalls(payload);
            probeVectors();
            probeExternal(host, payload);
            probeFrameScripts(host);
            probeMedia(host, payload);
            probeTimers(host, payload);
        }

        private function probeCalls(payload:Array):void {
            var receiver:Object = {id: 42};
            var fn:Function = function(...args):Array { return [this, args]; };
            var direct:Array = fn.call(receiver, 1, null, payload, 4, 5, 6);
            var applied:Array = fn.apply(receiver, [1, null, payload, 4, 5, 6]);
            check(direct[0] === receiver && applied[0] === receiver, "Function receiver");
            check(direct[1].length === 6 && direct[1][1] === null && direct[1][2] === payload, "Function.call");
            check(applied[1].length === 6 && applied[1][1] === null && applied[1][2] === payload, "Function.apply");

            var event:Event = new Event("ready", true, true);
            var formatted:String = event.formatToString("RestEvent", "type", "bubbles", "cancelable", "eventPhase", "target", "currentTarget");
            check(formatted.indexOf("currentTarget=") !== -1 && formatted.indexOf('type="ready"') !== -1, "Event.formatToString");
        }

        private function probeVectors():void {
            var array:Array = [];
            check(array.push(2, 3) === 2 && array.unshift(0, 1) === 4, "Array push/unshift");
            check(array.splice(2, 1, 8, 9)[0] === 2, "Array.splice");
            check(array.concat([6], [7]).join() === "0,1,8,9,3,6,7", "Array.concat");

            var builtin:Vector.<int> = new <int>[2, 3];
            builtin.push(4, 5);
            builtin.unshift(0, 1);
            check(builtin.splice(2, 1, 8, 9)[0] === 2, "Flash Vector.splice");
            check(builtin.concat(new <int>[6], new <int>[7]).join() === "0,1,8,9,3,4,5,6,7", "Flash Vector.concat");

            var open:OpenVector = new OpenVector();
            check(open.push(2, 3) === 2, "OpenFL Vector.push");
            open.unshift(0, 1);
            check(open.splice(2, 1, 8, 9)[0] === 2, "OpenFL Vector.splice");
            var suffix:OpenVector = new OpenVector();
            suffix.push(6, 7);
            var second:OpenVector = new OpenVector();
            second.push(10);
            var combined:OpenVector = open.concat(suffix, second);
            check(combined.length === 8 && combined[3] === 9 && combined[6] === 7 && combined[7] === 10, "OpenFL Vector.concat/unshift");
        }

        private function probeExternal(host:Object, payload:Array):void {
            var args:Array = ExternalInterface.call("restProbeHost.echo", "first", null, payload, 4, 5, 6);
            check(args.length === 7 && args[0] === host && args[2] === null && args[3] === payload && args[6] === 6,
                "ExternalInterface.call");
            check(ExternalInterface.call("restProbeHost.echo").length === 1, "ExternalInterface.call without arguments");
            ExternalInterface.addCallback("completeRest", function(value:*):Boolean { return value === payload; });
            check(host.element.completeRest(payload) === true, "ExternalInterface.addCallback");
        }

        private function probeFrameScripts(host:Object):void {
            var clip:MovieClip = new MovieClip();
            host.attachTimeline(clip);
            var calls:Array = [];
            clip.addFrameScript(0, function():void { calls.push(0); }, 1, function():void { calls.push(1); }, 2, function():void { calls.push(2); });
            clip.addFrameScript(1, null);
            host.runFrameScripts();
            check(calls.join() === "0,2", "MovieClip.addFrameScript");
        }

        private function probeMedia(host:Object, payload:Array):void {
            var status:String;
            var connection:NetConnection = new NetConnection();
            connection.addEventListener(NetStatusEvent.NET_STATUS, function(event:NetStatusEvent):void { status = event.info.code; });
            connection.connect(null, 1, 2, 3, 4, 5, 6);
            check(status === "NetConnection.Connect.Success", "NetConnection.connect for local playback");
            var stream:NetStream = new NetStream(connection);
            host.attachVideo(stream);
            stream.play("rest-probe.mp4", 1, 2, 3, 4, 5, 6);
            check(host.playedURL === "rest-probe.mp4", "NetStream.play");
            Security.allowDomain("a", "b", "c", "d", "e", "f");
            Security.allowInsecureDomain("a", "b", "c", "d", "e", "f");
            var shared:SharedObject = SharedObject.getLocal("rest_arguments_probe");
            host.observeSharedObject(shared);
            shared.send("method", null, payload, 4, 5, 6);
            var message:Array = host.sharedObjectArguments;
            check(message.length === 6 && message[0] === "method" && message[1] === null && message[2] === payload && message[5] === 6,
                "SharedObject.send");
        }

        private function probeTimers(host:Object, payload:Array):void {
            var pending:int = 2;
            var dispatcher:EventDispatcher = new EventDispatcher();
            var event:Event = new Event("ready");
            function done():void { if (--pending === 0) host.done(); }
            dispatcher.addEventListener("ready", function(received:Event):void {
                check(received === event, "setTimeout bound Event argument");
                done();
            });
            clearTimeout(setTimeout(function():void { throw new Error("clearTimeout"); }, 1));
            setTimeout(dispatcher.dispatchEvent, 1, event);
            var id:uint = setInterval(function(first:int, second:*, ...rest):void {
                clearInterval(id);
                check(first === 1 && second === null && rest.length === 4 && rest[0] === payload && rest[3] === 6, "setInterval");
                done();
            }, 1, 1, null, payload, 4, 5, 6);
        }

        private function check(result:Boolean, name:String):void {
            if (!result) throw new Error(name);
        }
    }
}
