package {
    import OpenPoint = openfl.geom.Point;
    import FlashPoint = flash.geom.Point;
    import OpenSprite = openfl.display.Sprite;
    import FlashSprite = flash.display.Sprite;
    import OpenStage = openfl.display.Stage;
    import FlashStage = flash.display.Stage;
    import Lib = openfl.Lib;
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
        }
    }
}
