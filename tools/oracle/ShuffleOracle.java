import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.watabou.noosa.Game;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;
import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collections;

// Prints what the original's two bare java.util.Collections.shuffle(list) calls of the ported code
// give (issue #74), for tests/spec/shuffle.spec.luau, which makes the same calls on the port:
//   bash tools/oracle/run-shuffle.sh > tests/fixtures/shuffle.txt
// Mob.restoreAllies (Mob.java:1776) and Hero.reallyDie (Hero.java:2289). That overload draws from
// Collections' own private static generator, never from watabou's Random: each case sets it to
// new java.util.Random(31 * seed) by reflection (run-shuffle.sh opens java.util) and runs under
// Random.pushGenerator(seed), then prints where things landed, Collections' next nextInt(1000)
// and the game generator's next Random.Int(1000).
// The original is the one tools/oracle/run-levelgen.sh builds headless from ../spd-reference,
// unchanged, set up as HeroOracle sets it up (a headless application, an empty profile, a new game
// started by Dungeon.init, a Game instance with no scene up). Headless, Level.drop gives a heap with no sprite (no scene adds one),
// so reallyDie throws at the first `.sprite.drop(pos)` when the backpack holds anything: the
// "kit" case stops there, after the first item has dropped; the "empty" case empties the backpack
// first and runs reallyDie to its end.
public class ShuffleOracle {

