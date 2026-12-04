// Included inside the OpenFL browser package factory.
function installRoyaleEmbedRuntime(api) {
  Object.defineProperty(api, '__royaleEmbeddedAsset', {
    value(kind, encoded, width, height) {
      const data = Uint8Array.from(atob(encoded), character => character.charCodeAt(0));
      const { ByteArray, Endian } = api.utils;
      switch (kind) {
        case 'binary':
          return class ByteArrayAsset extends ByteArray {
            constructor() {
              super();
              this.writeBytes(ByteArray.fromArrayBuffer(data.buffer));
              this.endian = Endian.BIG_ENDIAN;
              this.position = 0;
            }
          };
        case 'bitmap': {
          const { Bitmap, BitmapData } = api.display;
          return class BitmapAsset extends Bitmap {
            constructor() {
              const bitmapData = new BitmapData(width, height, true, 0);
              const pixels = ByteArray.fromArrayBuffer(data.buffer);
              pixels.endian = Endian.BIG_ENDIAN;
              bitmapData.setPixels(new api.geom.Rectangle(0, 0, width, height), pixels);
              super(bitmapData);
            }
          };
        }
        case 'sound':
          return class SoundAsset extends api.media.Sound {
            constructor() {
              super();
              this.loadCompressedDataFromByteArray(ByteArray.fromArrayBuffer(data.buffer), data.byteLength);
            }
          };
        default:
          throw new Error('Unknown Royale embed kind: ' + kind);
      }
    },
  });
  return api;
}
