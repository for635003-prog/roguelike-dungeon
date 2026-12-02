import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hunger;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LostInventory;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Weakness;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Honeypot;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.Recipe;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.*;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.*;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.*;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.*;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.GooBlob;
import com.shatteredpixel.shatteredpixeldungeon.items.remains.*;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ExoticCrystals;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.SpiritBow;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.CleansingDart;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.shatteredpixel.shatteredpixeldungeon.utils.Holiday;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;

// Prints what the original's exotic potions, brews, elixirs, remains and SpiritBow give, for
// tests/spec/potions_rest.spec.luau, which makes the same calls on the port. The original is the
// build of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-potions-rest.sh > tests/fixtures/potions_rest.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// The world is RingsFoodBombsOracle's (tests/lib/rfb_world.luau on the port): a 16x16 SewerLevel of
// empty floor walled round, a new Hero (a Rogue, no talents) whose sprite RecSprite records status
// texts and hands out new Emitters, TChars (plain Chars with 50 HP), and its CellEmitter double
// (tools/oracle/rfb) that hands out a new Emitter.
//
// UnstableBrew.potionChances is a HashMap keyed by Class, which Java walks in identity-hash order
// (docs/PORTING.md section 8). The oracle replaces it by reflection with a LinkedHashMap of the
// same entries in put order, the order the port walks it in, so the class each draw names is
// compared too. Where the original throws for want of a scene (a Flare's texture, a sprite's
// animation), the case prints EXN with the exception and the state after it: the spec does not
// compare EXN lines, and the state shows where the logic stopped.
//
// The last sections (aqua, unstable, breath, arrows, divine) reach what the first leave out: the
// effects that end in a missile's callback or in a window are run through the doubles described
// above more() below.
public class PotionsRestOracle {

