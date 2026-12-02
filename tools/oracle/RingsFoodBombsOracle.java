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
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Burning;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.EnhancedRings;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hunger;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MagicImmune;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.bombs.*;
import com.shatteredpixel.shatteredpixeldungeon.items.food.*;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.*;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.ExoticPotion;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.*;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ExoticScroll;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.*;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.*;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSpriteSheet;
import com.shatteredpixel.shatteredpixeldungeon.ui.BuffIndicator;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.shatteredpixel.shatteredpixeldungeon.utils.Holiday;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Reflection;
import com.watabou.utils.Signal;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

// Prints what the original's rings, food and bombs give, for tests/spec/rings.spec.luau,
// food.spec.luau and bombs.spec.luau, which make the same calls on the port. The original is the
// build of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-rings-food-bombs.sh > tests/fixtures/rings_food_bombs.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// The world is a 16x16 SewerLevel of empty floor walled round, with two inner walls, grass and
// high grass, a new Hero (a Rogue, 10 strength, no talents) in a corner whose sprite is RecSprite
// (it records status texts and hands out new Emitters), and TChars (plain Chars with 50 HP) round
// the blast cell. The hero sees no cell, so the effects shown only on seen cells are not made.
//
// Headless there is no scene, so CellEmitter (GameScene.emitter() is null) and Lightning (its arcs
// load textures) cannot run. tools/oracle/rfb holds test doubles of those two view classes, put
// before the original on the class path: CellEmitter hands out a new Emitter, as a scene would
// (Emitter.start draws its delay from Random, so the draws stay the game's), and Lightning keeps
// its arcs and draws nothing. Nothing else of the original is replaced. Level.drop gives a heap no
// sprite with no scene, so the lines that call heap.sprite.drop() throw there; a case that throws
// prints EX and the state it left. The current holiday is set through Holiday's cache.
public class RingsFoodBombsOracle {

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

	static Object call(Object o, String n, Class<?>[] types, Object... args) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Method m = c.getDeclaredMethod(n, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchMethodException(n);
	}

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

	static String bundle(Object o) {
		Bundle b = new Bundle();
		if (o instanceof Item) b.put("item", (Item) o);
		else b.put("b", (com.watabou.utils.Bundlable) o);
		return b.toString();
	}

