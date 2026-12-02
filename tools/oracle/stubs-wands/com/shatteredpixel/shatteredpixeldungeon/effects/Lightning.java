package com.shatteredpixel.shatteredpixeldungeon.effects;

import com.watabou.noosa.Group;
import com.watabou.utils.Callback;
import com.watabou.utils.PointF;

import java.util.List;

// The view class Lightning for tools/oracle/WandsOracle.java, with the original's constructors. The
// original's Arc lays out its bolt when it is made, drawing two floats from the game's generator; the
// port's lightning is the view stand-in until the effects are ported and draws nothing, so the zaps are
// compared with an arc that draws nothing either. No game state reads a lightning.
public class Lightning extends Group {

	public Lightning(int from, int to, Callback callback) {
	}

	public Lightning(PointF from, int to, Callback callback) {
	}

	public Lightning(int from, PointF to, Callback callback) {
	}

	public Lightning(PointF from, PointF to, Callback callback) {
	}

	public Lightning(List<Arc> arcs, Callback callback) {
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
