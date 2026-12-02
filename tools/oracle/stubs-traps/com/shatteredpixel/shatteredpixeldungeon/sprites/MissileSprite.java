/*
 * Pixel Dungeon
 * Copyright (C) 2012-2015 Oleg Dolya
 *
 * Shattered Pixel Dungeon
 * Copyright (C) 2014-2026 Evan Debenham
 *
 * GPL-3.0-or-later: see LICENSE.
 */

package com.shatteredpixel.shatteredpixeldungeon.sprites;

import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Visual;
import com.watabou.utils.Callback;
import com.watabou.utils.PointF;

// For tools/oracle/TrapsOracle.java only. The original's MissileSprite is an ItemSprite whose
// texture needs a scene. This one lands at once: each reset calls its listener before returning,
// as the port does while MissileSprite is not ported (WornDartTrap, PoisonDartTrap, Item.cast).
// Compiled ahead of the original's class.
public class MissileSprite extends Gizmo {

	public void reset(int from, int to, Item item, Callback listener) {
		listener.call();
	}

	public void reset(Visual from, int to, Item item, Callback listener) {
		listener.call();
	}

	public void reset(int from, Visual to, Item item, Callback listener) {
		listener.call();
	}

	public void reset(Visual from, Visual to, Item item, Callback listener) {
		listener.call();
	}

	public void reset(PointF from, PointF to, Item item, Callback listener) {
		listener.call();
	}
}
