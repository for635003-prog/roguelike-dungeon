import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barrier;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM300;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Pylon;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.CavesBossLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.DM300Sprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.PylonSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PathFinder;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import com.watabou.utils.SparseArray;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.TreeSet;

// Runs the original's DM-300 fight (CavesBossLevel with its PylonEnergy, DM300 with its
// FallingRockBuff, Pylon, DelayedRockFall; compiled unchanged from ../spd-reference by
// tools/oracle/levelgen) headless and prints, one record per line, what
// tests/spec/caves_boss.spec.luau compares with the port:
//
//   bash tools/oracle/run-caves-boss.sh > tests/fixtures/caves_boss.txt
//
// Every record starts from the arena as CavesBossLevel.build() makes it under the record's seed (the
// floor-15 levelgen fixtures check whole floors; here the arena is the stage), its four pylons from
// createMobs(), the hero (a Warrior, 300 HP, level 30, nothing on it) and, where the record needs
// it, DM-300. The level's drop() logs what is dropped and gives a heap whose sprite logs drop().
// Every character has a sprite that shows nothing (never visible) and logs status texts, places,
// moves, zaps, slams, charges and deaths; the pylons' is a PylonSprite and DM-300's a DM300Sprite
// (made without their constructors, which load textures), as the fight casts them.
// tools/oracle/stubs-traps's CellEmitter (an emitter that starts nothing) is compiled ahead of the
// original, as headless the original's fails at once. Dungeon.depth is 15. The records are described
// where they are made.
public class CavesBossOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();

	static void emit(String s) {
		OUT.append(s).append('\n');
	}

	static void log(String s) {
		if (LOG.length() > 0) LOG.append(';');
		LOG.append(s);
	}

	static String hex(String s) {
		if (s == null) return "null";
		StringBuilder b = new StringBuilder();
		for (byte x : s.getBytes(StandardCharsets.UTF_8)) b.append(String.format("%02x", x & 0xff));
		return b.length() == 0 ? "-" : b.toString();
	}

	static Object field(Object o, String name) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field fl = c.getDeclaredField(name);
				fl.setAccessible(true);
				return fl.get(o);
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(name);
	}

	static void setField(Object o, String name, Object v) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field fl = c.getDeclaredField(name);
				fl.setAccessible(true);
				fl.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(name);
	}

	static Object call(Object o, String name, Class<?>[] types, Object... args) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Method m = c.getDeclaredMethod(name, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchMethodException(name);
	}

	static Object unsafeMake(Class<?> c) {
		try {
			Field u = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			u.setAccessible(true);
			return ((sun.misc.Unsafe) u.get(null)).allocateInstance(c);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
	}

	static String blobCells(Class<? extends Blob> type) {
		Blob b = Dungeon.level.blobs.get(type);
		StringBuilder s = new StringBuilder();
		if (b != null) {
			for (int i = 0; i < Dungeon.level.length(); i++) {
				if (b.cur[i] > 0) s.append(s.length() > 0 ? "," : "").append(i).append(':').append(b.cur[i]);
			}
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static int blobCount(Class<? extends Blob> type) {
		Blob b = Dungeon.level.blobs.get(type);
		int n = 0;
		if (b != null) {
			for (int i = 0; i < Dungeon.level.length(); i++) if (b.cur[i] > 0) n++;
		}
		return n;
	}

	static int probe() {
		int next = Random.Int(1000);
		Random.popGenerator();
		return next;
	}

	// ---------------- the sprites ----------------

	public static class RecSprite extends MobSprite {
		public RecSprite() {
			super();
			parent = new Group();
			visible = false;
		}

		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) { log("status " + text); }
		@Override public void showStatus(int color, String text, Object... args) { log("status " + text); }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public Emitter bottomEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	public static class RecPylonSprite extends PylonSprite {
		@Override public void activate() { log("activate"); }
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) { log("status " + text); }
		@Override public void showStatus(int color, String text, Object... args) { log("status " + text); }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	public static class RecDM300Sprite extends DM300Sprite {
		@Override public void updateChargeState(boolean enraged) { log("chargeState " + enraged); }
		@Override public void charge() { log("charge"); }
		@Override public void slam(int cell) { log("slam " + cell); }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) { log("status " + text); }
		@Override public void showStatus(int color, String text, Object... args) { log("status " + text); }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public Emitter bottomEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	// a sprite made without its constructor: alive, unseen, with a Group for a parent
	static <T extends com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite> T bare(Class<T> c) {
		T s = c.cast(unsafeMake(c));
		s.alive = true;
		s.exists = true;
		s.visible = false;
		s.parent = new Group();
		return s;
	}

	public static class RecItemSprite extends ItemSprite {
		@Override public void drop() { log("sprite drop"); }
		@Override public void drop(int from) { log("sprite drop " + from); }
	}

	// ---------------- the arena ----------------

	public static class TestArena extends CavesBossLevel {
		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + item.getClass().getSimpleName() + "x" + item.quantity() + " " + cell);
			Heap h = new Heap();
			h.sprite = (ItemSprite) unsafeMake(RecItemSprite.class);
			return h;
		}
	}

	static TestArena arena;
	static String pylonOrder;
	static Hero hero;
	static int W;

	static int cell(int x, int y) {
		return x + y * W;
	}

	// the arena under the seed: build() (retried as Level.create retries it), flag maps, the pylons
	static TestArena build(long seed) throws Exception {
		Actor.clear();
		TestArena l = new TestArena();
		l.mobs = new HashSet<>();
		l.heaps = new SparseArray<>();
		l.blobs = new HashMap<>();
		l.plants = new SparseArray<>();
		l.traps = new SparseArray<>();
		Dungeon.level = l;
		Method build = CavesBossLevel.class.getDeclaredMethod("build");
		build.setAccessible(true);
		Random.pushGenerator(seed);
		do {
			l.transitions = new ArrayList<>();
			l.customTiles = new ArrayList<>();
			l.customTerrain = new ArrayList<>();
			l.customWalls = new ArrayList<>();
		} while (!(Boolean) build.invoke(l));
		l.buildFlagMaps();
		l.cleanWalls();
		Method mobs = CavesBossLevel.class.getDeclaredMethod("createMobs");
		mobs.setAccessible(true);
		mobs.invoke(l);
		Random.popGenerator();
		W = l.width();
		// Level.mobs is a HashSet of mobs, which iterates in identity-hash order: no two runs agree.
		// activatePylon picks among the pylons in that order, so the records that reach it print it
		StringBuilder order = new StringBuilder();
		for (Mob m : l.mobs) order.append(order.length() > 0 ? "," : "").append(m.pos);
		pylonOrder = order.toString();
		for (Mob m : l.mobs) {
			m.sprite = bare(RecPylonSprite.class);
			m.fieldOfView = new boolean[l.length()];
			Actor.add(m);
		}
		hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.lvl = 30;
		hero.HP = hero.HT = 300;
		hero.pos = l.entrance();
		hero.sprite = new RecSprite();
		hero.fieldOfView = new boolean[l.length()];
		Dungeon.hero = hero;
		Actor.add(hero);
		arena = l;
		LOG.setLength(0);
		return l;
	}

	static Mob place(Mob m, int pos) {
		m.pos = pos;
		if (m.sprite == null) m.sprite = new RecSprite();
		m.fieldOfView = new boolean[arena.length()];
		arena.mobs.add(m);
		Actor.add(m);
		return m;
	}

	static DM300 boss(int pos) {
		DM300 d = new DM300();
		d.sprite = bare(RecDM300Sprite.class);
		return (DM300) place(d, pos);
	}

	static Rat rat(int pos) {
		Rat r = (Rat) place(new Rat(), pos);
		r.HP = r.HT = 500;
		return r;
	}

	static void fov(Char m) {
		m.fieldOfView = new boolean[arena.length()];
		arena.updateFieldOfView(m, m.fieldOfView);
	}

	static Pylon pylonAt(int pos) {
		for (Mob m : arena.mobs) if (m instanceof Pylon && m.pos == pos) return (Pylon) m;
		return null;
	}

	// the first cell, in cell order, that passes: a place to put someone
	interface CellTest {
		boolean ok(int c);
	}

	static int firstCell(CellTest t) {
		for (int c = 0; c < arena.length(); c++) if (t.ok(c)) return c;
		return -1;
	}

	static boolean free(int c) {
		return arena.passable[c] && Actor.findChar(c) == null;
	}

	// a stable hash of the map: h = h*31 + tile over every cell, modulo 2^32
	static long mapHash() {
		long h = 0;
		for (int i = 0; i < arena.length(); i++) h = (h * 31 + arena.map[i]) % 4294967296L;
		return h;
	}

	static final long[] SEEDS = { 1, 2, 3, 4, 5, 6 };

	//   arena SEED map=H entrance=E exit=X pylons=a,b,c,d next=N   the arena build() makes, its map's
	//   hash, and the generator after build and createMobs
	static void arenas() throws Exception {
		for (long seed : SEEDS) {
			build(seed);
			StringBuilder p = new StringBuilder();
			for (int pos : CavesBossLevel.pylonPositions) {
				Pylon py = pylonAt(pos);
				p.append(p.length() > 0 ? "," : "").append(py == null ? "-" : py.pos + ":" + py.HP + ":"
						+ field(py, "targetNeighbor"));
			}
			Random.pushGenerator(seed);
			int next = probe();
			emit("arena " + seed + " map=" + mapHash() + " entrance=" + arena.entrance() + " exit=" + arena.exit()
					+ " pylons=" + p + " next=" + next);
		}
	}

	//   cells SEED invalid=c,c,.. water=c,.. respawn=a,b large=a,b next=N   invalidHeroPos for every
	//   cell, setCellToWater(false, c) for the cells by the pylons (on a copy), randomRespawnCell for no
	//   one and for DM-300 (twice each, under the seed)
	static void cells() throws Exception {
		for (long seed : SEEDS) {
			build(seed);
			StringBuilder inv = new StringBuilder();
			for (int c = 0; c < arena.length(); c++) {
				if (arena.invalidHeroPos(c)) inv.append(inv.length() > 0 ? "," : "").append(c);
			}
			StringBuilder water = new StringBuilder();
			for (int pos : CavesBossLevel.pylonPositions) {
				for (int i = 0; i < 25; i++) {
					int c = pos + (i % 5 - 2) + (i / 5 - 2) * W;
					if (c < 0 || c >= arena.length()) continue;
					int before = arena.map[c];
					boolean set = arena.setCellToWater(false, c);
					water.append(water.length() > 0 ? "," : "").append(c).append(':').append(set ? 1 : 0)
							.append(':').append(arena.map[c]);
					if (set) {
						arena.map[c] = before;
						arena.buildFlagMaps();
					}
				}
			}
			Random.pushGenerator(seed);
			int r1 = arena.randomRespawnCell(null), r2 = arena.randomRespawnCell(null);
			DM300 d = new DM300();
			int l1 = arena.randomRespawnCell(d), l2 = arena.randomRespawnCell(d);
			int next = probe();
			emit("cells " + seed + " invalid=" + inv + " water=" + water + " respawn=" + r1 + "," + r2 + " large=" + l1
					+ "," + l2 + " next=" + next);
		}
	}

	//   seal SEED locked=B boss=P entrance=T gate=T heroAt=P buffs=.. qualified=B [log] next=N
	//   the hero steps next to a pylon (occupyCell), which seals the arena and lets DM-300 in
	static void seals() throws Exception {
		for (long seed : SEEDS) {
			for (int which = 0; which < 4; which += 3) {
				build(seed);
				int py = CavesBossLevel.pylonPositions[which];
				Statistics.qualifiedForBossChallengeBadge = false;
				hero.pos = firstCell(c -> free(c) && arena.distance(c, py) <= 3 && arena.distance(c, py) >= 2);
				LOG.setLength(0);
				Random.pushGenerator(seed * 10 + which);
				arena.occupyCell(hero);
				int next = probe();
				DM300 boss = null;
				for (Mob m : arena.mobs) if (m instanceof DM300) boss = (DM300) m;
				emit("seal " + seed + " pylon=" + which + " locked=" + arena.locked + " boss="
						+ (boss == null ? "-" : boss.pos + ":" + (boss.state == boss.WANDERING)) + " entrance="
						+ arena.map[arena.entrance()] + " gate=" + arena.map[cell(14, 13)] + " heroAt=" + hero.pos
						+ " buffs=" + buffsOf(hero) + " qualified=" + Statistics.qualifiedForBossChallengeBadge
						+ " [" + LOG + "] next=" + next);
			}
		}
	}

	// a free open cell of the arena near (x, y): the first one in cell order within distance 2
	static int near(int x, int y) {
		int c0 = cell(x, y);
		return firstCell(c -> free(c) && arena.openSpace[c] && arena.map[c] != Terrain.INACTIVE_TRAP
				&& arena.distance(c, c0) <= 2);
	}

	static String pylonState() {
		StringBuilder s = new StringBuilder();
		for (int pos : CavesBossLevel.pylonPositions) {
			Pylon p = pylonAt(pos);
			s.append(s.length() > 0 ? "," : "").append(p == null ? "dead" : p.alignment.name());
		}
		return s.toString();
	}

	//   charge SEED chal=C hits=.. -> per hit HP/supercharged/pylonsActivated/pylons/energy cells,
	//   then the pylons DM-300 woke are killed one by one; [log] next=N
	static void charges() throws Exception {
		for (long seed : SEEDS) {
			for (int chal = 0; chal <= 1; chal++) {
				build(seed);
				String order = pylonOrder;
				Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
				hero.pos = near(16, 30);
				Random.pushGenerator(seed);
				DM300 d = boss(near(16, 20));
				Rat src = rat(near(10, 25));
				StringBuilder s = new StringBuilder();
				for (int hit : new int[] { 40, 60, 30, 5, 80, 30, 10 }) {
					d.damage(hit, src);
					s.append(' ').append(hit).append(':').append(d.HP).append(':').append(d.isSupercharged()).append(':')
							.append(d.pylonsActivated).append(':').append(pylonState()).append(':')
							.append(blobCount(CavesBossLevel.PylonEnergy.class));
					// kill a woken pylon once DM-300 is supercharged
					for (int pos : CavesBossLevel.pylonPositions) {
						Pylon p = pylonAt(pos);
						if (p != null && p.alignment == Char.Alignment.ENEMY && d.isSupercharged()) {
							p.die(null);
							arena.mobs.remove(p);
							s.append("|kill").append(pos).append(':').append(d.isSupercharged()).append(':')
									.append(field(d, "turnsSinceLastAbility")).append(':')
									.append(blobCount(CavesBossLevel.PylonEnergy.class));
							break;
						}
					}
				}
				int next = probe();
				emit("charge " + seed + " chal=" + chal + " order=" + order + s + " alive=" + d.isAlive() + " [" + LOG + "] next=" + next);
				Dungeon.challenges = 0;
			}
		}
	}

	//   rocks SEED case=C center=.. rocks=c,c,.. delay=D heroAt=P actors=N [log] next=N
	//   DM-300's dropRocks on the hero: far off, two cells off in its sight, and adjacent
	static void rocks() throws Exception {
		for (long seed : SEEDS) {
			for (String c : new String[] { "far", "two", "adjacent" }) {
				build(seed);
				DM300 d = boss(near(16, 20));
				int dist = c.equals("far") ? 4 : c.equals("two") ? 2 : 1;
				hero.pos = firstCell(x -> free(x) && arena.distance(x, d.pos) == dist
						&& arena.trueDistance(x, d.pos) == dist && x / W == d.pos / W);
				if (hero.pos == -1) hero.pos = firstCell(x -> free(x) && arena.distance(x, d.pos) == dist);
				fov(d);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				d.dropRocks(hero);
				int next = probe();
				DM300.FallingRockBuff b = d.buff(DM300.FallingRockBuff.class);
				int[] pos = (int[]) field(b, "rockPositions");
				StringBuilder s = new StringBuilder();
				for (int p : pos) s.append(s.length() > 0 ? "," : "").append(p);
				int actors = 0;
				for (Actor a : Actor.all()) if (!(a instanceof Char) && !(a instanceof Buff)) actors++;
				emit("rocks " + seed + " case=" + c + " boss=" + d.pos + " rocks=" + s + " delay="
						+ Math.round(b.cooldown() * 100) + " heroAt=" + hero.pos + " actors=" + actors + " [" + LOG
						+ "] next=" + next);
			}
		}
	}

	//   fall SEED chal=C hero=HP:buffs rat=.. weak=HP:alive pylon=HP boss=HP [log] next=N
	//   a FallingRockBuff on DM-300 falling on the hero, a rat, a rat of 3 HP, a pylon, DM-300 and an
	//   empty cell
	static void falls() throws Exception {
		for (long seed : SEEDS) {
			for (int chal = 0; chal <= 1; chal++) {
				build(seed);
				Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
				DM300 d = boss(near(16, 20));
				Rat r = rat(near(10, 25));
				Rat w = rat(near(22, 25));
				w.HP = 3;
				hero.pos = near(16, 31);
				int empty = near(12, 30);
				Pylon p = pylonAt(CavesBossLevel.pylonPositions[1]);
				ArrayList<Integer> cells = new ArrayList<>();
				cells.add(hero.pos);
				cells.add(r.pos);
				cells.add(w.pos);
				cells.add(p.pos);
				cells.add(d.pos);
				cells.add(empty);
				DM300.FallingRockBuff b = Buff.append(d, DM300.FallingRockBuff.class, 1f);
				b.setRockPositions(cells);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				b.act();
				int next = probe();
				emit("fall " + seed + " chal=" + chal + " hero=" + hero.HP + ":" + buffsOf(hero) + " rat=" + r.HP + ":"
						+ buffsOf(r) + " weak=" + w.HP + ":" + w.isAlive() + " pylon=" + p.HP + " boss=" + d.HP + ":"
						+ buffsOf(d) + " [" + LOG + "] next=" + next);
				Dungeon.challenges = 0;
			}
		}
	}

	//   gas SEED chal=C dist=D delay=D gas=cell:amount,... [log] next=N   ventGas on the hero D cells
	//   off, then the gas actor it queues acting
	static void gases() throws Exception {
		for (long seed : new long[] { 1, 2, 3 }) {
			for (int chal = 0; chal <= 1; chal++) {
				for (int dist : new int[] { 1, 3, 6 }) {
					build(seed);
					Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
					DM300 d = boss(near(16, 20));
					hero.pos = firstCell(x -> free(x) && arena.distance(x, d.pos) == dist && x / W == d.pos / W);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					d.ventGas(hero);
					Actor gas = null;
					for (Actor a : Actor.all()) {
						if (!(a instanceof Char) && !(a instanceof Buff) && !(a instanceof Blob)) gas = a;
					}
					long delay = Math.round(gas.cooldown() * 100);
					call(gas, "act", new Class<?>[0]);
					int next = probe();
					emit("gas " + seed + " chal=" + chal + " dist=" + dist + " boss=" + d.pos + " hero=" + hero.pos
							+ " delay=" + delay + " gas=" + blobCells(ToxicGas.class) + " [" + LOG + "] next=" + next);
					Dungeon.challenges = 0;
				}
			}
		}
	}

	//   ability SEED case ret=B last=L turns=T cooldown=C rocks=N gas=N boss=P hero=P [log] next=N
	//   one act() of a hunting DM-300 that sees the hero: abilities chosen after each last ability, one
	//   used beside the hero, and a turn too early for one
	static void abilities() throws Exception {
		String[] cases = { "none", "gas", "rocks", "adjacent", "early" };
		for (long seed : SEEDS) {
			for (String c : cases) {
				build(seed);
				DM300 d = boss(near(16, 20));
				int dist = c.equals("adjacent") ? 1 : 4;
				hero.pos = firstCell(x -> free(x) && arena.distance(x, d.pos) == dist && x / W == d.pos / W);
				d.state = d.HUNTING;
				setField(d, "enemy", hero);
				fov(d);
				setField(d, "turnsSinceLastAbility", c.equals("early") ? 2 : 10);
				setField(d, "abilityCooldown", 5);
				setField(d, "lastAbility", c.equals("gas") ? 1 : c.equals("rocks") ? 2 : 0);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				boolean ret = (Boolean) call(d, "act", new Class<?>[0]);
				int next = probe();
				DM300.FallingRockBuff b = d.buff(DM300.FallingRockBuff.class);
				int gas = 0;
				for (Actor a : Actor.all()) {
					if (!(a instanceof Char) && !(a instanceof Buff) && !(a instanceof Blob)) gas++;
				}
				emit("ability " + seed + " " + c + " ret=" + ret + " last=" + field(d, "lastAbility") + " turns="
						+ field(d, "turnsSinceLastAbility") + " cooldown=" + field(d, "abilityCooldown") + " rocks="
						+ (b == null ? 0 : ((int[]) field(b, "rockPositions")).length) + " gas=" + gas + " boss=" + d.pos
						+ " hero=" + hero.pos + " time=" + Math.round(d.cooldown() * 100) + " [" + LOG + "] next="
						+ next);
			}
		}
	}

	//   move SEED state=S energized=B seen=B shield=S [log]   DM-300 stepping onto a wire
	static void moves() throws Exception {
		for (long seed : new long[] { 1, 2, 3 }) {
			for (String st : new String[] { "HUNTING", "WANDERING" }) {
				for (int energized = 0; energized <= 1; energized++) {
					for (int seen = 0; seen <= 1; seen++) {
						build(seed);
						int wire = firstCell(t -> arena.map[t] == Terrain.INACTIVE_TRAP && arena.openSpace[t]
								&& firstFreeOpenNeighbour(t) != -1);
						DM300 d = boss(firstFreeOpenNeighbour(wire));
						d.HP = 200;
						d.state = st.equals("HUNTING") ? d.HUNTING : d.WANDERING;
						if (energized == 1) GameScene.add(Blob.seed(wire, 1, CavesBossLevel.PylonEnergy.class));
						if (seen == 1) arena.heroFOV[wire] = true;
						LOG.setLength(0);
						d.move(wire);
						Barrier b = d.buff(Barrier.class);
						emit("move " + seed + " state=" + st + " energized=" + energized + " seen=" + seen + " at=" + d.pos
								+ " shield=" + (b == null ? -1 : b.shielding()) + " [" + LOG + "]");
					}
				}
			}
		}
	}

	static int firstFreeOpenNeighbour(int t) {
		for (int i : PathFinder.NEIGHBOURS8) {
			int c = t + i;
			if (free(c) && arena.openSpace[c] && arena.map[c] != Terrain.INACTIVE_TRAP) return c;
		}
		return -1;
	}

	//   dig SEED row=Y chal=C ret=B pos=P dug=c,c,.. time=T [log] next=N   a supercharged DM-300 at the
	//   arena's west edge on row Y, getCloser to a wall cell three cells further west
	static void digs() throws Exception {
		for (long seed : new long[] { 1, 2, 3, 4 }) {
			for (int row : new int[] { 18, 25, 32 }) {
				for (int chal = 0; chal <= 1; chal++) {
					build(seed);
					Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
					int start = firstCell(c -> c / W == row && free(c) && arena.openSpace[c]);
					DM300 d = boss(start);
					setField(d, "supercharged", true);
					d.state = d.HUNTING;
					fov(d);
					int target = cell(start % W - 3, row);
					int[] before = arena.map.clone();
					LOG.setLength(0);
					Random.pushGenerator(seed);
					boolean ret = (Boolean) call(d, "getCloser", new Class<?>[] { int.class }, target);
					int next = probe();
					StringBuilder dug = new StringBuilder();
					for (int i = 0; i < before.length; i++) {
						if (before[i] != arena.map[i]) dug.append(dug.length() > 0 ? "," : "").append(i).append(':').append(arena.map[i]);
					}
					emit("dig " + seed + " row=" + row + " chal=" + chal + " start=" + start + " ret=" + ret + " pos=" + d.pos
							+ " dug=" + (dug.length() == 0 ? "-" : dug) + " time=" + Math.round(d.cooldown() * 100) + " ["
							+ LOG + "] next=" + next);
					Dungeon.challenges = 0;
				}
			}
		}
	}

	//   die SEED [log] entrance=T gate=a,b,.. locked=B energy=N score=S next=N   DM-300's death, with the
	//   hero dead too (bossSlain shows a banner when he lives, which needs a scene)
	static void deaths() throws Exception {
		for (long seed : SEEDS) {
			build(seed);
			DM300 d = boss(near(16, 20));
			GameScene.add(Blob.seed(near(10, 20), 1, CavesBossLevel.PylonEnergy.class));
			// sealed as the fight leaves it (seal() itself would let a second DM-300 in)
			arena.locked = true;
			hero.HP = 0;
			Statistics.bossScores[2] = 0;
			Statistics.qualifiedForBossChallengeBadge = false;
			LOG.setLength(0);
			Random.pushGenerator(seed);
			d.die(null);
			int next = probe();
			StringBuilder gate = new StringBuilder();
			for (int x = CavesBossLevel.gate.left; x < CavesBossLevel.gate.right; x++) {
				gate.append(gate.length() > 0 ? "," : "").append(arena.map[cell(x, CavesBossLevel.gate.top)]);
			}
			emit("die " + seed + " boss=" + d.pos + " [" + LOG + "] entrance=" + arena.map[arena.entrance()] + " gate="
					+ gate + " locked=" + arena.locked + " energy=" + blobCount(CavesBossLevel.PylonEnergy.class)
					+ " score=" + Statistics.bossScores[2] + " next=" + next);
		}
	}

	//   pylondmg active=B lost=d:l,...   HP a pylon of 50 HP loses to damage(d) from a rat
	static void pylonDamages() throws Exception {
		for (int active = 0; active <= 1; active++) {
			for (int chal = 0; chal <= 1; chal++) {
				build(1);
				Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
				Pylon p = pylonAt(CavesBossLevel.pylonPositions[0]);
				if (active == 1) p.activate();
				Rat src = rat(near(16, 30));
				StringBuilder s = new StringBuilder();
				for (int dmg = 1; dmg <= 45; dmg++) {
					p.HP = p.HT;
					p.damage(dmg, src);
					s.append(s.length() > 0 ? "," : "").append(dmg).append(':').append(p.HT - p.HP);
				}
				emit("pylondmg active=" + active + " chal=" + chal + " HT=" + p.HT + " lost=" + s);
				Dungeon.challenges = 0;
			}
		}
	}

	//   shock SEED pylon=I chal=C tn=T -> rats=HP,.. (CIRCLE8 order) tn=T heroHP=H [log] next=N
	//   one act() of an active pylon with rats on every free cell around it
	static void shocks() throws Exception {
		for (long seed : new long[] { 1, 2 }) {
			for (int which = 0; which < 4; which++) {
				for (int chal = 0; chal <= 1; chal++) {
					for (int tn : new int[] { 0, 3, 6 }) {
						build(seed);
						Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
						Pylon p = pylonAt(CavesBossLevel.pylonPositions[which]);
						p.activate();
						Rat[] rats = new Rat[8];
						for (int i = 0; i < 8; i++) {
							int c = p.pos + PathFinder.CIRCLE8[i];
							if (free(c)) rats[i] = rat(c);
						}
						setField(p, "targetNeighbor", tn);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						call(p, "act", new Class<?>[0]);
						int next = probe();
						StringBuilder s = new StringBuilder();
						for (Rat r : rats) s.append(s.length() > 0 ? "," : "").append(r == null ? "-" : String.valueOf(r.HP));
						emit("shock " + seed + " pylon=" + which + " chal=" + chal + " tn=" + tn + " rats=" + s + " now="
								+ field(p, "targetNeighbor") + " time=" + Math.round(p.cooldown() * 100) + " [" + LOG
								+ "] next=" + next);
						Dungeon.challenges = 0;
					}
				}
			}
		}
	}

	//   energy SEED source=S woke=P cells=N rat=HP water=HP hero=HP score=S qualified=B vol=V [log]
	//   next=N   activatePylon with the hero at a corner, then a turn of the PylonEnergy with a rat on a
	//   wire, one in water and the hero on a wire
	static void energies() throws Exception {
		for (long seed : SEEDS) {
			for (String source : new String[] { "none", "pylon" }) {
				build(seed);
				String order = pylonOrder;
				hero.pos = near(8, 18);
				Random.pushGenerator(seed);
				arena.activatePylon();
				String woke = pylonState();
				int cells = blobCount(CavesBossLevel.PylonEnergy.class);
				int wire = firstCell(c -> free(c) && arena.map[c] == Terrain.INACTIVE_TRAP);
				Rat r = rat(wire);
				int water = firstCell(c -> free(c) && arena.map[c] == Terrain.WATER);
				Rat rw = rat(water);
				hero.pos = firstCell(c -> free(c) && arena.map[c] == Terrain.INACTIVE_TRAP);
				Field src = CavesBossLevel.PylonEnergy.class.getDeclaredField("energySourceSprite");
				src.setAccessible(true);
				src.set(null, source.equals("pylon") ? pylonAt(CavesBossLevel.pylonPositions[0]).sprite : null);
				Statistics.bossScores[2] = 0;
				Statistics.qualifiedForBossChallengeBadge = true;
				Blob b = arena.blobs.get(CavesBossLevel.PylonEnergy.class);
				LOG.setLength(0);
				b.act();
				int next = probe();
				emit("energy " + seed + " source=" + source + " order=" + order + " woke=" + woke + " cells=" + cells + " rat=" + r.HP + ":"
						+ buffsOf(r) + " water=" + rw.HP + " hero=" + hero.HP + " score=" + Statistics.bossScores[2]
						+ " qualified=" + Statistics.qualifiedForBossChallengeBadge + " vol=" + b.volume + " after="
						+ blobCount(CavesBossLevel.PylonEnergy.class) + " [" + LOG + "] next=" + next);
				src.set(null, null);
			}
		}
	}

	//   text T name=hex desc=hex cavesName=hex cavesDesc=hex   tileName and tileDesc of the arena and of
	//   a CavesLevel for terrain T; then the arena visuals' and the energy's texts and the boss's and
	//   pylon's descriptions
	static void texts() throws Exception {
		build(1);
		com.shatteredpixel.shatteredpixeldungeon.levels.CavesLevel caves = new com.shatteredpixel.shatteredpixeldungeon.levels.CavesLevel();
		for (int t = 0; t <= 37; t++) {
			emit("text " + t + " name=" + hex(arena.tileName(t)) + " desc=" + hex(arena.tileDesc(t)) + " cavesName="
					+ hex(caves.tileName(t)) + " cavesDesc=" + hex(caves.tileDesc(t)));
		}
		CavesBossLevel.ArenaVisuals vis = null;
		for (Object c : arena.customTiles) if (c instanceof CavesBossLevel.ArenaVisuals) vis = (CavesBossLevel.ArenaVisuals) c;
		int wire = firstCell(c -> arena.map[c] == Terrain.INACTIVE_TRAP);
		int[][] at = { { wire % W, wire / W - 12 }, { 15, 1 }, { 3, 5 } };
		for (int[] p : at) {
			emit("vis " + p[0] + "," + p[1] + " name=" + hex(vis.name(p[0], p[1])) + " desc=" + hex(vis.desc(p[0], p[1])));
		}
		// the gate broken
		for (int x = CavesBossLevel.gate.left; x < CavesBossLevel.gate.right; x++) Level.set(cell(x, 13), Terrain.EMPTY);
		emit("vis 15,1 broken desc=" + hex(vis.desc(15, 1)));
		emit("energydesc " + hex(new CavesBossLevel.PylonEnergy().tileDesc()));
		DM300 d = boss(near(16, 20));
		emit("bossdesc 0 " + hex(d.description()));
		setField(d, "supercharged", true);
		emit("bossdesc 1 " + hex(d.description()));
		Pylon p = pylonAt(CavesBossLevel.pylonPositions[0]);
		emit("pylondesc 0 " + hex(p.description()));
		p.activate();
		emit("pylondesc 1 " + hex(p.description()));
	}

	//   restore Name bundle=JSON   storeInBundle after restoreFromBundle of a changed bundle
	static void restores() throws Exception {
		build(1);
		DM300 d = new DM300();
		d.sprite = bare(RecDM300Sprite.class);
		Bundle b = new Bundle();
		d.storeInBundle(b);
		b.put("HP", 77);
		b.put("pylons_activated", 1);
		b.put("supercharged", true);
		b.put("charge_announced", true);
		b.put("turns_since_last_ability", 4);
		b.put("ability_cooldown", 6);
		b.put("last_ability", 2);
		DM300 back = new DM300();
		back.restoreFromBundle(b);
		Bundle again = new Bundle();
		back.storeInBundle(again);
		emit("restore DM300 bundle=" + again.toString());

		Pylon p = new Pylon();
		b = new Bundle();
		p.storeInBundle(b);
		b.put("alignment", Char.Alignment.ENEMY);
		b.put("target_neighbour", 5);
		Pylon pb = new Pylon();
		pb.restoreFromBundle(b);
		again = new Bundle();
		pb.storeInBundle(again);
		emit("restore Pylon bundle=" + again.toString());

		// a buff with no positions throws in storeInBundle (Bundle.put of a null int[]); the fight sets
		// them as it makes the buff
		DM300.FallingRockBuff f = new DM300.FallingRockBuff();
		setField(f, "rockPositions", new int[] { 7, 8 });
		b = new Bundle();
		f.storeInBundle(b);
		b.put("positions", new int[] { 3, 40, 500 });
		DM300.FallingRockBuff fb = new DM300.FallingRockBuff();
		fb.restoreFromBundle(b);
		again = new Bundle();
		fb.storeInBundle(again);
		emit("restore FallingRockBuff bundle=" + again.toString());
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("caves-boss-oracle-profile");
		java.io.PrintStream real = System.out;
		System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = "4.0.3";
			Game.versionCode = 932;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			SPDSettings.language(Languages.ENGLISH);
			Camera.main = new Camera(0, 0, 100, 100, 1);
			Game.instance = (Game) unsafeMake(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
			Field sel = GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			sel.set(null, unsafeMake(CellSelector.class));
			Badges.loadGlobal();
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					log("glog " + text.trim());
					return false;
				}
			});

			Dungeon.challenges = 0;
			Dungeon.depth = 15;

			arenas();
			cells();
			seals();
			charges();
			rocks();
			falls();
			gases();
			abilities();
			moves();
			digs();
			deaths();
			pylonDamages();
			shocks();
			energies();
			texts();
			restores();

			real.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			real.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}
}
