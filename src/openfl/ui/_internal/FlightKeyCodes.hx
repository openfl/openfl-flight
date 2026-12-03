package openfl.ui._internal;

import openfl.ui.Keyboard;
import openfl.ui.KeyLocation;

@:noCompletion class FlightKeyCodes
{
	// Flight and Lime use the SDL key-code convention. Table values below are key codes,
	// including the SDL scancode mask for keys outside the character range.
	public static function toOpenFL(key:Int):Int
	{
		if (key >= "a".code && key <= "z".code) return key - "a".code + Keyboard.A;
		if (key >= 0x4000003A && key <= 0x40000045) return key - 0x4000003A + Keyboard.F1;
		if (key >= 0x40000068 && key <= 0x4000006A) return key - 0x40000068 + Keyboard.F13;
		if (key >= 0x40000059 && key <= 0x40000061) return key - 0x40000059 + Keyboard.NUMPAD_1;
		if (key == 0x40000062) return Keyboard.NUMPAD_0;

		return switch (key)
		{
			case 0x21: Keyboard.NUMBER_1; // EXCLAMATION
			case 0x22, 0x27: Keyboard.QUOTE; // QUOTE / SINGLE_QUOTE
			case 0x23: Keyboard.NUMBER_3; // HASH
			case 0x24: Keyboard.NUMBER_4; // DOLLAR
			case 0x25: Keyboard.NUMBER_5; // PERCENT
			case 0x26: Keyboard.NUMBER_7; // AMPERSAND
			case 0x28: Keyboard.NUMBER_9; // LEFT_PARENTHESIS
			case 0x29: Keyboard.NUMBER_0; // RIGHT_PARENTHESIS
			case 0x2A: Keyboard.NUMBER_8; // ASTERISK
			case 0x2C: Keyboard.COMMA; // COMMA
			case 0x2D, 0x5F: Keyboard.MINUS; // MINUS / UNDERSCORE
			case 0x2E, 0x3E: Keyboard.PERIOD; // PERIOD / GREATER_THAN
			case 0x2F, 0x3F: Keyboard.SLASH; // SLASH / QUESTION
			case 0x3A, 0x3B: Keyboard.SEMICOLON; // COLON / SEMICOLON
			case 0x3D: Keyboard.EQUAL; // EQUALS
			case 0x40: Keyboard.NUMBER_2; // AT
			case 0x5B: Keyboard.LEFTBRACKET; // LEFT_BRACKET
			case 0x5C: Keyboard.BACKSLASH; // BACKSLASH
			case 0x5D: Keyboard.RIGHTBRACKET; // RIGHT_BRACKET
			case 0x5E: Keyboard.NUMBER_6; // CARET
			case 0x60: Keyboard.BACKQUOTE; // GRAVE
			case 0x7F: Keyboard.DELETE; // DELETE
			case 0x40000039: Keyboard.CAPS_LOCK; // CAPS_LOCK
			case 0x40000046: 301; // PRINT_SCREEN
			case 0x40000047: 145; // SCROLL_LOCK
			case 0x40000048: Keyboard.BREAK; // PAUSE
			case 0x40000049: Keyboard.INSERT; // INSERT
			case 0x4000004A: Keyboard.HOME; // HOME
			case 0x4000004B: Keyboard.PAGE_UP; // PAGE_UP
			case 0x4000004D: Keyboard.END; // END
			case 0x4000004E: Keyboard.PAGE_DOWN; // PAGE_DOWN
			case 0x4000004F: Keyboard.RIGHT; // RIGHT
			case 0x40000050: Keyboard.LEFT; // LEFT
			case 0x40000051: Keyboard.DOWN; // DOWN
			case 0x40000052: Keyboard.UP; // UP
			case 0x40000053: Keyboard.NUMLOCK; // NUM_LOCK
			case 0x40000054: Keyboard.NUMPAD_DIVIDE; // NUMPAD_DIVIDE
			case 0x40000055: Keyboard.NUMPAD_MULTIPLY; // NUMPAD_MULTIPLY
			case 0x40000056: Keyboard.NUMPAD_SUBTRACT; // NUMPAD_MINUS
			case 0x40000057: Keyboard.NUMPAD_ADD; // NUMPAD_PLUS
			case 0x40000058: #if openfl_numpad_enter Keyboard.NUMPAD_ENTER #else Keyboard.ENTER #end; // NUMPAD_ENTER
			case 0x40000063, 0x400000DC: Keyboard.NUMPAD_DECIMAL; // NUMPAD_PERIOD / NUMPAD_DECIMAL
			case 0x40000065: 302; // APPLICATION
			case 0x4000009E: Keyboard.ENTER; // RETURN2
			case 0x400000E0, 0x400000E4: Keyboard.CONTROL; // LEFT_CTRL / RIGHT_CTRL
			case 0x400000E1, 0x400000E5: Keyboard.SHIFT; // LEFT_SHIFT / RIGHT_SHIFT
			case 0x400000E2, 0x400000E6: Keyboard.ALTERNATE; // LEFT_ALT / RIGHT_ALT
			case 0x400000E3, 0x400000E7: Keyboard.COMMAND; // LEFT_META / RIGHT_META
			default: key;
		};
	}

	/**
		The DOM layout code already uses the OpenFL numbering for most browser keys.
		Flight's physical code resolves synthetic events, modifiers and the keypad.
	**/
	public static function fromBrowser(layoutCode:Int, physicalCode:Int, location:KeyLocation):Int
	{
		if (layoutCode == 0 || location == KeyLocation.NUM_PAD || (layoutCode >= 16 && layoutCode <= 18)
			|| (layoutCode >= 91 && layoutCode <= 93) || layoutCode == 224)
		{
			return toOpenFL(physicalCode);
		}

		return switch (layoutCode)
		{
			case 44: 301; // Print Screen
			case 59: Keyboard.SEMICOLON;
			case 61: Keyboard.EQUAL;
			case 108, 194: Keyboard.NUMPAD_DECIMAL;
			case 127, 128, 129, 130, 131, 132, 133, 134, 135: toOpenFL(physicalCode);
			case 160: Keyboard.NUMBER_6;
			case 161: Keyboard.NUMBER_1;
			case 163: Keyboard.NUMBER_3;
			case 164: Keyboard.NUMBER_4;
			case 169: Keyboard.NUMBER_0;
			case 170: Keyboard.NUMBER_8;
			case 171, 223: Keyboard.BACKQUOTE;
			case 172: Keyboard.HOME;
			case 173: Keyboard.MINUS;
			case 193: Keyboard.SLASH;
			case 226: Keyboard.BACKSLASH;
			default: layoutCode;
		};
	}
}
