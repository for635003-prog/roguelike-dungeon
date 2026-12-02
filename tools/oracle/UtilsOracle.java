import com.shatteredpixel.shatteredpixeldungeon.utils.DungeonSeed;
import com.watabou.noosa.Game;
import com.watabou.utils.BArray;
import com.watabou.utils.ColorMath;
import com.watabou.utils.GameMath;
import com.watabou.utils.Point;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Rect;
import com.watabou.utils.RectF;
import com.watabou.utils.Signal;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.function.Consumer;

// Prints what the original geometry and helpers (Point, PointF, Rect, RectF, GameMath, ColorMath,
// BArray, Signal) and DungeonSeed give, compiled from ../spd-reference unchanged, for
// tests/spec/utils.spec.luau, which makes the same calls:
//   tools/oracle/run-utils.sh UtilsOracle > tests/fixtures/utils.txt
// Floats are printed as their bits, strings as the hex of their UTF-8 bytes ("-" when empty).
public class UtilsOracle {

	static int fb(float f) {
		return Float.floatToIntBits(f);
	}

	static String hex(String s) {
		if (s.isEmpty()) return "-";
		StringBuilder b = new StringBuilder();
		for (byte x : s.getBytes(StandardCharsets.UTF_8)) b.append(String.format("%02x", x & 0xFF));
		return b.toString();
	}

	static String r(Rect r) {
		return r.left + "," + r.top + "," + r.right + "," + r.bottom;
	}

	static String r(RectF r) {
		return fb(r.left) + "," + fb(r.top) + "," + fb(r.right) + "," + fb(r.bottom);
	}

	static String p(Point p) {
		return p.x + "," + p.y;
	}

	static String p(PointF p) {
		return fb(p.x) + "," + fb(p.y);
	}

	static String bits(boolean[] a) {
		StringBuilder b = new StringBuilder();
		for (boolean x : a) b.append(x ? '1' : '0');
		return b.toString();
	}

	static final int[][] RECTS = {
		{ 0, 0, 4, 4 }, { 1, 2, 6, 7 }, { 2, 3, 9, 8 }, { 0, 0, 1, 1 }, { -5, -3, 2, 4 },
		{ -6, -4, -1, 0 }, { 3, 3, 3, 3 }, { 5, 5, 2, 2 }, { -7, -7, -2, -2 }, { 10, 4, 17, 12 },
	};

	static void rects() {
		for (long seed : new long[] { 3, 77, -5 }) {
			Random.pushGenerator(seed);
			StringBuilder b = new StringBuilder("RC " + seed);
			for (int[] q : RECTS) b.append(' ').append(p(new Rect(q[0], q[1], q[2], q[3]).center()));
			b.append(" next ").append(Random.Int(1000000));
			Random.popGenerator();
			System.out.println(b);
		}
		Rect other = new Rect(2, 1, 7, 5);
		for (int i = 0; i < RECTS.length; i++) {
			int[] q = RECTS[i];
			Rect a = new Rect(q[0], q[1], q[2], q[3]);
			StringBuilder b = new StringBuilder("RO " + i);
			b.append(' ').append(a.width()).append(' ').append(a.height()).append(' ').append(a.square());
			b.append(' ').append(a.isEmpty());
			b.append(' ').append(r(a.intersect(other))).append(' ').append(r(a.union(other)));
			b.append(' ').append(r(a.shrink())).append(' ').append(r(a.shrink(2))).append(' ').append(r(a.scale(3)));
			b.append(' ').append(r(new Rect(a).setPos(4, -2))).append(' ').append(r(new Rect(a).shift(-1, 5)));
			b.append(' ').append(r(new Rect(a).resize(3, 7)));
			Rect u = new Rect(a);
			u.union(8, 0);
			b.append(' ').append(r(u));
			u.union(-1, 9);
			b.append(' ').append(r(u));
			u.union(new Point(3, 3));
			b.append(' ').append(r(u));
			for (Point t : new Point[] { new Point(0, 0), new Point(3, 3), new Point(q[0], q[1]), new Point(q[2], q[3]) }) {
				b.append(' ').append(a.inside(t));
			}
			ArrayList<Point> pts = a.getPoints();
			b.append(' ').append(pts.size());
			if (!pts.isEmpty()) b.append(' ').append(p(pts.get(0))).append(' ').append(p(pts.get(pts.size() - 1)));
			b.append(' ').append(r(new Rect(a).setEmpty())).append(' ').append(r(new Rect().set(a)));
			System.out.println(b);
		}
	}