	static final StringBuilder out = new StringBuilder();
	static final List<String> LOG = new ArrayList<>();

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) out.append(' ');
			out.append(parts[i]);
		}
		out.append('\n');
	}

	static String name(Class<?> c) {
		return c == null ? "-" : c.getName().replace("com.shatteredpixel.shatteredpixeldungeon.", "");
	}

	static String oname(Object o) {
		return o == null ? "-" : name(o.getClass());
	}

	static String esc(String s) {
		if (s == null) return "null";
		return s.replace("\\", "\\\\").replace("\n", "\\n");
	}

	static int fb(float f) {
		return Float.floatToIntBits(f);
	}

	static Field findField(Class<?> c, String n) throws Exception {
		while (c != null) {
			try {
				Field f = c.getDeclaredField(n);
				f.setAccessible(true);
				return f;
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(n);
	}

	static Object field(Object o, String n) throws Exception {
		return findField(o.getClass(), n).get(o);
	}

	static void setField(Object o, String n, Object v) throws Exception {
		findField(o.getClass(), n).set(o, v);
	}

	static void setStatic(Class<?> c, String n, Object v) throws Exception {
		Field f = c.getDeclaredField(n);
		f.setAccessible(true);
		f.set(null, v);
	}

	static Object getStatic(Class<?> c, String n) throws Exception {
		Field f = c.getDeclaredField(n);
		f.setAccessible(true);
		return f.get(null);
	}

	static Object call(Object o, String n, Class<?>[] types, Object... args) throws Exception {
		Class<?> c = o instanceof Class ? (Class<?>) o : o.getClass();
		Object self = o instanceof Class ? null : o;
		while (c != null) {
			try {
				Method m = c.getDeclaredMethod(n, types);
				m.setAccessible(true);
				return m.invoke(self, args);
			} catch (NoSuchMethodException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchMethodException(n);
	}

	static final Class<?>[] NONE = new Class<?>[0];
	static final Class<?>[] HERO = new Class<?>[] { Hero.class };

	// the log since the last call, one EL line each. Badges' announcements are left out: which
	// badge a case unlocks depends on the cases run before it (badges.spec checks them).
	static void log(String tag) {
		boolean badge = false;
		for (String l : LOG) {
			if (l.startsWith("glog @@ Badge unlocked")) {
				badge = true;
				continue;
			}
			if (badge && l.equals("glog \n")) {
				badge = false;
				continue;
			}
			badge = false;
			line("EL", tag, esc(l));
		}
		LOG.clear();
	}

	// the exception a case ran into, with the original's frame that threw it
	static void ex(String tag, Throwable t) {
		if (t instanceof java.lang.reflect.InvocationTargetException) t = t.getCause();
		StackTraceElement[] st = t.getStackTrace();
		line("EXN", tag, t.getClass().getSimpleName(), st.length > 0 ? st[0].toString() : "-");
	}

	static String bundle(Object o) {
		Bundle b = new Bundle();
		if (o instanceof Item) b.put("item", (Item) o);
		else b.put("b", (com.watabou.utils.Bundlable) o);
		return b.toString();
	}

	static Bundle reread(Bundle b) throws Exception {
		return Bundle.read(new java.io.ByteArrayInputStream(b.toString().getBytes(StandardCharsets.UTF_8)));
	}

	static String joined(List<?> l) {
		StringBuilder s = new StringBuilder();
		for (Object o : l) {
			if (s.length() > 0) s.append(',');
			s.append(o);
		}
		return s.toString();
	}

	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			parent = new Group();
			visible = false;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add("status " + text);
		}

		@Override
		public void showStatus(int color, String text, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add("status " + text);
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
		public void operate(int cell) {
			LOG.add("operate " + cell);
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
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public void die() {
			LOG.add("die");
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

	public static class TChar extends Char {
		public TChar(Alignment a) {
			alignment = a;
			HP = HT = 50;
		}

		@Override
		public String name() {
			return "T";
		}

		@Override
		public int attackSkill(Char target) {
			return 10;
		}

		@Override
		public int defenseSkill(Char enemy) {
			return 10;
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("pr-profile");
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
			Messages.setup(Languages.ENGLISH);
			// a game with no scene, and a cell selector with no keys held (as RingsFoodBombsOracle)
			Field uf = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			uf.setAccessible(true);
			sun.misc.Unsafe unsafe = (sun.misc.Unsafe) uf.get(null);
			Game.instance = (Game) unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
			Field sel = com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			sel.set(null, unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector.class));
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					LOG.add("glog " + text);
					return false;
				}
			});
			// UnstableBrew's chances in put order (see the header)
			@SuppressWarnings("unchecked")
			java.util.Map<Class<?>, Float> chances = (java.util.Map<Class<?>, Float>) getStatic(UnstableBrew.class, "potionChances");
			LinkedHashMap<Class<?>, Float> ordered = new LinkedHashMap<>();
			for (Class<?> c : UNSTABLE_ORDER) ordered.put(c, chances.get(c));
			setStatic(UnstableBrew.class, "potionChances", ordered);
			java.io.PrintStream console = System.out;
			System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
			run();
			System.setOut(console);
			OutputStream o = System.out;
			o.write(out.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	// UnstableBrew.java's puts, in their order
	static final Class<?>[] UNSTABLE_ORDER = { PotionOfHealing.class, PotionOfMindVision.class, PotionOfFrost.class,
			PotionOfLiquidFlame.class, PotionOfToxicGas.class, PotionOfHaste.class, PotionOfInvisibility.class,
			PotionOfLevitation.class, PotionOfParalyticGas.class, PotionOfPurity.class, PotionOfExperience.class };

	static final int W = 16, H = 16;
	static final int HERO_POS = 13 + 13 * W, BLAST = 7 + 7 * W;
	static final int[] CHARS = { 7 + 8 * W, 9 + 7 * W, 7 + 11 * W, 5 + 4 * W };

	static Hero hero;
	static SewerLevel level;
	static int[] initialMap;

	static void world() throws Exception {
		Actor.clear();
		Actor.resetNextID();
		Dungeon.depth = 1;
		Dungeon.branch = 0;
		Dungeon.challenges = 0;
		Dungeon.seed = 0;
		Dungeon.energy = 0;
		Dungeon.gold = 0;
		Dungeon.quickslot.reset();
		Statistics.reset();
		Notes.reset();
		Document.unload();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		setStatic(Holiday.class, "cached", Holiday.NONE);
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
			boolean wall = x == 0 || y == 0 || x == W - 1 || y == H - 1;
			lv.map[i] = wall ? Terrain.WALL : Terrain.EMPTY;
		}
		lv.map[5 + 5 * W] = Terrain.WALL;
		lv.map[6 + 5 * W] = Terrain.WALL;
		lv.map[8 + 8 * W] = Terrain.GRASS;
		lv.map[6 + 7 * W] = Terrain.HIGH_GRASS;
		lv.map[8 + 6 * W] = Terrain.EMBERS;
		lv.buildFlagMaps();
		lv.cleanWalls();
		level = lv;
		Dungeon.level = lv;
		hero = new Hero();
		hero.pos = HERO_POS;
		hero.sprite = new RecSprite();
		Dungeon.hero = hero;
		Actor.add(hero);
		setStatic(Item.class, "curUser", null);
		setStatic(Item.class, "curItem", null);
		initialMap = level.map.clone();
		LOG.clear();
	}

	// Dungeon.init's label draws: Scroll, Potion, Ring under seed + 1
	static void gems(long seed) {
		Random.pushGenerator(seed + 1);
		Scroll.initLabels();
		Potion.initColors();
		com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring.initGems();
		Random.popGenerator();
	}

	static void seeAll() {
		for (int i = 0; i < level.length(); i++) level.heroFOV[i] = true;
	}

	static TChar tchar(Char.Alignment a, int pos) {
		TChar c = new TChar(a);
		c.pos = pos;
		c.sprite = new RecSprite();
		Actor.add(c);
		return c;
	}

	static void hold(Item i) {
		hero.belongings.backpack.items.add(i);
	}

	static String buffs(Char ch) {
		StringBuilder sb = new StringBuilder();
		for (Buff b : ch.buffs()) {
			if (sb.length() > 0) sb.append(',');
			sb.append(name(b.getClass()).replaceAll("^.*\\.", "")).append(':').append(fb(b.cooldown()));
		}
		return sb.length() == 0 ? "-" : sb.toString();
	}

	// the hero: HP, HT, STR, level, shield, time, buffs, pack size; then each buff's save
	static void heroState(String tag) throws Exception {
		line("HS", tag, hero.HP, hero.HT, hero.STR, hero.lvl, hero.shielding(), fb(hero.cooldown()), buffs(hero),
				hero.belongings.backpack.items.size());
		for (Buff b : hero.buffs()) {
			line("HB", tag, name(b.getClass()).replaceAll("^.*\\.", ""), bundle(b));
		}
	}

	// the world: every char, the mobs, the changed terrain, the heaps, the blobs, the next draw
	static void state(String tag) throws Exception {
		List<Char> chars = new ArrayList<>(Actor.chars());
		chars.sort((a, b) -> a.pos - b.pos);
		for (Char ch : chars) line("XC", tag, ch.pos, ch.HP, ch.isAlive(), ch.alignment, buffs(ch));
		List<Integer> mobs = new ArrayList<>();
		for (Mob m : level.mobs) mobs.add(m.pos);
		java.util.Collections.sort(mobs);
		line("XM", tag, mobs.toString().replace(" ", ""));
		StringBuilder map = new StringBuilder();
		for (int i = 0; i < level.length(); i++) {
			if (level.map[i] != initialMap[i]) map.append(i).append(':').append(level.map[i]).append(',');
		}
		line("XT", tag, map.length() == 0 ? "-" : map.toString());
		List<Integer> heaps = new ArrayList<>();
		for (Heap heap : level.heaps.valueList()) heaps.add(heap.pos);
		java.util.Collections.sort(heaps);
		for (int pos : heaps) {
			StringBuilder sb = new StringBuilder();
			for (Item it : level.heaps.get(pos).items) sb.append(oname(it)).append('x').append(it.quantity()).append(',');
			line("XH", tag, pos, sb);
		}
		List<String> blobs = new ArrayList<>();
		for (Blob blob : level.blobs.values()) {
			StringBuilder sb = new StringBuilder(oname(blob)).append(' ').append(blob.volume).append(' ');
			for (int i = 0; i < blob.cur.length; i++) if (blob.cur[i] > 0) sb.append(i).append(':').append(blob.cur[i]).append(',');
			blobs.add(sb.toString());
		}
		java.util.Collections.sort(blobs);
		for (String s : blobs) line("XB", tag, s);
		line("XS", tag, Random.Int(1000));
		log(tag);
	}

	static void run() throws Exception {
		Dungeon.hero = null;
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		// each section starts with a SEC line, so the spec compares them one by one
		line("SEC", "maps");
		maps();
		line("SEC", "stats");
		stats();
		line("SEC", "drinks");
		drinks();
		line("SEC", "special");
		special();
		line("SEC", "shatters");
		shatters();
		line("SEC", "recipes");
		recipes();
		line("SEC", "remains");
		remains();
		line("SEC", "bow");
		bow();
		line("SEC", "generator");
		generator();
		more();
	}

	// ---------- ExoticPotion's maps, HTBoost's static boost ----------

	static void maps() throws Exception {
		for (java.util.Map.Entry<Class<? extends Potion>, Class<? extends ExoticPotion>> e : ExoticPotion.regToExo.entrySet()) {
			line("XX", name(e.getKey()), name(e.getValue()));
		}
		for (java.util.Map.Entry<Class<? extends ExoticPotion>, Class<? extends Potion>> e : ExoticPotion.exoToReg.entrySet()) {
			line("XR", name(e.getKey()), name(e.getValue()));
		}
		for (int ht : new int[] { 1, 20, 37, 100, 999 }) {
			line("MB", ht, ElixirOfMight.HTBoost.boost(ht));
		}
		Dungeon.hero = null;
		line("MD", "nohero", esc(new ElixirOfMight().desc()));
	}

	// ---------- every class: fields, value, text, save ----------

	static final Class<?>[] EXOTICS = { PotionOfCleansing.class, PotionOfCorrosiveGas.class,
			PotionOfDivineInspiration.class, PotionOfDragonsBreath.class, PotionOfEarthenArmor.class,
			PotionOfMagicalSight.class, PotionOfMastery.class, PotionOfShielding.class, PotionOfShroudingFog.class,
			PotionOfSnapFreeze.class, PotionOfStamina.class, PotionOfStormClouds.class };
	static final Class<?>[] BREWS = { AquaBrew.class, BlizzardBrew.class, CausticBrew.class, InfernalBrew.class,
			ShockingBrew.class, UnstableBrew.class };
	static final Class<?>[] ELIXIRS = { ElixirOfAquaticRejuvenation.class, ElixirOfArcaneArmor.class,
			ElixirOfDragonsBlood.class, ElixirOfFeatherFall.class, ElixirOfHoneyedHealing.class, ElixirOfIcyTouch.class,
			ElixirOfMight.class, ElixirOfToxicEssence.class };
	static final Class<?>[] REMAINS = { BowFragment.class, BrokenHilt.class, BrokenStaff.class, CloakScrap.class,
			SealShard.class, TornPage.class };

	static void stat(Item it, String st) throws Exception {
		String c = oname(it);
		String tf = "-", tc = "-";
		if (it instanceof Potion) {
			tf = Integer.toString(fb((Float) field(it, "talentFactor")));
			tc = Integer.toString(fb((Float) field(it, "talentChance")));
		}
		line("S", c, st, it.image(), it.icon, it.stackable, it.defaultAction(), it.unique, it.bones, it.isUpgradable(),
				it.isIdentified(), tf, tc, it.value(), it.energyVal(), it.quantity(), joined(it.actions(hero)));
		line("SN", c, st, esc(it.name()));
		line("SD", c, st, esc(it.desc()));
		line("SI", c, st, esc(it.info()));
		line("SB", c, st, bundle(it));
	}

	static void stats() throws Exception {
		world();
		gems(6);
		List<Class<?>> all = new ArrayList<>();
		for (Class<?> c : EXOTICS) all.add(c);
		for (Class<?> c : BREWS) all.add(c);
		for (Class<?> c : ELIXIRS) all.add(c);
		for (Class<?> c : REMAINS) all.add(c);
		for (Class<?> c : all) {
			Item it = (Item) c.getDeclaredConstructor().newInstance();
			it.quantity(3);
			if (it instanceof Potion && !((Potion) it).isKnown()) {
				stat(it, "u");
				it.identify();
			}
			stat(it, "k");
			it.quantity(1);
			line("SV", oname(it), it.value(), it.energyVal());
			Bundle b = new Bundle();
			b.put("item", it);
			Item back = (Item) reread(b).get("item");
			line("SR", oname(it), oname(back), back.quantity(), back.isIdentified(), bundle(back));
		}
		// an anonymous exotic is known, and a fresh label run leaves the exotics unknown again
		gems(6);
		PotionOfStamina anon = new PotionOfStamina();
		anon.anonymize();
		stat(anon, "a");
		// the hero's HT in ElixirOfMight's desc
		hero.HT = 120;
		line("MD", "ht120", esc(new ElixirOfMight().desc()));
		log("stats");
	}

	// ---------- drinking ----------

	static void drink(String tag, Potion p, long seed) throws Exception {
		hold(p);
		p.setCurrent(hero);
		Random.pushGenerator(seed);
		try {
			p.apply(hero);
		} catch (Throwable t) {
			ex(tag, t);
		}
		heroState(tag);
		line("HR", tag, p.isKnown(), Random.Int(1000));
		Random.popGenerator();
		log(tag);
	}

	static void drinkWorld(int ht, int hp) throws Exception {
		world();
		gems(6);
		hero.HT = ht;
		hero.HP = hp;
	}

	static void drinks() throws Exception {
		drinkWorld(30, 10);
		Buff.affect(hero, Poison.class).set(5);
		Buff.prolong(hero, Weakness.class, 10);
		Hunger hunger = Buff.affect(hero, Hunger.class);
		setField(hunger, "level", 450f);
		Buff.prolong(hero, Bless.class, 10);
		Buff.affect(hero, LostInventory.class);
		drink("clean", new PotionOfCleansing(), 1);

		for (int ht : new int[] { 20, 37, 100 }) {
			drinkWorld(ht, 1);
			drink("shield" + ht, new PotionOfShielding(), 2);
		}
		drinkWorld(30, 10);
		Dungeon.challenges = Challenges.NO_HEALING;
		drink("shieldph", new PotionOfShielding(), 3);
		Dungeon.challenges = 0;

		drinkWorld(30, 10);
		drink("sight", new PotionOfMagicalSight(), 4);
		drinkWorld(30, 10);
		drink("stamina", new PotionOfStamina(), 5);
		for (int lvl : new int[] { 1, 10, 30 }) {
			drinkWorld(30, 10);
			hero.lvl = lvl;
			drink("earth" + lvl, new PotionOfEarthenArmor(), 6);
		}

		for (int lvl : new int[] { 1, 10 }) {
			drinkWorld(30, 10);
			hero.lvl = lvl;
			drink("might" + lvl, new ElixirOfMight(), 7);
			ElixirOfMight.HTBoost boost = hero.buff(ElixirOfMight.HTBoost.class);
			line("MH", lvl, boost.boost(), esc(boost.desc()), boost.iconTextDisplay(), fb(boost.iconFadePercent()));
			boost.onLevelUp();
			line("MH", lvl, boost.boost(), field(boost, "left"), fb(boost.iconFadePercent()));
		}

		drinkWorld(30, 1);
		hunger = Buff.affect(hero, Hunger.class);
		setField(hunger, "level", 300f);
		Buff.affect(hero, Poison.class).set(5);
		drink("honey", new ElixirOfHoneyedHealing(), 8);

		drinkWorld(30, 5);
		drink("aqua", new ElixirOfAquaticRejuvenation(), 9);
		ElixirOfAquaticRejuvenation.AquaHealing aqua = hero.buff(ElixirOfAquaticRejuvenation.AquaHealing.class);
		line("AQ", "dry", call(aqua, "act", NONE), hero.HP, field(aqua, "left"), fb(aqua.iconFadePercent()));
		level.water[HERO_POS] = true;
		Random.pushGenerator(10);
		for (int t = 0; t < 30 && aqua.target != null; t++) {
			line("AQ", t, call(aqua, "act", NONE), hero.HP, field(aqua, "left"), fb(aqua.cooldown()), esc(aqua.desc()));
			if (t == 8) hero.HP = 1;
		}
		line("AQ", "end", aqua.target == null, hero.buff(ElixirOfAquaticRejuvenation.AquaHealing.class) == null,
				Random.Int(1000));
		Random.popGenerator();
		log("aquaact");
		drinkWorld(30, 5);
		Dungeon.challenges = Challenges.NO_HEALING;
		drink("aquaph", new ElixirOfAquaticRejuvenation(), 11);
		Dungeon.challenges = 0;

		drinkWorld(30, 10);
		drink("dragon", new ElixirOfDragonsBlood(), 12);
		drinkWorld(30, 10);
		drink("icy", new ElixirOfIcyTouch(), 13);
		drinkWorld(30, 10);
		drink("toxic", new ElixirOfToxicEssence(), 14);
		for (int lvl : new int[] { 1, 9 }) {
			drinkWorld(30, 10);
			hero.lvl = lvl;
			drink("arcane" + lvl, new ElixirOfArcaneArmor(), 15);
		}
		drinkWorld(30, 10);
		drink("feather", new ElixirOfFeatherFall(), 16);
		drink("feather2", new ElixirOfFeatherFall(), 16);
		ElixirOfFeatherFall.FeatherBuff fb = hero.buff(ElixirOfFeatherFall.FeatherBuff.class);
		for (int i = 0; i < 12 && fb.target != null; i++) {
			fb.processFall();
			line("FF", i, fb(fb.cooldown()), fb.target != null, fb(fb.iconFadePercent()));
		}

		for (int seed = 0; seed < 10; seed++) {
			drinkWorld(30, 10);
			drink("unstable" + seed, new UnstableBrew(), 100 + seed);
		}
		for (int seed = 0; seed < 4; seed++) {
			drinkWorld(30, 10);
			Dungeon.challenges = Challenges.NO_HEALING;
			drink("unstableph" + seed, new UnstableBrew(), 200 + seed);
			Dungeon.challenges = 0;
		}
	}

	// ---------- PotionOfMastery's selector, DivineInspiration's tracker, CleansingDart on an ally ----------

	static void special() throws Exception {
		drinkWorld(30, 10);
		PotionOfMastery m = new PotionOfMastery();
		hold(m);
		m.setCurrent(hero);
		com.shatteredpixel.shatteredpixeldungeon.windows.WndBag.ItemSelector sel =
				(com.shatteredpixel.shatteredpixeldungeon.windows.WndBag.ItemSelector) field(m, "itemSelector");
		WornShortsword sword = new WornShortsword();
		WornShortsword mastered = new WornShortsword();
		mastered.masteryPotionBonus = true;
		ClothArmor armor = new ClothArmor();
		line("PM", "sel", esc(sel.textPrompt()), sel.itemSelectable(sword), sel.itemSelectable(mastered),
				sel.itemSelectable(new SpiritBow()), sel.itemSelectable(armor), sel.itemSelectable(new Food()));
		hold(sword);
		hold(armor);
		Random.pushGenerator(20);
		try {
			call(m, "drink", HERO, hero);
		} catch (Throwable t) {
			ex("mastery", t);
		}
		line("PM", "drunk", m.isKnown(), getStatic(PotionOfMastery.class, "identifiedByUse"),
				hero.belongings.backpack.items.contains(m));
		sel.onSelect(sword);
		line("PM", "sword", sword.masteryPotionBonus, sword.STRReq(), getStatic(PotionOfMastery.class, "identifiedByUse"),
				hero.belongings.backpack.items.size(), Random.Int(1000));
		Random.popGenerator();
		log("mastery");
		PotionOfMastery m2 = new PotionOfMastery();
		hold(m2);
		m2.setCurrent(hero);
		sel = (com.shatteredpixel.shatteredpixeldungeon.windows.WndBag.ItemSelector) field(m2, "itemSelector");
		Random.pushGenerator(21);
		try {
			call(m2, "drink", HERO, hero);
		} catch (Throwable t) {
			ex("mastery2", t);
		}
		sel.onSelect(null);
		line("PM", "none", hero.belongings.backpack.items.contains(m2));
		sel.onSelect(armor);
		line("PM", "armor", armor.masteryPotionBonus, armor.STRReq(), hero.belongings.backpack.items.contains(m2),
				hero.belongings.backpack.items.size(), Random.Int(1000));
		Random.popGenerator();
		log("mastery2");

		drinkWorld(30, 10);
		PotionOfDivineInspiration.DivineInspirationTracker tr =
				Buff.affect(hero, PotionOfDivineInspiration.DivineInspirationTracker.class);
		line("DI", "fresh", tr.isBoosted(1), tr.isBoosted(4), bundle(tr));
		for (int i = 1; i <= 4; i++) tr.setBoosted(i);
		line("DI", "all", tr.isBoosted(1), tr.isBoosted(4), bundle(tr));
		Bundle b = new Bundle();
		b.put("b", tr);
		PotionOfDivineInspiration.DivineInspirationTracker back = new PotionOfDivineInspiration.DivineInspirationTracker();
		back.restoreFromBundle(reread(b).getBundle("b"));
		line("DI", "back", back.isBoosted(0), back.isBoosted(2), back.isBoosted(3));
		PotionOfDivineInspiration di = new PotionOfDivineInspiration();
		hold(di);
		di.setCurrent(hero);
		try {
			call(di, "drink", HERO, hero);
		} catch (Throwable t) {
			ex("divine", t);
		}
		line("DI", "drunk", di.isKnown(), hero.belongings.backpack.items.contains(di), fb(hero.cooldown()));
		log("divine");

		world();
		gems(6);
		TChar ally = tchar(Char.Alignment.ALLY, HERO_POS - 1);
		Buff.affect(ally, Poison.class).set(5);
		Buff.prolong(ally, Weakness.class, 10);
		Buff.prolong(ally, Bless.class, 10);
		CleansingDart dart = new CleansingDart();
		Random.pushGenerator(22);
		int dmg = dart.proc(hero, ally, 5);
		line("CD", dmg, buffs(ally), Random.Int(1000));
		Random.popGenerator();
		log("dart");

		// ScrollOfTransmutation on potions: each regular one to its exotic and back, and a brew
		world();
		gems(6);
		List<Item> tms = new ArrayList<>();
		for (Class<?> c : Generator.Category.POTION.classes) tms.add((Item) c.getDeclaredConstructor().newInstance());
		for (Class<?> c : EXOTICS) tms.add((Item) c.getDeclaredConstructor().newInstance());
		tms.add(new AquaBrew());
		tms.add(new ElixirOfMight());
		for (Item i : tms) {
			String res;
			try {
				Item r = com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfTransmutation.changeItem(i);
				res = oname(r) + (r == null ? "" : ":" + r.quantity());
			} catch (Throwable t) {
				res = "EX";
			}
			line("TM", oname(i), res);
		}
		log("transmute");
	}

	// ---------- throwing ----------

	static void shatterWorld(int depth, boolean see) throws Exception {
		world();
		gems(6);
		Dungeon.depth = depth;
		hero.HP = hero.HT = 100;
		tchar(Char.Alignment.ENEMY, CHARS[0]);
		tchar(Char.Alignment.ENEMY, CHARS[1]);
		tchar(Char.Alignment.ENEMY, CHARS[2]);
		tchar(Char.Alignment.ENEMY, CHARS[3]);
		tchar(Char.Alignment.ALLY, 8 + 9 * W).HP = 20;
		// no custom tiles (setCellToWater walks them)
		level.customTiles = new ArrayList<>();
		level.customWalls = new ArrayList<>();
		if (see) seeAll();
		LOG.clear();
	}

	static void shatter(String tag, Potion p, int cell, long seed) throws Exception {
		Random.pushGenerator(seed);
		try {
			p.shatter(cell);
		} catch (Throwable t) {
			ex(tag, t);
		}
		line("SK", tag, p.isKnown());
		state(tag);
		Random.popGenerator();
	}

	static void shatters() throws Exception {
		Class<?>[] thrown = { PotionOfCorrosiveGas.class, PotionOfSnapFreeze.class, PotionOfStormClouds.class,
				PotionOfShroudingFog.class, PotionOfCleansing.class, PotionOfDragonsBreath.class, PotionOfMastery.class,
				BlizzardBrew.class, InfernalBrew.class, ShockingBrew.class, CausticBrew.class, ElixirOfHoneyedHealing.class };
		int[] cells = { BLAST, CHARS[0], 6 + 6 * W };
		for (Class<?> c : thrown) {
			for (int k = 0; k < cells.length; k++) {
				int depth = k == 1 ? 7 : 1;
				shatterWorld(depth, k != 0);
				Char at = Actor.findChar(cells[k]);
				if (at != null) {
					Buff.affect(at, Poison.class).set(5);
					Buff.prolong(at, Weakness.class, 10);
				}
				Potion p = (Potion) c.getDeclaredConstructor().newInstance();
				p.setCurrent(hero);
				shatter(name(c) + "/" + k, p, cells[k], 30 + k);
			}
		}
		// AquaBrew's geyser pushes away from the thrower, or from the cell with no thrower
		for (int k = 0; k < 3; k++) {
			shatterWorld(1, true);
			AquaBrew a = new AquaBrew();
			if (k < 2) a.setCurrent(hero);
			shatter("aqua/" + k, a, k == 1 ? BLAST : CHARS[0], 40 + k);
		}
		// the honeyed elixir turns a hostile bee into an ally
		shatterWorld(1, true);
		com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee bee = new com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee();
		bee.pos = BLAST;
		bee.HP = 3;
		bee.sprite = new RecSprite();
		bee.spawn(5);
		Actor.add(bee);
		ElixirOfHoneyedHealing h = new ElixirOfHoneyedHealing();
		h.setCurrent(hero);
		shatter("bee", h, BLAST, 45);
		line("BE", bee.HP, bee.HT, bee.alignment, field(bee, "potPos"), field(bee, "potHolder"));
		for (int seed = 0; seed < 8; seed++) {
			shatterWorld(1, true);
			UnstableBrew u = new UnstableBrew();
			u.setCurrent(hero);
			shatter("unstable/" + seed, u, BLAST, 50 + seed);
			line("SC", seed, oname(getStatic(Item.class, "curItem")));
		}
	}

	// ---------- recipes ----------

	static String alchemyState(Item i) {
		if (i == null) return "-";
		return oname(i) + ":" + i.quantity() + ":" + i.name() + ":" + i.isIdentified();
	}

	static String recipeNames(ArrayList<Recipe> rs) {
		List<String> n = new ArrayList<>();
		for (Recipe r : rs) n.add(oname(r));
		return n.isEmpty() ? "-" : joined(n);
	}

	// the items are made before the world, under the labels recipes() drew once: identifying one
	// knows its class for the rest of the run
	static void alchemyFind(String tag, long seed, Item... items) throws Exception {
		world();
		ArrayList<Item> ing = new ArrayList<>();
		for (Item i : items) ing.add(i);
		ArrayList<Recipe> found = Recipe.findRecipes(ing);
		line("AF", tag, recipeNames(found));
		for (Recipe r : found) {
			ArrayList<Item> copy = new ArrayList<>(ing);
			Random.pushGenerator(seed);
			boolean test = r.testIngredients(copy);
			int cost = r.cost(copy);
			String sample = alchemyState(r.sampleOutput(copy));
			String brewed = alchemyState(r.brew(copy));
			StringBuilder after = new StringBuilder();
			for (Item i : copy) after.append(alchemyState(i)).append(',');
			line("AB", tag, oname(r), test, cost, sample, brewed, after, Random.Int(1000));
			Random.popGenerator();
			log("ab" + tag);
		}
	}

	// a new item of class c, identified
	static Item known(Class<?> c) throws Exception {
		Item i = (Item) c.getDeclaredConstructor().newInstance();
		i.identify();
		return i;
	}

	static void recipes() throws Exception {
		world();
		gems(6);
		long seed = 60;
		for (Class<?> c : Generator.Category.POTION.classes) {
			alchemyFind("reg-" + c.getSimpleName(), seed++, (Item) c.getDeclaredConstructor().newInstance());
		}
		for (Class<?> c : EXOTICS) {
			alchemyFind("exo-" + c.getSimpleName(), seed++, (Item) c.getDeclaredConstructor().newInstance());
		}
		// SimpleRecipe takes identified ingredients only
		for (Class<?> c : Generator.Category.POTION.classes) {
			alchemyFind("regk-" + c.getSimpleName(), seed++, known(c));
		}
		for (Class<?> c : EXOTICS) {
			alchemyFind("exok-" + c.getSimpleName(), seed++, known(c));
		}
		alchemyFind("caustic", seed++, known(PotionOfToxicGas.class), new GooBlob());
		alchemyFind("caustic-r", seed++, new GooBlob(), known(PotionOfToxicGas.class));
		alchemyFind("caustic-u", seed++, new PotionOfToxicGas(), new GooBlob());
		alchemyFind("aquaelx", seed++, known(PotionOfHealing.class), new GooBlob());
		alchemyFind("honey", seed++, known(PotionOfHealing.class), new Honeypot.ShatteredPot());
		alchemyFind("arcane", seed++, known(PotionOfEarthenArmor.class), new GooBlob());
		alchemyFind("arcane2", seed++, known(PotionOfEarthenArmor.class).quantity(2), new GooBlob().quantity(2));
		alchemyFind("unst", seed++, new Sungrass.Seed(), new PotionOfFrost());
		alchemyFind("unstx", seed++, new PotionOfSnapFreeze(), new Sungrass.Seed());
		alchemyFind("unst2", seed++, new Sungrass.Seed(), new Sungrass.Seed());
		alchemyFind("unstb", seed++, new UnstableBrew(), new Sungrass.Seed());
		alchemyFind("unst3", seed++, new Sungrass.Seed(), new PotionOfFrost(), new PotionOfHaste());
		alchemyFind("q2", seed++, new PotionOfFrost().quantity(2));
		alchemyFind("q3", seed++, new PotionOfStrength().quantity(3));
		alchemyFind("brew", seed++, new BlizzardBrew());
		alchemyFind("elixir", seed++, new ElixirOfMight());
		alchemyFind("two", seed++, new PotionOfFrost(), new PotionOfFrost());
	}

	// ---------- remains ----------

	static void remains() throws Exception {
		for (HeroClass hc : HeroClass.values()) line("RG", hc.name(), oname(RemainsItem.get(hc)));
		for (Class<?> c : REMAINS) {
			int seeds = c == BowFragment.class ? 4 : 1;
			for (int seed = 0; seed < seeds; seed++) {
				world();
				gems(6);
				hero.HT = 50;
				hero.HP = 10;
				hero.lvl = 7;
				WandOfMagicMissile wand = new WandOfMagicMissile();
				wand.identify();
				wand.curCharges = 0;
				hold(wand);
				if (c == BowFragment.class && seed == 1) {
					// grass, embers and a wall round the hero
					level.map[HERO_POS - 1] = Terrain.GRASS;
					level.map[HERO_POS + 1] = Terrain.EMBERS;
					level.map[HERO_POS - W] = Terrain.EMPTY_DECO;
					level.map[HERO_POS + W] = Terrain.WALL;
					level.buildFlagMaps();
					initialMap = level.map.clone();
				}
				RemainsItem r = (RemainsItem) c.getDeclaredConstructor().newInstance();
				hold(r);
				String tag = c.getSimpleName() + "/" + seed;
				Random.pushGenerator(70 + seed);
				try {
					r.execute(hero, RemainsItem.AC_USE);
				} catch (Throwable t) {
					ex(tag, t);
				}
				heroState(tag);
				line("RW", tag, wand.curCharges, fb(wand.partialCharge), hero.belongings.backpack.items.contains(r));
				state(tag);
				Random.popGenerator();
			}
		}
	}

	// ---------- SpiritBow ----------

	static final Weapon.Augment[] AUGS = { Weapon.Augment.NONE, Weapon.Augment.SPEED, Weapon.Augment.DAMAGE };

	static String rolls(SpiritBow b, Char owner, long seed) {
		Random.pushGenerator(seed);
		StringBuilder sb = new StringBuilder();
		for (int i = 0; i < 6; i++) sb.append(b.damageRoll(owner)).append(',');
		sb.append(Random.Int(1000));
		Random.popGenerator();
		return sb.toString();
	}

	static void bow() throws Exception {
		for (int lvl : new int[] { 1, 7, 30 }) {
			for (int str : new int[] { 8, 10, 14 }) {
				world();
				gems(6);
				hero.lvl = lvl;
				hero.STR = str;
				SpiritBow b = new SpiritBow();
				for (Weapon.Augment aug : AUGS) {
					b.augment = aug;
					line("BS", lvl, str, aug, b.STRReq(), b.min(), b.max(), b.level(), b.buffedLvl(), b.isUpgradable(),
							fb(b.delayFactor(hero)), b.reachFactor(hero), rolls(b, hero, lvl * 100 + str));
					if (str == 10) line("BI", lvl, aug, esc(b.info()));
				}
				b.augment = Weapon.Augment.NONE;
				b.curseInfusionBonus = true;
				line("BC", lvl, str, b.level(), b.min(), b.max(), b.STRReq(), rolls(b, hero, 7));
			}
		}

		world();
		gems(6);
		SpiritBow b = new SpiritBow();
		stat(b, "u");
		b.identify();
		stat(b, "k");
		b.enchant(new com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing());
		line("BI", "ench", "-", esc(b.info()));
		Bundle bb = new Bundle();
		bb.put("item", b);
		Item back = (Item) reread(bb).get("item");
		line("SR", oname(b), oname(back), back.quantity(), back.isIdentified(), bundle(back));

		// the sniper's special shot, at distances 1 to 9 for each augment
		world();
		gems(6);
		hero.lvl = 10;
		hero.STR = 12;
		b = new SpiritBow();
		b.sniperSpecial = true;
		b.sniperSpecialBonusDamage = 0.5f;
		for (Weapon.Augment aug : AUGS) {
			b.augment = aug;
			for (int d = 1; d <= 9; d += 4) {
				setField(b, "targetPos", HERO_POS - d * W);
				line("BP", aug, d, fb(b.delayFactor(hero)), rolls(b, hero, 300 + d));
			}
		}

		// the arrow it knocks
		world();
		gems(6);
		hero.lvl = 5;
		b = new SpiritBow();
		TChar foe = tchar(Char.Alignment.ENEMY, HERO_POS - 1);
		SpiritBow.SpiritArrow a = b.knockArrow();
		line("BA", a.image(), a.defaultAction(), a.actions(hero).size(), a.defaultQuantity(), a.quantity(),
				a.split(1) == null, a.STRReq(), fb(a.delayFactor(hero)), fb(a.accuracyFactor(hero, foe)), esc(a.name()),
				a.hasEnchant(com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing.class, hero));
		Random.pushGenerator(310);
		line("BA", "roll", a.damageRoll(hero), a.damageRoll(hero), Random.Int(1000));
		Random.popGenerator();
		b.sniperSpecial = true;
		b.augment = Weapon.Augment.DAMAGE;
		line("BA", "sniper", fb(a.accuracyFactor(hero, foe)), fb(a.delayFactor(hero)));
		b.augment = Weapon.Augment.SPEED;
		line("BA", "speed", fb(a.accuracyFactor(hero, foe)), fb(a.delayFactor(hero)));

		// shooting a foe and an empty cell
		for (int seed = 0; seed < 4; seed++) {
			world();
			gems(6);
			hero.lvl = 5;
			b = new SpiritBow();
			foe = tchar(Char.Alignment.ENEMY, HERO_POS - 1);
			initialMap = level.map.clone();
			a = b.knockArrow();
			setStatic(Item.class, "curUser", hero);
			setStatic(Item.class, "curItem", a);
			String tag = "shoot/" + seed;
			Random.pushGenerator(320 + seed);
			try {
				call(a, "onThrow", new Class<?>[] { int.class }, seed == 3 ? BLAST : foe.pos);
			} catch (Throwable t) {
				ex(tag, t);
			}
			state(tag);
			Random.popGenerator();
		}
	}

	// ---------- Generator's exotic swap with ExoticCrystals held ----------

	static void generator() throws Exception {
		for (int lvl : new int[] { 0, 3 }) {
			world();
			gems(6);
			ExoticCrystals ec = new ExoticCrystals();
			ec.level(lvl);
			hold(ec);
			Random.pushGenerator(77);
			Generator.fullReset();
			Random.popGenerator();
			StringBuilder sb = new StringBuilder();
			for (int seed = 0; seed < 30; seed++) {
				Random.pushGenerator(400 + seed);
				sb.append(oname(Generator.random(Generator.Category.POTION))).append(',');
				sb.append(oname(Generator.randomUsingDefaults(Generator.Category.POTION))).append(',');
				sb.append(Random.Int(1000)).append(';');
				Random.popGenerator();
			}
			line("GX", lvl, sb);
		}
	}

	// ---------- what the sections above leave out ----------
	//
	// An FxSprite is a RecSprite whose operate(cell, callback) ends at once and whose parent hands
	// out missiles made without their constructors (RecMagic, RecMissile): they keep the callback
	// their reset is given and draw nothing. The case calls the callbacks in order, as the missiles
	// would when they land. The game loop does not run: an Actor added to fire again (SpiritArrow's
	// flurry) is acted by the case.

	static final List<com.watabou.utils.Callback> FX = new ArrayList<>();
	static int fxMissiles = 0;

	static sun.misc.Unsafe unsafe() throws Exception {
		Field uf = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		uf.setAccessible(true);
		return (sun.misc.Unsafe) uf.get(null);
	}

	public static class RecMagic extends com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile {
		@Override
		public void reset(int type, PointF from, PointF to, com.watabou.utils.Callback callback) {
			fxMissiles++;
			if (callback != null) FX.add(callback);
		}
	}

	public static class RecMissile extends com.shatteredpixel.shatteredpixeldungeon.sprites.MissileSprite {
		@Override
		public void reset(PointF from, PointF to, Item item, com.watabou.utils.Callback listener) {
			fxMissiles++;
			if (listener != null) FX.add(listener);
		}
	}

	public static class FxGroup extends Group {
		@Override
		public synchronized com.watabou.noosa.Gizmo recycle(Class<? extends com.watabou.noosa.Gizmo> c) {
			try {
				if (c == com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile.class) {
					return (com.watabou.noosa.Gizmo) unsafe().allocateInstance(RecMagic.class);
				}
				if (c == com.shatteredpixel.shatteredpixeldungeon.sprites.MissileSprite.class) {
					return (com.watabou.noosa.Gizmo) unsafe().allocateInstance(RecMissile.class);
				}
			} catch (Exception e) {
				throw new RuntimeException(e);
			}
			return super.recycle(c);
		}
	}

	public static class FxSprite extends RecSprite {
		public FxSprite() {
			super();
			parent = new FxGroup();
		}

		@Override
		public synchronized void operate(int cell, com.watabou.utils.Callback callback) {
			LOG.add("operate " + cell);
			if (callback != null) callback.call();
		}

		@Override
		public void zap(int cell) {
			LOG.add("zap " + cell);
		}

		@Override
		public void idle() {
		}
	}

	static void fxWorld() throws Exception {
		hero.sprite = new FxSprite();
		FX.clear();
		fxMissiles = 0;
	}

	static void more() throws Exception {
		line("SEC", "aqua");
		moreAqua();
		line("SEC", "unstable");
		moreUnstable();
		line("SEC", "breath");
		moreBreath();
		line("SEC", "arrows");
		moreArrows();
		line("SEC", "divine");
		moreDivine();
	}

	// AquaHealing at an HT whose fiftieth is not whole: the heal is rounded up or down at random
	static void moreAqua() throws Exception {
		for (int ht : new int[] { 75, 83 }) {
			drinkWorld(ht, 5);
			drink("aqua" + ht, new ElixirOfAquaticRejuvenation(), 9);
			ElixirOfAquaticRejuvenation.AquaHealing aqua = hero.buff(ElixirOfAquaticRejuvenation.AquaHealing.class);
			level.water[HERO_POS] = true;
			Random.pushGenerator(ht);
			for (int t = 0; t < 40 && aqua.target != null; t++) {
				line("AQ", ht, t, call(aqua, "act", NONE), hero.HP, field(aqua, "left"), fb(aqua.cooldown()));
				if (t == 10) hero.HP = 2;
			}
			line("AQ", ht, "end", aqua.target == null, Random.Int(1000));
			Random.popGenerator();
			log("aqua" + ht + "act");
		}
	}

	// UnstableBrew thrown under forty more seeds: the class it throws for each, and the whole world
	// where the reroll stops on PotionOfLevitation
	static void moreUnstable() throws Exception {
		for (int seed = 58; seed < 98; seed++) {
			shatterWorld(1, true);
			UnstableBrew u = new UnstableBrew();
			u.setCurrent(hero);
			String tag = "unstable/" + seed;
			Random.pushGenerator(seed);
			try {
				u.shatter(BLAST);
			} catch (Throwable t) {
				ex(tag, t);
			}
			Object thrown = getStatic(Item.class, "curItem");
			line("UL", seed, oname(thrown));
			if (thrown instanceof PotionOfLevitation) {
				state(tag);
			} else {
				line("XS", tag, Random.Int(1000));
				log(tag);
			}
			Random.popGenerator();
		}
	}

	// PotionOfDragonsBreath drunk, unknown or known, and breathed at a cell: the targeter's flags, the
	// missiles, then the bolt's landing: doors, fire, the burning and crippled chars
	static void breath(String tag, boolean known, int target, long seed) throws Exception {
		fxWorld();
		initialMap = level.map.clone();
		// no listener left from an earlier case (selectCell calls the one it replaces)
		setField(getStatic(com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene.class, "cellSelector"), "listener", null);
		PotionOfDragonsBreath p = new PotionOfDragonsBreath();
		if (known) p.identify();
		hold(p);
		p.setCurrent(hero);
		com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector.Listener tg =
				(com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector.Listener) field(p, "targeter");
		Random.pushGenerator(seed);
		try {
			call(p, "drink", HERO, hero);
		} catch (Throwable t) {
			ex(tag, t);
		}
		line("DB", tag, "drunk", p.isKnown(), getStatic(PotionOfDragonsBreath.class, "identifiedByUse"),
				hero.belongings.backpack.items.contains(p), oname(getStatic(Item.class, "curItem")));
		try {
			tg.onSelect(target);
			line("DB", tag, "fx", fxMissiles, FX.size(), hero.ready, field(tg, "potionAlreadyUsed"),
					getStatic(PotionOfDragonsBreath.class, "identifiedByUse"), hero.belongings.backpack.items.contains(p));
			while (!FX.isEmpty()) FX.remove(0).call();
		} catch (Throwable t) {
			ex(tag, t);
		}
		tg.onSelect(null);
		line("DB", tag, "again", field(tg, "potionAlreadyUsed"), field(tg, "showingWindow"), fb(hero.cooldown()));
		heroState(tag);
		state(tag);
		Random.popGenerator();
	}

	static void moreBreath() throws Exception {
		// towards the foes and the grass, the potion unknown
		shatterWorld(1, true);
		breath("breath/0", false, BLAST, 80);
		// west at short range, a barricade and a bookshelf past the cells next to the hero
		shatterWorld(1, true);
		level.map[HERO_POS - 2] = Terrain.BARRICADE;
		level.map[HERO_POS - 2 - W] = Terrain.BOOKSHELF;
		level.map[HERO_POS - 1 + W] = Terrain.HIGH_GRASS;
		level.buildFlagMaps();
		breath("breath/1", true, HERO_POS - 4, 81);
		// north through a door, grass next to the hero
		shatterWorld(1, true);
		level.map[HERO_POS - 2 * W] = Terrain.DOOR;
		level.map[HERO_POS - 1 - W] = Terrain.HIGH_GRASS;
		level.map[HERO_POS - 3 * W - 1] = Terrain.BARRICADE;
		level.buildFlagMaps();
		breath("breath/2", false, HERO_POS - 5 * W, 82);
		// next to the hero, at a foe
		shatterWorld(1, true);
		tchar(Char.Alignment.ENEMY, HERO_POS - 1 - W);
		breath("breath/3", true, HERO_POS - 1 - W, 83);
		// west, grass on the cell next to the hero: it burns itself
		shatterWorld(1, true);
		level.map[HERO_POS - 1] = Terrain.HIGH_GRASS;
		level.buildFlagMaps();
		breath("breath/4", true, HERO_POS - 4, 84);
	}

	// SpiritArrow.cast from a bow with or without the sniper's special shot: each missile landing in
	// turn, and each flurry arrow's actor acting
	static Actor flurryActor() {
		for (Actor a : Actor.all()) {
			if (!(a instanceof Char) && !(a instanceof Buff) && !(a instanceof Blob)) return a;
		}
		return null;
	}

	static void arrows(String tag, Weapon.Augment aug, boolean sniper, int target, long seed, String extra) throws Exception {
		world();
		gems(6);
		hero.lvl = 5;
		fxWorld();
		setStatic(com.shatteredpixel.shatteredpixeldungeon.ui.TargetHealthIndicator.class, "instance",
				unsafe().allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ui.TargetHealthIndicator.class));
		TChar foe = tchar(Char.Alignment.ENEMY, HERO_POS - 1);
		if (extra.equals("dodgy")) foe.HP = 3;
		if (extra.startsWith("seer")) {
			LinkedHashMap<com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent, Integer> tier = new LinkedHashMap<>();
			tier.put(com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent.SEER_SHOT, 2);
			hero.talents.add(tier);
		}
		if (extra.equals("lethal")) {
			Buff.affect(hero, com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent.LethalMomentumTracker.class);
		}
		SpiritBow b = new SpiritBow();
		b.augment = aug;
		b.sniperSpecial = sniper;
		b.sniperSpecialBonusDamage = 0.5f;
		SpiritBow.SpiritArrow a = b.knockArrow();
		Random.pushGenerator(seed);
		try {
			a.cast(hero, target);
			for (int step = 0; step < 10; step++) {
				line("BF", tag, step, FX.size(), field(a, "flurryCount"), b.sniperSpecial, field(b, "targetPos"),
						fb(hero.cooldown()), hero.ready, foe.HP);
				if (!FX.isEmpty()) {
					FX.remove(0).call();
					continue;
				}
				Actor fl = flurryActor();
				if (fl == null) break;
				line("BF", tag, step, "act", fl.actPriority());
				call(fl, "act", NONE);
			}
			if (extra.equals("seer2")) {
				// a second shot at an empty cell while the cooldown lasts
				a = b.knockArrow();
				a.cast(hero, target - 1);
				while (!FX.isEmpty()) FX.remove(0).call();
			}
		} catch (Throwable t) {
			ex(tag, t);
		}
		line("BF", tag, "end", fxMissiles, field(a, "flurryCount"), b.sniperSpecial, field(b, "targetPos"));
		heroState(tag);
		state(tag);
		Random.popGenerator();
		setStatic(com.shatteredpixel.shatteredpixeldungeon.ui.TargetHealthIndicator.class, "instance", null);
	}

	static void moreArrows() throws Exception {
		arrows("arrow/none", Weapon.Augment.NONE, true, HERO_POS - 1, 90, "-");
		arrows("arrow/damage", Weapon.Augment.DAMAGE, true, HERO_POS - 1, 91, "-");
		arrows("arrow/speed", Weapon.Augment.SPEED, true, HERO_POS - 1, 92, "-");
		arrows("arrow/speedkill", Weapon.Augment.SPEED, true, HERO_POS - 1, 93, "dodgy");
		arrows("arrow/speedempty", Weapon.Augment.SPEED, true, BLAST, 94, "-");
		arrows("arrow/speedlethal", Weapon.Augment.SPEED, true, HERO_POS - 1, 95, "lethal");
		arrows("arrow/plain", Weapon.Augment.NONE, false, HERO_POS - 1, 96, "-");
		arrows("arrow/seer", Weapon.Augment.NONE, false, BLAST, 97, "seer2");
		arrows("arrow/seerfoe", Weapon.Augment.NONE, false, HERO_POS - 1, 98, "seer");
		arrows("arrow/seerspeed", Weapon.Augment.SPEED, true, BLAST, 99, "seer");
	}

	// PotionOfDivineInspiration's window: its drink throws headless while making the window (an
	// ItemSprite's texture), so the case makes the anonymous WndOptions without its constructor, gives
	// it the potion and the enabled tiers drink works out (every tier but the boosted ones), and picks
	// a tier. Its Flare needs a GL: a GL20 that does nothing stands in for that call only.
	static void divine(String tag, boolean known, int lvl, int boosted, int index, long seed) throws Exception {
		world();
		gems(6);
		hero.lvl = lvl;
		for (int i = 0; i < 4; i++) hero.talents.add(new LinkedHashMap<>());
		if (boosted > 0) Buff.affect(hero, PotionOfDivineInspiration.DivineInspirationTracker.class).setBoosted(boosted);
		setStatic(com.shatteredpixel.shatteredpixeldungeon.ui.StatusPane.class, "talentBlink", 0f);
		setStatic(com.shatteredpixel.shatteredpixeldungeon.windows.WndHero.class, "lastIdx", 0);
		PotionOfDivineInspiration p = new PotionOfDivineInspiration();
		if (known) p.identify();
		hold(p);
		p.setCurrent(hero);
		Random.pushGenerator(seed);
		try {
			call(p, "drink", HERO, hero);
		} catch (Throwable t) {
			ex(tag, t);
		}
		line("DV", tag, "drunk", p.isKnown(), getStatic(PotionOfDivineInspiration.class, "identifiedByUse"),
				hero.belongings.backpack.items.contains(p));
		Object w = unsafe().allocateInstance(Class.forName(PotionOfDivineInspiration.class.getName() + "$1"));
		setField(w, "this$0", p);
		boolean[] enabled = new boolean[5];
		enabled[1] = enabled[2] = enabled[3] = enabled[4] = true;
		PotionOfDivineInspiration.DivineInspirationTracker tr = hero.buff(PotionOfDivineInspiration.DivineInspirationTracker.class);
		for (int i = 1; i <= 4; i++) if (tr != null && tr.isBoosted(i)) enabled[i] = false;
		setField(w, "val$enabled", enabled);
		StringBuilder en = new StringBuilder();
		for (int i = 0; i < 4; i++) en.append(call(w, "enabled", new Class<?>[] { int.class }, i)).append(',');
		line("DV", tag, "enabled", en);
		com.badlogic.gdx.graphics.GL20 gl = Gdx.gl20;
		Gdx.gl = Gdx.gl20 = noGL();
		try {
			call(w, "onSelect", new Class<?>[] { int.class }, index);
		} catch (Throwable t) {
			ex(tag, t);
		} finally {
			Gdx.gl = Gdx.gl20 = gl;
		}
		tr = hero.buff(PotionOfDivineInspiration.DivineInspirationTracker.class);
		StringBuilder bo = new StringBuilder();
		for (int i = 1; i <= 4; i++) bo.append(tr != null && tr.isBoosted(i)).append(',');
		StringBuilder pts = new StringBuilder();
		for (int i = 1; i <= 4; i++) pts.append(hero.talentPointsAvailable(i)).append(',');
		line("DV", tag, "picked", bo, pts, fb(com.shatteredpixel.shatteredpixeldungeon.ui.StatusPane.talentBlink),
				com.shatteredpixel.shatteredpixeldungeon.windows.WndHero.lastIdx,
				getStatic(PotionOfDivineInspiration.class, "identifiedByUse"), hero.belongings.backpack.items.contains(p),
				hero.ready);
		heroState(tag);
		line("DV", tag, "next", Random.Int(1000));
		Random.popGenerator();
		log(tag);
	}

	static com.badlogic.gdx.graphics.GL20 noGL() {
		final int[] ids = { 0 };
		return (com.badlogic.gdx.graphics.GL20) java.lang.reflect.Proxy.newProxyInstance(
				com.badlogic.gdx.graphics.GL20.class.getClassLoader(), new Class<?>[] { com.badlogic.gdx.graphics.GL20.class },
				(proxy, m, args) -> {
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

	static void moreDivine() throws Exception {
		// tier 1 at level 1: unknown, so the potion was taken when drunk; the boosted tier has points
		divine("divine/0", false, 1, 0, 0, 100);
		// tier 2 at level 8, tier 1 boosted already: known, so the pick takes the potion
		divine("divine/1", true, 8, 1, 1, 101);
		// tier 4 at level 1: no points to spend
		divine("divine/2", true, 1, 0, 3, 102);
	}
}
