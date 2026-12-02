package com.watabou.noosa;

// The pieces of noosa's Game that original classes compiled by the oracles touch, so they can be
// compiled unchanged: reportException, the screen size, frame time and version.
public class Game {
	public static int width = 480;
	public static int height = 320;
	public static float density = 1;
	public static float elapsed = 0f;
	public static float timeScale = 1f;
	public static float timeTotal = 0f;
	public static String version = "4.0.3";
	public static int versionCode = 932;

	public static void reportException(Throwable t) {
		System.err.println(t);
	}
}
