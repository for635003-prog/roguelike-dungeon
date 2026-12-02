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

import com.watabou.noosa.Visual;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Callback;
import com.watabou.utils.PointF;

// For tools/oracle/TrapsOracle.java only. The original's MagicMissile flies over frames of a
// scene. This one lands at once: each reset calls its callback before returning, as the port does
// while MagicMissile is not ported (GrimTrap). The constants are the original's. Compiled ahead of
// the original's class.
public class MagicMissile extends Emitter {

	public static final int MAGIC_MISSILE = 0;
	public static final int FROST = 1;
	public static final int FIRE = 2;
	public static final int CORROSION = 3;
	public static final int FOLIAGE = 4;
	public static final int FORCE = 5;
	public static final int BEACON = 6;
	public static final int SHADOW = 7;
	public static final int RAINBOW = 8;
	public static final int EARTH = 9;
	public static final int WARD = 10;
	public static final int SHAMAN_RED = 11;
	public static final int SHAMAN_BLUE = 12;
	public static final int SHAMAN_PURPLE = 13;
	public static final int SHAMAN_ELMO = 14;
	public static final int ELMO = 15;
	public static final int POISON = 16;
	public static final int LIGHT_MISSILE = 17;

	public static final int MAGIC_MISS_CONE = 100;
	public static final int FROST_CONE = 101;
	public static final int FIRE_CONE = 102;
	public static final int CORROSION_CONE = 103;
	public static final int FOLIAGE_CONE = 104;
	public static final int FORCE_CONE = 105;
	public static final int SHADOW_CONE = 107;
	public static final int RAINBOW_CONE = 108;
	public static final int EARTH_CONE = 109;
	public static final int WARD_CONE = 110;
	public static final int PURPLE_CONE = 111;
	public static final int SPARK_CONE = 112;
	public static final int BLOOD_CONE = 113;
	public static final int POISON_CONE = 114;

	public static final int SPECK = 1000;

	public void reset(int type, int from, int to, Callback callback) {
		callback.call();
	}

	public void reset(int type, Visual from, Visual to, Callback callback) {
		callback.call();
	}

	public void reset(int type, Visual from, int to, Callback callback) {
		callback.call();
	}

	public void reset(int type, PointF from, PointF to, Callback callback) {
		callback.call();
	}
}
