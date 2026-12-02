package com.watabou.input;

// The two calls com.watabou.utils.PlatformSupport makes, so the font tools (tools/fonts) can compile
// the original PlatformSupport.java unchanged without gdx-controllers. Neither is called there.
public class ControllerHandler {
	public static void vibrate(int millis) {
	}

	public static boolean isControllerConnected() {
		return false;
	}
}
