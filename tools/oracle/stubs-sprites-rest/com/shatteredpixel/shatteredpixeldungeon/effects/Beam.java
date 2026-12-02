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

import oracle.Rec;

// For tools/oracle/SpritesRestOracle.java only: the rays the sprites make, recorded with their ends
// and the colour they are lit with. The original's draws a stretched image; nothing here draws.
public class Beam extends Image {

	public Beam(String kind, PointF s, PointF e) {
		super();
		Rec.fx("Beam." + kind + " " + Rec.f(s.x) + " " + Rec.f(s.y) + " " + Rec.f(e.x) + " " + Rec.f(e.y));
	}

	@Override
	public void hardlight(int color) {
		super.hardlight(color);
		Rec.fx("Beam.hardlight " + color);
	}

	public static class DeathRay extends Beam {
		public DeathRay(PointF s, PointF e) {
			super("DeathRay", s, e);
		}
	}

	public static class LightRay extends Beam {
		public LightRay(PointF s, PointF e) {
			super("LightRay", s, e);
		}
	}

	public static class HealthRay extends Beam {
		public HealthRay(PointF s, PointF e) {
			super("HealthRay", s, e);
		}
	}
}