	static Bundle reread(Bundle b) throws Exception {
		return Bundle.read(new java.io.ByteArrayInputStream(b.toString().getBytes(StandardCharsets.UTF_8)));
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

		public void prop(Property p) {
			properties.add(p);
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
		Path profile = java.nio.file.Files.createTempDirectory("rfb-profile");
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
			// Level.drop asks ShatteredPixelDungeon.scene() (Game.scene(), which reads Game.instance)
			// whether a GameScene is up: a game with no scene says no, as LevelCoreOracle has it.
			// Item.execute and Hero.interrupt reset the held keys of GameScene.cellSelector: a
			// selector with no keys held, as HeroOracle has it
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

	static final Class<?>[] RINGS = { RingOfAccuracy.class, RingOfArcana.class, RingOfElements.class,
			RingOfEnergy.class, RingOfEvasion.class, RingOfForce.class, RingOfFuror.class, RingOfHaste.class,
			RingOfMight.class, RingOfSharpshooting.class, RingOfTenacity.class, RingOfWealth.class };

	static final Class<?>[] FOODS = { Food.class, Pasty.class, Pasty.FishLeftover.class, MysteryMeat.class,
			MysteryMeat.PlaceHolder.class, ChargrilledMeat.class, FrozenCarpaccio.class, SmallRation.class,
			Berry.class, StewedMeat.class, MeatPie.class, PhantomMeat.class, SupplyRation.class, Blandfruit.class,
			Blandfruit.Chunks.class };

	static final Class<?>[] BOMBS = { Bomb.class, Bomb.DoubleBomb.class, Bomb.ConjuredBomb.class, Firebomb.class,
			FrostBomb.class, SmokeBomb.class, WoollyBomb.class, FlashBangBomb.class, HolyBomb.class,
			ShrapnelBomb.class, RegrowthBomb.class, ArcaneBomb.class, Noisemaker.class };

	static final int W = 16, H = 16;
	static final int HERO_POS = 13 + 13 * W, BLAST = 7 + 7 * W;
	// the chars round the blast: adjacent, two away, four away (shrapnel's reach), behind a wall
	static final int[] CHARS = { 7 + 8 * W, 9 + 7 * W, 7 + 11 * W, 5 + 4 * W };

	static Hero hero;
	static SewerLevel level;

	static void world() throws Exception {
		Actor.clear();
		Actor.resetNextID();
		Dungeon.depth = 1;
		Dungeon.branch = 0;
		Dungeon.challenges = 0;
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
		LOG.clear();
	}

	static TChar tchar(Char.Alignment a, int pos) {
		TChar c = new TChar(a);
		c.pos = pos;
		c.sprite = new RecSprite();
		Actor.add(c);
		return c;
	}

	static void run() throws Exception {
		Dungeon.hero = null;
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		for (Field f : ItemSpriteSheet.class.getFields()) {
			if (f.getType() == int.class) line("IS", f.getName(), f.getInt(null));
		}
		for (Field f : ItemSpriteSheet.Icons.class.getFields()) {
			if (f.getType() == int.class) line("IC", f.getName(), f.getInt(null));
		}
		line("BU", "NONE", BuffIndicator.NONE);
		line("BU", "DUEL_BRAWL", BuffIndicator.DUEL_BRAWL);
		for (java.util.Map.Entry<Class<? extends ExoticPotion>, Class<? extends Potion>> e : ExoticPotion.exoToReg.entrySet()) {
			line("XX", name(e.getKey()), name(e.getValue()));
		}
		for (java.util.Map.Entry<Class<? extends ExoticScroll>, Class<? extends Scroll>> e : ExoticScroll.exoToReg.entrySet()) {
			line("XX", name(e.getKey()), name(e.getValue()));
		}
		ringLabels();
		ringStats();
		ringMultipliers();
		ringRandoms();
		ringWorn();
		ringForce();
		ringWealth();
		foodStats();
		foodEat();
		pasty();
		blandfruit();
		bombStats();
		bombBlasts();
		bombFuses();
	}

	// ---------- rings ----------

	static void gems(long seed) {
		Random.pushGenerator(seed + 1);
		Scroll.initLabels();
		Potion.initColors();
		Ring.initGems();
		Random.popGenerator();
	}

	static void ringLabels() throws Exception {
		for (long seed : new long[] { 1, 2, 42, 5429503678975L }) {
			world();
			gems(seed);
			for (Class<?> c : Generator.Category.RING.classes) {
				Ring r = (Ring) Reflection.newInstance(c);
				line("RL", seed, name(c), field(r, "gem"), r.image(), esc(r.name()));
			}
			Bundle b = new Bundle();
			Ring.save(b);
			line("RLB", seed, b.toString());
		}
	}

	static void ringLines(Ring r, String c, String st) throws Exception {
		line("RS", c, st, r.image(), r.icon, fb((Float) field(r, "levelsToID")), r.value(), r.isKnown(),
				r.isIdentified(), r.level(), r.buffedLvl(), r.soloBonus(), r.soloBuffedBonus(), r.defaultAction(),
				String.join(",", r.actions(hero)));
		line("RN", c, st, esc(r.name()));
		line("RT", c, st, esc(r.title()));
		line("RD", c, st, esc(r.desc()));
		line("RI", c, st, esc(r.info()));
		line("RB", c, st, bundle(r));
	}

	static void ringStats() throws Exception {
		for (Class<?> cl : RINGS) {
			String c = name(cl);
			world();
			gems(6);
			Ring r = (Ring) Reflection.newInstance(cl);
			ringLines(r, c, "u");
			r.cursedKnown = true;
			ringLines(r, c, "uc");
			r.identify();
			ringLines(r, c, "k");
			for (int lvl : new int[] { -2, -1, 1, 3 }) {
				r.level(lvl);
				ringLines(r, c, "L" + lvl);
			}
			r.level(2);
			r.cursed = true;
			ringLines(r, c, "c");
			for (int lvl = -2; lvl <= 4; lvl++) {
				r.cursed = false;
				line("RU", c, "n", lvl, esc(r.upgradeStat1(lvl)), esc(r.upgradeStat2(lvl)), esc(r.upgradeStat3(lvl)));
				r.cursed = true;
				line("RU", c, "c", lvl, esc(r.upgradeStat1(lvl)), esc(r.upgradeStat2(lvl)), esc(r.upgradeStat3(lvl)));
			}
			// a save read back
			setField(r, "levelsToID", 0.4f);
			if (r instanceof RingOfWealth) {
				setField(r, "triesToDrop", 3.5f);
				setField(r, "dropsToRare", 7);
			}
			Bundle b = new Bundle();
			b.put("item", r);
			Item back = (Item) reread(b).get("item");
			line("RR", c, oname(back), fb((Float) field(back, "levelsToID")), bundle(back));

			world();
			gems(6);
			Ring a = (Ring) Reflection.newInstance(cl);
			a.anonymize();
			ringLines(a, c, "a");
		}
	}

	static void ringMultipliers() {
		for (int b = -3; b <= 10; b++) {
			line("RM", b, fb(RingOfAccuracy.accuracyMultiplier(b)), fb(RingOfArcana.enchantPowerMultiplier(b)),
					fb(RingOfElements.elementalPowerMultiplier(b)), fb(RingOfEnergy.rechargeSpeedMultiplier(b)),
					fb(RingOfEvasion.evasionMultiplier(b)), fb(RingOfFuror.attackSpeedMultiplier(b)),
					fb(RingOfHaste.speedMultiplier(b)), fb(RingOfMight.HTMultiplier(b)), RingOfMight.strengthBonus(b),
					RingOfSharpshooting.levelDamageBonus(b), fb(RingOfSharpshooting.durabilityMultiplier(b)),
					fb(RingOfTenacity.maxDamageMultiplier(b)), fb(RingOfWealth.dropChanceMultiplier(b)),
					fb(RingOfTenacity.effectiveDamageMultiplier(b, 0f)),
					fb(RingOfTenacity.effectiveDamageMultiplier(b, 0.25f)),
					fb(RingOfTenacity.effectiveDamageMultiplier(b, 0.37f)),
					fb(RingOfTenacity.effectiveDamageMultiplier(b, 1f)));
		}
	}

	static void ringRandoms() throws Exception {
		world();
		gems(6);
		for (Class<?> cl : RINGS) {
			for (int seed = 0; seed < 20; seed++) {
				Random.pushGenerator(seed);
				Ring r = (Ring) Reflection.newInstance(cl);
				r.random();
				int lvl = r.level();
				boolean cursed = r.cursed;
				r.cursed = true;
				r.upgrade();
				boolean c1 = r.cursed;
				r.upgrade(2);
				line("RX", name(cl), seed, lvl, cursed, c1, r.cursed, r.level());
				Random.popGenerator();
			}
		}
	}

	// the multiplier a ring's statics give for a char
	static String charStat(Class<?> cl, Char ch) {
		if (cl == RingOfAccuracy.class) return "" + fb(RingOfAccuracy.accuracyMultiplier(ch));
		if (cl == RingOfArcana.class) return "" + fb(RingOfArcana.enchantPowerMultiplier(ch));
		if (cl == RingOfElements.class)
			return fb(RingOfElements.elementalPowerMultiplier(ch)) + "," + fb(RingOfElements.resist(ch, Burning.class))
					+ "," + fb(RingOfElements.resist(ch, ToxicGas.class)) + "," + fb(RingOfElements.resist(ch, Bless.class))
					+ "," + fb(ch.resist(Burning.class));
		if (cl == RingOfEnergy.class) return "" + fb(RingOfEnergy.rechargeSpeedMultiplier(ch));
		if (cl == RingOfEvasion.class) return "" + fb(RingOfEvasion.evasionMultiplier(ch));
		if (cl == RingOfFuror.class) return "" + fb(RingOfFuror.attackSpeedMultiplier(ch));
		if (cl == RingOfHaste.class) return "" + fb(RingOfHaste.speedMultiplier(ch));
		if (cl == RingOfMight.class)
			return RingOfMight.strengthBonus(ch) + "," + fb(RingOfMight.HTMultiplier(ch)) + "," + hero.STR() + "," + hero.HT;
		if (cl == RingOfSharpshooting.class)
			return RingOfSharpshooting.levelDamageBonus(ch) + "," + fb(RingOfSharpshooting.durabilityMultiplier(ch));
		if (cl == RingOfTenacity.class)
			return fb(RingOfTenacity.maxDamageMultiplier(ch)) + "," + fb(RingOfTenacity.effectiveDamageMultiplier(ch));
		if (cl == RingOfWealth.class) return "" + fb(RingOfWealth.dropChanceMultiplier(ch));
		return "-";
	}

	static void wornLine(Class<?> cl, String st, Ring r) throws Exception {
		Class<? extends Ring.RingBuff> bc = (Class<? extends Ring.RingBuff>) field(r, "buffClass");
		line("RW", name(cl), st, Ring.getBonus(hero, bc), Ring.getBuffedBonus(hero, bc), r.combinedBonus(hero),
				r.combinedBuffedBonus(hero), charStat(cl, hero), r.isEquipped(hero));
		line("RWI", name(cl), st, esc(r.info()));
	}

	static void ringWorn() throws Exception {
		for (Class<?> cl : RINGS) {
			for (int lvl : new int[] { 0, 2, -2 }) {
				world();
				gems(6);
				hero.HP = 7;
				hero.HT = 20;
				Ring r = (Ring) Reflection.newInstance(cl);
				r.identify();
				r.level(lvl);
				r.cursed = lvl < 0;
				String st = "L" + lvl;
				wornLine(cl, st + "-off", r);
				hero.belongings.ring = r;
				r.activate(hero);
				hero.updateHT(false);
				wornLine(cl, st + "-on", r);
				Ring r2 = (Ring) Reflection.newInstance(cl);
				r2.identify();
				r2.level(1);
				hero.belongings.misc = r2;
				r2.activate(hero);
				hero.updateHT(false);
				wornLine(cl, st + "-two", r);
				Buff.affect(hero, EnhancedRings.class, 10f);
				hero.updateHT(false);
				wornLine(cl, st + "-enh", r);
				Buff.affect(hero, MagicImmune.class, 5f);
				hero.updateHT(false);
				wornLine(cl, st + "-immune", r);
			}
		}
		// identification by experience
		for (Class<?> cl : new Class<?>[] { RingOfHaste.class, RingOfMight.class }) {
			world();
			gems(6);
			Ring r = (Ring) Reflection.newInstance(cl);
			r.onHeroGainExp(0.6f, hero);
			line("RE", name(cl), "off", fb((Float) field(r, "levelsToID")), r.isIdentified());
			hero.belongings.ring = r;
			r.activate(hero);
			r.onHeroGainExp(0.6f, hero);
			line("RE", name(cl), "on", fb((Float) field(r, "levelsToID")), r.isIdentified());
			r.onHeroGainExp(0.6f, hero);
			line("RE", name(cl), "on2", fb((Float) field(r, "levelsToID")), r.isIdentified(), r.isKnown());
			log("RE" + name(cl));
		}
		// exactly at the boundary: 1 - 0.5 - 0.5 is 0, and levelsToID <= 0 identifies
		world();
		gems(6);
		Ring rb = new RingOfEnergy();
		hero.belongings.ring = rb;
		rb.activate(hero);
		rb.onHeroGainExp(0.5f, hero);
		line("RE", name(RingOfEnergy.class), "half", fb((Float) field(rb, "levelsToID")), rb.isIdentified());
		rb.onHeroGainExp(0.5f, hero);
		line("RE", name(RingOfEnergy.class), "zero", fb((Float) field(rb, "levelsToID")), rb.isIdentified(), rb.isKnown());
		log("RE" + name(RingOfEnergy.class));
	}

	static void ringForce() throws Exception {
		// unarmed damage and the bonus to weapons, under seeds
		int[][] cases = { { 10, 99 }, { 10, 0 }, { 14, 3 }, { 22, 2 }, { 30, 5 }, { 12, -2 } };
		for (int[] cs : cases) {
			world();
			gems(6);
			hero.STR = cs[0];
			String st = cs[0] + "/" + cs[1];
			if (cs[1] != 99) {
				RingOfForce r = new RingOfForce();
				r.level(cs[1]);
				r.cursed = cs[1] < 0;
				hero.belongings.ring = r;
				r.activate(hero);
			}
			KindOfWeaponHolder[] weps = { new KindOfWeaponHolder(null), new KindOfWeaponHolder(new Sword()),
					new KindOfWeaponHolder(new Dagger()), new KindOfWeaponHolder(new Greatsword()),
					new KindOfWeaponHolder(new ThrowingKnife()), new KindOfWeaponHolder(new Javelin()) };
			for (int seed = 0; seed < 6; seed++) {
				Random.pushGenerator(seed);
				StringBuilder sb = new StringBuilder();
				sb.append(RingOfForce.damageRoll(hero));
				for (KindOfWeaponHolder w : weps) sb.append(',').append(RingOfForce.armedDamageBonus(hero, w.w));
				Random.popGenerator();
				line("RF", st, seed, sb);
			}
			BrawlersHolder.stance(hero, true);
			for (int seed = 0; seed < 4; seed++) {
				Random.pushGenerator(seed);
				line("RFS", st, seed, RingOfForce.damageRoll(hero));
				Random.popGenerator();
			}
			hero.buff(RingOfForce.BrawlersStance.class).detach();
		}

		// the Duelist's text and actions
		for (int lvl : new int[] { 0, 3, -2 }) {
			for (boolean known : new boolean[] { false, true }) {
				world();
				gems(6);
				hero.heroClass = HeroClass.DUELIST;
				hero.STR = 13;
				RingOfForce r = new RingOfForce();
				r.level(lvl);
				r.cursed = lvl < 0;
				if (known) r.identify();
				String st = lvl + "/" + known;
				line("RFD", st, "off", r.defaultAction(), String.join(",", r.actions(hero)), esc(r.info()),
						esc(r.upgradeStat3(lvl)), esc(r.actionName(RingOfForce.AC_ABILITY, hero)));
				r.execute(hero, RingOfForce.AC_ABILITY);
				log("RFD" + st);
				hero.belongings.ring = r;
				try {
					r.activate(hero);
				} catch (Throwable t) {
					line("RFD", st, "EX");
				}
				line("RFD", st, "on", r.defaultAction(), String.join(",", r.actions(hero)), esc(r.info()),
						hero.buff(MeleeWeapon.Charger.class) != null);
			}
		}

		// the stance: its turns, its save, and the unarmed checks
		world();
		RingOfForce.BrawlersStance s = Buff.affect(hero, RingOfForce.BrawlersStance.class);
		line("RFB", "new", s.active, field(s, "minTurnsLeft"), s.icon(), bundle(s));
		s.reset();
		log("RFBreset1");
		s.active = false;
		s.reset();
		log("RFBreset2");
		line("RFB", "reset", s.active, field(s, "minTurnsLeft"), s.icon());
		for (int i = 0; i < 49; i++) s.act();
		line("RFB", "act49", s.active, field(s, "minTurnsLeft"), hero.buff(RingOfForce.BrawlersStance.class) != null);
		s.active = false;
		line("RFB", "off", s.icon(), bundle(s));
		s.act();
		line("RFB", "act50", field(s, "minTurnsLeft"), hero.buff(RingOfForce.BrawlersStance.class) != null);
		Bundle b = new Bundle();
		RingOfForce.BrawlersStance s2 = new RingOfForce.BrawlersStance();
		s2.active = false;
		setField(s2, "minTurnsLeft", 17);
		b.put("b", s2);
		RingOfForce.BrawlersStance s3 = (RingOfForce.BrawlersStance) reread(b).get("b");
		line("RFB", "read", s3.active, field(s3, "minTurnsLeft"));

		world();
		line("RFU", "bare", RingOfForce.fightingUnarmed(hero), RingOfForce.unarmedGetsWeaponEnchantment(hero),
				RingOfForce.unarmedGetsWeaponAugment(hero));
		hero.belongings.weapon = new Sword();
		line("RFU", "sword", RingOfForce.fightingUnarmed(hero), RingOfForce.unarmedGetsWeaponEnchantment(hero),
				RingOfForce.unarmedGetsWeaponAugment(hero));
		RingOfForce r = new RingOfForce();
		hero.belongings.ring = r;
		r.activate(hero);
		BrawlersHolder.stance(hero, true);
		line("RFU", "stance", RingOfForce.fightingUnarmed(hero), RingOfForce.unarmedGetsWeaponEnchantment(hero),
				RingOfForce.unarmedGetsWeaponAugment(hero));
		hero.buff(RingOfForce.BrawlersStance.class).active = false;
		line("RFU", "idle", RingOfForce.fightingUnarmed(hero), RingOfForce.unarmedGetsWeaponEnchantment(hero),
				RingOfForce.unarmedGetsWeaponAugment(hero));
	}

	static class KindOfWeaponHolder {
		final com.shatteredpixel.shatteredpixeldungeon.items.KindOfWeapon w;

		KindOfWeaponHolder(com.shatteredpixel.shatteredpixeldungeon.items.KindOfWeapon w) {
			this.w = w;
		}
	}

	static class BrawlersHolder {
		static void stance(Hero h, boolean active) {
			RingOfForce.BrawlersStance s = Buff.affect(h, RingOfForce.BrawlersStance.class);
			s.active = active;
		}
	}

	// ---------- RingOfWealth's drops ----------

	static String itemLine(Item d) throws Exception {
		if (d == null) return "null";
		String extra = "-";
		if (d instanceof Weapon) extra = oname(((Weapon) d).enchantment);
		if (d instanceof Armor) extra = oname(((Armor) d).glyph);
		return oname(d) + " " + d.quantity() + " " + d.level() + " " + d.cursed + " " + d.cursedKnown + " " + extra;
	}

	static int latestDropTier() throws Exception {
		Field f = RingOfWealth.class.getDeclaredField("latestDropTier");
		f.setAccessible(true);
		return f.getInt(null);
	}

	static void ringWealth() throws Exception {
		// one draw of each generator, by level, under seeds
		Method equip = RingOfWealth.class.getDeclaredMethod("genEquipmentDrop", int.class);
		equip.setAccessible(true);
		for (int lvl : new int[] { 0, 1, 4, 15, 20 }) {
			for (int seed = 0; seed < 12; seed++) {
				world();
				Dungeon.depth = 3;
				gems(6);
				Random.pushGenerator(100 + seed);
				Generator.fullReset();
				Random.popGenerator();
				Random.pushGenerator(seed);
				line("WC", lvl, seed, itemLine(RingOfWealth.genConsumableDrop(lvl)), latestDropTier());
				Random.popGenerator();
			}
		}
		for (int lvl : new int[] { 0, 1, 3, 6 }) {
			for (int seed = 0; seed < 12; seed++) {
				world();
				Dungeon.depth = 3;
				gems(6);
				Random.pushGenerator(100 + seed);
				Generator.fullReset();
				Random.popGenerator();
				Random.pushGenerator(seed);
				line("WE", lvl, seed, itemLine((Item) equip.invoke(null, lvl)), latestDropTier());
				Random.popGenerator();
			}
		}

		// kills in a row, one try each, with one or two rings worn
		// {2,4} and {4,2}: buffedLvl 3 and 5, where the second ring's cap of 2 counts (equipBonus 7,
		// so genEquipmentDrop(6): minimum level 3). Their trackers start at 0, so the first kill
		// gives an equipment drop before any consumable the port has not got.
		int[][] cases = { { 0, 99, 1 }, { 2, 99, 2 }, { 5, 1, 3 }, { -1, 99, 4 }, { 2, 4, 6, 40 }, { 4, 2, 6, 40 } };
		for (int[] cs : cases) {
			world();
			Dungeon.depth = 4;
			gems(6);
			Random.pushGenerator(200 + cs[2]);
			Generator.fullReset();
			Random.popGenerator();
			RingOfWealth r = new RingOfWealth();
			r.level(cs[0]);
			r.cursed = cs[0] < 0;
			hero.belongings.ring = r;
			r.activate(hero);
			if (cs[1] != 99) {
				RingOfWealth r2 = new RingOfWealth();
				r2.level(cs[1]);
				hero.belongings.misc = r2;
				r2.activate(hero);
			}
			String st = cs[0] + "/" + cs[1];
			if (cs.length > 3) {
				Buff.affect(hero, RingOfWealth.TriesToDropTracker.class);
				Buff.affect(hero, RingOfWealth.DropsToEquipTracker.class);
			}
			Random.pushGenerator(cs[2]);
			int kills = cs.length > 3 ? cs[3] : 60;
			for (int k = 0; k < kills; k++) {
				ArrayList<Item> drops = RingOfWealth.tryForBonusDrop(hero, k % 7 == 6 ? 5 : 1);
				if (drops == null) {
					line("WD", st, k, "null");
					continue;
				}
				for (Item d : drops) line("WD", st, k, itemLine(d));
				CounterBuff2 t = new CounterBuff2(hero);
				line("WT", st, k, drops.size(), t.tries, t.equip, latestDropTier());
			}
			Random.popGenerator();
			// a revive keeps both counters (revivePersists)
			hero.live();
			RingOfWealth.TriesToDropTracker tt = hero.buff(RingOfWealth.TriesToDropTracker.class);
			RingOfWealth.DropsToEquipTracker de = hero.buff(RingOfWealth.DropsToEquipTracker.class);
			line("WL", st, tt == null ? "-" : "" + fb(tt.count()), de == null ? "-" : "" + fb(de.count()));
		}
	}

	static class CounterBuff2 {
		final int tries, equip;

		CounterBuff2(Hero h) {
			tries = fb(h.buff(RingOfWealth.TriesToDropTracker.class).count());
			equip = fb(h.buff(RingOfWealth.DropsToEquipTracker.class).count());
		}
	}

	// ---------- food ----------

	static void itemLines(String tag, Item it, String c, String st) throws Exception {
		line(tag + "S", c, st, it.image(), it.stackable, it.bones, it.isUpgradable(), it.isIdentified(),
				it.defaultAction(), String.join(",", it.actions(hero)), it.value(), it.quantity());
		line(tag + "N", c, st, esc(it.name()));
		line(tag + "T", c, st, esc(it.title()));
		line(tag + "D", c, st, esc(it.desc()));
		line(tag + "I", c, st, esc(it.info()));
		line(tag + "B", c, st, bundle(it));
	}

	static void foodStats() throws Exception {
		world();
		gems(6);
		for (Class<?> cl : FOODS) {
			Food f = (Food) Reflection.newInstance(cl);
			line("FE0", name(cl), fb(f.energy));
			f.quantity(3);
			itemLines("F", f, name(cl), "q3");
		}
		MysteryMeat.PlaceHolder ph = new MysteryMeat.PlaceHolder();
		line("FP", ph.isSimilar(new MysteryMeat()), ph.isSimilar(new StewedMeat()), ph.isSimilar(new ChargrilledMeat()),
				ph.isSimilar(new FrozenCarpaccio()), ph.isSimilar(new Food()), ph.isSimilar(new Pasty()));
		MysteryMeat meat = new MysteryMeat();
		meat.quantity(4);
		Food steak = ChargrilledMeat.cook(5);
		Food carp = FrozenCarpaccio.cook(meat);
		line("FC", oname(steak), steak.quantity(), oname(carp), carp.quantity());
	}

	static String buffs(Char ch) {
		StringBuilder sb = new StringBuilder();
		for (Buff b : ch.buffs()) {
			if (sb.length() > 0) sb.append(',');
			sb.append(name(b.getClass()).replaceAll("^.*\\.", "")).append(':').append(fb(b.cooldown()));
		}
		return sb.length() == 0 ? "-" : sb.toString();
	}

	static void eatLine(String tag, Food f) throws Exception {
		Hunger h = hero.buff(Hunger.class);
		line("FX", tag, h == null ? "-" : "" + fb((Float) field(h, "level")), hero.HP, hero.HT, f.quantity(),
				hero.belongings.backpack.items.contains(f), fb(hero.cooldown()), Statistics.foodEaten, buffs(hero),
				hero.belongings.backpack.items.size());
		// each buff's state: what eating passed to it (WellFed's reset, Poison's, Barkskin's, Barrier's amounts)
		for (Buff b : hero.buffs()) {
			line("FY", tag, name(b.getClass()).replaceAll("^.*\\.", ""), bundle(b));
		}
		log(tag);
	}

	static Food eat(Class<?> cl, int seed, String tag) throws Exception {
		Food f = (Food) Reflection.newInstance(cl);
		f.quantity(2);
		hero.belongings.backpack.items.add(f);
		Random.pushGenerator(seed);
		try {
			f.execute(hero, Food.AC_EAT);
		} catch (Throwable t) {
			line("FX", tag, "EX");
		}
		Random.popGenerator();
		eatLine(tag, f);
		return f;
	}

	static void foodWorld() throws Exception {
		world();
		gems(6);
		hero.HP = 10;
		hero.HT = 40;
		hero.lvl = 3;
		Hunger h = Buff.affect(hero, Hunger.class);
		setField(h, "level", 260f);
	}

	static void foodEat() throws Exception {
		for (Class<?> cl : FOODS) {
			if (cl == MysteryMeat.PlaceHolder.class || cl == Blandfruit.class) continue;
			for (int seed = 0; seed < 5; seed++) {
				foodWorld();
				eat(cl, seed, name(cl) + "/" + seed);
			}
		}
		// the third berry eaten drops a seed (the heap has no sprite headless)
		for (int seed = 0; seed < 3; seed++) {
			foodWorld();
			for (int k = 0; k < 3; k++) eat(Berry.class, seed, "berry/" + seed + "/" + k);
			List<Heap> hs = level.heaps.valueList();
			line("FH", seed, hs.size(), hs.size() > 0 ? oname(hs.get(0).peek()) : "-");
		}
		// one berry, then a revive: the seed counter persists (revivePersists)
		foodWorld();
		eat(Berry.class, 0, "berry-live");
		hero.live();
		Berry.SeedCounter sc = hero.buff(Berry.SeedCounter.class);
		line("FL", sc == null ? "-" : "" + fb(sc.count()), buffs(hero));
		// on the no food challenge
		foodWorld();
		Dungeon.challenges = Challenges.NO_FOOD;
		eat(Food.class, 0, "nofood");
		eat(Pasty.class, 0, "nofood-pasty");
		Dungeon.challenges = 0;
		// cooked effects by themselves
		for (int seed = 0; seed < 30; seed++) {
			foodWorld();
			Random.pushGenerator(seed);
			MysteryMeat.effect(hero);
			FrozenCarpaccio.effect(hero);
			Random.popGenerator();
			eatLine("effects/" + seed, new Food());
		}
		foodWorld();
		PhantomMeat.effect(hero);
		eatLine("phantom", new Food());
	}

	static final Holiday[] HOLIDAYS = Holiday.values();

	static void pasty() throws Exception {
		for (Holiday hd : HOLIDAYS) {
			foodWorld();
			setStatic(Holiday.class, "cached", hd);
			Pasty p = new Pasty();
			itemLines("P", p, hd.name(), "-");
			line("PE", hd.name(), fb(p.energy));
			if (hd == Holiday.PRIDE) {
				TChar e = tchar(Char.Alignment.ENEMY, hero.pos - 1);
				line("PC", "enemy", e.id());
			}
			Random.pushGenerator(3);
			try {
				p.quantity(2);
				hero.belongings.backpack.items.add(p);
				p.execute(hero, Food.AC_EAT);
			} catch (Throwable t) {
				line("PX", hd.name(), "EX");
			}
			Random.popGenerator();
			eatLine("pasty/" + hd.name(), p);
			for (Char ch : Actor.chars()) {
				if (ch != hero) line("PC", hd.name(), buffs(ch));
			}
			line("PL", hd.name(), hero.exp, hero.lvl, fb(p.energy), hero.belongings.backpack.items.size());
		}
		// with 120 HT the NEW_YEARS shield is HT/10, above its minimum of 5
		foodWorld();
		hero.HT = 120;
		setStatic(Holiday.class, "cached", Holiday.NEW_YEARS);
		Pasty ph = new Pasty();
		ph.quantity(2);
		hero.belongings.backpack.items.add(ph);
		Random.pushGenerator(3);
		ph.execute(hero, Food.AC_EAT);
		Random.popGenerator();
		eatLine("pasty-ht/NEW_YEARS", ph);
		setStatic(Holiday.class, "cached", Holiday.NONE);
	}

	static final Class<?>[] POTIONS = { PotionOfHealing.class, PotionOfStrength.class, PotionOfParalyticGas.class,
			PotionOfInvisibility.class, PotionOfLiquidFlame.class, PotionOfFrost.class, PotionOfMindVision.class,
			PotionOfToxicGas.class, PotionOfLevitation.class, PotionOfPurity.class, PotionOfExperience.class,
			PotionOfHaste.class };

	static void blandfruit() throws Exception {
		foodWorld();
		Blandfruit raw = new Blandfruit();
		hero.belongings.backpack.items.add(raw);
		raw.execute(hero, Food.AC_EAT);
		log("bland-raw");
		line("BF", "raw", raw.quantity(), hero.belongings.backpack.items.contains(raw), raw.glowing() == null);
		for (Class<?> pc : POTIONS) {
			foodWorld();
			Blandfruit b = new Blandfruit();
			b.imbuePotion((Potion) Reflection.newInstance(pc));
			itemLines("B", b, name(pc), "-");
			line("BG", name(pc), b.glowing() == null ? "-" : Integer.toHexString(b.glowing().color),
					b.potionAttrib.image(), ((Potion) b.potionAttrib).isKnown());
			Bundle bd = new Bundle();
			bd.put("item", b);
			Blandfruit back = (Blandfruit) reread(bd).get("item");
			line("BR", name(pc), oname(back.potionAttrib), back.isSimilar(b), back.isSimilar(new Blandfruit()),
					back.name().equals(b.name()));
		}
	}

	// ---------- bombs ----------

	static void bombStats() throws Exception {
		world();
		gems(6);
		for (Class<?> cl : BOMBS) {
			Bomb b = (Bomb) Reflection.newInstance(cl);
			b.quantity(2);
			itemLines("Y", b, name(cl), "q2");
			line("XR", name(cl), b.explodesDestructively(), call(b, "explosionRange", new Class<?>[0]));
			Dungeon.depth = 8;
			line("YX", name(cl), "d8", esc(b.desc()));
			Dungeon.hero = null;
			line("YX", name(cl), "nohero", esc(b.desc()));
			Dungeon.hero = hero;
			Dungeon.depth = 1;
		}
		for (int seed = 0; seed < 20; seed++) {
			Random.pushGenerator(seed);
			Bomb b = new Bomb();
			line("XQ", seed, oname(b.random()));
			Random.popGenerator();
		}
	}

	static int[] initialMap;

	static void bombWorld(int depth) throws Exception {
		world();
		gems(6);
		Dungeon.depth = depth;
		Random.pushGenerator(77);
		Generator.fullReset();
		Random.popGenerator();
		hero.HP = hero.HT = 100;
		tchar(Char.Alignment.ENEMY, CHARS[0]);
		tchar(Char.Alignment.ENEMY, CHARS[1]).prop(Char.Property.UNDEAD);
		tchar(Char.Alignment.ENEMY, CHARS[2]);
		tchar(Char.Alignment.ENEMY, CHARS[3]);
		tchar(Char.Alignment.ALLY, 8 + 9 * W).HP = 20;
		level.drop(new PotionOfHealing(), 6 + 8 * W);
		level.drop(new Bomb(), 7 + 5 * W);
		Heap h = level.drop(new MysteryMeat(), 7 + 9 * W);
		h.drop(new Food());
		initialMap = level.map.clone();
		LOG.clear();
	}

	static void state(String tag) throws Exception {
		List<Char> chars = new ArrayList<>(Actor.chars());
		chars.sort((a, b) -> a.pos - b.pos);
		for (Char ch : chars) line("XC", tag, ch.pos, ch.HP, ch.isAlive(), buffs(ch));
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
		List<Integer> plants = new ArrayList<>();
		for (Plant p : level.plants.valueList()) plants.add(p.pos);
		java.util.Collections.sort(plants);
		for (int pos : plants) line("XP", tag, pos, oname(level.plants.get(pos)));
		line("XS", tag, Statistics.enemiesSlain, Random.Int(1000));
		log(tag);
	}

	static void bombBlasts() throws Exception {
		for (Class<?> cl : BOMBS) {
			for (int depth : new int[] { 1, 7 }) {
				for (int seed = 0; seed < 3; seed++) {
					bombWorld(depth);
					Bomb b = (Bomb) Reflection.newInstance(cl);
					String tag = name(cl) + "/" + depth + "/" + seed;
					Random.pushGenerator(seed);
					try {
						b.explode(BLAST);
					} catch (Throwable t) {
						line("XE", tag, "EX");
					}
					state(tag);
					Random.popGenerator();
				}
			}
		}
	}

	// lights the bomb's fuse and throws it at cell, as execute(AC_LIGHTTHROW) and the throw do
	static void lightAndThrow(Bomb b, int cell, String tag) throws Exception {
		setStatic(Bomb.class, "lightingFuse", true);
		try {
			call(b, "onThrow", new Class<?>[] { int.class }, cell);
		} catch (java.lang.reflect.InvocationTargetException e) {
			line("XF", tag, "throwEX");
		}
		setStatic(Bomb.class, "lightingFuse", false);
		line("XF", tag, "lit", oname(b.fuse), b.fuse == null ? "-" : "" + fb(b.fuse.cooldown()),
				level.heaps.get(cell) != null && level.heaps.get(cell).items.contains(b));
	}

	static boolean act(Actor a) throws Exception {
		return (Boolean) call(a, "act", new Class<?>[0]);
	}

	static void bombFuses() throws Exception {
		int cell = 10 + 10 * W;
		// a plain fuse: lit, then burnt down
		for (Class<?> cl : new Class<?>[] { Bomb.class, ArcaneBomb.class, Firebomb.class }) {
			bombWorld(2);
			Bomb b = (Bomb) Reflection.newInstance(cl);
			String tag = name(cl);
			Random.pushGenerator(5);
			lightAndThrow(b, cell, tag);
			Bomb.Fuse f = b.fuse;
			line("XF", tag, "act", act(f), b.fuse == null, level.heaps.get(cell) == null);
			state("fuse/" + tag);
			Random.popGenerator();
		}

		// the noisemaker: armed by its first trigger, alarms every six turns, blows when a char steps on it
		bombWorld(2);
		Noisemaker n = new Noisemaker();
		Random.pushGenerator(6);
		lightAndThrow(n, cell, "noise");
		Bomb.Fuse nf = n.fuse;
		for (int k = 0; k < 9; k++) {
			boolean r = act(nf);
			line("XN", k, r, field(nf, "triggered"), field(nf, "left"), fb(nf.cooldown()), n.fuse == nf,
					level.heaps.get(cell) != null);
			if (k == 2) {
				line("XN", "pickup", n.doPickUp(hero, cell));
				line("XN", "freeze", nf.freeze(), n.fuse == nf);
				Bundle bd = new Bundle();
				bd.put("b", nf);
				Bomb.Fuse back = (Bomb.Fuse) reread(bd).get("b");
				line("XN", "read", oname(back), field(back, "triggered"), field(back, "left"));
			}
		}
		log("noise");
		tchar(Char.Alignment.ENEMY, cell);
		line("XN", "step", act(nf), n.fuse == null);
		state("fuse/noise");
		Random.popGenerator();

		// frozen, picked up, saved, and lost
		bombWorld(2);
		Bomb b = new Bomb();
		lightAndThrow(b, cell, "freeze");
		level.heaps.get(cell).freeze();
		line("XG", "freeze", b.fuse == null);
		b = new Bomb();
		lightAndThrow(b, cell + 1, "pick");
		line("XG", "pick", b.doPickUp(hero, cell + 1), b.fuse == null, hero.belongings.backpack.items.contains(b));
		log("pick");
		b = new Bomb();
		lightAndThrow(b, cell + 2, "save");
		Bundle bd = new Bundle();
		bd.put("item", b);
		line("XG", "save", bundle(b).contains("fuse"));
		Bomb back = (Bomb) reread(bd).get("item");
		line("XG", "read", oname(back.fuse), back.fuse != null && field(back.fuse, "bomb") == back, back.isSimilar(b),
				new Bomb().isSimilar(new Bomb()));
		Bomb.Fuse lost = b.fuse;
		level.heaps.get(cell + 2).items.remove(b);
		line("XG", "lost", act(lost), b.fuse == null);
		Bomb.Fuse stale = new Bomb.Fuse().ignite(new Bomb());
		line("XG", "stale", act(stale));

		// a double bomb picked up gives two bombs
		bombWorld(2);
		Bomb.DoubleBomb db = new Bomb.DoubleBomb();
		level.drop(db, cell);
		line("XG", "double", db.doPickUp(hero, cell), hero.belongings.backpack.items.size(),
				hero.belongings.backpack.items.get(hero.belongings.backpack.items.size() - 1).quantity());
		log("double");

		// a heap that burns with bombs and meat in it
		bombWorld(1);
		Heap hp = level.drop(new RegrowthBomb(), cell);
		hp.drop(new MysteryMeat());
		Random.pushGenerator(9);
		try {
			hp.burn();
		} catch (Throwable t) {
			line("XG", "burnEX");
		}
		state("burn");
		Random.popGenerator();
	}
}
