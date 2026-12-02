package com.shatteredpixel.shatteredpixeldungeon.actors;

import java.util.HashSet;

// Actor.findChar over the cells the oracle's fixed map marks as holding a character.
public class Actor {
	public static final HashSet<Integer> chars = new HashSet<>();
	private static final Char CHAR = new Char();

	public static Char findChar(int pos) {
		return chars.contains(pos) ? CHAR : null;
	}
}
