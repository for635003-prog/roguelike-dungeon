import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AscensionChallenge;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Charm;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Acidic;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DemonSpawner;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Eye;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RipperDemon;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Scorpio;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Succubus;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogDzewa;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Sheep;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.HallsLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.EyeSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.RipperSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.Callback;
import com.watabou.utils.FileUtils;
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

import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Fire;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LockedFloor;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogFist;
import com.shatteredpixel.shatteredpixeldungeon.levels.HallsBossLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.LastLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.ui.BossHealthBar;

// Runs the original's Yog-Dzewa, its six fists and the floors of the end (HallsBossLevel,
// LastLevel), compiled unchanged from ../spd-reference by tools/oracle/levelgen, headless, and
// prints one record per line for tests/spec/halls_boss.spec.luau:
//
//   bash tools/oracle/run-halls-boss.sh > tests/fixtures/halls_boss.txt
//
// The records are described where they are made. The test level is HallsMobsOracle's (a 20 x 20
// HallsLevel with walls around, one EmptyRoom, a logging drop()) with an exit at 10,2, so Yog-Dzewa
// stands at 10,5 as on its floor (the exit and three rows), and the hero at 10,12 with 500 HP.
// tools/oracle/stubs-traps's CellEmitter and stubs-halls's Beam (Yog-Dzewa's rays, an Image with no
// texture) are compiled ahead of the original, as headless the original's fail at once.
// GameScene.bossSlain makes a banner, which needs a texture: Yog-Dzewa dies with the hero at 0 HP,
// so the banner is not made. Floats are printed as Double.toString of the float.
public class HallsBossOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();
	static final int W = 20, H = 20;

	static void emit(String s) {
		OUT.append(s).append('\n');
	}

	static void log(String s) {
		if (LOG.length() > 0) LOG.append(';');
		LOG.append(s);
	}

	static String f(float x) {
		return Double.toString((double) x);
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

	static final String[] NAMES = { "Succubus", "Eye", "Scorpio", "Acidic", "DemonSpawner", "RipperDemon", "Larva",
			"YogRipper", "YogEye", "YogScorpio" };

	static Class<?> cls(String name) {
		switch (name) {
			case "Succubus": return Succubus.class;
			case "Eye": return Eye.class;
			case "Scorpio": return Scorpio.class;
			case "Acidic": return Acidic.class;
			case "DemonSpawner": return DemonSpawner.class;
			case "RipperDemon": return RipperDemon.class;
			case "Larva": return YogDzewa.Larva.class;
			case "YogRipper": return YogDzewa.YogRipper.class;
			case "YogEye": return YogDzewa.YogEye.class;
			case "YogScorpio": return YogDzewa.YogScorpio.class;
		}
		throw new IllegalArgumentException(name);
	}

	static Mob make(String name) throws Exception {
		return (Mob) cls(name).getDeclaredConstructor().newInstance();
	}

	static String lootOf(Object loot) {
		if (loot == null) return "null";
		if (loot instanceof Generator.Category) return "cat:" + ((Generator.Category) loot).name();
		if (loot instanceof Class) return "cls:" + ((Class<?>) loot).getSimpleName();
		return "item:" + loot.getClass().getSimpleName();
	}

	static String stateTag(Mob m) {
		if (m.state == m.SLEEPING) return "SLEEPING";
		if (m.state == m.HUNTING) return "HUNTING";
		if (m.state == m.WANDERING) return "WANDERING";
		if (m.state == m.FLEEING) return "FLEEING";
		if (m.state == m.PASSIVE) return "PASSIVE";
		return "?";
	}

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
	}

	// every mob on the level but the given ones, sorted, as Class@cell:STATE (two alike both listed:
	// Yog-Dzewa's summons of one turn can share a cell, see yogSummons)
	static String mobsOf(Mob... skip) {
		ArrayList<String> out = new ArrayList<>();
		outer:
		for (Mob m : Dungeon.level.mobs) {
			for (Mob s : skip) if (m == s) continue outer;
			out.add(m.getClass().getSimpleName() + "@" + m.pos + ":" + stateTag(m));
		}
		java.util.Collections.sort(out);
		return out.isEmpty() ? "-" : String.join(",", out);
	}

	static int time(Actor a) {
		return Math.round(a.cooldown() * 100);
	}

	// ---------------- the test level, the sprites and the hero ----------------

	public static class RecSprite extends MobSprite {
		public RecSprite() {
			super();
			parent = new Group();
			visible = false;
		}

		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) {
			log("status " + text);
		}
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
		@Override public void interruptMotion() { }
		@Override public void jump(int from, int to, float height, float duration, Callback callback) {
			log("jump " + from + " " + to);
			callback.call();
		}
	}

	// the Eye's own sprite class (Eye casts to it), made without its constructor (no textures
	// headless), with RecSprite's calls
	public static class RecEyeSprite extends EyeSprite {
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) {
			log("status " + text);
		}
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { log("turn " + from + " " + to); }
		@Override public void idle() { log("idle"); }
		@Override public void charge(int pos) { log("charge " + pos); }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public PointF center() { return new PointF(); }
		@Override public void interruptMotion() { }
	}

	// the RipperDemon's own sprite class (its leap casts to it), as RecEyeSprite
	public static class RecRipperSprite extends RipperSprite {
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) {
			log("status " + text);
		}
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { log("lost"); }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void leapPrep(int cell) { log("prep " + cell); }
		@Override public void jump(int from, int to, float height, float duration, Callback callback) {
			log("jump " + from + " " + to);
			callback.call();
		}
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public PointF center() { return new PointF(); }
		@Override public void interruptMotion() { }
	}

	static <T extends MobSprite> T bare(Class<T> c) {
		@SuppressWarnings("unchecked")
		T s = (T) unsafeMake(c);
		s.parent = new Group();
		s.visible = false;
		s.alive = true;
		s.exists = true;
		return s;
	}

	// Yog-Dzewa's regular summons, made by its Reflection.newInstance, with the sprite a scene would
	// give them (each is beckoned, which shows an alert on it)
	public static class RecLarva extends YogDzewa.Larva {
		public RecLarva() {
			super();
			sprite = new RecSprite();
		}
	}

	public static class RecYogRipper extends YogDzewa.YogRipper {
		public RecYogRipper() {
			super();
			sprite = bare(RecRipperSprite.class);
		}
	}

	public static class RecItemSprite extends ItemSprite {
		@Override public void drop() { log("sprite drop"); }
		@Override public void drop(int from) { log("sprite drop " + from); }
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

	public static class TestLevel extends HallsLevel {
		void setRooms(Room r) {
			rooms = new ArrayList<>();
			rooms.add(r);
		}

		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + item.getClass().getSimpleName() + "x" + item.quantity() + " " + cell);
			Heap h = new Heap();
			h.sprite = (ItemSprite) unsafeMake(RecItemSprite.class);
			return h;
		}
	}

	static int cell(int x, int y) {
		return x + y * W;
	}

	static TestLevel makeLevel(int... walls) {
		TestLevel l = new TestLevel();
		l.mobs = new HashSet<>();
		l.heaps = new SparseArray<>();
		l.blobs = new HashMap<>();
		l.plants = new SparseArray<>();
		l.traps = new SparseArray<>();
		l.transitions = new ArrayList<>();
		l.customTiles = new ArrayList<>();
		l.customTerrain = new ArrayList<>();
		l.customWalls = new ArrayList<>();
		l.setSize(W, H);
		for (int i = 0; i < l.length(); i++) {
			int x = i % W, y = i / W;
			l.map[i] = (x == 0 || y == 0 || x == W - 1 || y == H - 1) ? Terrain.WALL : Terrain.EMPTY;
		}
		for (int c : walls) l.map[c] = Terrain.WALL;
		l.buildFlagMaps();
		l.cleanWalls();
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		l.setRooms(room);
		Dungeon.level = l;
		return l;
	}

	static Hero newHero(int pos) {
		Hero hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.lvl = 30;
		hero.pos = pos;
		hero.sprite = new RecSprite();
		hero.fieldOfView = new boolean[W * H];
		Dungeon.hero = hero;
		Actor.add(hero);
		return hero;
	}

	static Mob place(Mob m, int pos) {
		m.pos = pos;
		if (m instanceof Eye) m.sprite = bare(RecEyeSprite.class);
		else if (m instanceof RipperDemon) m.sprite = bare(RecRipperSprite.class);
		else m.sprite = new RecSprite();
		m.fieldOfView = new boolean[W * H];
		Dungeon.level.mobs.add(m);
		Actor.add(m);
		return m;
	}

	static void fov(Mob m) {
		m.fieldOfView = new boolean[Dungeon.level.length()];
		Dungeon.level.updateFieldOfView(m, m.fieldOfView);
	}

	// a fresh level and hero, nothing acting
	static TestLevel world(int... walls) {
		Actor.clear();
		TestLevel l = makeLevel(walls);
		newHero(cell(17, 17));
		LOG.setLength(0);
		return l;
	}

	// a rat that does not die from what a record does to it
	static Rat target(int pos) throws Exception {
		Rat r = (Rat) place(new Rat(), pos);
		r.HP = r.HT = 500;
		return r;
	}

	static int probe() {
		int next = Random.Int(1000);
		Random.popGenerator();
		return next;
	}

	// ---------------- Yog-Dzewa ----------------

	static final int EXIT = cell(10, 2);
	static final int YOG = EXIT + 3 * W;
	static final int HERO = cell(10, 12);

	static void setStatic(Class<?> c, String name, Object v) throws Exception {
		Field fl = c.getDeclaredField(name);
		fl.setAccessible(true);
		fl.set(null, v);
	}

	// the test level with an exit at 10,2, the hero at 10,12 with 500 HP, no boss on the health bar
	static TestLevel bossWorld(int... walls) throws Exception {
		TestLevel l = world(walls);
		l.transitions.add(new LevelTransition(l, EXIT, LevelTransition.Type.REGULAR_EXIT));
		Dungeon.hero.pos = HERO;
		Dungeon.hero.HP = Dungeon.hero.HT = 500;
		Statistics.spawnersAlive = 0;
		Statistics.bossScores = new int[5];
		setStatic(BossHealthBar.class, "boss", null);
		BossHealthBar.bleed(false);
		return l;
	}

	// made under a generator of its own: its constructor shuffles the regular summons with the
	// generator on top, which would otherwise be the clock-seeded base
	static YogDzewa yog() throws Exception {
		Random.pushGenerator(5);
		YogDzewa y = new YogDzewa();
		Random.popGenerator();
		return (YogDzewa) place(y, YOG);
	}

	static String names(Object list) {
		StringBuilder s = new StringBuilder();
		for (Object c : (Iterable<?>) list) s.append(s.length() > 0 ? "," : "").append(((Class<?>) c).getSimpleName());
		return s.length() == 0 ? "-" : s.toString();
	}

	static String ints(Object list) {
		StringBuilder s = new StringBuilder();
		for (Object c : (Iterable<?>) list) s.append(s.length() > 0 ? "," : "").append(c);
		return s.length() == 0 ? "-" : s.toString();
	}

	static String yogState(YogDzewa y) throws Exception {
		return "phase=" + field(y, "phase") + " acd=" + f((Float) field(y, "abilityCooldown")) + " scd="
				+ f((Float) field(y, "summonCooldown")) + " targeted=" + ints(field(y, "targetedCells"));
	}

	//   yog SEED alive=A chal=C fists=.. challenge=.. regular=.. next=N bundle=JSON
	static void yogs() throws Exception {
		for (long seed : new long[] { 1, 2, 3, 4 }) {
			for (int alive : new int[] { 0, 2, 4 }) {
				for (int chal : new int[] { 0, Challenges.STRONGER_BOSSES }) {
					Dungeon.seed = seed;
					Dungeon.depth = 25;
					Dungeon.challenges = chal;
					Statistics.spawnersAlive = alive;
					Random.pushGenerator(seed * 7);
					YogDzewa y = new YogDzewa();
					int next = probe();
					Bundle b = new Bundle();
					y.storeInBundle(b);
					emit("yog " + seed + " alive=" + alive + " chal=" + chal + " fists=" + names(field(y, "fistSummons"))
							+ " challenge=" + names(field(y, "challengeSummons")) + " regular="
							+ names(field(y, "regularSummons")) + " HP=" + y.HP + " EXP=" + y.EXP + " view="
							+ y.viewDistance + " state=" + stateTag(y) + " next=" + next + " bundle=" + b.toString());
				}
			}
		}
		Dungeon.challenges = 0;
		Dungeon.seed = 1;
		Statistics.spawnersAlive = 0;
	}

	//   yognotice SEED phase=.. acd=.. scd=.. [log] next=N   notice() twice
	static void yogNotices() throws Exception {
		for (long seed : new long[] { 11, 12, 13 }) {
			bossWorld();
			YogDzewa y = yog();
			Random.pushGenerator(seed);
			y.notice();
			String first = yogState(y);
			y.notice();
			int next = probe();
			emit("yognotice " + seed + " " + first + " then " + yogState(y) + " assigned=" + BossHealthBar.isAssigned()
					+ " [" + LOG + "] next=" + next);
		}
		Actor.clear();
	}

	//   yogact SEED phase=P acd=A scd=S pre=B rooted=B fist=B ret=B ... [log] next=N   one turn of Yog-Dzewa
	@SuppressWarnings("unchecked")
	static void yogActs() throws Exception {
		for (long seed : new long[] { 101, 102, 103 }) {
			for (int phase : new int[] { 1, 2, 4, 5 }) {
				for (float acd : new float[] { 0f, 3f }) {
					for (float scd : new float[] { 0f, 4f }) {
						for (int pre = 0; pre < 3; pre++) {
							for (boolean fist : new boolean[] { false, true }) {
								if (fist && phase != 2) continue;
								bossWorld();
								Statistics.spawnersAlive = 2;
								YogDzewa y = yog();
								setField(y, "phase", phase);
								y.HP = phase == 5 ? 50 : y.HT - 300 * (phase - 1) - 50;
								setField(y, "abilityCooldown", acd);
								setField(y, "summonCooldown", scd);
								if (pre > 0) ((ArrayList<Integer>) field(y, "targetedCells")).add(HERO);
								Dungeon.hero.rooted = pre == 2;
								if (fist) place(new YogFist.BurningFist(), cell(3, 10));
								// a summon is beckoned, which needs the sprite a scene gives it: with the
								// summon due, every cell around is taken, so none is placed
								if (scd <= 0) {
									for (int n : com.watabou.utils.PathFinder.NEIGHBOURS8) target(YOG + n);
								}
								LOG.setLength(0);
								Random.pushGenerator(seed);
								boolean ret = (Boolean) call(y, "act", new Class<?>[0]);
								int next = probe();
								emit("yogact " + seed + " phase=" + phase + " acd=" + f(acd) + " scd=" + f(scd) + " pre="
										+ pre + " fist=" + fist + " ret=" + ret + " " + yogState(y) + " heroHP="
										+ Dungeon.hero.HP + " score=" + Statistics.bossScores[4] + " time=" + time(y)
										+ " regular=" + names(field(y, "regularSummons")) + " mobs=" + mobsOf(y) + " [" + LOG + "] next=" + next);
							}
						}
					}
				}
			}
		}
		Dungeon.hero.rooted = false;
		Actor.clear();
	}

	// the cells around Yog-Dzewa, in PathFinder.NEIGHBOURS8's order: '.' free, 'r' a rat, 's' a sheep
	static final String[] AROUND = { "........", "......r.", "....r...", "rrr.rrrr", "rrrrrrrs", "rrrrrsrs",
			"rrrrrrrr", "r.r.r.r." };
	static final String[] HEROES = { "south", "west", "east" };

	static int heroAt(String where) {
		switch (where) {
			case "south": return HERO;
			case "west": return cell(3, 5);
			case "east": return cell(17, 5);
		}
		throw new IllegalArgumentException(where);
	}

	//   yogsummon SEED phase=P fist=B scd=S hero=H cells=C ret=B phase=.. scd=.. regular=.. mobs=.. [log] next=N
	//   one turn of Yog-Dzewa with a summon due: the cells around it free or taken by rats and sheep,
	//   the hero south, west or east of it, its regular summons RecLarva, RecYogRipper, RecLarva.
	//   Headless, GameScene.add puts a summon on the level but not among the actors (there is no
	//   scene), so a later summon of the same turn finds its cell free as well.
	@SuppressWarnings("unchecked")
	static void yogSummons() throws Exception {
		for (long seed : new long[] { 201, 202 }) {
			for (int phase : new int[] { 1, 2, 4, 5 }) {
				for (boolean fist : new boolean[] { false, true }) {
					if (fist && phase != 2) continue;
					for (float scd : new float[] { 0f, -20f }) {
						for (String where : HEROES) {
							for (String around : AROUND) {
								bossWorld();
								Dungeon.hero.pos = heroAt(where);
								Statistics.spawnersAlive = 2;
								YogDzewa y = yog();
								setField(y, "phase", phase);
								y.HP = phase == 5 ? 50 : y.HT - 300 * (phase - 1) - 50;
								setField(y, "abilityCooldown", 5f);
								setField(y, "summonCooldown", scd);
								ArrayList<Class<?>> regular = (ArrayList<Class<?>>) field(y, "regularSummons");
								regular.clear();
								regular.add(RecLarva.class);
								regular.add(RecYogRipper.class);
								regular.add(RecLarva.class);
								if (fist) place(new YogFist.BurningFist(), cell(3, 10));
								int[] n8 = com.watabou.utils.PathFinder.NEIGHBOURS8;
								for (int k = 0; k < 8; k++) {
									char c = around.charAt(k);
									if (c == 'r') target(YOG + n8[k]);
									else if (c == 's') place(new Sheep(), YOG + n8[k]);
								}
								LOG.setLength(0);
								Random.pushGenerator(seed);
								boolean ret = (Boolean) call(y, "act", new Class<?>[0]);
								int next = probe();
								emit("yogsummon " + seed + " phase=" + phase + " fist=" + fist + " scd=" + f(scd) + " hero=" + where
										+ " cells=" + around + " ret=" + ret + " " + yogState(y) + " time=" + time(y) + " regular="
										+ names(field(y, "regularSummons")) + " mobs=" + mobsOf(y) + " [" + LOG + "] next=" + next);
							}
						}
					}
				}
			}
		}
		Actor.clear();
	}

	//   yogdmg phase=P dmg=D fist=B lock=B HP=.. phase=.. ... [log] next=N   Yog-Dzewa.damage
	static void yogDamages() throws Exception {
		for (int phase = 0; phase <= 4; phase++) {
			for (int dmg : new int[] { 30, 120, 400 }) {
				for (boolean fist : new boolean[] { false, true }) {
					for (boolean lock : new boolean[] { false, true }) {
						if (lock && phase != 1) continue;
						bossWorld();
						YogDzewa y = yog();
						setField(y, "phase", phase);
						y.HP = phase == 0 ? 1000 : phase < 4 ? y.HT - 300 * (phase - 1) - 20 : 120;
						setField(y, "abilityCooldown", 8f);
						setField(y, "summonCooldown", 2f);
						if (fist) place(new YogFist.BurningFist(), cell(3, 10));
						if (lock) Buff.affect(Dungeon.hero, LockedFloor.class);
						LOG.setLength(0);
						Random.pushGenerator(7);
						y.damage(dmg, new Object());
						int next = probe();
						LockedFloor lf = Dungeon.hero.buff(LockedFloor.class);
						emit("yogdmg phase=" + phase + " dmg=" + dmg + " fist=" + fist + " lock=" + lock + " HP=" + y.HP + " "
								+ yogState(y) + " view=" + Dungeon.level.viewDistance + "," + Dungeon.hero.viewDistance
								+ " left=" + (lf == null ? "-" : f((Float) field(lf, "left"))) + " mobs=" + mobsOf(y)
								+ " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   yogfist phase=P fist=B phase=.. scd=.. bleeding=B [log]   processFistDeath, then a fist's death
	static void yogFistDeaths() throws Exception {
		for (int phase : new int[] { 3, 4 }) {
			for (boolean fist : new boolean[] { false, true }) {
				bossWorld();
				YogDzewa y = yog();
				setField(y, "phase", phase);
				if (fist) place(new YogFist.DarkFist(), cell(3, 10));
				y.processFistDeath();
				emit("yogfist phase=" + phase + " fist=" + fist + " " + yogState(y) + " bleeding="
						+ BossHealthBar.isBleeding() + " [" + LOG + "]");
			}
		}
		bossWorld();
		YogDzewa y = yog();
		setField(y, "phase", 4);
		YogFist fist = (YogFist) place(new YogFist.RustedFist(), cell(3, 10));
		Random.pushGenerator(3);
		fist.die(null);
		int next = probe();
		emit("yogfistdie " + yogState(y) + " mobs=" + mobsOf(y) + " [" + LOG + "] next=" + next);
		Actor.clear();
	}

	//   yogdie alive=A chal=C mobs=.. alive=.. score=.. qualified=B view=V [log] next=N
	//   Yog-Dzewa.die with a Larva, a YogEye and a plain Eye about, the hero at 0 HP (see the header)
	static void yogDeaths() throws Exception {
		for (int alive : new int[] { 0, 3, 4 }) {
			for (int chal : new int[] { 0, Challenges.STRONGER_BOSSES }) {
				bossWorld();
				Dungeon.challenges = chal;
				Statistics.spawnersAlive = alive;
				Statistics.qualifiedForBossChallengeBadge = true;
				place(new YogDzewa.Larva(), cell(5, 5));
				place(new YogDzewa.YogEye(), cell(6, 6));
				place(new Eye(), cell(7, 7));
				YogDzewa y = yog();
				setField(y, "phase", 5);
				y.HP = 0;
				Dungeon.hero.HP = 0;
				LOG.setLength(0);
				Random.pushGenerator(9);
				y.die(null);
				int next = probe();
				emit("yogdie alive=" + alive + " chal=" + chal + " mobs=" + mobsOf() + " spawners="
						+ Statistics.spawnersAlive + " score=" + Statistics.bossScores[4] + " qualified="
						+ Statistics.qualifiedForBossChallengeBadge + " view=" + Dungeon.level.viewDistance + " locked="
						+ Dungeon.level.locked + " [" + LOG + "] next=" + next);
				Dungeon.challenges = 0;
			}
		}
		Actor.clear();
	}

	//   yogaggro ch=C enemies=..   Yog-Dzewa.aggro(ch) with minions and a plain eye about
	static void yogAggros() throws Exception {
		for (String who : new String[] { "hero", "larva", "null", "ally" }) {
			bossWorld();
			YogDzewa y = yog();
			Mob near = place(new YogDzewa.Larva(), YOG + 2);
			Mob mid = place(new YogDzewa.YogEye(), YOG + 3 * W);
			Mob far = place(new YogDzewa.Larva(), cell(10, 16));
			Mob plain = place(new Eye(), YOG - 2);
			Rat ally = target(cell(14, 5));
			ally.alignment = Char.Alignment.ALLY;
			Char ch = who.equals("hero") ? Dungeon.hero : who.equals("larva") ? near : who.equals("ally") ? ally : null;
			y.aggro(ch);
			StringBuilder s = new StringBuilder();
			for (Mob m : new Mob[] { near, mid, far, plain }) {
				Object e = field(m, "enemy");
				s.append(s.length() > 0 ? "," : "").append(e == null ? "-" : e == Dungeon.hero ? "hero"
						: e == near ? "larva" : e == ally ? "ally" : "?").append(":").append(stateTag(m));
			}
			emit("yogaggro ch=" + who + " enemies=" + s);
		}
		Actor.clear();
	}

	//   yogview phase=P dark=B light=B view=..   updateVisibility
	static void yogViews() throws Exception {
		for (int phase = 0; phase <= 5; phase++) {
			for (boolean dark : new boolean[] { false, true }) {
				for (boolean light : new boolean[] { false, true }) {
					bossWorld();
					Dungeon.challenges = dark ? Challenges.DARKNESS : 0;
					if (light) Buff.affect(Dungeon.hero, com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Light.class, 10f);
					Dungeon.hero.viewDistance = 9;
					YogDzewa y = yog();
					setField(y, "phase", phase);
					y.updateVisibility(Dungeon.level);
					emit("yogview phase=" + phase + " dark=" + dark + " light=" + light + " view="
							+ Dungeon.level.viewDistance + "," + Dungeon.hero.viewDistance);
					Dungeon.challenges = 0;
				}
			}
		}
		Actor.clear();
	}

	//   yogrestore bundle=JSON   storeInBundle after restoreFromBundle of a changed bundle
	static void yogRestores() throws Exception {
		bossWorld();
		Random.pushGenerator(5);
		YogDzewa y = new YogDzewa();
		Bundle b = new Bundle();
		y.storeInBundle(b);
		b.put("phase", 3);
		b.put("ability_cd", 4.5f);
		b.put("summon_cd", -2.25f);
		b.put("fist_summons", new Class[] { YogFist.DarkFist.class });
		b.put("regular_summons", new Class[] { YogDzewa.Larva.class, YogDzewa.YogRipper.class });
		b.put("targeted_cells", new int[] { 44, 45 });
		YogDzewa back = new YogDzewa();
		Random.popGenerator();
		back.restoreFromBundle(b);
		Bundle again = new Bundle();
		back.storeInBundle(again);
		emit("yogrestore phase=" + field(back, "phase") + " bundle=" + again.toString());
		Actor.clear();
	}

	// ---------------- the fists ----------------

	static final String[] FISTS = { "Burning", "Soiled", "Rotting", "Rusted", "Bright", "Dark" };

	static YogFist fist(String name) {
		switch (name) {
			case "Burning": return new YogFist.BurningFist();
			case "Soiled": return new YogFist.SoiledFist();
			case "Rotting": return new YogFist.RottingFist();
			case "Rusted": return new YogFist.RustedFist();
			case "Bright": return new YogFist.BrightFist();
			case "Dark": return new YogFist.DarkFist();
		}
		throw new IllegalArgumentException(name);
	}

	// every cell of a blob with something in it, as cell:amount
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

	// the terrain of the 3 x 3 cells around a cell
	static String around(int c) {
		StringBuilder s = new StringBuilder();
		for (int n : com.watabou.utils.PathFinder.NEIGHBOURS9) s.append(s.length() > 0 ? "," : "").append(Dungeon.level.map[c + n]);
		return s.toString();
	}

	// the 3 x 3 cells around a cell made into a terrain
	static void paint(TestLevel l, int c, int terrain) {
		for (int n : com.watabou.utils.PathFinder.NEIGHBOURS9) l.map[c + n] = terrain;
		l.buildFlagMaps();
		l.cleanWalls();
	}

	@SuppressWarnings("unchecked")
	static void fists() throws Exception {
		//   fist SEED Name HP=.. ... next=N bundle=JSON   the constructor under the seed
		for (long seed : new long[] { 1, 2 }) {
			for (String name : FISTS) {
				Random.pushGenerator(seed);
				YogFist m = fist(name);
				int next = probe();
				TreeSet<String> props = new TreeSet<>(), imm = new TreeSet<>(), res = new TreeSet<>();
				for (Object p : (HashSet<Object>) field(m, "properties")) props.add(p.toString());
				for (Object c : (HashSet<Object>) field(m, "immunities")) imm.add(((Class<?>) c).getSimpleName());
				for (Object c : (HashSet<Object>) field(m, "resistances")) res.add(((Class<?>) c).getSimpleName());
				Bundle b = new Bundle();
				m.storeInBundle(b);
				String sprite = ((Class<?>) field(m, "spriteClass")).getName();
				emit("fist " + seed + " " + name + " HP=" + m.HP + " def=" + m.defenseSkill + " EXP=" + m.EXP + " maxLvl="
						+ m.maxLvl + " props=" + String.join(",", props) + " imm=" + String.join(",", imm) + " res="
						+ String.join(",", res) + " state=" + stateTag(m) + " view=" + m.viewDistance + " melee="
						+ field(m, "canRangedInMelee") + " sprite=" + sprite.substring(sprite.lastIndexOf('.') + 1)
						+ " next=" + next + " bundle=" + b.toString());
			}
		}
		//   fistroll SEED Name dmg=.. acc=.. dr=.. next=N
		for (long seed : new long[] { 7, 8 }) {
			for (String name : FISTS) {
				YogFist m = fist(name);
				Random.pushGenerator(seed);
				StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
				for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
				int acc = m.attackSkill(null);
				for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
				int next = probe();
				emit("fistroll " + seed + " " + name + " dmg=" + dmg + " acc=" + acc + " dr=" + dr + " next=" + next);
			}
		}
		//   fistact SEED Name ground=G pos=.. HP=.. ground=.. fire=.. gas=.. [log] next=N
		//   one turn of a hunting fist at 5,10 on water, grass or floor, the hero far off
		for (long seed : new long[] { 21, 22, 23 }) {
			for (String name : FISTS) {
				for (String ground : new String[] { "floor", "water", "grass" }) {
					TestLevel l = bossWorld();
					int at = cell(5, 10);
					if (ground.equals("water")) paint(l, at, Terrain.WATER);
					if (ground.equals("grass")) paint(l, at, Terrain.GRASS);
					YogFist m = (YogFist) place(fist(name), at);
					m.HP = 200;
					setField(m, "rangedCooldown", 5f);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					boolean ret = (Boolean) call(m, "act", new Class<?>[0]);
					int next = probe();
					emit("fistact " + seed + " " + name + " ground=" + ground + " ret=" + ret + " pos=" + m.pos + " HP=" + m.HP
							+ " ranged=" + f((Float) field(m, "rangedCooldown")) + " around=" + around(at) + " fire="
							+ blobCells(Fire.class) + " gas=" + blobCells(ToxicGas.class) + " [" + LOG + "] next=" + next);
				}
			}
		}
		//   fistzap SEED Name ground=G HP=.. buffs=.. around=.. fire=.. gas=.. time=T [log] next=N
		//   the fist's zap at a rat on water, grass or floor
		for (long seed : new long[] { 31, 32, 33 }) {
			for (String name : FISTS) {
				for (String ground : new String[] { "floor", "water", "grass" }) {
					TestLevel l = bossWorld();
					int at = cell(5, 14);
					if (ground.equals("water")) paint(l, at, Terrain.WATER);
					if (ground.equals("grass")) paint(l, at, Terrain.GRASS);
					YogFist m = (YogFist) place(fist(name), cell(5, 10));
					Rat r = target(at);
					setField(m, "enemy", r);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					call(m, "zap", new Class<?>[0]);
					int next = probe();
					emit("fistzap " + seed + " " + name + " ground=" + ground + " HP=" + r.HP + " buffs=" + buffsOf(r)
							+ " around=" + around(at) + " fire=" + blobCells(Fire.class) + " gas=" + blobCells(ToxicGas.class)
							+ " time=" + time(m) + " [" + LOG + "] next=" + next);
				}
			}
		}
		//   fistattack SEED Name dx=D ranged=R ret=B ranged=.. HP=.. time=T [log] next=N   doAttack on a rat
		for (long seed : new long[] { 41, 42 }) {
			for (String name : FISTS) {
				for (int dx : new int[] { 1, 4 }) {
					for (float rc : new float[] { 0f, 5f }) {
						bossWorld();
						YogFist m = (YogFist) place(fist(name), cell(5, 10));
						Rat r = target(cell(5 + dx, 10));
						setField(m, "enemy", r);
						setField(m, "rangedCooldown", rc);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						Object ret = call(m, "doAttack", new Class<?>[] { Char.class }, r);
						int next = probe();
						emit("fistattack " + seed + " " + name + " dx=" + dx + " ranged=" + f(rc) + " ret=" + ret + " after="
								+ f((Float) field(m, "rangedCooldown")) + " HP=" + r.HP + " buffs=" + buffsOf(r) + " time="
								+ time(m) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		//   fistcan Name x,y ranged=R ret=B   canAttack from 5,10 with a wall at 7,10
		for (String name : new String[] { "Burning", "Bright" }) {
			for (int[] at : new int[][] { { 5, 11 }, { 5, 14 }, { 9, 10 }, { 9, 14 } }) {
				for (float rc : new float[] { 0f, 5f }) {
					bossWorld(cell(7, 10));
					YogFist m = (YogFist) place(fist(name), cell(5, 10));
					Rat r = target(cell(at[0], at[1]));
					setField(m, "rangedCooldown", rc);
					fov(m);
					emit("fistcan " + name + " " + at[0] + "," + at[1] + " ranged=" + f(rc) + " ret="
							+ call(m, "canAttack", new Class<?>[] { Char.class }, r));
				}
			}
		}
	}

	//   fistdmg Name src=S hp=H near=B grass=G HP=.. pos=.. state=.. buffs=.. hero=.. [log] next=N
	//   damage(40, src) on a fist at 5,10 (or beside Yog-Dzewa's place), the hero in a Light
	static void fistDamages() throws Exception {
		for (String name : FISTS) {
			for (String src : new String[] { "obj", "burning", "bleeding", "deferred" }) {
				for (int hp : new int[] { 300, 160, 20 }) {
					for (boolean near : new boolean[] { false, true }) {
						for (int grass : name.equals("Soiled") ? new int[] { 0, 3 } : new int[] { 0 }) {
							TestLevel l = bossWorld();
							int at = near ? YOG + 1 : cell(5, 10);
							for (int g = 0; g < grass; g++) l.map[at + W - 1 + g] = Terrain.FURROWED_GRASS;
							l.buildFlagMaps();
							l.cleanWalls();
							Buff.affect(Dungeon.hero, com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Light.class, 10f);
							YogFist m = (YogFist) place(fist(name), at);
							m.HP = hp;
							Object s = src.equals("burning") ? new com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Burning()
									: src.equals("bleeding") ? new com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bleeding()
									: src.equals("deferred")
											? new com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Viscosity.DeferedDamage()
											: new Object();
							LOG.setLength(0);
							Random.pushGenerator(51);
							m.damage(40, s);
							int next = probe();
							emit("fistdmg " + name + " src=" + src + " hp=" + hp + " near=" + near + " grass=" + grass + " HP="
									+ m.HP + " pos=" + m.pos + " state=" + stateTag(m) + " buffs=" + buffsOf(m) + " hero="
									+ buffsOf(Dungeon.hero) + " [" + LOG + "] next=" + next);
						}
					}
				}
			}
		}
		Actor.clear();
	}

	// ---------------- the floors ----------------

	static String flags(Level l, int c) {
		return (l.passable[c] ? "p" : "-") + (l.solid[c] ? "s" : "-") + (l.avoid[c] ? "a" : "-")
				+ (l.discoverable[c] ? "d" : "-") + (l.visited[c] ? "v" : "-");
	}

	//   bosslevel SEED respawn=.. map=.. locked=B view=V mobs=.. [log] next=N; unsealed: ...; restored: view=V
	static void bossLevels() throws Exception {
		for (long seed : new long[] { 1, 2, 3, 4 }) {
			Actor.clear();
			Dungeon.seed = seed;
			Dungeon.depth = 25;
			Statistics.spawnersAlive = 0;
			setStatic(BossHealthBar.class, "boss", null);
			HallsBossLevel l = new HallsBossLevel();
			l.create();
			Dungeon.level = l;
			Hero hero = newHero(l.entrance());
			hero.HP = hero.HT = 500;
			hero.fieldOfView = new boolean[l.length()];
			Random.pushGenerator(seed);
			int respawn = l.randomRespawnCell(null);
			LOG.setLength(0);
			hero.pos = l.entrance() - 2 * l.width();
			l.occupyCell(hero);
			int next = probe();
			StringBuilder mobs = new StringBuilder();
			for (Mob m : l.mobs) mobs.append(m.getClass().getSimpleName()).append("@").append(m.pos);
			emit("bosslevel " + seed + " respawn=" + respawn + " entrance=" + l.map[l.entrance()] + " exit="
					+ l.map[l.exit()] + " locked=" + l.locked + " view=" + l.viewDistance + "," + hero.viewDistance + " mobs="
					+ mobs + " [" + LOG + "] next=" + next);
			LOG.setLength(0);
			l.unseal();
			emit("bossunseal " + seed + " entrance=" + l.map[l.entrance()] + " exit=" + l.map[l.exit()] + " locked="
					+ l.locked + " [" + LOG + "]");
			Bundle b = new Bundle();
			b.put("level", l);
			Actor.clear();
			HallsBossLevel back = (HallsBossLevel) Bundle.read(new java.io.ByteArrayInputStream(
					b.toString().getBytes(StandardCharsets.UTF_8))).get("level");
			emit("bossrestore " + seed + " view=" + back.viewDistance + " mobs=" + back.mobs.size());
		}
		Actor.clear();
	}

	//   lastlevel SEED amulet=.. respawn=.. flags=..   LastLevel made, then updateCellFlags of some cells
	static void lastLevels() throws Exception {
		for (long seed : new long[] { 1, 2 }) {
			Actor.clear();
			Dungeon.seed = seed;
			Dungeon.depth = 26;
			LastLevel l = new LastLevel();
			l.create();
			Dungeon.level = l;
			Heap h = l.heaps.get(LastLevel.AMULET_POS);
			Hero hero = newHero(l.entrance());
			hero.fieldOfView = new boolean[l.length()];
			Random.pushGenerator(seed);
			int respawn = l.randomRespawnCell(null);
			int next = probe();
			StringBuilder fl = new StringBuilder();
			int w = l.width();
			for (int c : new int[] { l.entrance(), l.entrance() + w, 55 * w + 2, 55 * w + 7, 5 + 10 * w, l.length() - 3,
					3 + 60 * w, 8 + 30 * w }) {
				l.map[c] = Terrain.EMPTY;
				l.updateCellFlags(c);
				fl.append(fl.length() > 0 ? "," : "").append(c).append(':').append(flags(l, c));
			}
			emit("lastlevel " + seed + " amulet=" + (h == null ? "-" : h.peek().getClass().getSimpleName()) + " respawn="
					+ respawn + " view=" + l.viewDistance + " flags=" + fl + " next=" + next);
		}
		Dungeon.depth = 25;
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("halls-boss-oracle-profile");
		PrintStreamHolder.real = System.out;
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
			Dungeon.seed = 1;
			Dungeon.depth = 25;
			world();

			yogs();
			yogNotices();
			yogActs();
			yogSummons();
			yogDamages();
			yogFistDeaths();
			yogDeaths();
			yogAggros();
			yogViews();
			yogRestores();
			fists();
			fistDamages();
			bossLevels();
			lastLevels();

			OutputStream o = PrintStreamHolder.real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	static class PrintStreamHolder {
		static java.io.PrintStream real;
	}
}
