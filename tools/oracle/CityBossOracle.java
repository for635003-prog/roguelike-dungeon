import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.Graphics;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Degrade;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Doom;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LifeLink;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LockedFloor;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DwarfKing;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Golem;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Monk;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Warlock;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Imp;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Sheep;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Viscosity;
import com.shatteredpixel.shatteredpixeldungeon.levels.CityBossLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.CityLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.LastShopLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.AmbitiousImpRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.GhoulSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.GolemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.shatteredpixel.shatteredpixeldungeon.ui.BossHealthBar;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.Tilemap;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import com.watabou.utils.SparseArray;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.TreeSet;

// Runs the original's Dwarf King fight and the city's last levels (CityBossLevel with its custom
// tilemaps, DwarfKing with its minions, Summoning, KingDamager and DKBarrior, AmbitiousImpRoom's
// tilemaps, LastShopLevel with LineBuilder; compiled unchanged from ../spd-reference by
// tools/oracle/levelgen) headless and prints, one record per line, what
// tests/spec/city_boss.spec.luau compares with the port:
//
//   bash tools/oracle/run-city-boss.sh > tests/fixtures/city_boss.txt
//
// Most records start from the arena as CityBossLevel.build() makes it under the record's seed (the
// floor-20 levelgen fixtures check whole floors; here the arena is the stage), the hero (a Warrior,
// 300 HP, level 30, nothing on it) at the entrance and, where the record needs it, the Dwarf King on
// the throne. The level's drop() logs what is dropped and gives a heap whose sprite logs drop().
// Every character has a sprite that shows nothing (never visible) and logs status texts, places,
// moves, zaps, attacks and deaths (a ghoul's and golem's are their own classes, made without their
// constructors, which load textures). tools/oracle/stubs-traps's CellEmitter (an emitter that starts
// nothing) is compiled ahead of the original, as headless the original's fails at once. The
// platform has no GL, so Gdx.gl is a GL20 that does nothing, which lets the custom tilemaps load
// their textures. Dungeon.depth is 20. The records are described where they are made.
public class CityBossOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();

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

	static Object unsafeMake(Class<?> c) {
		try {
			Field u = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			u.setAccessible(true);
			return ((sun.misc.Unsafe) u.get(null)).allocateInstance(c);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	@SuppressWarnings("unchecked")
	static <T> T nothing(Class<T> iface) {
		final int[] ids = { 0 };
		return (T) Proxy.newProxyInstance(iface.getClassLoader(), new Class<?>[] { iface }, (proxy, m, args) -> {
			Class<?> r = m.getReturnType();
			if (m.getName().startsWith("glGen")) return ++ids[0];
			if (r == boolean.class) return false;
			if (r == int.class) return 0;
			if (r == long.class) return 0L;
			if (r == float.class) return 0f;
			if (r == double.class) return 0d;
			if (r == String.class) return "";
			return null;
		});
	}

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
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
		@Override public PointF destinationCenter() { return new PointF(); }
	}

	public static class RecGhoulSprite extends GhoulSprite {
		@Override public void crumple() { log("crumple"); }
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
		@Override public void idle() { log("idle"); }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void interruptMotion() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
		@Override public PointF destinationCenter() { return new PointF(); }
	}

	public static class RecGolemSprite extends GolemSprite {
		@Override public void teleParticles(boolean value) { log("teleParticles " + value); }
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
		@Override public void interruptMotion() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
		@Override public PointF destinationCenter() { return new PointF(); }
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

	static com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite spriteFor(Char m) {
		if (m instanceof Ghoul) return bare(RecGhoulSprite.class);
		if (m instanceof Golem) return bare(RecGolemSprite.class);
		return new RecSprite();
	}

	public static class RecItemSprite extends ItemSprite {
		@Override public void drop() { log("sprite drop"); }
		@Override public void drop(int from) { log("sprite drop " + from); }
	}

	// ---------------- the arena ----------------

	public static class TestArena extends CityBossLevel {
		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + item.getClass().getSimpleName() + "x" + item.quantity() + " " + cell);
			Heap h = new Heap();
			h.sprite = (ItemSprite) unsafeMake(RecItemSprite.class);
			return h;
		}
	}

	static TestArena arena;
	static Hero hero;
	static int W;

	static int cell(int x, int y) {
		return x + y * W;
	}

	// the arena under the seed: build(), flag maps, the hero at the entrance
	static TestArena build(long seed) throws Exception {
		Actor.clear();
		// no record kills enough for a badge (the port's badge validators are stubs); no boss is
		// shown from an earlier record
		Statistics.enemiesSlain = 0;
		Field boss = BossHealthBar.class.getDeclaredField("boss");
		boss.setAccessible(true);
		boss.set(null, null);
		BossHealthBar.bleed(false);
		TestArena l = new TestArena();
		l.mobs = new HashSet<>();
		l.heaps = new SparseArray<>();
		l.blobs = new HashMap<>();
		l.plants = new SparseArray<>();
		l.traps = new SparseArray<>();
		l.transitions = new ArrayList<>();
		l.customTiles = new ArrayList<>();
		l.customTerrain = new ArrayList<>();
		l.customWalls = new ArrayList<>();
		Dungeon.level = l;
		// the shop's items (ImpShopRoom.paint) look at the hero
		hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.lvl = 30;
		hero.HP = hero.HT = 300;
		Dungeon.hero = hero;
		Method build = CityBossLevel.class.getDeclaredMethod("build");
		build.setAccessible(true);
		Random.pushGenerator(seed);
		// the shop's items come from the Generator, whose decks earlier records have drawn from
		Generator.fullReset();
		build.invoke(l);
		l.buildFlagMaps();
		l.cleanWalls();
		Random.popGenerator();
		W = l.width();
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
		if (m.sprite == null) m.sprite = spriteFor(m);
		m.fieldOfView = new boolean[arena.length()];
		arena.mobs.add(m);
		Actor.add(m);
		return m;
	}

	static DwarfKing king(int pos) {
		return (DwarfKing) place(new DwarfKing(), pos);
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

	static String mobsOf() {
		TreeSet<String> out = new TreeSet<>();
		for (Mob m : arena.mobs) {
			out.add(m.pos + ":" + m.getClass().getSimpleName() + ":" + m.HP);
		}
		return String.join(",", out);
	}

	// a stable hash of a map: h = h*31 + tile over every cell, modulo 2^32
	static long hash(int[] map) {
		long h = 0;
		for (int t : map) h = (h * 31 + t) % 4294967296L;
		return h;
	}

	static final long[] SEEDS = { 1, 2, 3, 4 };
	static int throne() {
		return CityBossLevel.throne;
	}

	static int[] pedestals() throws Exception {
		Field f = CityBossLevel.class.getDeclaredField("pedestals");
		f.setAccessible(true);
		return (int[]) f.get(null);
	}

	static int staticInt(String name) throws Exception {
		Field f = CityBossLevel.class.getDeclaredField(name);
		f.setAccessible(true);
		return (Integer) f.get(null);
	}

	static String join(int[] a) {
		StringBuilder s = new StringBuilder();
		for (int x : a) s.append(s.length() > 0 ? "," : "").append(x);
		return s.toString();
	}

	// ---------------- the arena ----------------

	//   arena SEED map=H w=W h=H entrance=E exit=X/l,t,r,b throne=T pedestals=.. doors=b,t shop=l,t,r,b
	//   custom=n,n,n next=N   the arena build() makes, its map's hash, and the generator after build
	static void arenas() throws Exception {
		for (long seed : SEEDS) {
			build(seed);
			Room shop = (Room) field(arena, "impShop");
			com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition exit = arena
					.getTransition(com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition.Type.REGULAR_EXIT);
			Random.pushGenerator(seed);
			int next = probe();
			emit("arena " + seed + " map=" + hash(arena.map) + " w=" + arena.width() + " h=" + arena.height()
					+ " entrance=" + arena.entrance() + " exit=" + exit.cell() + "/" + exit.left + "," + exit.top + ","
					+ exit.right + "," + exit.bottom + " throne=" + throne() + " pedestals=" + join(pedestals())
					+ " doors=" + staticInt("bottomDoor") + "," + staticInt("topDoor") + " shop=" + shop.left + ","
					+ shop.top + "," + shop.right + "," + shop.bottom + " custom=" + arena.customTiles.size() + ","
					+ arena.customTerrain.size() + "," + arena.customWalls.size() + " next=" + next);
		}
	}

	// the data a tilemap's create() maps, as v*n runs
	static String rle(int[] data) {
		StringBuilder s = new StringBuilder();
		int i = 0;
		while (i < data.length) {
			int j = i;
			while (j < data.length && data[j] == data[i]) j++;
			s.append(s.length() > 0 ? "," : "").append(data[i]).append('*').append(j - i);
			i = j;
		}
		return s.toString();
	}

	static int[] dataOf(Tilemap v) throws Exception {
		Field f = Tilemap.class.getDeclaredField("data");
		f.setAccessible(true);
		return (int[]) f.get(v);
	}

	static String text(String s) {
		return s == null ? "<null>" : s.replace(' ', '_').replace("\n", "\\n");
	}

	//   tiles SEED kind data=RLE water=c,c,.. names=x:y:name|desc;..   the arena's custom tilemaps:
	//   create(), allowWater, and every tile's name and desc that is not null
	static void tiles() throws Exception {
		for (long seed : SEEDS) {
			build(seed);
			ArrayList<CustomTilemap> all = new ArrayList<>();
			all.addAll(arena.customTiles);
			all.addAll(arena.customTerrain);
			all.addAll(arena.customWalls);
			for (CustomTilemap t : all) {
				Tilemap v = t.create();
				StringBuilder water = new StringBuilder(), names = new StringBuilder();
				for (int y = 0; y < t.tileH; y++) {
					for (int x = 0; x < t.tileW; x++) {
						if (t.allowWater(x, y)) water.append(water.length() > 0 ? "," : "").append(x + y * t.tileW);
						String n = t.name(x, y), d = t.desc(x, y);
						if (n != null || d != null) {
							names.append(names.length() > 0 ? ";" : "").append(x).append(':').append(y).append(':')
									.append(text(n)).append('|').append(text(d));
						}
						boolean img = t.image(x, y) != null;
						if (!img) names.append(names.length() > 0 ? ";" : "").append(x).append(':').append(y).append(":noimage");
					}
				}
				emit("tiles " + seed + " " + t.getClass().getSimpleName() + " data=" + rle(dataOf(v)) + " water="
						+ (water.length() == 0 ? "-" : water) + " names=" + (names.length() == 0 ? "-" : names));
			}
		}
	}

	//   cells SEED invalid=c-c,.. (locked) open=c-c,.. (top door opened) respawn=a,b large=a,b next=N
	//   invalidHeroPos for every cell, randomRespawnCell for no one and for a golem (twice each)
	static void cells() throws Exception {
		for (long seed : SEEDS) {
			build(seed);
			String locked = ranges();
			int top = staticInt("topDoor");
			arena.map[top] = Terrain.DOOR;
			String open = ranges();
			arena.map[top] = Terrain.LOCKED_DOOR;
			Random.pushGenerator(seed);
			int r1 = arena.randomRespawnCell(null), r2 = arena.randomRespawnCell(null);
			Golem g = new Golem();
			int l1 = arena.randomRespawnCell(g), l2 = arena.randomRespawnCell(g);
			int next = probe();
			emit("cells " + seed + " invalid=" + locked + " open=" + open + " respawn=" + r1 + "," + r2 + " large=" + l1
					+ "," + l2 + " next=" + next);
		}
	}

	// the cells for which invalidHeroPos holds, as runs a-b
	static String ranges() {
		StringBuilder s = new StringBuilder();
		int c = 0;
		while (c < arena.length()) {
			if (arena.invalidHeroPos(c)) {
				int d = c;
				while (d + 1 < arena.length() && arena.invalidHeroPos(d + 1)) d++;
				s.append(s.length() > 0 ? "," : "").append(c).append('-').append(d);
				c = d + 1;
			} else {
				c++;
			}
		}
		return s.toString();
	}

	//   summonpos SEED taken=k pos=P next=N   getSummoningPos() with the first k pedestals taken by
	//   summons already inbound
	static void summonPositions() throws Exception {
		for (long seed : SEEDS) {
			for (int taken = 0; taken <= 4; taken++) {
				build(seed);
				DwarfKing k = king(throne());
				for (int i = 0; i < taken; i++) {
					DwarfKing.Summoning s = new DwarfKing.Summoning();
					setField(s, "pos", pedestals()[i]);
					setField(s, "summon", DwarfKing.DKGhoul.class);
					setField(s, "delay", 3);
					s.attachTo(k);
				}
				Random.pushGenerator(seed * 10 + taken);
				int pos = arena.getSummoningPos();
				int next = probe();
				emit("summonpos " + seed + " taken=" + taken + " pos=" + pos + " next=" + next);
			}
		}
	}

	//   seal SEED at=P heap=B locked=B boss=P:S:HP bottom=T qualified=B mobs=.. [log] next=N
	//   the hero steps to a cell (occupyCell) in or below the bottom door, which does not seal the
	//   level; "heap": gold lies in the bottom door. Inside the arena occupyCell seals it, and seal()
	//   is not reached headless: GameScene.add gives the king no sprite with no scene, and its
	//   beckon() calls notice(), which shows an alert on it
	static void seals() throws Exception {
		for (long seed : SEEDS) {
			for (String at : new String[] { "door", "below" }) {
				for (int heap = 0; heap <= 1; heap++) {
					build(seed);
					int bottom = staticInt("bottomDoor");
					if (heap == 1) {
						Heap h = new Heap();
						h.pos = bottom;
						h.drop(new Gold(15));
						arena.heaps.put(bottom, h);
					}
					hero.pos = at.equals("inside") ? bottom - W : at.equals("door") ? bottom : bottom + W;
					Statistics.qualifiedForBossChallengeBadge = false;
					LOG.setLength(0);
					Random.pushGenerator(seed * 10 + heap);
					arena.occupyCell(hero);
					int next = probe();
					DwarfKing boss = null;
					for (Mob m : arena.mobs) if (m instanceof DwarfKing) boss = (DwarfKing) m;
					emit("seal " + seed + " at=" + at + " heap=" + heap + " locked=" + arena.locked + " boss="
							+ (boss == null ? "-" : boss.pos + ":" + stateTag(boss) + ":" + boss.HP) + " bottom="
							+ arena.map[bottom] + " heaps=" + arena.heaps.size + " qualified="
							+ Statistics.qualifiedForBossChallengeBadge + " buffs=" + buffsOf(hero) + " [" + LOG
							+ "] next=" + next);
				}
			}
		}
	}

	static String stateTag(Mob m) {
		if (m.state == m.SLEEPING) return "SLEEPING";
		if (m.state == m.HUNTING) return "HUNTING";
		if (m.state == m.WANDERING) return "WANDERING";
		if (m.state == m.FLEEING) return "FLEEING";
		if (m.state == m.PASSIVE) return "PASSIVE";
		return "?";
	}

	static void setImp(boolean completed, int score) throws Exception {
		Field c = Imp.Quest.class.getDeclaredField("completed");
		c.setAccessible(true);
		c.set(null, completed);
		Field s = Imp.Quest.class.getDeclaredField("score");
		s.setAccessible(true);
		s.set(null, score);
	}

	//   unseal SEED imp=Q locked=B bottom=T top=T mobs=.. shop=B heaps=N [log] next=N   the sealed arena
	//   (locked, the bottom door locked) opened again (unseal()), with the Imp's quest done (and enough
	//   score for the shop) or not
	static void unseals() throws Exception {
		for (long seed : SEEDS) {
			for (String imp : new String[] { "none", "done", "low" }) {
				build(seed);
				int bottom = staticInt("bottomDoor"), top = staticInt("topDoor");
				// sealed as seal() leaves it (see seals)
				arena.locked = true;
				arena.map[bottom] = Terrain.LOCKED_DOOR;
				hero.pos = bottom - W;
				setImp(!imp.equals("none"), imp.equals("done") ? 1200 : 300);
				LOG.setLength(0);
				Random.pushGenerator(seed * 10 + 7);
				arena.unseal();
				int next = probe();
				Room shop = (Room) field(arena, "impShop");
				emit("unseal " + seed + " imp=" + imp + " locked=" + arena.locked + " bottom=" + arena.map[bottom] + " top="
						+ arena.map[top] + " mobs=" + mobsOf() + " shop=" + call(shop, "shopSpawned", new Class<?>[0])
						+ "/" + shop.bottom + " heaps=" + arena.heaps.size + " [" + LOG + "] next=" + next);
				setImp(false, 0);
			}
		}
	}

	//   lvlbundle SEED imp=Q bundle=JSON   storeInBundle of the arena, restored into a new one (which
	//   spawns the shop when the top door is open and the shop earned) and stored again
	static void levelBundles() throws Exception {
		for (long seed : new long[] { 1, 2 }) {
			for (String imp : new String[] { "none", "done" }) {
				build(seed);
				if (imp.equals("done")) arena.map[staticInt("topDoor")] = Terrain.DOOR;
				setImp(imp.equals("done"), 1200);
				Bundle b = new Bundle();
				arena.storeInBundle(b);
				TestArena back = new TestArena();
				Dungeon.level = back;
				Random.pushGenerator(seed + 50);
				back.restoreFromBundle(b);
				Random.popGenerator();
				Bundle again = new Bundle();
				back.storeInBundle(again);
				emit("lvlbundle " + seed + " imp=" + imp + " bundle=" + again.toString());
				setImp(false, 0);
				Dungeon.level = arena;
			}
		}
	}

	//   imptiles SEED kind walls=W data=RLE noimage=c,..   AmbitiousImpRoom's tilemaps' create() over a
	//   20 x 20 level of walls with a hall (WallBanners asks which cells around it are passable): closed,
	//   with doors and a pedestal above it, and both again with the WALL_DECO the room's paint() puts
	//   at (left+1, top+1) and (left+7, top+1), under the banners' second row ("room", "roomdoors")
	static void impTiles() throws Exception {
		for (long seed : new long[] { 1, 2, 3 }) {
			for (String walls : new String[] { "closed", "doors", "room", "roomdoors" }) {
				Level l = new CityLevel();
				l.mobs = new HashSet<>();
				l.heaps = new SparseArray<>();
				l.blobs = new HashMap<>();
				l.plants = new SparseArray<>();
				l.traps = new SparseArray<>();
				l.transitions = new ArrayList<>();
				l.customTiles = new ArrayList<>();
				l.customTerrain = new ArrayList<>();
				l.customWalls = new ArrayList<>();
				l.setSize(20, 20);
				for (int i = 0; i < l.length(); i++) {
					int x = i % 20, y = i / 20;
					l.map[i] = (x >= 4 && x <= 12 && y >= 4 && y <= 12) ? Terrain.EMPTY : Terrain.WALL;
				}
				if (walls.equals("room") || walls.equals("roomdoors")) {
					l.map[4 + 4 * 20] = Terrain.WALL_DECO;
					l.map[10 + 4 * 20] = Terrain.WALL_DECO;
				}
				if (walls.equals("doors") || walls.equals("roomdoors")) {
					l.map[5 + 3 * 20] = Terrain.DOOR;
					l.map[9 + 3 * 20] = Terrain.DOOR;
					l.map[3 + 4 * 20] = Terrain.DOOR;
					l.map[8 + 4 * 20] = Terrain.PEDESTAL;
				}
				l.buildFlagMaps();
				Dungeon.level = l;
				CustomTilemap[] ts = { new AmbitiousImpRoom.QuestEntrance(), new AmbitiousImpRoom.WallBanners(),
						new AmbitiousImpRoom.EntranceBarrier() };
				ts[0].pos(6, 6);
				ts[1].pos(4, 3);
				ts[2].pos(7, 7);
				for (CustomTilemap t : ts) {
					Random.pushGenerator(seed);
					Tilemap v = t.create();
					int next = probe();
					StringBuilder noimg = new StringBuilder(), names = new StringBuilder();
					for (int y = 0; y < t.tileH; y++) {
						for (int x = 0; x < t.tileW; x++) {
							if (t.image(x, y) == null) noimg.append(noimg.length() > 0 ? "," : "").append(x + y * t.tileW);
							if (t.name(x, y) != null) names.append(names.length() > 0 ? ";" : "").append(x + y * t.tileW)
									.append(':').append(text(t.name(x, y))).append('|').append(text(t.desc(x, y)));
						}
					}
					emit("imptiles " + seed + " " + t.getClass().getSimpleName() + " walls=" + walls + " data="
							+ rle(dataOf(v)) + " xy=" + f(v.x) + "," + f(v.y) + " noimage=" + noimg + " names="
							+ (names.length() == 0 ? "-" : names) + " next=" + next);
				}
			}
		}
		Dungeon.level = arena;
	}

	// ---------------- the Dwarf King ----------------

	static void challenge(int chal) {
		Dungeon.challenges = chal == 1 ? Challenges.STRONGER_BOSSES : 0;
	}

	static String kingState(DwarfKing k) throws Exception {
		return "phase=" + field(k, "phase") + " made=" + field(k, "summonsMade") + " scd="
				+ f((Float) field(k, "summonCooldown")) + " acd=" + f((Float) field(k, "abilityCooldown")) + " last="
				+ field(k, "lastAbility") + " HP=" + k.HP + " shield=" + k.shielding() + " pos=" + k.pos;
	}

	static String summons(DwarfKing k) throws Exception {
		TreeSet<String> out = new TreeSet<>();
		for (DwarfKing.Summoning s : k.buffs(DwarfKing.Summoning.class)) {
			out.add(s.getPos() + ":" + ((Class<?>) field(s, "summon")).getSimpleName() + ":" + field(s, "delay"));
		}
		return String.join(",", out);
	}

	@SuppressWarnings("unchecked")
	static String props(Char m) throws Exception {
		TreeSet<String> out = new TreeSet<>();
		for (Object p : (HashSet<Object>) field(m, "properties")) out.add(p.toString());
		return String.join(",", out);
	}

	//   dk SEED chal=C HP=.. def=.. EXP=.. props=.. min=a max=b weight=W bundle=JSON next=N
	//   the king's constructor; dkmin Name chal=C HP=.. props=.. state=S maxLvl=M   its minions'
	static void kings() throws Exception {
		for (long seed : new long[] { 1, 2 }) {
			for (int chal = 0; chal <= 1; chal++) {
				challenge(chal);
				Random.pushGenerator(seed);
				DwarfKing k = new DwarfKing();
				int next = probe();
				Bundle b = new Bundle();
				k.storeInBundle(b);
				emit("dk " + seed + " chal=" + chal + " HP=" + k.HP + " HT=" + k.HT + " def=" + k.defenseSkill + " EXP="
						+ k.EXP + " props=" + props(k) + " min=" + field(k, "MIN_COOLDOWN") + " max="
						+ field(k, "MAX_COOLDOWN") + " next=" + next + " bundle=" + b.toString());
			}
		}
		challenge(0);
		for (Class<?> c : new Class<?>[] { DwarfKing.DKGhoul.class, DwarfKing.DKMonk.class, DwarfKing.DKWarlock.class,
				DwarfKing.DKGolem.class }) {
			Mob m = (Mob) c.getDeclaredConstructor().newInstance();
			emit("dkmin " + c.getSimpleName() + " HP=" + m.HP + " props=" + props(m) + " state=" + stateTag(m)
					+ " maxLvl=" + m.maxLvl);
		}
		for (long seed : new long[] { 7, 8, 9 }) {
			DwarfKing k = new DwarfKing();
			Random.pushGenerator(seed);
			StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
			for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(k.damageRoll());
			int acc = k.attackSkill(null);
			for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(k.drRoll());
			int next = probe();
			emit("dkroll " + seed + " dmg=" + dmg + " acc=" + acc + " dr=" + dr + " next=" + next);
		}
	}

	//   dksummon SEED chal=C made=N ret=B summons=pos:Class:delay,.. next=N   summonSubject(3) with
	//   summonsMade at N
	static void kingSummons() throws Exception {
		for (long seed : new long[] { 11, 12 }) {
			for (int chal = 0; chal <= 1; chal++) {
				for (int made = 0; made <= 9; made++) {
					challenge(chal);
					build(seed);
					DwarfKing k = king(throne());
					setField(k, "summonsMade", made);
					Random.pushGenerator(seed * 100 + made);
					Object ret = call(k, "summonSubject", new Class<?>[] { int.class }, 3);
					int next = probe();
					emit("dksummon " + seed + " chal=" + chal + " made=" + made + " ret=" + ret + " summons=" + summons(k)
							+ " next=" + next);
				}
			}
		}
		challenge(0);
	}

	// subjects for the king's abilities: a ghoul, a monk, a warlock and a golem about the arena, each
	// at its own distance from the king's 7,33 (the king picks the furthest, and among equals the
	// HashSet of mobs follows identity hashes, different every run)
	static void subjects() {
		place(new Ghoul(), cell(4, 28));
		place(new Monk(), cell(10, 30));
		place(new Warlock(), cell(5, 35));
		place(new Golem(), cell(11, 32));
	}

	static String links() {
		TreeSet<String> out = new TreeSet<>();
		for (Mob m : arena.mobs) {
			for (LifeLink l : m.buffs(LifeLink.class)) out.add(m.pos + ">" + (Actor.findById(l.object) instanceof Char ? ((Char) Actor.findById(l.object)).pos : -1));
		}
		return String.join(",", out);
	}

	//   dkact1 SEED chal=C scd=S acd=A last=L subj=B par=P ret=B state.. summons=.. links=.. mobs=..
	//   [log] next=N   one act() of the king in phase 1 at 7,33, the hero two cells below it
	static void kingActs1() throws Exception {
		for (long seed : new long[] { 21, 22, 23 }) {
			for (int chal = 0; chal <= 1; chal++) {
				for (float scd : new float[] { 0f, 4f }) {
					for (float acd : new float[] { 0f, 3f }) {
						for (int last = 0; last <= 2; last++) {
							for (int subj = 0; subj <= 1; subj++) {
								challenge(chal);
								build(seed);
								DwarfKing k = king(cell(7, 33));
								hero.pos = cell(7, 35);
								k.state = k.HUNTING;
								setField(k, "enemy", hero);
								setField(k, "summonCooldown", scd);
								setField(k, "abilityCooldown", acd);
								setField(k, "lastAbility", last);
								if (subj == 1) subjects();
								LOG.setLength(0);
								Random.pushGenerator(seed * 1000 + (long) (scd * 10 + acd) + last * 7 + subj);
								boolean ret = (Boolean) call(k, "act", new Class<?>[0]);
								int next = probe();
								emit("dkact1 " + seed + " chal=" + chal + " scd=" + f(scd) + " acd=" + f(acd) + " last="
										+ last + " subj=" + subj + " ret=" + ret + " " + kingState(k) + " summons="
										+ summons(k) + " links=" + links() + " mobs=" + mobsOf() + " hero=" + hero.pos
										+ " [" + LOG + "] next=" + next);
							}
						}
					}
				}
			}
		}
		challenge(0);
	}

	//   dkact2 SEED chal=C made=N shield=S ret=B state.. summons=.. [log] next=N   one act() of the king in
	//   phase 2 on the throne, its barrier at S
	static void kingActs2() throws Exception {
		for (long seed : new long[] { 31, 32 }) {
			for (int chal = 0; chal <= 1; chal++) {
				for (int made : new int[] { 0, 3, 4, 6, 7, 8, 11, 12, 14, 18 }) {
					for (int shield : new int[] { 300, 180, 90 }) {
						challenge(chal);
						build(seed);
						DwarfKing k = king(throne());
						setField(k, "phase", 2);
						setField(k, "summonsMade", made);
						Buff.affect(k, DwarfKing.DKBarrior.class).setShield(shield);
						LOG.setLength(0);
						Random.pushGenerator(seed * 1000 + made * 10 + shield / 30);
						boolean ret = (Boolean) call(k, "act", new Class<?>[0]);
						int next = probe();
						emit("dkact2 " + seed + " chal=" + chal + " made=" + made + " shield=" + shield + " ret=" + ret
								+ " " + kingState(k) + " summons=" + summons(k) + " time=" + Math.round(k.cooldown() * 100)
								+ " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		challenge(0);
	}

	//   dkact3 SEED have=N ret=B state.. summons=.. [log] next=N   one act() of the king in phase 3 with N
	//   summons already inbound
	static void kingActs3() throws Exception {
		for (long seed : new long[] { 41, 42, 43 }) {
			for (int have = 0; have <= 4; have++) {
				build(seed);
				DwarfKing k = king(cell(7, 29));
				setField(k, "phase", 3);
				setField(k, "summonsMade", 1);
				for (int i = 0; i < have; i++) {
					DwarfKing.Summoning s = new DwarfKing.Summoning();
					setField(s, "pos", pedestals()[i]);
					setField(s, "summon", DwarfKing.DKGhoul.class);
					setField(s, "delay", 2);
					s.attachTo(k);
				}
				LOG.setLength(0);
				Random.pushGenerator(seed * 10 + have);
				boolean ret = (Boolean) call(k, "act", new Class<?>[0]);
				int next = probe();
				emit("dkact3 " + seed + " have=" + have + " ret=" + ret + " " + kingState(k) + " summons=" + summons(k)
						+ " [" + LOG + "] next=" + next);
			}
		}
	}

	//   dkdmg SEED chal=C phase=P HP=H dmg=D src=S state.. props=.. buffs=.. mobs=.. lock=L [log] next=N
	//   damage(D, src) on the king at HP H in phase P (phase 2 with its barrier at 40), with its
	//   subjects about and a LockedFloor on the hero
	static void kingDamages() throws Exception {
		for (long seed : new long[] { 51, 52 }) {
			for (int chal = 0; chal <= 1; chal++) {
				for (int phase = 1; phase <= 3; phase++) {
					for (int hp : new int[] { 200, 60 }) {
						for (String src : new String[] { "hero", "rat", "damager", "deferred" }) {
							for (int dmg : new int[] { 30, 45 }) {
								challenge(chal);
								build(seed);
								DwarfKing k = king(cell(7, 33));
								setField(k, "phase", phase);
								k.HP = hp;
								if (phase == 2) Buff.affect(k, DwarfKing.DKBarrior.class).setShield(40);
								subjects();
								Rat r = rat(cell(2, 30));
								Buff.affect(hero, LockedFloor.class);
								Object s = src.equals("hero") ? hero : src.equals("rat") ? r
										: src.equals("damager") ? new DwarfKing.KingDamager() : new Viscosity.DeferedDamage();
								Statistics.qualifiedForBossChallengeBadge = true;
								LOG.setLength(0);
								Random.pushGenerator(seed * 1000 + phase * 100 + hp + dmg);
								k.damage(dmg, s);
								int next = probe();
								LockedFloor lock = hero.buff(LockedFloor.class);
								emit("dkdmg " + seed + " chal=" + chal + " phase=" + phase + " HP=" + hp + " dmg=" + dmg
										+ " src=" + src + " " + kingState(k) + " props=" + props(k) + " buffs=" + buffsOf(k)
										+ " mobs=" + mobsOf() + " lock=" + f((Float) field(lock, "left")) + " qualified="
										+ Statistics.qualifiedForBossChallengeBadge + " alive=" + k.isAlive() + " [" + LOG
										+ "] next=" + next);
							}
						}
					}
				}
			}
		}
		challenge(0);
	}

	//   dkdie SEED onThrone=B heap=B degrade=B mobs=.. heaps=.. locked=B scores=S degrade=B [log] next=N
	//   die(null) of the king in phase 3, on the throne or below it, gold on the throne or not
	static void kingDeaths() throws Exception {
		for (long seed : new long[] { 61, 62 }) {
			for (int onThrone = 0; onThrone <= 1; onThrone++) {
				for (int heap = 0; heap <= 1; heap++) {
					build(seed);
					// sealed as seal() leaves it (see seals)
					arena.locked = true;
					arena.map[staticInt("bottomDoor")] = Terrain.LOCKED_DOOR;
					hero.pos = staticInt("bottomDoor") - W;
					DwarfKing k = king(onThrone == 1 ? throne() : cell(9, 33));
					setField(k, "phase", 3);
					k.HP = 0;
					subjects();
					if (heap == 1) {
						Heap h = new Heap();
						h.pos = throne();
						h.drop(new Gold(20));
						arena.heaps.put(throne(), h);
					}
					Buff.affect(hero, Degrade.class, 5f);
					// a hero at 0 HP: GameScene.bossSlain shows its banner only for a living hero, and
					// headless there is no scene to show it in (as CavesBossOracle's deaths)
					hero.HP = 0;
					Statistics.bossScores[3] = 0;
					LOG.setLength(0);
					Random.pushGenerator(seed * 10 + onThrone * 2 + heap);
					k.die(null);
					int next = probe();
					emit("dkdie " + seed + " onThrone=" + onThrone + " heap=" + heap + " mobs=" + mobsOf() + " heaps="
							+ arena.heaps.size + " locked=" + arena.locked + " score=" + Statistics.bossScores[3]
							+ " bottom=" + arena.map[staticInt("bottomDoor")] + " top=" + arena.map[staticInt("topDoor")]
							+ " hero=" + buffsOf(hero) + " [" + LOG + "] next=" + next);
				}
			}
		}
	}

	//   summoning SEED type=T on=O phase=P chal=C steps=.. mobs=.. king=HP hero=HP [log] next=N
	//   a Summoning on pedestal 0 acting until it summons: onto a free pedestal, one the hero stands on,
	//   one a sheep stands on, or one a rat stands on with the cells around taken
	static void summonings() throws Exception {
		for (long seed : new long[] { 71, 72 }) {
			for (Class<?> type : new Class<?>[] { DwarfKing.DKGhoul.class, DwarfKing.DKMonk.class,
					DwarfKing.DKWarlock.class, DwarfKing.DKGolem.class }) {
				for (String on : new String[] { "free", "hero", "sheep", "boxed" }) {
					for (int phase = 1; phase <= 2; phase++) {
						for (int chal = 0; chal <= (phase == 2 ? 1 : 0); chal++) {
							challenge(chal);
							build(seed);
							DwarfKing k = king(throne());
							setField(k, "phase", phase);
							int p = pedestals()[0];
							if (on.equals("hero")) hero.pos = p;
							if (on.equals("sheep")) {
								Sheep sh = new Sheep();
								place(sh, p);
							}
							if (on.equals("boxed")) {
								rat(p);
								for (int i : com.watabou.utils.PathFinder.NEIGHBOURS8) {
									if (arena.passable[p + i] && Actor.findChar(p + i) == null) rat(p + i);
								}
							}
							DwarfKing.Summoning s = new DwarfKing.Summoning();
							setField(s, "pos", p);
							setField(s, "summon", type);
							setField(s, "delay", 2);
							s.attachTo(k);
							LOG.setLength(0);
							Random.pushGenerator(seed * 100 + phase * 10 + chal);
							StringBuilder steps = new StringBuilder();
							for (int i = 0; i < 3 && s.target != null && k.buff(DwarfKing.Summoning.class) == s; i++) {
								s.act();
								steps.append(i > 0 ? "," : "").append(field(s, "delay")).append(':').append(s.getPos());
							}
							int next = probe();
							StringBuilder spawned = new StringBuilder();
							for (Mob m : arena.mobs) {
								if (m instanceof DwarfKing || m instanceof Rat || m instanceof Sheep) continue;
								spawned.append(m.pos).append(':').append(m.getClass().getSimpleName()).append(':')
										.append(stateTag(m)).append(':').append(m.maxLvl).append(':').append(buffsOf(m));
							}
							emit("summoning " + seed + " type=" + type.getSimpleName() + " on=" + on + " phase=" + phase
									+ " chal=" + chal + " steps=" + steps + " spawned=" + spawned + " mobs=" + mobsOf()
									+ " king=" + k.HP + " hero=" + hero.HP + " [" + LOG + "] next=" + next);
						}
					}
				}
			}
		}
		challenge(0);
	}

	//   damager align=A chal=C king=HP mobs=.. [log]   a KingDamager on a ghoul acting (an ally's
	//   detaches) and detached, which hurts the king
	static void damagers() throws Exception {
		for (String align : new String[] { "ENEMY", "ALLY" }) {
			for (int chal = 0; chal <= 1; chal++) {
				challenge(chal);
				build(1);
				DwarfKing k = king(throne());
				setField(k, "phase", 2);
				Ghoul g = (Ghoul) place(new Ghoul(), cell(4, 28));
				g.alignment = Char.Alignment.valueOf(align);
				DwarfKing.KingDamager d = Buff.affect(g, DwarfKing.KingDamager.class);
				LOG.setLength(0);
				d.act();
				String after = buffsOf(g);
				int kingAfterAct = k.HP;
				d.detach();
				emit("damager align=" + align + " chal=" + chal + " afterAct=" + after + ":" + kingAfterAct + " king="
						+ k.HP + " mobs=" + mobsOf() + " [" + LOG + "]");
			}
		}
		challenge(0);
	}

	//   barrior shields=a,b,c   a DKBarrior set to 100 acting three times; dkimm phase=P doom=B
	//   immune=B invuln=..   isImmune(Doom) and isInvulnerable for some effects
	static void barriers() throws Exception {
		build(1);
		DwarfKing k = king(throne());
		DwarfKing.DKBarrior b = Buff.affect(k, DwarfKing.DKBarrior.class);
		b.setShield(100);
		StringBuilder sh = new StringBuilder();
		for (int i = 0; i < 3; i++) {
			b.act();
			sh.append(i > 0 ? "," : "").append(b.shielding());
		}
		emit("barrior shields=" + sh + " icon=" + b.icon());
		for (int phase = 1; phase <= 3; phase++) {
			for (int doom = 0; doom <= 1; doom++) {
				build(1);
				k = king(throne());
				setField(k, "phase", phase);
				if (doom == 1) Buff.affect(k, Doom.class);
				emit("dkimm phase=" + phase + " doom=" + doom + " immune=" + k.isImmune(Doom.class) + " invuln="
						+ k.isInvulnerable(DwarfKing.KingDamager.class) + "," + k.isInvulnerable(Rat.class) + " alive="
						+ k.isAlive());
			}
		}
	}

	//   dkghoul SEED partner=P [log] next=N   a DKGhoul's act (no partner, ever); dkwarlock enemy=E
	//   score=S   a DKWarlock's zap on the hero or a rat
	static void minions() throws Exception {
		for (long seed : new long[] { 81, 82 }) {
			build(seed);
			DwarfKing.DKGhoul g = (DwarfKing.DKGhoul) place(new DwarfKing.DKGhoul(), cell(4, 28));
			LOG.setLength(0);
			Random.pushGenerator(seed);
			call(g, "act", new Class<?>[0]);
			int next = probe();
			emit("dkghoul " + seed + " partner=" + field(g, "partnerID") + " mobs=" + mobsOf() + " [" + LOG + "] next="
					+ next);
		}
		for (String e : new String[] { "hero", "rat" }) {
			build(91);
			DwarfKing.DKWarlock w = (DwarfKing.DKWarlock) place(new DwarfKing.DKWarlock(), cell(7, 30));
			Char t = e.equals("hero") ? hero : rat(cell(7, 33));
			if (e.equals("hero")) hero.pos = cell(7, 33);
			setField(w, "enemy", t);
			Statistics.bossScores[3] = 1000;
			Random.pushGenerator(91);
			call(w, "zap", new Class<?>[0]);
			int next = probe();
			emit("dkwarlock enemy=" + e + " score=" + Statistics.bossScores[3] + " next=" + next);
		}
	}

	//   dkrestore phase=P bundle=JSON props=..   a king saved in phase P, restored and saved again
	static void kingRestores() throws Exception {
		for (int phase = 1; phase <= 3; phase++) {
			build(1);
			// not added to the actors, so it has no id (ids count up across the whole run)
			DwarfKing k = new DwarfKing();
			k.pos = throne();
			setField(k, "phase", phase);
			setField(k, "summonsMade", 5);
			setField(k, "summonCooldown", 2.5f);
			setField(k, "abilityCooldown", 7.25f);
			setField(k, "lastAbility", 2);
			Bundle b = new Bundle();
			k.storeInBundle(b);
			DwarfKing back = new DwarfKing();
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			emit("dkrestore phase=" + phase + " props=" + props(back) + " bleeding=" + BossHealthBar.isBleeding()
					+ " bundle=" + again.toString());
		}
	}

	// ---------------- the last shop ----------------

	//   lastshop SEED map=H w=W h=H feeling=F entrance=E exit=X rooms=Class:l,t,r,b;.. doors=N next=N
	//   LastShopLevel.build() at depth 21, retried as Level.create retries it (LineBuilder, CityPainter)
	@SuppressWarnings("unchecked")
	static void lastShops() throws Exception {
		Dungeon.depth = 21;
		Method build = LastShopLevel.class.getDeclaredMethod("build");
		build.setAccessible(true);
		for (long seed = 1; seed <= 8; seed++) {
			Actor.clear();
			LastShopLevel l = new LastShopLevel();
			Dungeon.level = l;
			// a fresh hero, and the Generator's decks fresh for the shop's items
			hero = new Hero();
			hero.heroClass = HeroClass.WARRIOR;
			hero.lvl = 30;
			hero.HP = hero.HT = 300;
			Dungeon.hero = hero;
			Random.pushGenerator(seed);
			Generator.fullReset();
			do {
				l.mobs = new HashSet<>();
				l.heaps = new SparseArray<>();
				l.blobs = new HashMap<>();
				l.plants = new SparseArray<>();
				l.traps = new SparseArray<>();
				l.transitions = new ArrayList<>();
				l.customTiles = new ArrayList<>();
				l.customTerrain = new ArrayList<>();
				l.customWalls = new ArrayList<>();
			} while (!(Boolean) build.invoke(l));
			int next = probe();
			StringBuilder rooms = new StringBuilder();
			int doors = 0;
			for (Room r : (ArrayList<Room>) field(l, "rooms")) {
				rooms.append(rooms.length() > 0 ? ";" : "").append(r.getClass().getSimpleName()).append(':').append(r.left)
						.append(',').append(r.top).append(',').append(r.right).append(',').append(r.bottom);
				doors += r.connected.size();
			}
			emit("lastshop " + seed + " map=" + hash(l.map) + " w=" + l.width() + " h=" + l.height() + " feeling="
					+ l.feeling + " entrance=" + l.entrance() + " exit=" + l.exit() + " rooms=" + rooms + " doors=" + doors
					+ " next=" + next);
		}
		Dungeon.depth = 20;
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("city-boss-oracle-profile");
		PrintStreamHolder.real = System.out;
		System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Gdx.gl = Gdx.gl20 = nothing(GL20.class);
			Game.version = "4.0.3";
			Game.versionCode = 932;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			SPDSettings.language(Languages.ENGLISH);
			Camera.main = new Camera(0, 0, 100, 100, 1);
			// Level.drop asks whether a GameScene is up (Game.instance): a game with no scene says no;
			// Hero.interrupt resets the held keys of GameScene.cellSelector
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
			Dungeon.depth = 20;
			Statistics.bossScores = new int[5];

			arenas();
			tiles();
			cells();
			summonPositions();
			seals();
			unseals();
			levelBundles();
			impTiles();
			kings();
			kingSummons();
			kingActs1();
			kingActs2();
			kingActs3();
			kingDamages();
			kingDeaths();
			summonings();
			damagers();
			barriers();
			minions();
			kingRestores();
			lastShops();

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