	static final int[][] POINTS = { { 0, 0 }, { 3, 4 }, { -5, 7 }, { 12, -9 }, { -1, -1 } };

	static void points() {
		for (int i = 0; i < POINTS.length; i++) {
			Point a = new Point(POINTS[i][0], POINTS[i][1]);
			StringBuilder b = new StringBuilder("P " + i);
			b.append(' ').append(p(a.clone().scale(1.7f))).append(' ').append(p(a.clone().scale(-0.33f)));
			b.append(' ').append(p(a.clone().scale(2.5f)));
			b.append(' ').append(fb(a.length())).append(' ').append(fb(Point.distance(a, new Point(2, -3))));
			b.append(' ').append(p(new Point(a).offset(3, -2))).append(' ').append(p(new Point(a).offset(new Point(1, 1))));
			b.append(' ').append(p(new Point().set(a))).append(' ').append(p(new Point().set(7, 8)));
			b.append(' ').append(a.isZero()).append(' ').append(a.equals(new Point(a))).append(' ').append(a.equals(new Point(9, 9)));
			System.out.println(b);
		}
		// float32 boundaries: 0.7f * 10 is 6.99999988 as a double but rounds to 7.0f
		StringBuilder b = new StringBuilder("PS");
		for (float f : new float[] { 0.7f, 0.9f, 2.3f }) {
			b.append(' ').append(p(new Point(10, -20).scale(f))).append(' ').append(p(new Point(-10, 30).scale(f)));
		}
		System.out.println(b);
	}

	static final float[][] POINTFS = { { 0, 0 }, { 1.5f, -2.25f }, { 0.1f, 0.2f }, { -3.7f, 8.9f }, { 1e-3f, 12345.678f } };

	static void pointFs() {
		System.out.println("PFC " + fb(PointF.PI) + " " + fb(PointF.PI2) + " " + fb(PointF.G2R));
		PointF q = new PointF(2.5f, -1f);
		for (int i = 0; i < POINTFS.length; i++) {
			PointF a = new PointF(POINTFS[i][0], POINTFS[i][1]);
			StringBuilder b = new StringBuilder("PF " + i);
			b.append(' ').append(p(a.clone().scale(1.7f))).append(' ').append(p(a.clone().invScale(3f)));
			b.append(' ').append(p(a.clone().normalize())).append(' ').append(p(a.floor())).append(' ').append(p(a.clone().negate().floor()));
			b.append(' ').append(fb(a.length())).append(' ').append(fb(PointF.distance(a, q)));
			b.append(' ').append(fb(PointF.angle(a, q))).append(' ').append(fb(PointF.angle(a.x, a.y)));
			b.append(' ').append(p(PointF.sum(a, q))).append(' ').append(p(PointF.diff(a, q))).append(' ').append(p(PointF.inter(a, q, 0.3f)));
			b.append(' ').append(p(a.clone().negate())).append(' ').append(p(a.clone().offset(0.1f, -0.2f))).append(' ').append(p(a.clone().offset(q)));
			b.append(' ').append(p(a.clone().set(0.7f))).append(' ').append(p(a.clone().set(q))).append(' ').append(p(a.clone().set(-1.1f, 2.2f)));
			b.append(' ').append(a.isZero()).append(' ').append(a.equals(new PointF(a))).append(' ').append(a.equals(q));
			b.append(' ').append(p(new PointF(new Point(POINTS[i][0], POINTS[i][1]))));
			b.append(' ').append(fb(PointF.angle(new Point(POINTS[i][0], POINTS[i][1]), new Point(2, -3))));
			System.out.println(b);
		}
		// float32 boundaries: the squares and their sum round in float before the root
		StringBuilder b = new StringBuilder("PFD");
		for (float[] d : new float[][] { { -6f, -5.6f }, { -6f, 4.1f }, { -5.9f, -5.8f } }) {
			b.append(' ').append(fb(PointF.distance(new PointF(d[0], d[1]), q)));
		}
		System.out.println(b);
		float[] angles = { 0, 0.5f, 1.5707964f, 3.1415926f, -2.1f, 10.3f, 45 * PointF.G2R };
		b = new StringBuilder("PFP");
		for (float an : angles) {
			for (float l : new float[] { 1, 3.3f }) b.append(' ').append(p(new PointF().polar(an, l)));
		}
		System.out.println(b);
	}

