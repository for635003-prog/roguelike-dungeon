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
import com.watabou.utils.PointF;

import oracle.Rec;

// For tools/oracle/SpritesRestOracle.java only: the splashes the sprites ask for, recorded. The
// original's bursts an emitter, whose start draws from the game's generator.
public class Splash {

	public static void at(PointF p, final int color, int n) {
		Rec.fx("Splash.at " + Rec.f(p.x) + " " + Rec.f(p.y) + " " + color + " " + n);
	}

	public static void at(PointF p, final float dir, final float cone, final int color, int n) {
		Rec.fx("Splash.at " + Rec.f(p.x) + " " + Rec.f(p.y) + " " + Rec.f(dir) + " " + Rec.f(cone) + " " + color
				+ " " + n);
	}

	public static void at(PointF p, final float dir, final float cone, final int color, int n, float interval) {
		Rec.fx("Splash.at " + Rec.f(p.x) + " " + Rec.f(p.y) + " " + Rec.f(dir) + " " + Rec.f(cone) + " " + color
				+ " " + n + " " + Rec.f(interval));
	}

	public static void around(Visual v, final int color, int n) {
		Rec.fx("Splash.around " + Rec.f(v.x) + " " + Rec.f(v.y) + " " + color + " " + n);
	}
}
