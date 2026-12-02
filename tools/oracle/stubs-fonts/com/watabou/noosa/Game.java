package com.watabou.noosa;

// The pieces of noosa's Game that the classes around BitmapText (Visual, Camera, NoosaScript,
// DeviceCompat) name, so tools/oracle/FontsOracle.java can compile the original BitmapText.java
// unchanged. Only reportException is ever called.
public class Game {
	public static int width;
	public static int height;
	public static float elapsed = 0f;
	public static String version = "";

	public static void reportException(Throwable t) {
		System.err.println(t);
	}
}
