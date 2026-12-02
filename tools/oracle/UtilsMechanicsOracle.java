import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.mechanics.Ballistica;
import com.shatteredpixel.shatteredpixeldungeon.mechanics.ConeAOE;
import com.shatteredpixel.shatteredpixeldungeon.mechanics.ShadowCaster;

import java.util.List;

// Prints what the original ShadowCaster, Ballistica and ConeAOE (compiled from ../spd-reference
// unchanged) give on fixed maps, for tests/spec/utils_mechanics.spec.luau, which reads the maps
// from the same output and replays every query:
//   tools/oracle/run-utils.sh UtilsMechanicsOracle > tests/fixtures/utils_mechanics.txt
// The map legend is in tools/oracle/stubs-utils/.../levels/Level.java.
public class UtilsMechanicsOracle {

	static final String[][] MAPS = {
		{
			"################",
			"#......#.......#",
			"#..m...+...S...#",
			"#.w....#....\"\".#",
			"#.~~...#....B..#",
			"###+####'#######",
			"#......#.......#",
			"#..S...D..^....#",
			"#..\"\"\"..#..X...#",
			"#.m....W#......#",
			"#......#....~..#",
			"################",
		},
		{
			"########################",
			"#......................#",
			"#..#....#.......#......#",
			"#......................#",
			"#.....S.......##.......#",
			"#...........m..........#",
			"#..#.....~~............#",
			"#........~~.....#......#",
			"#..........w...........#",
			"#....B.....\"...........#",
			"#...........\"..........#",
			"#......#...............#",
			"#..................S...#",
			"#...m...........#......#",
			"#......................#",
			"#..#.......#...........#",
			"#...............m......#",
			"#......#..........#....#",
			"#......................#",
			"########################",
		},
		{
			".........",
			".........",
			"....m....",
			".........",
			"..S......",
			".........",
			".........",
		},
	};

	// Ballistica sources per map, as cells
	static final int[][] SOURCES = {
		{ 2 * 16 + 3, 7 * 16 + 12, 10 * 16 + 1, 5 * 16 },
		{ 5 * 24 + 12, 18 * 24 + 2 },
		{ 2 * 9 + 4, 1 * 9 + 1 },
	};

	static final int[] PARAMS = {
		Ballistica.PROJECTILE,
		Ballistica.MAGIC_BOLT,
		Ballistica.WONT_STOP,
		Ballistica.STOP_TARGET | Ballistica.STOP_SOLID | Ballistica.IGNORE_SOFT_SOLID,
		Ballistica.STOP_CHARS,
		Ballistica.STOP_SOLID | Ballistica.IGNORE_SOFT_SOLID,
		Ballistica.STOP_TARGET,
		Ballistica.STOP_SOLID,
	};

	// field-of-view distances: every STEP-th cell of each map views at these
	static final int[] FOV_DIST = { 1, 2, 3, 8 };
	static final int[] FOV_STEP = { 1, 6, 1 };
	// and every STEP_FEW-th cell at these as well
	static final int[] FOV_DIST_FEW = { -1, 0, 4, 5, 6, 20, 25 };
	static final int[] FOV_STEP_FEW = { 7, 29, 5 };
	// Ballistica targets: every TARGET_STEP-th cell
	static final int[] TARGET_STEP = { 1, 3, 1 };

	// cone cores per map: from, to, params
	static final int[][][] CORES = {
		{
			{ 2 * 16 + 3, 2 * 16 + 10, Ballistica.PROJECTILE },
			{ 2 * 16 + 3, 9 * 16 + 3, Ballistica.MAGIC_BOLT },
			{ 7 * 16 + 12, 2 * 16 + 12, Ballistica.MAGIC_BOLT },
			{ 7 * 16 + 12, 8 * 16 + 2, Ballistica.WONT_STOP },
			{ 9 * 16 + 2, 9 * 16 + 6, Ballistica.PROJECTILE },
			{ 7 * 16 + 12, 7 * 16 + 12, Ballistica.PROJECTILE },
			{ 1 * 16 + 1, 10 * 16 + 14, Ballistica.STOP_TARGET | Ballistica.STOP_SOLID },
			// a cone whose outer arc finds other cells if the scan angle is not rounded to float
			{ 7 * 16 + 12, 1 * 16 + 6, Ballistica.PROJECTILE },
		},
		{
			{ 5 * 24 + 12, 5 * 24 + 20, Ballistica.PROJECTILE },
			{ 5 * 24 + 12, 15 * 24 + 4, Ballistica.MAGIC_BOLT },
			{ 18 * 24 + 2, 1 * 24 + 22, Ballistica.WONT_STOP },
			{ 10 * 24 + 10, 3 * 24 + 13, Ballistica.STOP_TARGET | Ballistica.STOP_SOLID | Ballistica.IGNORE_SOFT_SOLID },
			{ 13 * 24 + 4, 13 * 24 + 1, Ballistica.PROJECTILE },
			{ 8 * 24 + 20, 16 * 24 + 16, Ballistica.MAGIC_BOLT },
			{ 5 * 24 + 12, 2 * 24 + 9, Ballistica.STOP_TARGET | Ballistica.STOP_SOLID },
		},
		{
			{ 2 * 9 + 4, 5 * 9 + 7, Ballistica.PROJECTILE },
			{ 3 * 9 + 1, 3 * 9 + 7, Ballistica.WONT_STOP },
		},
	};

