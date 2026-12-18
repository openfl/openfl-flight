package {
    import openfl.Lib;
    import flash.text.Font;
    import flash.text.FontStyle;
    import flash.text.FontType;
    import flash.text.TextField;
    import flash.text.TextFormat;

    public class EmbeddedFontProbe {
        [Embed(source="../../../openfl/assets/fonts/NotoMono-Regular.ttf", fontName="Royale Mono",
            mimeType="application/x-font-truetype", embedAsCFF="false", unicodeRange="U+0041-005A")]
        private static const embedded:Class;

        [Embed(source="../../../openfl/assets/fonts/NotoSerif-Regular.ttf", fontName="Royale Serif",
            mimeType="application/x-font", embedAsCFF="true", fontWeight="bold", fontStyle="italic")]
        private static const cff:Class;

        public static function run():void {
            var face:Font = new embedded() as Font;
            var cffFace:Font = new cff() as Font;
            if (face == null || face.fontName != "Royale Mono" || face.fontStyle != FontStyle.REGULAR
                || face.fontType != FontType.EMBEDDED || cffFace == null || cffFace.fontName != "Royale Serif"
                || cffFace.fontStyle != FontStyle.BOLD_ITALIC || cffFace.fontType != FontType.EMBEDDED_CFF)
                throw new Error("Embedded font metadata");

            var field:TextField = new TextField();
            field.width = 120;
            field.height = 40;
            field.embedFonts = true;
            field.defaultTextFormat = new TextFormat("Royale Mono", 24, 0xFF0000);
            field.text = "ABCD";
            Lib.current.addChild(field);
            Font.registerFont(embedded);
            var found:Boolean = false;
            for each (var registered:Font in Font.enumerateFonts(false))
                if (registered.fontName == face.fontName && registered.fontType == face.fontType) found = true;
            if (!found) throw new Error("Embedded font registration");

            if (field.textWidth <= 0) throw new Error("Embedded face has no advance");
        }
    }
}
