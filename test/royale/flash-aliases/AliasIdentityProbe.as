package {
    import OpenPoint = openfl.geom.Point;
    import FlashPoint = flash.geom.Point;
    import OpenSprite = openfl.display.Sprite;
    import FlashSprite = flash.display.Sprite;
    import OpenStage = openfl.display.Stage;
    import FlashStage = flash.display.Stage;
    import Lib = openfl.Lib;
    import flash.display3D.Context3D;
    import flash.display3D.Context3DProgramType;
    import flash.geom.Matrix3D;
    import flash.utils.getQualifiedClassName;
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
            Lib.current.addChild(flashSprite);
            var openStage:OpenStage = Lib.current.stage;
            var flashStage:FlashStage = openStage;
            if (flashStage !== sprite.stage) throw new Error("Stage API identity");
            if (!window["verifyAliases"](openPoint, flashPoint, sprite, flashStage)) throw new Error("JS instanceof identity");
            checkNumericVectors();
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
    }
}
