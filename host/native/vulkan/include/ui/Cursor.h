// Lime's ui/Cursor.h, which VKRenderer.h includes and its Vulkan code does not use. lime-flight declares here what
// VKRenderer.h names from elsewhere in Lime for ReadPixels: a Rectangle, and an ImageBuffer holding the pixels read,
// with the members ReadPixels uses (Resize, and the pixels at data->buffer->b), which lime-flight copies to Haxe.
#ifndef LIME_UI_CURSOR_H
#define LIME_UI_CURSOR_H

#include <vector>

namespace lime {

	struct Rectangle {

		double height;
		double width;
		double x;
		double y;

	};

	struct ImageBuffer {

		struct Storage { unsigned char* b; };
		struct View { Storage* buffer; };

		int width = 0;
		int height = 0;
		View* data = &view;

		void Resize (int newWidth, int newHeight, int bitsPerPixel = 32) {

			width = newWidth > 0 ? newWidth : 0;
			height = newHeight > 0 ? newHeight : 0;
			pixels.resize ((size_t)width * height * (bitsPerPixel / 8));
			storage.b = pixels.empty () ? 0 : &pixels[0];

		}

		std::vector<unsigned char> pixels;
		Storage storage = { 0 };
		View view = { &storage };

	};

}

#endif
