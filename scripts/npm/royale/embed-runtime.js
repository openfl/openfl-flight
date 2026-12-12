// Included inside the OpenFL browser package factory.
function installRoyaleEmbedRuntime(api) {
  const hasOwnProperty = Object.prototype.hasOwnProperty;
  Object.defineProperty(api, '__royaleHasOwnProperty', {
    value(receiver) {
      const method = receiver.hasOwnProperty;
      if (method !== hasOwnProperty) return key => Reflect.apply(method, receiver, [key]);
      return name => {
        const key = typeof name === 'symbol' ? name : String(name);
        if (hasOwnProperty.call(receiver, key)) return true;
        // AS3 counts fixed class traits even when Royale emits them on a prototype.
        if (receiver.ROYALE_CLASS_INFO == null && receiver.__class__ == null) return false;
        for (let proto = Object.getPrototypeOf(receiver); proto && proto !== Object.prototype; proto = Object.getPrototypeOf(proto)) {
          const reflect = Object.getOwnPropertyDescriptor(proto, 'ROYALE_REFLECTION_INFO')?.value;
          // Royale prefixes static trait names with a pipe.
          if (typeof reflect === 'function' && typeof key === 'string' && !key.startsWith('|')) {
            const traits = reflect.call(proto);
            if (['constants', 'variables', 'accessors', 'methods'].some(group => {
              const members = traits[group]?.();
              return members != null && hasOwnProperty.call(members, key) && (group !== 'methods' || members[key].type !== '');
            })) return true;
          }
          // OpenFL aliases provide native Haxe accessors without Royale reflection metadata.
          const descriptor = Object.getOwnPropertyDescriptor(proto, key);
          if (hasOwnProperty.call(proto, '__class__') && (descriptor?.get != null || descriptor?.set != null)) return true;
        }
        return false;
      };
    },
  });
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
