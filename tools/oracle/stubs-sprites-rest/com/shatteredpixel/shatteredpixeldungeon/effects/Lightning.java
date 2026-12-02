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

import com.watabou.noosa.Group;
import com.watabou.utils.Callback;
import com.watabou.utils.PointF;

import java.util.List;

import oracle.Rec;

// For tools/oracle/SpritesRestOracle.java only: a lightning a sprite makes, recorded with its ends;
// its callback is kept for the oracle to fire when the bolt "ends". The original's lays out its arcs
// with draws from the game's generator and flashes for 0.3 s.
public class Lightning extends Group {

	static String end(Object o) {
		if (o instanceof PointF) return Rec.f(((PointF) o).x) + "," + Rec.f(((PointF) o).y);
		return String.valueOf(o);
	}

	void rec(Object from, Object to, Callback callback) {
		Rec.fx("Lightning " + end(from) + " " + end(to) + " " + (callback != null));
		Rec.pending.add(callback);
	}

	public Lightning(int from, int to, Callback callback) {
		rec(from, to, callback);
	}

	public Lightning(PointF from, int to, Callback callback) {
		rec(from, to, callback);
	}

	public Lightning(int from, PointF to, Callback callback) {
		rec(from, to, callback);
	}

	public Lightning(PointF from, PointF to, Callback callback) {
		rec(from, to, callback);
	}

	public Lightning(List<Arc> arcs, Callback callback) {
		rec("arcs", arcs.size(), callback);
	}

	public static class Arc extends Group {

		public Arc(int from, int to) {
		}

		public Arc(PointF from, int to) {
		}

		public Arc(int from, PointF to) {
		}

		public Arc(PointF from, PointF to) {
		}
	}
}
