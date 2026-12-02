import com.watabou.utils.PathFinder;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.util.Random;

// Prints the original PathFinder's results (compiled from ../spd-reference unchanged) on random
// maps of several sizes and wall densities, with and without a wall border, for
// tests/spec/pathfinder.spec.luau, which replays every line:
//   tools/oracle/run.sh PathFinderOracle > tests/fixtures/pathfinder.txt
//
// Every line is fields joined by " | ". The first field is the call:
// M w h bits                  setMapSize(w, h) and the map (1 = passable) the queries below use
// N n4 | n8 | n9 | c4 | c8    NEIGHBOURS4/8/9 and CIRCLE4/8 after setMapSize
// Z                           no call: the distances setMapSize leaves
// D to                        buildDistanceMap(to, passable)
// L to limit                  buildDistanceMap(to, passable, limit)
// F from to                   find: "path" and its cells, or null
// S from to                   getStep
// B cur from look can         getStepBack on a copy of the map; the copy afterwards is a field
// P from to                   private buildDistanceMap(from, to, passable)
// G from goals                private buildDistanceMap(from, goals, passable)
// E cur from look             private buildEscapeDistanceMap(cur, from, look, passable)
// then the result ("-" for none, "throws" where the original throws
// ArrayIndexOutOfBoundsException: a path along the map's edge, or the queue overflowing on a map
// without a wall border), then every cell of PathFinder.distance afterwards (x for
// Integer.MAX_VALUE, v*k for a run of k cells holding v). Queries on a map run in order, so one
// that returns early leaves the previous query's distances, as in the original.
public class PathFinderOracle {
	static final int[][] SIZES = { { 1, 9 }, { 9, 1 }, { 2, 2 }, { 3, 3 }, { 6, 5 }, { 13, 8 }, { 24, 17 },
			{ 48, 48 } };
	static final float[] WALLS = { 0f, 0.25f, 0.45f };
	static final String[] KINDS = { "D", "L", "F", "S", "B", "P", "G", "E" };
	// the extra queries on a 48x48 map with a wall border, the size the game uses: weighted to
	// getStepBack, the from/to search (find, getStep and the private overload) and the escape search
	static final String[] BORDERED = { "B", "E", "P", "B", "S", "E", "B", "F" };
	static final int BORDERED_QUERIES = 40;

	static Method fromTo, toGoals, escape;

	static String bits(boolean[] a) {
		StringBuilder b = new StringBuilder(a.length);
		for (boolean x : a) b.append(x ? '1' : '0');
		return b.toString();
	}

