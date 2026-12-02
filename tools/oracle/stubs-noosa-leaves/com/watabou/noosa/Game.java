package com.watabou.noosa;

import com.watabou.utils.PlatformSupport;

// The pieces of noosa's Game that the noosa leaves (tools/oracle/NoosaLeavesOracle.java) and the
// classes around them read, so the original's files compile unchanged: the screen size, the frame
// time the oracle sets before every update, timeTotal (Emitter.isFrozen), the platform
// (RenderedText's getFont) and reportException (RenderedText's missing-glyph report).
public class Game {
	public static int width = 480;
	public static int height = 320;
	public static float density = 1;
	public static float elapsed = 0f;
	public static float timeScale = 1f;
	public static float timeTotal = 0f;
	public static String version = "4.0.3";
	public static int versionCode = 932;

	public static PlatformSupport platform;

	public static void reportException(Throwable t) {
		System.err.println(t);
	}
}
