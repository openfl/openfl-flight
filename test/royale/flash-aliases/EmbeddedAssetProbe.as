package {
    import flash.display.Bitmap;
    import flash.events.Event;
    import flash.events.IOErrorEvent;
    import flash.media.Sound;
    import flash.utils.ByteArray;
    import flash.utils.describeType;
    import flash.utils.getQualifiedClassName;
    import flash.utils.getQualifiedSuperclassName;

    public class EmbeddedAssetProbe {
        [Embed(source="assets/atlas.xml", mimeType="application/octet-stream")]
        private static const xmlAsset:Class;

        [Embed(source="assets/binary.atf", mimeType="application/octet-stream")]
        private static const binaryAsset:Class;

        [Embed(source="assets/red.png")]
        private const pngAsset:Class;

        [Embed(source="assets/red.jpg")]
        private static const jpgAsset:Class;

        [Embed(source="assets/red.gif")]
        private static const gifAsset:Class;

        [Embed(source="assets/silence.mp3")]
        private static const mp3Asset:Class;

        public function run():void {
            var xmlBytes:* = new xmlAsset();
            var binary:* = new binaryAsset();
            if (!(xmlBytes is ByteArray) || !(binary is ByteArray))
                throw new Error("ByteArray embed class identity");
            verifyClass(xmlAsset, xmlBytes, ByteArray);
            verifyClass(binaryAsset, binary, ByteArray);
            if (getQualifiedClassName(xmlAsset) == getQualifiedClassName(binaryAsset))
                throw new Error("Embedded classes lost their individual names");
            if (xmlBytes == null || xmlBytes.position != 0 || xmlBytes.readUTFBytes(xmlBytes.length) != "<atlas />\n"
                || binary == null || binary.length != 6 || binary.readUTFBytes(3) != "ATF")
                throw new Error("ByteArray embed bytes");
            binary.position = 0;
            binary.writeByte(0);
            if ((new binaryAsset() as ByteArray).readUnsignedByte() != 65)
                throw new Error("Embedded instances share writable bytes");

            var png:* = new pngAsset();
            var jpg:* = new jpgAsset();
            var gif:* = new gifAsset();
            if (!(png is Bitmap) || !(jpg is Bitmap) || !(gif is Bitmap))
                throw new Error("Bitmap embed class identity");
            verifyClass(pngAsset, png, Bitmap);
            verifyClass(jpgAsset, jpg, Bitmap);
            verifyClass(gifAsset, gif, Bitmap);
            verifyRedBitmap(png, 0);
            verifyRedBitmap(jpg, 3);
            verifyRedBitmap(gif, 0);

            var sound:* = new mp3Asset();
            if (!(sound is Sound)) throw new Error("Sound embed class identity");
            verifyClass(mp3Asset, sound, Sound);
            sound.addEventListener(Event.COMPLETE, function(event:Event):void {
                if (sound.length <= 0) throw new Error("Embedded MP3 duration");
                window["finishAssetEmbedding"]();
            });
            sound.addEventListener(IOErrorEvent.IO_ERROR, function(event:IOErrorEvent):void {
                throw new Error("Could not decode embedded MP3: " + event.text);
            });
        }

        private function verifyClass(embedded:*, instance:*, base:Class):void {
            if (!(embedded is Class)) throw new Error("Embedded constructor is not a Class");
            var name:String = getQualifiedClassName(embedded);
            var baseName:String = getQualifiedClassName(base);
            if (!name || name == baseName || getQualifiedClassName(instance) != name
                || getQualifiedSuperclassName(embedded) != baseName
                || getQualifiedSuperclassName(instance) != baseName)
                throw new Error("Embedded class or base class name: " + name + ", " + baseName);

            var description:XML = describeType(embedded);
            var factory:XML = description.child("factory")[0];
            var instanceDescription:XML = describeType(instance);
            if (String(description.@name) != name || String(factory.@type) != name
                || String(factory.child("extendsClass")[0].@type) != baseName
                || String(instanceDescription.@name) != name || String(instanceDescription.@base) != baseName)
                throw new Error("Embedded reflection traits: " + name);
        }

        private function verifyRedBitmap(bitmap:Bitmap, tolerance:uint):void {
            if (bitmap == null || bitmap.width != 2 || bitmap.height != 1
                || bitmap.bitmapData.width != 2 || bitmap.bitmapData.height != 1)
                throw new Error("Bitmap embed must have its dimensions at construction");
            var color:uint = bitmap.bitmapData.getPixel(1, 0);
            if (255 - (color >> 16) > tolerance || ((color >> 8) & 255) > tolerance || (color & 255) > tolerance)
                throw new Error("Bitmap embed must have its red pixels at construction: " + color);
        }
    }
}