	static String ints(int[] a) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < a.length; i++) {
			if (i > 0) b.append(' ');
			b.append(a[i]);
		}
		return b.toString();
	}

	// every cell of PathFinder.distance, x for Integer.MAX_VALUE, a run of k equal values as v*k
	static String dump() {
		StringBuilder b = new StringBuilder();
		int[] d = PathFinder.distance;
		for (int i = 0; i < d.length;) {
			int k = 1;
			while (i + k < d.length && d[i + k] == d[i]) k++;
			if (i > 0) b.append(' ');
			if (d[i] == Integer.MAX_VALUE) b.append('x');
			else b.append(d[i]);
			if (k > 1) b.append('*').append(k);
			i += k;
		}
		return b.toString();
	}

	// a cell: mostly a passable one, sometimes any
	static int cell(Random r, boolean[] passable) {
		int size = passable.length;
		if (r.nextInt(4) != 0) {
			for (int t = 0; t < 20; t++) {
				int c = r.nextInt(size);
				if (passable[c]) return c;
			}
		}
		return r.nextInt(size);
	}

	// a cell near c (within 3 in each direction, clamped to the map), or c itself
	static int near(Random r, int c, int w, int h) {
		int x = Math.max(0, Math.min(w - 1, c % w + r.nextInt(7) - 3));
		int y = Math.max(0, Math.min(h - 1, c / w + r.nextInt(7) - 3));
		return x + y * w;
	}

	// a private method's result, or "throws" when the original throws ArrayIndexOutOfBoundsException
	static String call(Method m, Object... args) throws IllegalAccessException {
		try {
			return m.invoke(null, args).toString();
		} catch (InvocationTargetException e) {
			if (e.getCause() instanceof ArrayIndexOutOfBoundsException) return "throws";
			throw new RuntimeException(e.getCause());
		}
	}

	static void query(String kind, Random r, int w, int h, boolean[] passable) throws Exception {
		int size = w * h;
		StringBuilder b = new StringBuilder(kind);
		String result;
		switch (kind) {
			case "D": {
				int to = cell(r, passable);
				b.append(' ').append(to);
				PathFinder.buildDistanceMap(to, passable);
				result = "-";
				break;
			}
			case "L": {
				int to = cell(r, passable);
				int limit = r.nextInt(6) == 0 ? Integer.MAX_VALUE : r.nextInt(12);
				b.append(' ').append(to).append(' ').append(limit);
				PathFinder.buildDistanceMap(to, passable, limit);
				result = "-";
				break;
			}
			case "F": {
				int from = cell(r, passable);
				int to = r.nextInt(8) == 0 ? from : cell(r, passable);
				b.append(' ').append(from).append(' ').append(to);
				PathFinder.Path p = null;
				try {
					p = PathFinder.find(from, to, passable);
					if (p == null) {
						result = "null";
					} else {
						StringBuilder s = new StringBuilder("path");
						for (int c : p) s.append(' ').append(c);
						result = s.toString();
					}
				} catch (ArrayIndexOutOfBoundsException e) {
					result = "throws";
				}
				break;
			}
			case "S": {
				int from = cell(r, passable);
				int to = r.nextInt(8) == 0 ? from : (r.nextBoolean() ? near(r, from, w, h) : cell(r, passable));
				b.append(' ').append(from).append(' ').append(to);
				try {
					result = Integer.toString(PathFinder.getStep(from, to, passable));
				} catch (ArrayIndexOutOfBoundsException e) {
					result = "throws";
				}
				break;
			}
			case "B": {
				int cur = cell(r, passable);
				int from = r.nextInt(8) == 0 ? cur : near(r, cur, w, h);
				int[] looks = { 4, 8, 0, 1, 3, 20 };
				int look = looks[r.nextInt(looks.length)];
				boolean can = r.nextBoolean();
				b.append(' ').append(cur).append(' ').append(from).append(' ').append(look).append(' ')
						.append(can ? 1 : 0);
				boolean[] copy = passable.clone();
				String step;
				try {
					step = Integer.toString(PathFinder.getStepBack(cur, from, look, copy, can));
				} catch (ArrayIndexOutOfBoundsException e) {
					step = "throws";
				}
				result = step + " | " + bits(copy);
				break;
			}
			case "P": {
				int from = cell(r, passable);
				int to = r.nextInt(8) == 0 ? from : cell(r, passable);
				b.append(' ').append(from).append(' ').append(to);
				result = call(fromTo, from, to, passable);
				break;
			}
			case "G": {
				int from = cell(r, passable);
				boolean[] goals = new boolean[size];
				float density = r.nextInt(3) == 0 ? 0f : r.nextFloat() * 0.1f;
				for (int i = 0; i < size; i++) goals[i] = r.nextFloat() < density;
				if (r.nextInt(6) == 0) goals[from] = true;
				b.append(' ').append(from).append(' ').append(bits(goals));
				result = call(toGoals, from, goals, passable);
				break;
			}
			default: { // E
				int cur = cell(r, passable);
				int from = r.nextInt(8) == 0 ? cur : near(r, cur, w, h);
				int look = r.nextInt(10);
				b.append(' ').append(cur).append(' ').append(from).append(' ').append(look);
				result = call(escape, cur, from, look, passable);
				break;
			}
		}
		b.append(" | ").append(result).append(" | ").append(dump());
		System.out.println(b);
	}

	public static void main(String[] args) throws Exception {
		fromTo = PathFinder.class.getDeclaredMethod("buildDistanceMap", int.class, int.class, boolean[].class);
		toGoals = PathFinder.class.getDeclaredMethod("buildDistanceMap", int.class, boolean[].class,
				boolean[].class);
		escape = PathFinder.class.getDeclaredMethod("buildEscapeDistanceMap", int.class, int.class, int.class,
				boolean[].class);
		fromTo.setAccessible(true);
		toGoals.setAccessible(true);
		escape.setAccessible(true);

		Random r = new Random(20261130L);
		for (int[] wh : SIZES) {
			int w = wh[0], h = wh[1], size = w * h;
			for (float walls : WALLS) {
				for (int border = 0; border < 2; border++) {
					if (border == 1 && (w < 3 || h < 3)) continue;
					boolean[] passable = new boolean[size];
					for (int i = 0; i < size; i++) {
						int x = i % w, y = i / w;
						boolean edge = x == 0 || y == 0 || x == w - 1 || y == h - 1;
						passable[i] = !(border == 1 && edge) && r.nextFloat() >= walls;
					}
					PathFinder.setMapSize(w, h);
					System.out.println("M " + w + " " + h + " " + bits(passable));
					System.out.println("N " + ints(PathFinder.NEIGHBOURS4) + " | " + ints(PathFinder.NEIGHBOURS8) + " | "
							+ ints(PathFinder.NEIGHBOURS9) + " | " + ints(PathFinder.CIRCLE4) + " | "
							+ ints(PathFinder.CIRCLE8));
					// the arrays as setMapSize leaves them, before any search
					System.out.println("Z | - | " + dump());
					int queries = size >= 1000 ? 12 : 20;
					for (int q = 0; q < queries; q++) {
						query(KINDS[q % KINDS.length], r, w, h, passable);
					}
					if (size >= 1000 && border == 1) {
						for (int q = 0; q < BORDERED_QUERIES; q++) {
							query(BORDERED[q % BORDERED.length], r, w, h, passable);
						}
					}
				}
			}
		}
	}
}
