package {
    import OpenPoint = openfl.geom.Point;
    import FlashPoint = flash.geom.Point;
    import OpenSprite = openfl.display.Sprite;
    import FlashSprite = flash.display.Sprite;
    import OpenStage = openfl.display.Stage;
    import FlashStage = flash.display.Stage;
    import FlashEvent = flash.events.Event;
    import FlashGraphicsPath = flash.display.GraphicsPath;
    import OpenVector = openfl.Vector;
    import Lib = openfl.Lib;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DProgramType;
    import flash.geom.Matrix3D;
    import flash.errors.IllegalOperationError;
    import flash.utils.getQualifiedClassName;
    import flash.utils.getDefinitionByName;
    import flash.utils.ByteArray;
    import flash.utils.Endian;
    import reflection.RoyaleNamedProbe;
    import flash.utils.describeType;
    public class AliasIdentityProbe {
        public function AliasIdentityProbe() {
            var openPoint:OpenPoint = new OpenPoint(2, 3);
            var flashPoint:FlashPoint = new FlashPoint(4, 5);
            var independentOpenPoint:OpenPoint = openPoint;
            var independentFlashPoint:FlashPoint = flashPoint;
            openPoint = flashPoint;
            flashPoint = independentOpenPoint;
            var fromOpen:Object = flashPoint;
            var fromFlash:Object = openPoint;
            if (!(fromOpen is FlashPoint) || !(fromFlash is OpenPoint)
                || (fromOpen as FlashPoint) !== independentOpenPoint
                || (fromFlash as OpenPoint) !== independentFlashPoint
                || FlashPoint(fromOpen) !== independentOpenPoint
                || OpenPoint(fromFlash) !== independentFlashPoint) throw new Error("AS3 type identity");
            var qualifiedPoint:flash.geom.Point = new openfl.geom.Point();
            if (!(qualifiedPoint is OpenPoint)) throw new Error("Qualified AS3 alias");
            var openVector:Vector.<OpenPoint> = new Vector.<FlashPoint>();
            var flashVector:Vector.<FlashPoint> = openVector;
            flashVector.push(openPoint);
            var points:Array = [openPoint, flashPoint];
            if (flashVector[0] !== points[0]) throw new Error("Vector and Array identity");
            if (getQualifiedClassName(independentFlashPoint) != getQualifiedClassName(independentOpenPoint)
                || String(describeType(independentFlashPoint)) != String(describeType(independentOpenPoint)))
                throw new Error("Reflection identity");
            var sprite:OpenSprite = new AliasSprite();
            var flashSprite:FlashSprite = sprite;
            if (getQualifiedClassName(flashSprite) != "AliasSprite" || getQualifiedClassName(AliasSprite) != "AliasSprite")
                throw new Error("Royale constructor and instance class names");
            Lib.current.addChild(flashSprite);
            var openStage:OpenStage = Lib.current.stage;
            var flashStage:FlashStage = openStage;
            if (flashStage !== sprite.stage) throw new Error("Stage API identity");
            if (!window["verifyAliases"](openPoint, flashPoint, sprite, flashStage)) throw new Error("JS instanceof identity");
            checkStageAndPath(flashStage, flashSprite);
            checkNumericVectors();
            EmbeddedFontProbe.run();
            checkFlashBuiltins();
            checkFlashByteArray();
            AccessorLeaf.run();
            E4XIterationProbe.run();
            if (!(DictionaryProbe is Class)) throw new Error("Dictionary probe was not linked");
            if (window["checkRoyaleReflection"]) checkRoyaleReflection();
            new EmbeddedAssetProbe().run();
        }

        private function checkFlashByteArray():void {
            var compressed:ByteArray = new ByteArray();
            if (compressed.endian !== Endian.BIG_ENDIAN) throw new Error("Flash byte-order default");
            var words:Vector.<uint> = new <uint>[0x789c6360, 0x2e484c01, 0x00028701, 0x39000000];
            for (var i:int = 0; i < words.length; ++i) compressed.writeUnsignedInt(words[i]);
            compressed.uncompress();
            if (compressed.position !== 0 || compressed.readUTF() !== "pad" || compressed.bytesAvailable !== 0)
                throw new Error("Compressed uint words with alignment padding");
        }

        private function checkRoyaleReflection():void {
            var name:String = getQualifiedClassName(new RoyaleNamedProbe());
            if (name == null || name.replace("::", ".") != "reflection.RoyaleNamedProbe"
                || getQualifiedClassName(RoyaleNamedProbe) != name
                || getDefinitionByName("reflection.RoyaleNamedProbe") !== RoyaleNamedProbe
                || getDefinitionByName("reflection::RoyaleNamedProbe") !== RoyaleNamedProbe)
                throw new Error("Royale class name and definition identity");

            // Compare the normalized E4X traits with the ActionScript describeType schema.
            var describe:Function = describeType;
            var description:XML = describe(RoyaleNamedProbe);
            if (!(flash.utils.describeType(RoyaleNamedProbe) is XML))
                throw new Error("Qualified Flash reflection alias");
            if (!(description is XML) || String(description.@name) != "reflection::RoyaleNamedProbe"
                || String(description.@base) != "Class" || String(description.@isStatic) != "true"
                || String(description.@isDynamic) != "true" || String(description.@isFinal) != "true"
                || description.toXMLString().indexOf("<factory ") < 0)
                throw new Error("Flash XML class traits");

            var constants:XMLList = description.child("constant");
            var constantTypes:Object = {};
            for (var index:int = 0; index < constants.length(); index++) {
                var constant:XML = constants[index];
                constantTypes[String(constant.@name)] = String(constant.@type);
            }
            if (constants.length() != 2 || constantTypes.PlayerArt != "Class" || constantTypes.Answer != "int"
                || "Secret" in constantTypes)
                throw new Error("Public reflected constants");

            var factory:XML = description.child("factory")[0];
            if (String(factory.@type) != "reflection::RoyaleNamedProbe"
                || String(factory.child("metadata")[0].child("arg")[0].@value) != "document")
                throw new Error("Flash XML instance factory and class metadata");
            var instance:XML = describe(new RoyaleNamedProbe());
            if (String(instance.@isStatic) != "false" || String(instance.@isDynamic) != "false"
                || String(instance.@isFinal) != "true" || instance.child("constant").length() != 0)
                throw new Error("Flash XML final instance traits");
            var accessor:XML = findTrait(factory.child("accessor"), "caption");
            var method:XML = findTrait(factory.child("method"), "sample");
            if (accessor == null || String(accessor.@access) != "readonly" || String(accessor.@type) != "String"
                || String(accessor.child("metadata")[0].@name) != "Inspect")
                throw new Error("Flash XML accessor traits");
            if (method == null || String(method.@returnType) != "String"
                || String(method.@declaredBy) != "reflection::RoyaleNamedProbe"
                || String(method.child("parameter")[1].@optional) != "true")
                throw new Error("Flash XML method traits");
        }

        private function findTrait(traits:XMLList, name:String):XML {
            for (var index:int = 0; index < traits.length(); index++) {
                var trait:XML = traits[index];
                if (String(trait.@name) == name) return trait;
            }
            return null;
        }

        private function checkFlashBuiltins():void {
            var generic:Error = new Error("generic", 10);
            var argument:Error = new ArgumentError("argument");
            var operation:Error = new IllegalOperationError("operation");
            if (generic.errorID != 10 || argument.errorID != 0 || operation.errorID != 0
                || !(argument is Error) || !(operation is Error)) throw new Error("Flash Error hierarchy");
            var matches:Array = /b(c)/.exec("abc");
            if (matches.length != 2 || matches[0] != "bc" || matches[1] != "c"
                || matches.index != 1 || matches.input != "abc") throw new Error("Flash RegExp result");
        }

        private function checkNumericVectors():void {
            var constants:Vector.<Number> = new <Number>[1.25, -2.5, 3.75, 4.5, 8, 9, 10, 11];
            var context:Context3D = window["createVectorProbeContext"]();
            context.setProgramConstantsFromVector(Context3DProgramType.VERTEX, 2, constants, 1);
            context.setProgramConstantsFromVector(Context3DProgramType.FRAGMENT, 3, constants);
            if (constants.join(",") != "1.25,-2.5,3.75,4.5,8,9,10,11" || !window["verifyVectorRegisters"](context))
                throw new Error("Native Vector shader constants and register offsets");

            var matrix:Matrix3D = new Matrix3D();
            matrix.appendTranslation(7, -2, 4);
            var destination:Vector.<Number> = new Vector.<Number>(19, true);
            destination[0] = 96;
            destination[1] = 97;
            destination[18] = 98;
            matrix.copyRawDataTo(destination, 2, true);
            if (destination.join(",") != "96,97,1,0,0,7,0,1,0,-2,0,0,1,4,0,0,0,1,98")
                throw new Error("Transposed Matrix3D copy into a native Vector");
            matrix.copyRawDataTo(destination, 2);
            if (destination.join(",") != "96,97,1,0,0,0,0,1,0,0,0,0,1,0,7,-2,4,1,98")
                throw new Error("Matrix3D copy into a native Vector");
            var source:Vector.<Number> = destination.slice(0, 18);
            var copy:Matrix3D = new Matrix3D();
            copy.copyRawDataFrom(source, 2);
            destination[14] = 0;
            copy.copyRawDataTo(destination, 2);
            if (destination[14] != 7 || destination[15] != -2 || destination[16] != 4)
                throw new Error("Matrix3D copy from a native Vector");
        }

        private function checkStageAndPath(flashStage:FlashStage, sprite:FlashSprite):void {
            flashStage.color = 0x112233;
            var stageColor:uint = flashStage.color;
            if ((stageColor & 0xffffff) != 0x112233 || flashStage.browserZoomFactor != 1
                || FlashEvent.BROWSER_ZOOM_CHANGE != "browserZoomChange") throw new Error("Stage zoom and color API");

            sprite.graphics.beginFill(0x112233);
            sprite.graphics.moveTo(2.5, 3.5);
            sprite.graphics.lineTo(4.5, 5.5);
            sprite.graphics.endFill();
            var drawing:OpenVector = sprite.graphics.readGraphicsData();
            var path:FlashGraphicsPath;
            for (var index:int = 0; index < drawing.length; index++) {
                path = drawing[index] as FlashGraphicsPath;
                if (path) break;
            }
            if (!path) throw new Error("GraphicsPath reflection");
            var openCoordinates:OpenVector = path.data;
            var coordinates:Vector.<Number> = path.data;
            if (coordinates.length < 4 || coordinates[0] != 2.5 || coordinates[3] != 5.5)
                throw new Error("GraphicsPath numeric coordinates");
            coordinates[2] = 6.5;
            if (openCoordinates !== path.data || openCoordinates[2] != 4.5)
                throw new Error("GraphicsPath OpenFL vector was changed by the AS3 conversion");
            path.data = coordinates;
            var assignedCoordinates:Vector.<Number> = path.data;
            path.lineTo(8.5, 9.5);
            if (assignedCoordinates !== coordinates || assignedCoordinates[2] != 6.5
                || assignedCoordinates[assignedCoordinates.length - 1] != 9.5)
                throw new Error("GraphicsPath accepts native AS3 vector data");
        }
    }
}