	// cone shapes: maxDist (NaN = the two-argument constructor), degrees, ballistica params
	static final float[] CONE_MAX = { Float.NaN, 8, 3.5f, 5, Float.POSITIVE_INFINITY, 2.2f, 6 };
	static final float[] CONE_DEG = { 90, 60, 30, 120, 360, 45.5f, 10 };
	static final int[] CONE_PARAMS = {
		0,
		Ballistica.STOP_TARGET | Ballistica.STOP_SOLID | Ballistica.IGNORE_SOFT_SOLID,
		Ballistica.MAGIC_BOLT,
		Ballistica.PROJECTILE,
		Ballistica.WONT_STOP,
		Ballistica.STOP_SOLID | Ballistica.IGNORE_SOFT_SOLID,
		Ballistica.STOP_CHARS | Ballistica.STOP_SOLID,
	};

	static String hex(boolean[] a) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < a.length; i += 4) {
			int v = 0;
			for (int k = 0; k < 4; k++) {
				v = v * 2 + (i + k < a.length && a[i + k] ? 1 : 0);
			}
			b.append(Character.forDigit(v, 16));
		}
		return b.toString();
	}

	static void fov(int m, Level level, int cell, int dist) {
		boolean[] fov = new boolean[level.length()];
		int before = ShatteredPixelDungeon.reports;
		int w = level.width();
		ShadowCaster.castShadow(cell % w, cell / w, w, fov, level.losBlocking, dist);
		int reported = ShatteredPixelDungeon.reports - before;
		System.out.println("F " + m + " " + cell + " " + dist + " " + reported + " " + hex(fov));
	}

	public static void main(String[] args) {
		StringBuilder b = new StringBuilder("RND");
		for (int i = 1; i <= ShadowCaster.MAX_DISTANCE; i++) {
			b.append(" |");
			for (int j = 0; j <= i; j++) b.append(' ').append(ShadowCaster.rounding[i][j]);
		}
		System.out.println(b);

		b = new StringBuilder("P");
		for (int p : PARAMS) b.append(' ').append(p);
		System.out.println(b);
		// cone shapes as float bits (maxDist NaN: the two-argument constructor)
		for (int v = 0; v < CONE_MAX.length; v++) {
			System.out.println("K " + v + " " + Float.floatToIntBits(CONE_MAX[v]) + " "
					+ Float.floatToIntBits(CONE_DEG[v]) + " " + CONE_PARAMS[v]);
		}

		for (int m = 0; m < MAPS.length; m++) {
			Level level = new Level(MAPS[m]);
			Dungeon.level = level;
			System.out.println("M " + m + " " + level.width() + " " + level.height());
			for (String row : MAPS[m]) System.out.println("R " + row);

			// ShadowCaster
			for (int cell = 0; cell < level.length(); cell += FOV_STEP[m]) {
				for (int d : FOV_DIST) fov(m, level, cell, d);
			}
			for (int cell = 0; cell < level.length(); cell += FOV_STEP_FEW[m]) {
				for (int d : FOV_DIST_FEW) fov(m, level, cell, d);
			}

			// Ballistica: the path depends on from and to only; the collision on the params
			for (int from : SOURCES[m]) {
				for (int to = 0; to < level.length(); to += TARGET_STEP[m]) {
					b = new StringBuilder("B " + m + " " + from + " " + to + " |");
					Ballistica first = new Ballistica(from, to, PARAMS[0]);
					b.append(' ').append(first.path.size());
					for (int c : first.path) b.append(' ').append(c);
					b.append(" |");
					for (int p : PARAMS) {
						Ballistica ray = new Ballistica(from, to, p);
						if (!ray.path.equals(first.path)) throw new IllegalStateException("path depends on params");
						b.append(' ').append(ray.collisionPos).append(' ').append(ray.dist);
					}
					System.out.println(b);
				}
			}

			// ConeAOE
			for (int[] core : CORES[m]) {
				Ballistica coreRay = new Ballistica(core[0], core[1], core[2]);
				for (int v = 0; v < CONE_MAX.length; v++) {
					ConeAOE cone = Float.isNaN(CONE_MAX[v])
							? new ConeAOE(coreRay, CONE_DEG[v])
							: new ConeAOE(coreRay, CONE_MAX[v], CONE_DEG[v], CONE_PARAMS[v]);
					b = new StringBuilder("C " + m + " " + core[0] + " " + core[1] + " " + core[2] + " " + v + " |");
					for (int c : cone.cells) b.append(' ').append(c);
					b.append(" |");
					for (Ballistica ray : cone.rays) {
						b.append(' ').append(ray.collisionPos).append(':').append(ray.dist).append(':').append(ray.path.size());
					}
					b.append(" |");
					for (Ballistica ray : cone.outerRays) b.append(' ').append(ray.collisionPos);
					System.out.println(b);
				}
			}

			// subPath, including the ranges that make subList throw
			int[][] subs = { { 0, 99 }, { 1, 3 }, { 2, 1 }, { 3, 1 }, { -1, 2 }, { 0, -1 }, { 4, 4 }, { 5, 99 } };
			for (int from : SOURCES[m]) {
				Ballistica ray = new Ballistica(from, level.length() - 1 - from, Ballistica.MAGIC_BOLT);
				for (int[] s : subs) {
					int before = ShatteredPixelDungeon.reports;
					List<Integer> sub = ray.subPath(s[0], s[1]);
					b = new StringBuilder("S " + m + " " + from + " " + s[0] + " " + s[1] + " "
							+ (ShatteredPixelDungeon.reports - before) + " |");
					for (int c : sub) b.append(' ').append(c);
					System.out.println(b);
				}
			}
		}
	}
}
