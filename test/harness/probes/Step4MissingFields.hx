#if (flight >= "0.6.0")
/** Compile-only negative probes. None of these field/option accesses is executed. */
class Step4MissingFields {
    #if probe_bitmap_metadata
    static function probe(bitmap:flight.Bitmap):Void {
        var width = bitmap.width;
        var height = bitmap.height;
        var pixels = bitmap.data;
        var version = bitmap.version;
        var alphaType = bitmap.alphaType;
    }
    #elseif probe_texture_options
    static function probe():Void {
        var options:flight.CreateTextureOptions = {source: null};
    }
    #elseif probe_texture_projection
    static function probe(texture:flight.Texture2D):Void {
        var generic:flight.Texture = texture;
    }
    #elseif probe_font_family
    static function probe(font:flight.FontResource):Void {
        font.family = "Example";
    }
    #elseif probe_color_scale_bias
    static function probe(color:flight.ColorScaleBias):Void {
        color.redScale = 0.5;
    }
    #else
    #error "Select a documented Step4MissingFields probe define"
    #end

    static function main():Void {}
}
#else
#error "Step4MissingFields requires Flight 0.6.0 native bindings"
#end
