import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.painters.Painter;
import com.shatteredpixel.shatteredpixeldungeon.levels.painters.SewerPainter;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.ChillingTrap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.GatewayTrap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.WornDartTrap;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.ApplicationAdapter;
import com.watabou.utils.Point;
import com.watabou.utils.Random;
import com.watabou.utils.Rect;

// Prints what the original's painters do, for tests/spec/painters.spec.luau:
//   bash tools/oracle/run-painters.sh > tests/fixtures/painters.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
//
// Lines: "P <case> <w> <h> <map>" after a Painter primitive on a blank wall map; "S <seed> <depth>
// <feeling> <nTraps> <w> <h> <before> <after> <traps> <next>" for SewerPainter.paint(level, null) (water,
// grass, traps and decoration over a whole level), where <traps> lists "cell:class:visible" and
// <next> is the next Random.Int() of the generator the case pushed.
public class PaintersOracle {

	static String map(Level l) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < l.length(); i++) {
			if (i > 0) b.append(',');
			b.append(l.map[i]);
		}
		return b.toString();
	}

	static Level blank(int w, int h) {
		SewerLevel l = new SewerLevel();
		l.setSize(w, h);
		return l;
	}

	static void p(String name, Level l) {
		System.out.println("P " + name + " " + l.width() + " " + l.height() + " " + map(l));
	}

	public static void main(String[] args) {
		try {
			run();
		} catch (Throwable t) {
			// the headless application's thread would keep the JVM alive after a failure
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}

	static void run() throws Exception {
		new HeadlessApplication(new ApplicationAdapter() {});
		// what Game.create would have set; Document's static block reads it
		com.watabou.noosa.Game.version = "4.0.3";
		com.watabou.noosa.Game.versionCode = 932;

		// ---- primitives ----
		Level l;
		l = blank(9, 7); Painter.fill(l, 1, 2, 5, 3, Terrain.EMPTY); p("fill_xywh", l);
		l = blank(9, 7); Painter.fill(l, new Rect(1, 1, 8, 6), Terrain.WATER); p("fill_rect", l);
		l = blank(9, 7); Painter.fill(l, new Rect(0, 0, 9, 7), 1, Terrain.EMPTY); p("fill_m", l);
		l = blank(9, 7); Painter.fill(l, new Rect(0, 0, 9, 7), 1, 2, 3, 1, Terrain.GRASS); p("fill_ltrb", l);
		l = blank(9, 7); Painter.set(l, 10, Terrain.DOOR); Painter.set(l, 2, 3, Terrain.TRAP); Painter.set(l, new Point(8, 6), Terrain.STATUE); p("set", l);
		int[][] lines = {
			{0, 0, 8, 6}, {8, 6, 0, 0}, {1, 5, 7, 2}, {4, 0, 4, 6}, {0, 3, 8, 3}, {2, 6, 5, 0}, {7, 1, 1, 4}, {0, 6, 3, 0}, {6, 0, 0, 1},
		};
		for (int i = 0; i < lines.length; i++) {
			l = blank(9, 7);
			int[] c = lines[i];
			Painter.drawLine(l, new Point(c[0], c[1]), new Point(c[2], c[3]), Terrain.EMPTY_SP);
			p("line" + i, l);
		}
		for (int w = 1; w <= 11; w++) {
			for (int h = 1; h <= 9; h += 2) {
				l = blank(13, 11);
				Painter.fillEllipse(l, 1, 1, w, h, Terrain.WATER);
				p("ellipse_" + w + "x" + h, l);
				l = blank(13, 11);
				Painter.fillDiamond(l, 1, 1, w, h, Terrain.EMPTY);
				p("diamond_" + w + "x" + h, l);
			}
		}
		l = blank(13, 11); Painter.fillEllipse(l, new Rect(1, 1, 12, 10), Terrain.WATER); p("ellipse_rect", l);
		l = blank(13, 11); Painter.fillEllipse(l, new Rect(0, 0, 13, 11), 2, Terrain.WATER); p("ellipse_m", l);
		l = blank(13, 11); Painter.fillDiamond(l, new Rect(1, 1, 12, 10), Terrain.EMPTY); p("diamond_rect", l);
		l = blank(13, 11); Painter.fillDiamond(l, new Rect(0, 0, 13, 11), 2, Terrain.EMPTY); p("diamond_m", l);

		// ---- a whole sewer painter over a level with no rooms ----
		long[] seeds = {1, 2, 3, 42, 777, 123456, 5429503678975L};
		Level.Feeling[] feelings = {Level.Feeling.NONE, Level.Feeling.WATER, Level.Feeling.GRASS, Level.Feeling.TRAPS, Level.Feeling.NONE, Level.Feeling.SECRETS, Level.Feeling.NONE};
		for (int k = 0; k < seeds.length; k++) {
			long seed = seeds[k];
			int depth = 1 + k % 4;
			Dungeon.depth = depth;
			Random.pushGenerator(seed);
			int w = 18 + Random.Int(14), h = 14 + Random.Int(12);
			SewerLevel lv = new SewerLevel();
			lv.feeling = feelings[k];
			// what Level.create resets before each build
			lv.mobs = new java.util.HashSet<>();
			lv.heaps = new com.watabou.utils.SparseArray<>();
			lv.blobs = new java.util.HashMap<>();
			lv.plants = new com.watabou.utils.SparseArray<>();
			lv.traps = new com.watabou.utils.SparseArray<>();
			lv.setSize(w, h);
			// a map of rooms of floor with wall borders and some water, as a painted level has
			for (int i = 0; i < lv.length(); i++) {
				int x = i % w, y = i / w;
				boolean border = x == 0 || y == 0 || x == w - 1 || y == h - 1;
				int r = Random.Int(10);
				lv.map[i] = border ? Terrain.WALL : (r < 6 ? Terrain.EMPTY : r < 8 ? Terrain.WALL : r < 9 ? Terrain.WATER : Terrain.EMPTY_SP);
			}
			String before = map(lv);
			int nTraps = 2 + Random.Int(3);
			Class<?>[] classes = depth == 1 ? new Class<?>[]{WornDartTrap.class} : new Class<?>[]{ChillingTrap.class, WornDartTrap.class, GatewayTrap.class};
			float[] chances = depth == 1 ? new float[]{1} : new float[]{4, 4, 1};
			float water = lv.feeling == Level.Feeling.WATER ? 0.85f : 0.30f;
			float grass = lv.feeling == Level.Feeling.GRASS ? 0.80f : 0.20f;
			new SewerPainter().setWater(water, 5).setGrass(grass, 4).setTraps(nTraps, classes, chances).paint(lv, null);
			StringBuilder traps = new StringBuilder();
			for (int cell : lv.traps.keyArray()) {
				if (traps.length() > 0) traps.append(',');
				traps.append(cell).append(':').append(lv.traps.get(cell).getClass().getSimpleName()).append(':').append(lv.traps.get(cell).visible ? 1 : 0);
			}
			System.out.println("S " + seed + " " + depth + " " + lv.feeling.name() + " " + nTraps + " " + w + " " + h + " " + before + " " + map(lv) + " " + (traps.length() == 0 ? "-" : traps) + " " + Random.Int());
			Random.popGenerator();
		}
	}
}
