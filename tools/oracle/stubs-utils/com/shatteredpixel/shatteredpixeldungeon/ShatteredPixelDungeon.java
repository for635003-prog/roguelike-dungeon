package com.shatteredpixel.shatteredpixeldungeon;

import com.watabou.noosa.Game;

// Counts the exceptions the mechanics report (ShadowCaster's cleared view, Ballistica.subPath's
// empty list), so the oracle can print them.
public class ShatteredPixelDungeon extends Game {
	public static int reports = 0;

	public static void reportException(Throwable t) {
		reports++;
	}
}