	static final float[][] RECTFS = { { 0, 0, 4, 4 }, { 0.5f, 1.25f, 7.75f, 3.1f }, { -2.2f, -3.3f, 1.1f, 0.9f }, { 3, 3, 1, 5 } };

	static void rectFs() {
		RectF other = new RectF(0.1f, 0.2f, 3.3f, 2.2f);
		for (int i = 0; i <= RECTFS.length; i++) {
			RectF a = i < RECTFS.length
					? new RectF(RECTFS[i][0], RECTFS[i][1], RECTFS[i][2], RECTFS[i][3])
					: new RectF(new Rect(1, 2, 6, 7));
			StringBuilder b = new StringBuilder("RF " + i);
			b.append(' ').append(fb(a.width())).append(' ').append(fb(a.height())).append(' ').append(fb(a.square()));
			b.append(' ').append(a.isEmpty());
			b.append(' ').append(r(new RectF(a).setPos(0.3f, -1.7f))).append(' ').append(r(new RectF(a).shift(0.25f, 0.1f)));
			b.append(' ').append(r(new RectF(a).resize(2.5f, 1.1f)));
			b.append(' ').append(r(a.intersect(other))).append(' ').append(r(a.union(other)));
			RectF u = new RectF(a);
			u.union(4.5f, -1.2f);
			b.append(' ').append(r(u));
			u.union(new Point(9, 9));
			b.append(' ').append(r(u));
			b.append(' ').append(a.inside(new Point(1, 1)));
			b.append(' ').append(r(a.shrink())).append(' ').append(r(a.shrink(0.4f))).append(' ').append(r(a.scale(1.5f)));
			b.append(' ').append(r(new RectF(a).setEmpty())).append(' ').append(r(new RectF().set(new Rect(1, 2, 3, 4))));
			System.out.println(b);
		}
	}

	static void gameMath() {
		StringBuilder b = new StringBuilder("GM");
		Game.elapsed = 0.016f;
		b.append(' ').append(fb(GameMath.speed(1.5f, 0))).append(' ').append(fb(GameMath.speed(1.5f, 2.25f)));
		b.append(' ').append(fb(GameMath.speed(-3f, -9.81f))).append(' ').append(fb(GameMath.speed(100f, 0.3f)));
		Game.elapsed = 1 / 60f;
		b.append(' ').append(fb(GameMath.speed(0f, 1f))).append(' ').append(fb(GameMath.speed(0.1f, 7.7f)));
		b.append(' ').append(fb(GameMath.gate(0, -1, 5))).append(' ').append(fb(GameMath.gate(0, 3.5f, 5)));
		b.append(' ').append(fb(GameMath.gate(0, 7, 5))).append(' ').append(fb(GameMath.gate(-2.5f, -2.5f, 1)));
		System.out.println(b);
	}

	static final int[][] COLOR_PAIRS = {
		{ 0xFFFFFF, 0x000000 }, { 0xFF4D4D, 0x801A1A }, { 0xFF112233, 0x00445566 },
		{ 0x80FF00FF, 0xFF00FF00 }, { 0xb7b0a5, 0x6a6662 },
		// at 0.3f each channel's sum rounds up to an int in float32 (0.7f * 10 is 7.0f), not in double
		{ 0x0A0B0C, 0x000102 },
	};
	static final float[] COLOR_P = { -0.1f, 0, 0.3f, 0.5f, 0.999f, 1, 1.5f, 0.1234567f };

