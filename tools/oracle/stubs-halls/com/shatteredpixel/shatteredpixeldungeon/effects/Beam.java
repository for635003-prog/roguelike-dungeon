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

import com.watabou.noosa.Image;
import com.watabou.utils.PointF;

// For tools/oracle/HallsBossOracle.java only: Yog-Dzewa's death rays, made with no texture (none
// loads headless). The original's draws a stretched image; nothing here draws.
public class Beam extends Image {

	public Beam(PointF s, PointF e) {
		super();
	}

	public static class DeathRay extends Beam {
		public DeathRay(PointF s, PointF e) {
			super(s, e);
		}
	}

	public static class LightRay extends Beam {
		public LightRay(PointF s, PointF e) {
			super(s, e);
		}
	}

	public static class SunRay extends Beam {
		public SunRay(PointF s, PointF e) {
			super(s, e);
		}
	}

	public static class HealthRay extends Beam {
		public HealthRay(PointF s, PointF e) {
			super(s, e);
		}
	}
}
