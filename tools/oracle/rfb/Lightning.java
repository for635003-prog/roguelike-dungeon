package com.shatteredpixel.shatteredpixeldungeon.effects;

import com.watabou.noosa.Group;
import com.watabou.utils.Callback;
import com.watabou.utils.PointF;

import java.util.List;

// A test double of the view class Lightning for tools/oracle/RingsFoodBombsOracle.java, put before
// the original on the class path: the original's arcs load their texture, which needs GL. This one
// keeps its arcs and points and draws nothing.
public class Lightning extends Group {

	public List<Arc> arcs;
	public Callback callback;

	public Lightning(List<Arc> arcs, Callback callback) {
		super();
		this.arcs = arcs;
		this.callback = callback;
	}

	public static class Arc extends Group {
		public PointF start, end;

		public Arc(PointF from, PointF to) {
			start = from;
			end = to;
		}
	}
}