	static void colors() {
		for (int[] c : COLOR_PAIRS) {
			StringBuilder b = new StringBuilder("CI " + c[0] + " " + c[1]);
			for (float pr : COLOR_P) b.append(' ').append(ColorMath.interpolate(c[0], c[1], pr));
			System.out.println(b);
		}
		StringBuilder b = new StringBuilder("CV");
		b.append(' ').append(ColorMath.interpolate(0.4f, 0xFF0000, 0x00FF00, 0x0000FF));
		b.append(' ').append(ColorMath.interpolate(0.75f, new int[] { 0x112233, 0x445566, 0x778899, 0xAABBCC }));
		b.append(' ').append(ColorMath.interpolate(0f, 0x112233, 0x445566));
		b.append(' ').append(ColorMath.interpolate(1f, 0x112233, 0x445566, 0x778899));
		b.append(' ').append(ColorMath.interpolate(0.99f, 0x112233, 0x445566, 0xFF778899));
		b.append(' ').append(ColorMath.interpolate(0.5f, new int[] { 0x123456, 0x654321 }));
		b.append(' ').append(ColorMath.interpolate(0xd0bca3, 0xa38d81));
		// the early returns hand back a colour with alpha bits as the int it is
		b.append(' ').append(ColorMath.interpolate(0f, 0xFF112233, 0x445566));
		b.append(' ').append(ColorMath.interpolate(1f, 0x112233, 0xFF445566));
		System.out.println(b);
		for (long seed : new long[] { 5, 9 }) {
			Random.pushGenerator(seed);
			b = new StringBuilder("CR " + seed);
			for (int i = 0; i < 4; i++) b.append(' ').append(ColorMath.random(0xFFF266, 0x80771A));
			for (int i = 0; i < 2; i++) b.append(' ').append(ColorMath.random(0x805500, 0x332500));
			for (int i = 0; i < 2; i++) b.append(' ').append(ColorMath.random(0xFF112233, 0x11FFEEDD));
			b.append(" next ").append(Random.Int(1000000));
			Random.popGenerator();
			System.out.println(b);
		}
	}

	static void barrays() {
		int[] map = { 0, 1, 2, 3, 1, 4, 0, 2, 5, 1 };
		boolean[] a = { true, false, true, false, true, true, false, false, true, false };
		boolean[] c = { true, true, false, false, false, true, true, false, false, true };
		StringBuilder b = new StringBuilder("BA");
		b.append(' ').append(bits(BArray.and(a, c, null)));
		b.append(' ').append(bits(BArray.or(a, c, null)));
		b.append(' ').append(bits(BArray.or(a, c, 2, 5, new boolean[10])));
		b.append(' ').append(bits(BArray.not(a, null)));
		b.append(' ').append(bits(BArray.is(map, null, 1)));
		b.append(' ').append(bits(BArray.isOneOf(map, null, 1, 2)));
		b.append(' ').append(bits(BArray.isOneOf(map, null, new int[] { 0, 5 })));
		b.append(' ').append(bits(BArray.isNot(map, null, 1)));
		b.append(' ').append(bits(BArray.isNotOneOf(map, null, 0, 4)));
		boolean[] into = new boolean[10];
		b.append(' ').append(bits(BArray.and(a, c, into))).append(' ').append(bits(into));
		boolean[] f = a.clone();
		BArray.setFalse(f);
		b.append(' ').append(bits(f));
		System.out.println(b);
	}

	static class Rec implements Signal.Listener<String> {
		final String name;
		final String consumeOn;
		final StringBuilder log;
		Consumer<String> hook;

		Rec(String name, String consumeOn, StringBuilder log) {
			this.name = name;
			this.consumeOn = consumeOn;
			this.log = log;
		}

		@Override
		public boolean onSignal(String t) {
			log.append(' ').append(name).append(':').append(t);
			if (hook != null) hook.accept(t);
			return t.equals(consumeOn);
		}
	}

	static void signals() {
		for (boolean stack : new boolean[] { false, true }) {
			Signal<String> s = new Signal<>(stack);
			StringBuilder log = new StringBuilder("SG " + stack);
			Rec a = new Rec("a", "stop", log);
			Rec b = new Rec("b", null, log);
			Rec c = new Rec("c", "halt", log);
			Rec d = new Rec("d", null, log);
			Rec e = new Rec("e", null, log);
			a.hook = t -> {
				if (t.equals("x")) s.remove(b);
			};
			d.hook = t -> {
				if (t.equals("x")) s.add(e);
				if (t.equals("y")) s.remove(d);
			};
			s.add(a);
			s.add(b);
			s.add(c);
			s.add(d);
			s.add(a);
			log.append(" n").append(s.numListeners());
			s.dispatch("x");
			log.append(" /");
			s.dispatch("y");
			log.append(" /");
			s.dispatch("stop");
			log.append(" /");
			s.dispatch("halt");
			log.append(" /");
			s.remove(a);
			s.dispatch("stop");
			log.append(" /");
			s.add(b);
			s.add(d);
			s.dispatch("z");
			log.append(" n").append(s.numListeners());
			s.replace(c);
			s.dispatch("halt");
			s.dispatch("w");
			log.append(" n").append(s.numListeners());
			s.removeAll();
			s.dispatch("q");
			log.append(" n").append(s.numListeners());
			System.out.println(log);
		}
	}

