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

import com.watabou.noosa.particles.Emitter;

// For tools/oracle/TrapsOracle.java only. With no scene the original's CellEmitter fails at once
// (GameScene.emitter() is null), and several traps call it whatever the hero sees. This one hands
// out an emitter that takes the calls and does nothing, as the port's J.view stand-in does while
// no scene is up; it is compiled ahead of the original's class.
public class CellEmitter {

	public static class Quiet extends Emitter {
		@Override
		public void start(Factory factory, float interval, int quantity) {
		}

		@Override
		public void startDelayed(Factory factory, float interval, int quantity, float delay) {
		}
	}

	public static Emitter floor(int cell) {
		return new Quiet();
	}

	public static Emitter get(int cell) {
		return new Quiet();
	}

	public static Emitter center(int cell) {
		return new Quiet();
	}

	public static Emitter bottom(int cell) {
		return new Quiet();
	}
}
