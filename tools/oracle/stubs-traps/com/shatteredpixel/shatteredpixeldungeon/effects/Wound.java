/*
 * Pixel Dungeon
 * Copyright (C) 2012-2015 Oleg Dolya
 *
 * Shattered Pixel Dungeon
 * Copyright (C) 2014-2026 Evan Debenham
 *
 * GPL-3.0-or-later: see LICENSE.
 */

package com.shatteredpixel.shatteredpixeldungeon.effects;

import com.shatteredpixel.shatteredpixeldungeon.actors.Char;

// For tools/oracle/TrapsOracle.java only: the original's Wound is an Image whose texture needs a
// scene; GrippingTrap's calls show nothing here, as the port's J.view stand-in shows nothing.
// Compiled ahead of the original's class.
public class Wound {

	public static void hit(Char ch) {
	}

	public static void hit(Char ch, float angle) {
	}

	public static void hit(int pos) {
	}

	public static void hit(int pos, float angle) {
	}
}