	static final StringBuilder out = new StringBuilder();

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) out.append(' ');
			out.append(parts[i]);
		}
		out.append('\n');
	}

	// java.util.Collections' private static Random r
	static final Field COLLECTIONS_R;
	// Mob.intelligentAlly is protected
	static final Field INTELLIGENT_ALLY;
	// Mob's private static heldAllies, in the order restoreAllies puts them back
	static final Field HELD_ALLIES;
	static {
		try {
			COLLECTIONS_R = Collections.class.getDeclaredField("r");
			COLLECTIONS_R.setAccessible(true);
			INTELLIGENT_ALLY = Mob.class.getDeclaredField("intelligentAlly");
			INTELLIGENT_ALLY.setAccessible(true);
			HELD_ALLIES = Mob.class.getDeclaredField("heldAllies");
			HELD_ALLIES.setAccessible(true);
		} catch (ReflectiveOperationException e) {
			throw new ExceptionInInitializerError(e);
		}
	}

	static final long[] SEEDS = { 1, 2, 3, 7, 42, 101, 202, 5429503678975L };

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("shuffle-profile");
		int code = 0;
		try {
			run(profile);
			OutputStream o = System.out;
			o.write(out.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		} finally {
			deleteTree(profile);
		}
		System.exit(code);
	}

	static void deleteTree(Path p) throws java.io.IOException {
		if (!java.nio.file.Files.exists(p)) return;
		try (java.util.stream.Stream<Path> s = java.nio.file.Files.walk(p)) {
			s.sorted(java.util.Comparator.reverseOrder()).forEach(q -> q.toFile().delete());
		}
	}

	static void run(Path profile) throws Exception {
		java.util.Locale.setDefault(java.util.Locale.ENGLISH);
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());
		Game.version = "4.0.3";
		Game.versionCode = 932;
		String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);

		line("# ShuffleOracle: Shattered Pixel Dungeon 4.0.3 headless, JDK", System.getProperty("java.version"));

		GamesInProgress.selectedClass = null;
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Badges.loadGlobal();
		Journal.loadGlobal();
		// Level.drop asks Game.scene(): a game with no scene up, as HeroOracle's world() makes it
		Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		f.setAccessible(true);
		sun.misc.Unsafe unsafe = (sun.misc.Unsafe) f.get(null);
		Game.instance = (Game) unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);

		for (long seed : SEEDS) {
			for (int allies = 1; allies <= 3; allies++) {
				allies(seed, allies);
			}
		}
		for (long seed : SEEDS) {
			death(seed, "kit");
			death(seed, "empty");
		}
	}

	// a new game, as HeroOracle starts one
	static void init(HeroClass cls, long seed) {
		GamesInProgress.selectedClass = cls;
		GamesInProgress.randomizedClass = false;
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Dungeon.customSeedText = "";
		Dungeon.seed = seed;
		Actor.fixTime();
		Mob.clearHeldAllies();
		Dungeon.init();
	}

	static final int W = 7, H = 7, HERO = 24, BLOCKED = 25;

	// HeroOracle's level(): a SewerLevel with what Level.create resets, walls around an empty 5x5
	// floor, finished as a built level with no rooms; here one neighbour of the hero is a wall too
	static SewerLevel level() throws Exception {
		SewerLevel lv = new SewerLevel();
		lv.mobs = new java.util.HashSet<>();
		lv.heaps = new com.watabou.utils.SparseArray<>();
		lv.blobs = new java.util.HashMap<>();
		lv.plants = new com.watabou.utils.SparseArray<>();
		lv.traps = new com.watabou.utils.SparseArray<>();
		lv.transitions = new ArrayList<>();
		lv.setSize(W, H);
		for (int i = 0; i < lv.length(); i++) {
			int x = i % W, y = i / W;
			lv.map[i] = x == 0 || y == 0 || x == W - 1 || y == H - 1 || i == BLOCKED ? Terrain.WALL : Terrain.EMPTY;
		}
		lv.buildFlagMaps();
		lv.cleanWalls();
		Field rooms = RegularLevel.class.getDeclaredField("rooms");
		rooms.setAccessible(true);
		rooms.set(lv, new ArrayList<>());
		return lv;
	}

	// a new Warrior on a new level(), at HERO, seeing every cell
	static Hero onLevel() throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		Dungeon.level = level();
		h.pos = HERO;
		h.fieldOfView = new boolean[Dungeon.level.length()];
		java.util.Arrays.fill(h.fieldOfView, true);
		return h;
	}

	static final int[] ALLY_CELLS = { 8, 12, 38 };

	// Mob.holdAllies then restoreAllies(level, pos): the held allies are put back on the cells
	// around the hero in the order Collections.shuffle gives
	static void allies(long seed, int n) throws Exception {
		onLevel();
		for (int i = 0; i < n; i++) {
			Rat r = new Rat();
			r.alignment = Char.Alignment.ALLY;
			INTELLIGENT_ALLY.setBoolean(r, true);
			r.pos = ALLY_CELLS[i];
			Dungeon.level.mobs.add(r);
		}
		Mob.holdAllies(Dungeon.level);
		// holdAllies walks level.mobs, a HashSet of mobs, in identity-hash order, which no run
		// repeats: the allies are printed in the order they were held, which is the order they are
		// put back on the shuffled cells (the port's HashSet of objects walks in insertion order)
		@SuppressWarnings("unchecked")
		ArrayList<Mob> held = new ArrayList<>((ArrayList<Mob>) HELD_ALLIES.get(null));
		COLLECTIONS_R.set(null, new java.util.Random(31 * seed));
		Random.pushGenerator(seed);
		int next;
		try {
			Mob.restoreAllies(Dungeon.level, HERO);
			next = Random.Int(1000);
		} finally {
			Random.popGenerator();
		}
		StringBuilder pos = new StringBuilder();
		for (Mob m : held) {
			if (pos.length() > 0) pos.append(',');
			pos.append(m.pos).append(':').append(m.state == m.WANDERING).append(':').append(Dungeon.level.mobs.contains(m));
		}
		line("ALLIES", seed, n, pos, collectionsNext(), next);
	}

	static int collectionsNext() throws Exception {
		return ((java.util.Random) COLLECTIONS_R.get(null)).nextInt(1000);
	}

	// Hero.reallyDie: the hero's backpack is dropped on the cells around him, in shuffled order
	static void death(long seed, String kind) throws Exception {
		Hero h = onLevel();
		if (kind.equals("empty")) h.belongings.backpack.items.clear();
		COLLECTIONS_R.set(null, new java.util.Random(31 * seed));
		Random.pushGenerator(seed);
		String stop = "end";
		int next;
		try {
			try {
				Hero.reallyDie(null);
			} catch (NullPointerException e) {
				// the first dropped heap's missing sprite (see the header)
				StackTraceElement top = e.getStackTrace()[0];
				if (!top.getClassName().endsWith(".Hero") || !top.getMethodName().equals("reallyDie")) throw e;
				stop = "sprite";
			}
			next = Random.Int(1000);
		} finally {
			Random.popGenerator();
		}
		StringBuilder heaps = new StringBuilder();
		for (int cell = 0; cell < Dungeon.level.length(); cell++) {
			Heap heap = Dungeon.level.heaps.get(cell);
			if (heap == null) continue;
			for (Item i : heap.items) {
				if (heaps.length() > 0) heaps.append(',');
				heaps.append(cell).append(':').append(i.getClass().getSimpleName()).append(':').append(i.quantity());
			}
		}
		line("DEATH", seed, kind, stop, heaps.length() == 0 ? "-" : heaps, h.belongings.backpack.items.size(),
				collectionsNext(), next);
	}
}
