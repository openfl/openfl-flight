package {
    import flash.display.Bitmap;
    import flash.events.Event;
    import flash.events.IOErrorEvent;
    import flash.media.Sound;
    import flash.utils.ByteArray;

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
            var xmlBytes:ByteArray = new xmlAsset() as ByteArray;
            var binary:ByteArray = new binaryAsset() as ByteArray;
            if (xmlBytes == null || xmlBytes.position != 0 || xmlBytes.readUTFBytes(xmlBytes.length) != "<atlas />\n"
                || binary == null || binary.length != 6 || binary.readUTFBytes(3) != "ATF")
                throw new Error("ByteArray embed bytes");
            binary.position = 0;
            binary.writeByte(0);
            if ((new binaryAsset() as ByteArray).readUnsignedByte() != 65)
                throw new Error("Embedded instances share writable bytes");

            verifyRedBitmap(new pngAsset() as Bitmap, 0);
            verifyRedBitmap(new jpgAsset() as Bitmap, 3);
            verifyRedBitmap(new gifAsset() as Bitmap, 0);

            var sound:Sound = new mp3Asset() as Sound;
            if (sound == null) throw new Error("Sound embed class identity");
            sound.addEventListener(Event.COMPLETE, function(event:Event):void {
                if (sound.length <= 0) throw new Error("Embedded MP3 duration");
                window["finishAssetEmbedding"]();
            });
            sound.addEventListener(IOErrorEvent.IO_ERROR, function(event:IOErrorEvent):void {
                throw new Error("Could not decode embedded MP3: " + event.text);
            });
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
