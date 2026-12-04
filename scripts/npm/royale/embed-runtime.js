// Included inside the OpenFL browser package factory.
function installRoyaleEmbedRuntime(api) {
  let nextClassId = 0;
  Object.defineProperty(api, '__royaleEmbeddedAsset', {
    value(kind, encoded, width, height, qualifiedName) {
      const data = Uint8Array.from(atob(encoded), character => character.charCodeAt(0));
      const { ByteArray, Endian } = api.utils;
      let Asset;
      switch (kind) {
        case 'binary':
          Asset = class ByteArrayAsset extends ByteArray {
            constructor() {
              super();
              this.writeBytes(ByteArray.fromArrayBuffer(data.buffer));
              this.endian = Endian.BIG_ENDIAN;
              this.position = 0;
            }
          };
          break;
        case 'bitmap': {
          const { Bitmap, BitmapData } = api.display;
          Asset = class BitmapAsset extends Bitmap {
            constructor() {
              const bitmapData = new BitmapData(width, height, true, 0);
              const pixels = ByteArray.fromArrayBuffer(data.buffer);
              pixels.endian = Endian.BIG_ENDIAN;
              bitmapData.setPixels(new api.geom.Rectangle(0, 0, width, height), pixels);
              super(bitmapData);
            }
          };
          break;
        }
        case 'sound':
          Asset = class SoundAsset extends api.media.Sound {
            constructor() {
              super();
              this.loadCompressedDataFromByteArray(ByteArray.fromArrayBuffer(data.buffer), data.byteLength);
            }
          };
          break;
        default:
          throw new Error('Unknown Royale embed kind: ' + kind);
      }
      const base = Object.getPrototypeOf(Asset);
      const qName = qualifiedName || `openfl.royale.${Asset.name}$${++nextClassId}`;
      const name = qName.slice(qName.lastIndexOf('.') + 1);
      const interfaces = base.prototype.ROYALE_CLASS_INFO?.interfaces ?? base.__interfaces__ ?? [];
      Object.defineProperty(Asset.prototype, 'ROYALE_CLASS_INFO', {
        value: { names: [{ name, qName, kind: 'class', isDynamic: false, isFinal: false }], interfaces },
      });
      Object.defineProperty(Asset, 'superClass_', { value: base.prototype });
      return Asset;
    },
  });
  return api;
}
