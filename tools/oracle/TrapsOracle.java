import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Stone;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.*;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import com.watabou.utils.SparseArray;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.Collections;
import java.util.List;

// Runs the original's traps (compiled unchanged from ../spd-reference by tools/oracle/run-levelgen.sh)
// headless and prints, one record per line, what tests/spec/traps.spec.luau compares with the port:
//
//   bash tools/oracle/run-traps.sh > tests/fixtures/traps.txt
//
//   info NAME k=v ... bundle=JSON     each trap's fields, name and desc (active and not), and its
//                                     storeInBundle at pos 37, visible
//   guardian DEPTH k=v ...            GuardianTrap.Guardian's constructor fields at a depth
//   pit JSON                          PitfallTrap.DelayedPit's storeInBundle
//   act NAME LAYOUT DEPTH SEED JSON   the trap set on a test level and triggered (Trap.trigger) under
//                                     the seed; the actor a dart or grim trap queues is acted, and a
//                                     pitfall's DelayedPit too. JSON is what the level holds after
//                                     (see snapshot()), ending with the generator's next Int(1000).
//
// The test level is a SewerLevel of 24 x 24 with walls around and one EmptyRoom over all of it. The
// hero (a Warrior with 100 HP and a WornShortsword in hand) and two Rats (100 HP) stand where the
// layout puts them, with heaps of a WornShortsword, a ClothArmor and gold. CursingTrap also runs
// with the hero wearing a ClothArmor (both items plain, and both enchanted: Blazing and Stone),
// GrimTrap with a Rat of 30 HP and 15 HT on it, and the dart traps at depth 4 too. Each case fixes
// java.util.Collections' own static generator (Collections.shuffle(list)) to new Random(31*seed).
// Every character has a sprite that takes the calls and shows nothing (a MobSprite, with a Group
// for a parent, as the teleport's fade-in needs one); the hero sees nothing (heroFOV all false)
// until a teleport makes him look, so the visual branches that need a scene (darts and rays
// flying to the target) are not run, except in the "...Seen" layouts of the dart and grim traps,
// where the hero sees every cell and a bare Scene is up.
//
// Headless, the original's CellEmitter and Wound fail at once (no scene). tools/oracle/stubs-traps
// supplies both, compiled ahead of the original: they take the calls and do nothing, as the port's
// J.view stand-ins do. It also supplies MissileSprite and MagicMissile, whose reset calls its
// callback at once, as the port's dart and grim traps do while those classes are not ported. Floats are printed as Double.toString of the float.
public class TrapsOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final int W = 24, H = 24;

	static void emit(String s) {
		OUT.append(s).append('\n');
	}

	static String f(float x) {
		return Double.toString((double) x);
	}

	static String hex(String s) {
		if (s == null) return "null";
		StringBuilder b = new StringBuilder();
		for (byte x : s.getBytes(StandardCharsets.UTF_8)) b.append(String.format("%02x", x & 0xff));
		return b.length() == 0 ? "-" : b.toString();
	}

	static int cell(int x, int y) {
		return x + y * W;
	}

	static final Class<?>[] TRAPS = {
		AlarmTrap.class, BlazingTrap.class, BurningTrap.class, ChillingTrap.class, ConfusionTrap.class,
		CorrosionTrap.class, CursingTrap.class, DisarmingTrap.class, DisintegrationTrap.class,
		DistortionTrap.class, ExplosiveTrap.class, FlashingTrap.class, FlockTrap.class, FrostTrap.class,
		GatewayTrap.class, GeyserTrap.class, GnollRockfallTrap.class, GrimTrap.class, GrippingTrap.class,
		GuardianTrap.class, OozeTrap.class, PitfallTrap.class, PoisonDartTrap.class, RockfallTrap.class,
		ShockingTrap.class, StormTrap.class, SummoningTrap.class, TeleportationTrap.class,
		TenguDartTrap.class, ToxicTrap.class, WarpingTrap.class, WeakeningTrap.class, WornDartTrap.class,
	};

	static Trap make(Class<?> c) throws Exception {
		return (Trap) c.getDeclaredConstructor().newInstance();
	}

	// ---------------- the sprites ----------------

	public static class RecSprite extends MobSprite {
		public RecSprite() {
			super();
			parent = new Group();
			visible = false;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
		}

		@Override
		public void showStatus(int color, String text, Object... args) {
		}

		@Override
		public void showAlert() {
		}

		@Override
		public void hideAlert() {
		}

		@Override
		public Emitter emitter() {
			return new Emitter();
		}

		@Override
		public Emitter centerEmitter() {
			return new Emitter();
		}

		@Override
		public Emitter bottomEmitter() {
			return new Emitter();
		}

		@Override
		public void place(int cell) {
		}

		@Override
		public void move(int from, int to) {
		}

		@Override
		public void turnTo(int from, int to) {
		}

		@Override
		public void idle() {
		}

		@Override
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public void die() {
		}

		@Override
		public void fall() {
		}

		@Override
		public void flash() {
		}

		@Override
		public void bloodBurstA(PointF from, int damage) {
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

	public static class RecItemSprite extends ItemSprite {
		@Override
		public void drop() {
		}

		@Override
		public void drop(int from) {
		}

		@Override
		public void kill() {
		}

		@Override
		public ItemSprite view(Heap heap) {
			return this;
		}

		@Override
		public ItemSprite view(Item item) {
			return this;
		}

		@Override
		public void place(int p) {
		}
	}

	// an ItemSprite's constructor loads the items texture, which nothing here needs
	static ItemSprite itemSprite() {
		try {
			Field fl = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			fl.setAccessible(true);
			return (ItemSprite) ((sun.misc.Unsafe) fl.get(null)).allocateInstance(RecItemSprite.class);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	// ---------------- the test level ----------------

	public static class TestLevel extends SewerLevel {
		void setRooms(Room r) {
			rooms = new ArrayList<>();
			rooms.add(r);
		}

		// mobs a summoning trap makes are shown by the teleport's fade-in, which needs a sprite
		@Override
		public Mob createMob() {
			Mob m = super.createMob();
			if (m != null) m.sprite = new RecSprite();
			return m;
		}
	}

	static final int T = cell(6, 6);
	static Hero hero;
	static final ArrayList<Char> TRACKED = new ArrayList<>();

	static TestLevel makeLevel() {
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
		l.map[T] = Terrain.TRAP;
		l.buildFlagMaps();
		l.cleanWalls();
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		l.setRooms(room);
		Dungeon.level = l;
		return l;
	}

	static void addHero(TestLevel l, int pos) {
		Hero h = new Hero();
		h.heroClass = HeroClass.WARRIOR;
		h.HP = h.HT = 100;
		h.pos = pos;
		h.sprite = new RecSprite();
		h.fieldOfView = new boolean[l.length()];
		h.belongings.weapon = new WornShortsword();
		Dungeon.hero = h;
		hero = h;
		Actor.add(h);
		TRACKED.add(h);
	}

	static void addRat(TestLevel l, int pos) {
		Rat r = new Rat();
		r.HP = r.HT = 100;
		r.pos = pos;
		r.sprite = new RecSprite();
		r.fieldOfView = new boolean[l.length()];
		l.mobs.add(r);
		Actor.add(r);
		TRACKED.add(r);
	}

	static void addHeap(TestLevel l, int pos, Item... items) {
		for (Item i : items) l.drop(i, pos);
		l.heaps.get(pos).sprite = itemSprite();
	}

	static final String[] LAYOUTS = {"heroOn", "mobOn", "none", "far"};

	static final Field GAME_SCENE;
	static {
		try {
			GAME_SCENE = Game.class.getDeclaredField("scene");
			GAME_SCENE.setAccessible(true);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	// A layout named with "Seen" after it is that layout with the hero seeing every cell and a scene
	// up (ShatteredPixelDungeon.scene(), where the dart traps' MissileSprite goes), so the visual
	// branches run; the stub MissileSprite and MagicMissile land at once. Any other layout has no
	// scene, as before.
	static TestLevel layout(String name) throws Exception {
		boolean seen = name.endsWith("Seen");
		TestLevel l = layoutBase(seen ? name.substring(0, name.length() - "Seen".length()) : name);
		if (seen) java.util.Arrays.fill(l.heroFOV, true);
		GAME_SCENE.set(Game.instance, seen ? new com.watabou.noosa.Scene() : null);
		return l;
	}

	static TestLevel layoutBase(String name) {
		Actor.clear();
		TRACKED.clear();
		TestLevel l = makeLevel();
		switch (name) {
			case "heroOn":
				addHero(l, T);
				addRat(l, cell(7, 6));
				addRat(l, cell(6, 8));
				addHeap(l, cell(5, 6), new WornShortsword(), new Gold(15));
				addHeap(l, T, new ClothArmor());
				break;
			case "armored":
				addHero(l, T);
				hero.belongings.armor = new ClothArmor();
				addRat(l, cell(7, 6));
				break;
			case "enchanted":
				addHero(l, T);
				((Weapon) hero.belongings.weapon).enchant(new Blazing());
				hero.belongings.armor = new ClothArmor();
				hero.belongings.armor.inscribe(new Stone());
				addRat(l, cell(7, 6));
				break;
			case "oddOn":
				addHero(l, cell(9, 6));
				addRat(l, T);
				// HT/2 + HP/2 is 22.5, under its HP: the rat lives and shows what the hit rounded to
				((Char) TRACKED.get(1)).HT = 15;
				((Char) TRACKED.get(1)).HP = 30;
				break;
			case "mobOn":
				addHero(l, cell(9, 6));
				addRat(l, T);
				addRat(l, cell(6, 5));
				addHeap(l, cell(6, 7), new WornShortsword(), new ClothArmor());
				break;
			case "none":
				addHero(l, cell(6, 10));
				addRat(l, cell(8, 6));
				addHeap(l, T, new WornShortsword(), new Gold(15));
				break;
			default:
				addHero(l, cell(20, 20));
				addHeap(l, T, new ClothArmor());
				break;
		}
		return l;
	}

	// ---------------- what the level holds ----------------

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

	// the class's name after its package, with $ for a nested class
	static String name(Object o) {
		Class<?> c = o instanceof Class ? (Class<?>) o : o.getClass();
		String n = c.getName();
		return n.substring(n.lastIndexOf('.') + 1);
	}

	static String stateTag(Mob m) {
		if (m.state == m.SLEEPING) return "SLEEPING";
		if (m.state == m.HUNTING) return "HUNTING";
		if (m.state == m.INVESTIGATING) return "INVESTIGATING";
		if (m.state == m.WANDERING) return "WANDERING";
		if (m.state == m.FLEEING) return "FLEEING";
		if (m.state == m.PASSIVE) return "PASSIVE";
		return "?";
	}

	static String itemDesc(Item i) {
		String ench = "-";
		if (i instanceof Weapon && ((Weapon) i).enchantment != null) ench = name(((Weapon) i).enchantment);
		if (i instanceof Armor && ((Armor) i).glyph != null) ench = name(((Armor) i).glyph);
		return name(i) + ":" + i.quantity() + ":" + i.cursed + ":" + i.cursedKnown + ":" + i.level() + ":" + ench;
	}

	static JSONObject bundleOf(com.watabou.utils.Bundlable b) {
		Bundle bb = new Bundle();
		b.storeInBundle(bb);
		JSONObject data = new JSONObject(bb.toString());
		data.remove("id");
		return data;
	}

	static JSONObject snapshot(TestLevel l, int[] map0, List<String> log, int next) throws Exception {
		JSONObject o = new JSONObject();

		LinkedHashSet<Char> all = new LinkedHashSet<>(TRACKED);
		all.addAll(l.mobs);
		all.addAll(Actor.chars());
		ArrayList<Char> chars = new ArrayList<>(all);
		chars.sort(Comparator.comparingInt((Char c) -> c.pos).thenComparing(c -> name(c)));
		JSONArray ca = new JSONArray();
		for (Char c : chars) {
			JSONObject j = new JSONObject();
			j.put("cls", name(c));
			j.put("pos", c.pos);
			j.put("HP", c.HP);
			j.put("HT", c.HT);
			j.put("alive", c.isAlive());
			j.put("acting", Actor.chars().contains(c));
			if (c instanceof Mob) {
				Mob m = (Mob) c;
				j.put("onLevel", l.mobs.contains(m));
				j.put("state", stateTag(m));
				j.put("target", (Integer) field(m, "target"));
				j.put("alignment", m.alignment.name());
			}
			JSONArray ba = new JSONArray();
			for (Buff b : c.buffs()) {
				JSONObject bj = new JSONObject();
				bj.put("cls", name(b));
				bj.put("cd", f(b.cooldown()));
				bj.put("b", bundleOf(b));
				ba.put(bj);
			}
			j.put("buffs", ba);
			ca.put(j);
		}
		o.put("chars", ca);

		ArrayList<Blob> blobs = new ArrayList<>(l.blobs.values());
		blobs.sort(Comparator.comparing(b -> name(b)));
		JSONArray bla = new JSONArray();
		for (Blob b : blobs) {
			JSONObject j = new JSONObject();
			j.put("cls", name(b));
			j.put("vol", b.volume);
			StringBuilder cells = new StringBuilder();
			for (int i = 0; i < b.cur.length; i++) {
				if (b.cur[i] != 0) cells.append(cells.length() > 0 ? "," : "").append(i).append(':').append(b.cur[i]);
			}
			j.put("cells", cells.toString());
			if (b instanceof com.shatteredpixel.shatteredpixeldungeon.actors.blobs.CorrosiveGas) {
				j.put("strength", (Integer) field(b, "strength"));
			}
			bla.put(j);
		}
		o.put("blobs", bla);

		ArrayList<Heap> heaps = new ArrayList<>(l.heaps.valueList());
		heaps.sort(Comparator.comparingInt(h -> h.pos));
		JSONArray ha = new JSONArray();
		for (Heap h : heaps) {
			JSONObject j = new JSONObject();
			j.put("pos", h.pos);
			j.put("type", h.type.name());
			j.put("seen", h.seen);
			StringBuilder items = new StringBuilder();
			for (Item i : h.items) items.append(items.length() > 0 ? "," : "").append(itemDesc(i));
			j.put("items", items.toString());
			ha.put(j);
		}
		o.put("heaps", ha);

		StringBuilder map = new StringBuilder();
		for (int i = 0; i < l.length(); i++) {
			if (l.map[i] != map0[i]) map.append(map.length() > 0 ? "," : "").append(i).append(':').append(l.map[i]);
		}
		o.put("map", map.toString());

		ArrayList<Trap> traps = new ArrayList<>(l.traps.valueList());
		traps.sort(Comparator.comparingInt(t -> t.pos));
		JSONArray ta = new JSONArray();
		for (Trap t : traps) {
			JSONObject j = new JSONObject();
			j.put("cls", name(t));
			j.put("b", bundleOf(t));
			ta.put(j);
		}
		o.put("traps", ta);

		JSONArray la = new JSONArray();
		for (String s : log) la.put(hex(s));
		o.put("log", la);

		o.put("weapon", hero.belongings.weapon == null ? "null" : itemDesc(hero.belongings.weapon));
		o.put("armor", hero.belongings.armor == null ? "null" : itemDesc(hero.belongings.armor));
		int visited = 0, mapped = 0;
		for (int i = 0; i < l.length(); i++) {
			if (l.visited[i]) visited++;
			if (l.mapped[i]) mapped++;
		}
		o.put("visited", visited);
		o.put("mapped", mapped);
		o.put("chasm", Dungeon.droppedItems.get(Dungeon.depth + 1) == null ? 0 : Dungeon.droppedItems.get(Dungeon.depth + 1).size());
		int pending = 0;
		for (Actor a : Actor.all()) {
			if (!(a instanceof Char) && !(a instanceof Blob) && !(a instanceof Buff)) pending++;
		}
		o.put("pending", pending);
		o.put("next", next);
		return o;
	}

	static final Method ACT;
	static {
		try {
			ACT = Actor.class.getDeclaredMethod("act");
			ACT.setAccessible(true);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static final ArrayList<String> LOG = new ArrayList<>();

	// java.util.Collections' private static Random r (run-traps.sh opens java.util for it)
	static final Field COLLECTIONS_R;
	static {
		try {
			COLLECTIONS_R = Collections.class.getDeclaredField("r");
			COLLECTIONS_R.setAccessible(true);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static void act(Class<?> c, String layoutName, int depth, long seed) throws Exception {
		Dungeon.depth = depth;
		Dungeon.branch = 0;
		Dungeon.droppedItems = new SparseArray<>();
		// kills and hazard kills count towards badges: each case starts from none
		com.shatteredpixel.shatteredpixeldungeon.Statistics.reset();
		TestLevel l = layout(layoutName);
		Trap trap = make(c);
		l.setTrap(trap, T);
		int[] map0 = l.map.clone();
		LOG.clear();
		// java.util.Collections.shuffle(list) draws from Collections' own static generator, which the
		// JDK seeds from the clock: each case fixes it to new java.util.Random(31 * seed). (The first
		// nextInt(2) of a fresh java.util.Random is 1 for 101, 202 and 303 alike; 31 * 202 gives 0, so
		// both orders of a two-item shuffle are run.)
		COLLECTIONS_R.set(null, new java.util.Random(31 * seed));
		Random.pushGenerator(seed);
		int next;
		try {
			trap.trigger();
			// the actor a dart or grim trap queues to show its effect
			for (Actor a : new ArrayList<>(Actor.all())) {
				if (!(a instanceof Char) && !(a instanceof Blob) && !(a instanceof Buff)) ACT.invoke(a);
			}
			PitfallTrap.DelayedPit pit = hero.buff(PitfallTrap.DelayedPit.class);
			if (pit != null) pit.act();
			next = Random.Int(1000);
		} finally {
			Random.popGenerator();
		}
		emit("act " + c.getSimpleName() + " " + layoutName + " " + depth + " " + seed + " "
				+ snapshot(l, map0, LOG, next));
	}

	// which layouts and depths each trap runs on (see the spec's header for what is left out)
	static String[] layoutsOf(Class<?> c) {
		if (c == GeyserTrap.class) return new String[]{"far"};
		if (c == PitfallTrap.class) return new String[]{"mobOn", "none", "far"};
		// the hero with two items to curse: both plain (priorityCurse), both enchanted (canCurse)
		if (c == CursingTrap.class) return new String[]{"heroOn", "mobOn", "none", "far", "armored", "enchanted"};
		// a Rat with an odd HT on the trap (a hero takes at most 90% of HT, which hides the rounding)
		if (c == GrimTrap.class) return new String[]{"heroOn", "mobOn", "none", "far", "oddOn", "heroOnSeen", "mobOnSeen", "oddOnSeen"};
		// the dart flying where the hero sees
		if (c == WornDartTrap.class || c == PoisonDartTrap.class || c == TenguDartTrap.class) {
			return new String[]{"heroOn", "mobOn", "none", "far", "heroOnSeen", "mobOnSeen"};
		}
		return LAYOUTS;
	}

	static int[] depthsOf(Class<?> c) {
		if (c == SummoningTrap.class) return new int[]{2, 3, 4};
		// 2*4/3 = 2.67 rounds up
		if (c == PoisonDartTrap.class || c == TenguDartTrap.class) return new int[]{3, 4, 9};
		return new int[]{3, 9};
	}

	static final Class<?>[] NOT_RUN = {DistortionTrap.class, ExplosiveTrap.class};

	static void acts() throws Exception {
		long[] seeds = {101, 202, 303};
		for (Class<?> c : TRAPS) {
			boolean skip = false;
			for (Class<?> n : NOT_RUN) skip |= n == c;
			if (skip) continue;
			for (String lay : layoutsOf(c)) {
				for (int depth : depthsOf(c)) {
					for (long seed : seeds) {
						try {
							act(c, lay, depth, seed);
						} catch (Throwable t) {
							Throwable cause = t instanceof java.lang.reflect.InvocationTargetException ? t.getCause() : t;
							java.io.StringWriter sw = new java.io.StringWriter();
							cause.printStackTrace(new java.io.PrintWriter(sw));
							System.err.println("FAILED " + c.getSimpleName() + " " + lay + " " + depth + " " + seed + "\n" + sw);
						}
					}
				}
			}
		}
		Actor.clear();
	}

	// ---------------- fields, texts and bundles ----------------

	static void infos() throws Exception {
		for (Class<?> c : TRAPS) {
			Trap t = make(c);
			String fields = "color=" + t.color + " shape=" + t.shape + " canBeHidden=" + t.canBeHidden
					+ " canBeSearched=" + t.canBeSearched + " avoidsClosedSpaces=" + t.avoidsClosedSpaces
					+ " disarmedByActivation=" + t.disarmedByActivation + " active=" + t.active + " visible="
					+ t.visible + " reclaimed=" + t.reclaimed + " pos=" + t.pos;
			String nm = hex(t.name()), desc = hex(t.desc());
			t.active = false;
			String inactive = hex(t.desc());
			t.active = true;
			t.set(37);
			t.visible = true;
			emit("info " + c.getSimpleName() + " " + fields + " name=" + nm + " desc=" + desc + " inactive=" + inactive
					+ " bundle=" + bundleOf(t));
		}
	}

	static void guardians() throws Exception {
		for (int depth : new int[]{1, 3, 4, 9, 14}) {
			Dungeon.depth = depth;
			GuardianTrap.Guardian g = new GuardianTrap.Guardian();
			java.util.TreeSet<String> props = new java.util.TreeSet<>();
			for (Object p : (HashSet<?>) field(g, "properties")) props.add(p.toString());
			StringBuilder s = new StringBuilder("guardian " + depth + " HP=" + g.HP + " HT=" + g.HT + " def="
					+ g.defenseSkill + " EXP=" + g.EXP + " maxLvl=" + g.maxLvl + " levelGenStatue="
					+ field(g, "levelGenStatue") + " state=" + stateTag(g) + " alignment=" + g.alignment.name()
					+ " props=" + String.join(",", props));
			// beckon from each state
			g.sprite = new RecSprite();
			Object[] states = {g.SLEEPING, g.WANDERING, g.HUNTING, g.FLEEING, g.PASSIVE};
			for (Object st : states) {
				g.state = (Mob.AiState) st;
				g.beckon(50 + depth);
				s.append(" beckon=").append(stateTag(g)).append(':').append(field(g, "target"));
			}
			emit(s.toString());
		}
		Dungeon.depth = 3;
	}

	static void pits() throws Exception {
		PitfallTrap.DelayedPit p = new PitfallTrap.DelayedPit();
		emit("pit " + bundleOf(p));
		ArrayList<Integer> positions = new ArrayList<>();
		positions.add(30);
		positions.add(31);
		positions.add(55);
		p.setPositions(positions);
		p.depth = 4;
		p.branch = 0;
		p.ignoreAllies = true;
		emit("pit " + bundleOf(p));
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("traps-oracle-profile");
		// GLog also prints each line to standard output: only the records go there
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
			// Level.drop asks whether a GameScene is up (Game.instance): a game with no scene says no;
			// Hero.interrupt (a teleported hero) resets the held keys of GameScene.cellSelector
			Field uf = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			uf.setAccessible(true);
			sun.misc.Unsafe unsafe = (sun.misc.Unsafe) uf.get(null);
			Game.instance = (Game) unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
			Field sel = com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			sel.set(null, unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector.class));

			Dungeon.challenges = 0;
			Dungeon.depth = 3;
			// a mob's death validates badges against the global set
			com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					LOG.add(text);
					return false;
				}
			});

			infos();
			guardians();
			pits();
			acts();

			OutputStream o = real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}
}
