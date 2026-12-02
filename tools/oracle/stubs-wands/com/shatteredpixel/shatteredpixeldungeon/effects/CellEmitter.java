package com.shatteredpixel.shatteredpixeldungeon.effects;

import com.watabou.noosa.particles.Emitter;

// The view class CellEmitter for tools/oracle/WandsOracle.java: the original's asks GameScene for an
// emitter, and there is no scene headless (it returns null, and the wands' effects stop on it). This
// one hands out an emitter that belongs to nothing and starts nothing, so the game logic around the
// calls runs as it does with a scene up. The original's Emitter.start draws its first delay from the
// game's generator; the port's emitters are the view stand-in until the effects are ported and draw
// nothing, so these draw nothing either. No game state reads an emitter.
public class CellEmitter {

	public static class Quiet extends Emitter {
		@Override
		public void start(Factory factory, float interval, int quantity) {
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
