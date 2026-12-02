package com.shatteredpixel.shatteredpixeldungeon.effects;

import com.watabou.noosa.particles.Emitter;

// A test double of the view class CellEmitter for tools/oracle/RingsFoodBombsOracle.java, put before
// the original on the class path: with no scene, GameScene.emitter() is null and the original's
// calls would throw. Each call hands out a new Emitter, as a scene would hand out one of its own;
// Emitter.start still draws its delay from Random. Positions are the view's and are not set.
public class CellEmitter {

	public static Emitter floor(int cell) {
		return new Emitter();
	}

	public static Emitter get(int cell) {
		return new Emitter();
	}

	public static Emitter center(int cell) {
		return new Emitter();
	}

	public static Emitter bottom(int cell) {
		return new Emitter();
	}
}
