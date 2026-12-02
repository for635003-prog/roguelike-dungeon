package com.watabou.noosa;

// The pieces of noosa's Game that the utilities read: elapsed (GameMath.speed) and
// reportException (Random, and ShatteredPixelDungeon's through inheritance).
public class Game {
	public static float elapsed = 0f;

	public static void reportException(Throwable t) {
		System.err.println(t);
	}
}