	static final String[] CODES = {
		"AAA-AAA-AAA", "ZZZ-ZZZ-ZZZ", "bcd-fgh-jkl", "BCDFGHJKL", "B C D F G H J K L", "bCd-FgH-jKl",
		"ABC", "ABC-DEF-GH1", "abcdefghi", "ABC-DEF-GHIJ", " ABC-DEF-GHI ", "abc\tdef\nghi", "",
	};

	static final String[] TEXTS = {
		"", "ABC-DEF-GHI", "abc-def-ghi", "abcdefghi", "ZZZ-ZZZ-ZZZ", "zzzzzzzzz", " BCD FGH JKL ",
		"12345", "-12345", " 98 76 54 ", "+77", "-0", "9223372036854775807", "-9223372036854775808",
		"9223372036854775808", "-9223372036854775809", "00000000000000000000000012", "5429503678976",
		"12a", "--5", "+", "Hello World", "The quick brown fox jumps over the lazy dog",
		"Пиксельное подземелье",
		"🐀 rat king", "AAA-AAA-AA1", "abc-def-gh", "a", "été",
		"Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor",
	};

	// Bytes that are not well-formed UTF-8, as text from outside the game can be, and well-formed
	// ones at the edges of each length. A Java String is never malformed: the seed methods get the
	// String that Java's UTF-8 decoder makes of the bytes.
	static final String[] BYTES = {
		"ff616263", "80", "bf41", "c3", "c341", "c0af", "c1bf", "e282", "e241", "e28241", "e08080",
		"e09f", "e09f80", "eda080", "eda041", "edbfbf", "f09f90", "f09f41", "f09f9041", "f09f90f0",
		"f4908080", "f0808080", "f08f8080", "f5808080", "f888808080", "fe", "f0", "f09f", "f4", "f541",
		"4141412d4141412d4141ff", "3132ff33", "d09fd0b8d0", "54686520717569636b2062726f776e20666f78ff",
		"c280", "dfbf", "e0a080", "ed9fbf", "ee8080", "efbfbf", "efbfbd", "f0908080", "f48fbfbf",
	};

	static byte[] unhex(String h) {
		byte[] b = new byte[h.length() / 2];
		for (int i = 0; i < b.length; i++) b[i] = (byte) Integer.parseInt(h.substring(2 * i, 2 * i + 2), 16);
		return b;
	}

	static void seeds() {
		for (long seed : new long[] { 1, 2, 3, 42, 1000, -7 }) {
			Random.pushGenerator(seed);
			long s = DungeonSeed.randomSeed();
			System.out.println("DR " + seed + " " + s + " " + DungeonSeed.convertToCode(s) + " " + Random.Int(1000000));
			Random.popGenerator();
		}
		for (long v : new long[] { 0, 1, 25, 26, 675, 676, 123456789012L, 794280046581L, 5429503678975L, 5429503678976L, -1 }) {
			String code;
			try {
				code = DungeonSeed.convertToCode(v);
			} catch (IllegalArgumentException e) {
				code = "ERR";
			}
			System.out.println("DC " + v + " " + code);
		}
		for (String c : CODES) {
			String v;
			try {
				v = Long.toString(DungeonSeed.convertFromCode(c));
			} catch (IllegalArgumentException e) {
				v = "ERR";
			}
			System.out.println("DF " + hex(c) + " " + v);
		}
		for (String t : TEXTS) {
			System.out.println("DT " + hex(t) + " " + DungeonSeed.convertFromText(t));
		}
		for (String t : CODES) {
			System.out.println("DX " + hex(t) + " " + hex(DungeonSeed.formatText(t)));
		}
		for (String h : BYTES) {
			String t = new String(unhex(h), StandardCharsets.UTF_8);
			System.out.println("DB " + h + " " + DungeonSeed.convertFromText(t) + " " + hex(DungeonSeed.formatText(t)));
		}
	}

	public static void main(String[] args) {
		rects();
		points();
		pointFs();
		rectFs();
		gameMath();
		colors();
		barrays();
		signals();
		seeds();
	}
}
