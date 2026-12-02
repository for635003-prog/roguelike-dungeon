import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Light;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.*;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.bombs.Bomb;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Blandfruit;
import com.shatteredpixel.shatteredpixeldungeon.items.food.ChargrilledMeat;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.food.FrozenCarpaccio;
import com.shatteredpixel.shatteredpixeldungeon.items.food.MysteryMeat;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Pasty;
import com.shatteredpixel.shatteredpixeldungeon.items.food.PhantomMeat;
import com.shatteredpixel.shatteredpixeldungeon.items.food.SmallRation;
import com.shatteredpixel.shatteredpixeldungeon.items.food.StewedMeat;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfFrost;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfIdentify;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfRage;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfTerror;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.plants.Fadeleaf;
import com.shatteredpixel.shatteredpixeldungeon.plants.Icecap;
import com.shatteredpixel.shatteredpixeldungeon.plants.Rotberry;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.*;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.*;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.Dart;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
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
import java.util.List;

// Prints what the original's trinkets, loose items (items/*.java not ported before) and quest items
// give, for tests/spec/trinkets.spec.luau and misc_items.spec.luau, which make the same calls on the
// port. The original is the build of tools/oracle/levelgen (../spd-reference compiled unchanged, run
// headless on JDK 17):
//   bash tools/oracle/run-trinkets-misc.sh > tests/fixtures/trinkets_misc.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// The world is RingsFoodBombsOracle's (tests/lib/rfb_world.luau on the port): a 16x16 SewerLevel of
// empty floor walled round, a new Hero (a Rogue, no talents) whose sprite RecSprite records status
// texts and hands out new Emitters, TChars (plain Chars with 50 HP), and its CellEmitter double
// (tools/oracle/rfb) that hands out a new Emitter. Headless there is no scene: where the original
// then throws (a mob's or heap's missing sprite), the case prints EX and the state it left.
public class TrinketsMiscOracle {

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
	static final Class<?>[] INT = new Class<?>[] { int.class };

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
		Path profile = java.nio.file.Files.createTempDirectory("tm-profile");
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

	static final int W = 16, H = 16;
	static final int HERO_POS = 13 + 13 * W;

	static Hero hero;
	static SewerLevel level;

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
		WondrousResin.forcePositive = false;
		LOG.clear();
	}

	// the hero sees every cell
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

	static void run() throws Exception {
		Dungeon.hero = null;
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		hooks();
		trinkets();
		feelings();
		clover();
		censer();
		shard();
		recipes();
		items();
		effects();
		alchemy();
	}

	// the recipes nested in other packages' items (StewedMeat's three, MeatPie.Recipe,
	// Blandfruit.CookFruit, Bomb.EnhanceBomb, Potion.SeedToPotion, Scroll.ScrollToStone): through
	// findRecipes where no recipe that is not ported yet takes the same ingredients, and called
	// directly where one does (ExoticScroll.ScrollToExotic takes every scroll). Last, since gems(6)
	// sets the static potion and scroll labels for the rest of the run.
	static void alchemy() throws Exception {
		world();
		Random.pushGenerator(7);
		Scroll.initLabels();
		Potion.initColors();
		com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring.initGems();
		Random.popGenerator();

		alchemyFind("m1", 1, new MysteryMeat());
		alchemyFind("m1q3", 2, new MysteryMeat().quantity(3));
		alchemyFind("m2", 3, new MysteryMeat(), new MysteryMeat());
		alchemyFind("m2q", 4, new MysteryMeat().quantity(2), new StewedMeat());
		alchemyFind("m3", 5, new MysteryMeat(), new MysteryMeat(), new MysteryMeat());
		alchemyFind("pie", 6, new Pasty(), new Food(), new MysteryMeat());
		alchemyFind("pie2", 7, new Food(), new StewedMeat(), new PhantomMeat());
		alchemyFind("pie3", 8, new Pasty(), new FrozenCarpaccio(), new Food());
		alchemyFind("nopie", 9, new SmallRation(), new Pasty(), new ChargrilledMeat());
		alchemyFind("fruit", 10, new Blandfruit(), new Sungrass.Seed());
		alchemyFind("fruitr", 11, new Rotberry.Seed(), new Blandfruit());
		Blandfruit cooked = new Blandfruit();
		cooked.cook(new Icecap.Seed());
		alchemyFind("fruitc", 12, cooked, new Sungrass.Seed());
		alchemyFind("bombg", 13, new Bomb(), new GooBlob());
		alchemyFind("bombm", 14, new MetalShard(), new Bomb());
		alchemyFind("bombx", 15, new Bomb(), new MysteryMeat());
		PotionOfFrost frost = new PotionOfFrost();
		frost.identify();
		alchemyFind("bombp", 16, new Bomb(), frost);
		alchemyFind("seeds", 17, new Sungrass.Seed(), new Sungrass.Seed(), new Sungrass.Seed());
		for (int s = 0; s < 4; s++) {
			alchemyFind("seeds2-" + s, 20 + s, new Sungrass.Seed(), new Rotberry.Seed(), new Sungrass.Seed());
			alchemyFind("seeds3-" + s, 30 + s, new Rotberry.Seed(), new Icecap.Seed(), new Fadeleaf.Seed());
		}
		Dungeon.LimitedDrops.COOKING_HP.count = 3;
		for (int s = 0; s < 3; s++) {
			alchemyFind("seedshp-" + s, 40 + s, new Sungrass.Seed(), new Sungrass.Seed(), new Sungrass.Seed());
		}

		alchemyDirect("stone-u", 50, new Scroll.ScrollToStone(), new ScrollOfUpgrade());
		ScrollOfIdentify known = new ScrollOfIdentify();
		known.identify();
		alchemyDirect("stone-k", 51, new Scroll.ScrollToStone(), known);
		alchemyDirect("stone-2", 52, new Scroll.ScrollToStone(), new ScrollOfTerror().quantity(2));
		alchemyDirect("stone-n", 53, new Scroll.ScrollToStone(), new MysteryMeat());
		alchemyDirect("stone-two", 54, new Scroll.ScrollToStone(), new ScrollOfRage(), new ScrollOfRage());
		alchemyDirect("seed-two", 55, new Potion.SeedToPotion(), new Sungrass.Seed(), new Sungrass.Seed());
		alchemyDirect("fruit-0", 56, new Blandfruit.CookFruit(), new Blandfruit().quantity(0), new Sungrass.Seed());
		alchemyDirect("bomb-u", 57, new Bomb.EnhanceBomb(), new Bomb(), new PotionOfFrost());
	}

	static void alchemyFind(String tag, long seed, Item... items) throws Exception {
		world();
		ArrayList<Item> ing = new ArrayList<>();
		for (Item i : items) ing.add(i);
		ArrayList<Recipe> found = Recipe.findRecipes(ing);
		line("AF", tag, recipeNames(found));
		for (Recipe r : found) alchemyLine(tag, seed, r, ing);
	}

	static void alchemyDirect(String tag, long seed, Recipe r, Item... items) throws Exception {
		world();
		ArrayList<Item> ing = new ArrayList<>();
		for (Item i : items) ing.add(i);
		alchemyLine(tag, seed, r, ing);
	}

	// test, cost, sample and brew under `seed`, then every ingredient after the brew
	static void alchemyLine(String tag, long seed, Recipe r, ArrayList<Item> ing) throws Exception {
		Random.pushGenerator(seed);
		boolean test = r.testIngredients(ing);
		int cost = r.cost(ing);
		String sample = alchemyState(r.sampleOutput(ing));
		String brewed = alchemyState(r.brew(ing));
		StringBuilder after = new StringBuilder();
		for (Item i : ing) after.append(alchemyState(i)).append(',');
		line("AB", tag, oname(r), test, cost, sample, brewed, after, Dungeon.LimitedDrops.COOKING_HP.count,
				Random.Int(1000));
		Random.popGenerator();
		log("ab" + tag);
	}

	// an item's class (a WndBag.Placeholder as "placeholder"), quantity, name, identified, and a
	// blandfruit's potion
	static String alchemyState(Item i) {
		if (i == null) return "-";
		String cls = i instanceof com.shatteredpixel.shatteredpixeldungeon.windows.WndBag.Placeholder ? "placeholder" : oname(i);
		String potion = i instanceof Blandfruit ? "/" + oname(((Blandfruit) i).potionAttrib) : "";
		return cls + potion + ":" + i.quantity() + ":" + i.name() + ":" + i.isIdentified();
	}

	static final Class<?>[] TRINKETS = { ChaoticCenser.class, CrackedSpyglass.class, DimensionalSundial.class,
			ExoticCrystals.class, EyeOfNewt.class, FerretTuft.class, MimicTooth.class, MossyClump.class,
			ParchmentScrap.class, PetrifiedSeed.class, RatSkull.class, SaltCube.class, ShardOfOblivion.class,
			ThirteenLeafClover.class, TrapMechanism.class, VialOfBlood.class, WondrousResin.class };

	// every hook with no level: the held trinket's (or none)
	static void heldHooks(String tag, Object state) {
		line(tag, state, fb(CrackedSpyglass.extraLootChance()), fb(DimensionalSundial.enemySpawnMultiplierDaytime()),
				fb(DimensionalSundial.enemySpawnMultiplierNighttime()), fb(ExoticCrystals.consumableExoticChance()),
				fb(ExoticCrystals.extraConsumableChance()), fb(EyeOfNewt.visionRangeMultiplier()),
				EyeOfNewt.mindVisionRange(), fb(FerretTuft.evasionMultiplier()), fb(MimicTooth.mimicChanceMultiplier()),
				fb(MimicTooth.ebonyMimicChance()), MimicTooth.stealthyMimics(),
				fb(MossyClump.overrideNormalLevelChance()), fb(ParchmentScrap.enchantChanceMultiplier()),
				fb(ParchmentScrap.curseChanceMultiplier()), fb(PetrifiedSeed.grassLootMultiplier()),
				fb(PetrifiedSeed.stoneInsteadOfSeedChance()), fb(RatSkull.exoticChanceMultiplier()),
				fb(SaltCube.hungerGainMultiplier()), fb(SaltCube.healthRegenMultiplier()),
				fb(ThirteenLeafClover.alterHeroDamageChance()), fb(TrapMechanism.overrideNormalLevelChance()),
				fb(TrapMechanism.revealHiddenTrapChance()), fb(VialOfBlood.totalHealMultiplier()),
				VialOfBlood.maxHealPerTurn(), VialOfBlood.delayBurstHealing(), VialOfBlood.bloodVialLevel(),
				fb(WondrousResin.positiveCurseEffectChance()), fb(WondrousResin.extraCurseEffectChance()),
				ChaoticCenser.averageTurnsUntilGas(), ShardOfOblivion.passiveIDDisabled(),
				fb(ShardOfOblivion.lootChanceMultiplier()));
	}

	// every hook at a given level
	static void levelHooks(int l) {
		line("HL", l, fb(CrackedSpyglass.extraLootChance(l)), fb(DimensionalSundial.enemySpawnMultiplierDaytime(l)),
				fb(DimensionalSundial.enemySpawnMultiplierNighttime(l)), fb(ExoticCrystals.consumableExoticChance(l)),
				fb(ExoticCrystals.extraConsumableChance(l)), fb(EyeOfNewt.visionRangeMultiplier(l)),
				EyeOfNewt.mindVisionRange(l), fb(FerretTuft.evasionMultiplier(l)), fb(MimicTooth.mimicChanceMultiplier(l)),
				fb(MimicTooth.ebonyMimicChance(l)), fb(MossyClump.overrideNormalLevelChance(l)),
				fb(ParchmentScrap.enchantChanceMultiplier(l)), fb(ParchmentScrap.curseChanceMultiplier(l)),
				fb(PetrifiedSeed.grassLootMultiplier(l)), fb(PetrifiedSeed.stoneInsteadOfSeedChance(l)),
				fb(RatSkull.exoticChanceMultiplier(l)), fb(SaltCube.hungerGainMultiplier(l)),
				fb(SaltCube.healthRegenMultiplier(l)), fb(ThirteenLeafClover.alterHeroDamageChance(l)),
				fb(TrapMechanism.overrideNormalLevelChance(l)), fb(TrapMechanism.revealHiddenTrapChance(l)),
				fb(VialOfBlood.totalHealMultiplier(l)), VialOfBlood.maxHealPerTurn(l),
				fb(WondrousResin.positiveCurseEffectChance(l)), fb(WondrousResin.extraCurseEffectChance(l)),
				ChaoticCenser.averageTurnsUntilGas(l), fb(ShardOfOblivion.lootChanceMultiplier(l)));
	}

	static void hooks() throws Exception {
		Dungeon.hero = null;
		heldHooks("HN", "nohero");
		world();
		heldHooks("HN", "none");
		WondrousResin.forcePositive = true;
		line("HF", fb(WondrousResin.positiveCurseEffectChance()), fb(WondrousResin.positiveCurseEffectChance(0)));
		WondrousResin.forcePositive = false;
		for (int l = -2; l <= 4; l++) levelHooks(l);
		for (int l = 0; l <= 3; l++) {
			world();
			for (Class<?> c : TRINKETS) {
				Trinket t = (Trinket) c.getDeclaredConstructor().newInstance();
				t.level(l);
				hold(t);
			}
			heldHooks("HH", l);
		}
		// maxHealPerTurn follows the hero's HT
		for (int ht : new int[] { 1, 20, 37, 100, 999 }) {
			world();
			hero.HT = ht;
			line("HV", ht, VialOfBlood.maxHealPerTurn(), VialOfBlood.maxHealPerTurn(0), VialOfBlood.maxHealPerTurn(1),
					VialOfBlood.maxHealPerTurn(2), VialOfBlood.maxHealPerTurn(3), VialOfBlood.maxHealPerTurn(7));
		}
	}

	static void trinketLines(Trinket t, String st) throws Exception {
		String c = oname(t);
		line("TS", c, st, t.image(), call(t, "upgradeEnergyCost", NONE), t.energyVal(), t.value(), t.isIdentified(),
				t.levelKnown, t.cursedKnown, t.unique, t.stackable, t.isUpgradable(), t.level(), t.buffedLvl(),
				t.defaultAction(), joined(t.actions(hero)));
		line("TN", c, st, esc(t.name()));
		line("TD", c, st, esc(t.desc()));
		line("TI", c, st, esc(t.info()));
		line("TB", c, st, bundle(t));
	}

	static void trinkets() throws Exception {
		for (Class<?> cl : TRINKETS) {
			world();
			Trinket t = (Trinket) cl.getDeclaredConstructor().newInstance();
			trinketLines(t, "u");
			t.identify();
			trinketLines(t, "k");
			for (int l = 1; l <= 3; l++) {
				t.level(l);
				trinketLines(t, "L" + l);
			}
			Bundle b = new Bundle();
			b.put("item", t);
			Item back = (Item) reread(b).get("item");
			line("TR", oname(t), oname(back), back.levelKnown, back.cursedKnown, bundle(back));
			log(oname(t));
		}
		world();
		Trinket p = new Trinket.PlaceHolder();
		trinketLines(p, "p");
		line("TP", p.isSimilar(new RatSkull()), p.isSimilar(new TrinketCatalyst()));
		log("ph");
	}

	// MossyClump's and TrapMechanism's level feelings under run seeds, saved and restored mid-way
	static void feelings() throws Exception {
		for (long seed : new long[] { 1, 2, 42, 5429503678975L }) {
			for (int k = 0; k < 2; k++) {
				world();
				Dungeon.seed = seed;
				Trinket t = k == 0 ? new MossyClump() : new TrapMechanism();
				hold(t);
				StringBuilder s = new StringBuilder();
				for (int i = 0; i < 8; i++) {
					s.append(k == 0 ? MossyClump.getNextFeeling() : TrapMechanism.getNextFeeling()).append(',');
				}
				line("FE", seed, oname(t), s, bundle(t));
				Bundle b = new Bundle();
				b.put("item", t);
				Trinket back = (Trinket) reread(b).get("item");
				hero.belongings.backpack.items.remove(t);
				hold(back);
				StringBuilder r = new StringBuilder();
				for (int i = 0; i < 5; i++) {
					r.append(k == 0 ? MossyClump.getNextFeeling() : TrapMechanism.getNextFeeling()).append(',');
				}
				line("FR", seed, oname(t), r, bundle(back));
			}
		}
		world();
		line("FN", MossyClump.getNextFeeling(), TrapMechanism.getNextFeeling());
	}

	static void clover() {
		for (int seed = 0; seed < 10; seed++) {
			Random.pushGenerator(seed);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 6; i++) s.append(ThirteenLeafClover.alterDamageRoll(3, 9)).append(',');
			s.append(Random.Int(1000));
			Random.popGenerator();
			line("CL", seed, s);
		}
	}

	// the censer's tracker acting with no censer and at each level; produceGas under seeds
	static void censer() throws Exception {
		for (int l = -1; l <= 3; l++) {
			world();
			if (l >= 0) {
				ChaoticCenser c = new ChaoticCenser();
				c.level(l);
				hold(c);
			}
			Random.pushGenerator(70 + l);
			ChaoticCenser.CenserGasTracker tr = Buff.affect(hero, ChaoticCenser.CenserGasTracker.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 12; i++) {
				tr.act();
				s.append(field(tr, "left")).append(':').append(fb(tr.cooldown())).append(',');
			}
			s.append(Random.Int(1000));
			Random.popGenerator();
			line("CT", l, s, bundle(tr));
			ChaoticCenser.CenserGasTracker back = new ChaoticCenser.CenserGasTracker();
			Bundle b = new Bundle();
			tr.storeInBundle(b);
			back.restoreFromBundle(reread(b));
			line("CR", l, field(back, "left"));
			log("ct" + l);
		}
		int[] targets = { 5 + 9 * W, 12 + 3 * W, 9 + 12 * W, 2 + 2 * W };
		for (int l = 0; l <= 3; l++) {
			for (int ti = 0; ti < targets.length; ti++) {
				for (int seed = 0; seed < 5; seed++) {
					world();
					seeAll();
					ChaoticCenser c = new ChaoticCenser();
					c.level(l);
					hold(c);
					TChar t = tchar(Char.Alignment.ENEMY, targets[ti]);
					t.sprite.parent = null;
					Random.pushGenerator(seed * 10 + l);
					boolean made = (Boolean) call(ChaoticCenser.class, "produceGas", new Class<?>[] { Char.class }, t);
					ChaoticCenser.GasSpewer sp = hero.buff(ChaoticCenser.GasSpewer.class);
					String spew = sp == null ? "-"
							: field(sp, "targetCell") + ":" + field(sp, "gasQuantity") + ":" + fb(sp.cooldown()) + ":"
									+ name((Class<?>) field(sp, "gasType"));
					int after = Random.Int(1000);
					Random.popGenerator();
					line("CG", l, ti, seed, made, spew, after);
					LOG.clear();
				}
			}
		}
	}

	static void shard() throws Exception {
		for (int l = -1; l <= 3; l++) {
			for (int worn = 0; worn <= 4; worn++) {
				world();
				if (l >= 0) {
					ShardOfOblivion s = new ShardOfOblivion();
					s.level(l);
					hold(s);
				}
				if (worn >= 1) hero.belongings.weapon = new WornShortsword();
				if (worn >= 2) hero.belongings.armor = new LeatherArmor();
				if (worn >= 3) Buff.prolong(hero, ShardOfOblivion.WandUseTracker.class, ShardOfOblivion.WandUseTracker.DURATION);
				if (worn >= 4) {
					Buff.prolong(hero, ShardOfOblivion.ThrownUseTracker.class, ShardOfOblivion.ThrownUseTracker.DURATION);
					hero.belongings.ring = new com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy();
				}
				line("SL", l, worn, fb(ShardOfOblivion.lootChanceMultiplier()), ShardOfOblivion.passiveIDDisabled());
			}
		}
		world();
		ShardOfOblivion.WandUseTracker w = Buff.prolong(hero, ShardOfOblivion.WandUseTracker.class, 50f);
		ShardOfOblivion.ThrownUseTracker th = Buff.prolong(hero, ShardOfOblivion.ThrownUseTracker.class, 20f);
		line("SB", fb(w.iconFadePercent()), fb(th.iconFadePercent()), w.type, th.type, bundle(w));
		// the identify selector, on items not ready to be identified
		setStatic(Item.class, "curUser", hero);
		WornShortsword ws = new WornShortsword();
		LeatherArmor la = new LeatherArmor();
		line("SS", esc(ShardOfOblivion.identifySelector.textPrompt()),
				ShardOfOblivion.identifySelector.itemSelectable(ws), ShardOfOblivion.identifySelector.itemSelectable(new Torch()));
		ShardOfOblivion.identifySelector.onSelect(ws);
		ShardOfOblivion.identifySelector.onSelect(la);
		ShardOfOblivion.identifySelector.onSelect(null);
		line("SI", ws.isIdentified(), la.isIdentified());
		log("ss");
	}

	static String itemState(Item i) {
		return i == null ? "-" : oname(i) + ":" + i.quantity() + ":" + i.level() + ":" + i.levelKnown + ":" + i.cursed;
	}

	static String recipeNames(ArrayList<Recipe> rs) {
		StringBuilder s = new StringBuilder();
		for (Recipe r : rs) s.append(oname(r)).append(',');
		return s.toString();
	}

	// one recipe case: the recipes found, then for each its cost, sample output and brew
	static void recipeCase(String tag, Item... items) throws Exception {
		world();
		ArrayList<Item> ing = new ArrayList<>();
		for (Item i : items) ing.add(i);
		ArrayList<Recipe> found = Recipe.findRecipes(ing);
		StringBuilder use = new StringBuilder();
		for (Item i : items) use.append(Recipe.usableInRecipe(i)).append(',');
		line("RF", tag, recipeNames(found), use);
		for (Recipe r : found) {
			Item sample = r.sampleOutput(ing);
			String brewed;
			if (r instanceof TrinketCatalyst.Recipe) {
				brewed = "skip"; // opens WndTrinket, which needs a scene
			} else {
				Item b = r.brew(ing);
				brewed = itemState(b) + ";" + itemState(ing.get(0));
			}
			line("RB", tag, oname(r), r.cost(ing), itemState(sample), brewed);
		}
		log("rc" + tag);
	}

	static void recipes() throws Exception {
		CrackedSpyglass s0 = new CrackedSpyglass();
		recipeCase("t0", s0);
		MossyClump m2 = new MossyClump();
		m2.level(2);
		recipeCase("t2", m2);
		ParchmentScrap p3 = new ParchmentScrap();
		p3.level(3);
		recipeCase("t3", p3);
		recipeCase("cata", new TrinketCatalyst());
		WandOfMagicMissile w = new WandOfMagicMissile();
		w.cursedKnown = true;
		recipeCase("wu", w);
		WandOfMagicMissile wk = new WandOfMagicMissile();
		wk.identify();
		wk.level(2);
		wk.resinBonus = 1;
		recipeCase("wk", wk);
		WandOfMagicMissile wc = new WandOfMagicMissile();
		wc.cursedKnown = true;
		wc.cursed = true;
		recipeCase("wc", wc);
		for (int q = 1; q <= 3; q++) {
			ThrowingKnife k = new ThrowingKnife();
			k.cursedKnown = true;
			k.quantity(q);
			recipeCase("ku" + q, k);
			ThrowingKnife kk = new ThrowingKnife();
			kk.identify();
			kk.level(q - 1);
			kk.quantity(q);
			kk.damage(17f * q);
			recipeCase("kk" + q, kk);
		}
		Dart d = new Dart();
		d.identify();
		d.quantity(5);
		recipeCase("dart", d);
		recipeCase("two", new CrackedSpyglass(), new MossyClump());
		recipeCase("torch", new Torch());
	}

	static final Class<?>[] ITEMS = { Amulet.class, Ankh.class, ArcaneResin.class, EnergyCrystal.class,
			Honeypot.class, Honeypot.ShatteredPot.class, KingsCrown.class, LiquidMetal.class, LostBackpack.class,
			Stylus.class, TengusMask.class, Torch.class, CeremonialCandle.class, CorpseDust.class, DarkGold.class,
			DwarfToken.class, Embers.class, EscapeCrystal.class, GooBlob.class, ImpStatue.class, MetalShard.class,
			Pickaxe.class, VaultBeacon.class, TrinketCatalyst.class, TrinketCatalyst.RandomTrinket.class };

	static void itemLines(Item i, String st) {
		String c = oname(i);
		line("IS", c, st, i.image(), i.value(), i.energyVal(), i.isIdentified(), i.isUpgradable(), i.unique,
				i.stackable, i.bones, i.levelKnown, i.cursed, i.cursedKnown, i.quantity(), i.defaultAction(),
				joined(i.actions(hero)), i.usesTargeting);
		line("IN", c, st, esc(i.name()));
		line("ID", c, st, esc(i.desc()));
		line("II", c, st, esc(i.info()));
		try {
			line("IB", c, st, bundle(i));
		} catch (Throwable t) {
			line("IB", c, st, "EX");
		}
	}

	static void items() throws Exception {
		for (Class<?> cl : ITEMS) {
			world();
			Item i = (Item) cl.getDeclaredConstructor().newInstance();
			itemLines(i, "n");
			i.quantity(3);
			itemLines(i, "q3");
			log(oname(i));
		}
		world();
		Ankh a = new Ankh();
		a.bless();
		itemLines(a, "blessed");
		Bundle b = new Bundle();
		b.put("item", a);
		line("IR", ((Ankh) reread(b).get("item")).isBlessed());
		CeremonialCandle cc = new CeremonialCandle();
		cc.aflame = true;
		itemLines(cc, "aflame");
		itemLines(new EnergyCrystal(9), "e9");
		Pickaxe p = new Pickaxe();
		for (int l = 0; l <= 3; l++) {
			p.level(l);
			line("PK", l, p.STRReq(), p.STRReq(l), p.min(), p.max(), esc(p.abilityInfo()), p.upgradeAbilityStat(l),
					esc(p.info()));
		}
		log("items");
	}

	static String heroState() {
		return hero.HP + "/" + hero.HT + ":" + fb(hero.cooldown()) + ":" + Dungeon.energy + ":" + Dungeon.gold + ":"
				+ hero.belongings.backpack.items.size() + ":" + hero.viewDistance;
	}

	// every bee's potPos:holder (H for the hero), sorted
	static String potBees() {
		ArrayList<String> out = new ArrayList<>();
		for (Char c : Actor.chars()) {
			if (c instanceof com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee) {
				com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee bee = (com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee) c;
				out.add(bee.potPos() + ":" + (bee.potHolderID() == hero.id() ? "H" : String.valueOf(bee.potHolderID())));
			}
		}
		java.util.Collections.sort(out);
		return String.join(",", out);
	}

	static void selectOn(Item holder, Item target) throws Exception {
		Object sel = field(holder, "itemSelector");
		((com.shatteredpixel.shatteredpixeldungeon.windows.WndBag.ItemSelector) sel).onSelect(target);
	}

	static String knife(ThrowingKnife k) {
		return k.quantity() + ":" + fb(k.durabilityLeft());
	}

	static void effects() throws Exception {
		// EnergyCrystal picked up
		world();
		new EnergyCrystal(7).doPickUp(hero, hero.pos);
		line("XE", heroState());
		log("xe");

		// Torch lit
		world();
		Random.pushGenerator(5);
		Torch t = new Torch();
		t.quantity(2);
		t.collect(hero.belongings.backpack);
		t.execute(hero, Torch.AC_LIGHT);
		Light light = hero.buff(Light.class);
		line("XT", heroState(), t.quantity(), light == null ? "-" : fb(light.cooldown()), Random.Int(1000));
		Random.popGenerator();
		log("xt");

		// Ankh blessed with a full waterskin
		world();
		Random.pushGenerator(6);
		Waterskin ws = new Waterskin();
		setField(ws, "volume", 20);
		ws.collect(hero.belongings.backpack);
		Ankh a = new Ankh();
		a.collect(hero.belongings.backpack);
		line("XA", joined(a.actions(hero)));
		a.execute(hero, Ankh.AC_BLESS);
		line("XA", a.isBlessed(), field(ws, "volume"), heroState(), joined(a.actions(hero)), Random.Int(1000));
		Random.popGenerator();
		log("xa");

		// ArcaneResin on wands
		int[][] resinCases = { { 1, 5 }, { 1, 1 }, { 3, 9 }, { 0, 1 }, { 2, 3 } };
		for (int[] rc : resinCases) {
			world();
			Random.pushGenerator(7);
			ArcaneResin r = new ArcaneResin();
			r.quantity(rc[1]);
			r.collect(hero.belongings.backpack);
			WandOfMagicMissile w = new WandOfMagicMissile();
			w.identify();
			w.level(rc[0]);
			w.collect(hero.belongings.backpack);
			setStatic(Item.class, "curUser", hero);
			selectOn(r, w);
			line("XR", rc[0], rc[1], r.quantity(), hero.belongings.backpack.items.contains(r), w.resinBonus,
					w.curCharges, w.level(), heroState(), Random.Int(1000));
			Random.popGenerator();
			log("xr" + rc[0] + "_" + rc[1]);
		}

		// LiquidMetal on thrown weapons: {knife quantity, damage taken, metal, knife level}
		int[][] metalCases = { { 3, 50, 20, 0 }, { 3, 50, 2, 0 }, { 2, 0, 20, 0 }, { 2, 0, 1, 0 }, { 3, 0, 20, 0 },
				{ 3, 99, 40, 1 }, { 1, 30, 100, 2 } };
		for (int[] mc : metalCases) {
			world();
			Random.pushGenerator(8);
			LiquidMetal m = new LiquidMetal();
			m.quantity(mc[2]);
			m.collect(hero.belongings.backpack);
			ThrowingKnife k = new ThrowingKnife();
			k.identify();
			k.level(mc[3]);
			k.quantity(mc[0]);
			k.damage(mc[1]);
			setStatic(Item.class, "curUser", hero);
			String before = knife(k);
			selectOn(m, k);
			line("XM", mc[0], mc[1], mc[2], mc[3], before, knife(k), m.quantity(),
					hero.belongings.backpack.items.contains(m), Random.Int(1000));
			Random.popGenerator();
			log("xm" + mc[0] + "_" + mc[1] + "_" + mc[2] + "_" + mc[3]);
		}

		// Stylus on armor: unknown curse, cursed, then inscribed under seeds
		for (int seed = 0; seed < 6; seed++) {
			world();
			Random.pushGenerator(seed);
			Stylus s = new Stylus();
			s.quantity(2);
			s.collect(hero.belongings.backpack);
			LeatherArmor arm = new LeatherArmor();
			setStatic(Item.class, "curUser", hero);
			selectOn(s, arm);
			arm.cursedKnown = true;
			arm.cursed = seed == 1;
			selectOn(s, arm);
			line("XS", seed, s.quantity(), oname(arm.glyph), heroState(), Random.Int(1000));
			Random.popGenerator();
			log("xs" + seed);
		}

		// Honeypot shattered on a free cell and on a char
		for (int k = 0; k < 2; k++) {
			for (int seed = 0; seed < 3; seed++) {
				world();
				Random.pushGenerator(seed);
				int cell = 7 + 7 * W;
				if (k == 1) tchar(Char.Alignment.ENEMY, cell);
				String res;
				try {
					res = oname(new Honeypot().shatter(hero, cell));
				} catch (Throwable e) {
					res = "EX";
				}
				StringBuilder bees = new StringBuilder();
				for (Mob mob : level.mobs) {
					com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee bee = (com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee) mob;
					bees.append(bee.pos).append(':').append(bee.potPos()).append(':').append(bee.potHolderID()).append(':')
							.append(bee.HP).append(':').append(bee.HT).append(':').append(bee.alignment).append(',');
				}
				line("XH", k, seed, res, bees, Random.Int(1000));
				Random.popGenerator();
				LOG.clear();
			}
		}

		// ShatteredPot of quantity 1 to 3 with three enemy bees around it: picked up (the one-argument
		// overload the hero's pickup uses), dropped, moved and destroyed; then an allied bee, which
		// the pot never binds. Actor.chars() is a HashSet, so the bees are printed as a sorted list
		// of potPos:holder (H for the hero), which does not depend on which bees were found first.
		for (int q = 1; q <= 4; q++) {
			world();
			int at = hero.pos;
			int n = q == 4 ? 1 : 3;
			for (int b = 0; b < n; b++) {
				com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee bee = new com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee();
				bee.spawn(1);
				bee.pos = 3 + b + 3 * W;
				if (q == 4) bee.alignment = Char.Alignment.ALLY;
				bee.setPotInfo(at, null);
				Actor.add(bee);
			}
			Honeypot.ShatteredPot pot = new Honeypot.ShatteredPot();
			pot.quantity(q == 4 ? 1 : q);
			boolean picked = pot.doPickUp(hero);
			line("XP", q, "pickup", picked, potBees());
			pot.dropPot(hero, 9 + 9 * W);
			line("XP", q, "drop", potBees());
			pot.movePot(9 + 9 * W, 10 + 9 * W);
			line("XP", q, "move", potBees());
			pot.destroyPot(10 + 9 * W);
			line("XP", q, "destroy", potBees());
			log("xp" + q);
		}

		// CorpseDust picked up: the spawner's power until its first wraith
		world();
		seeAll();
		Random.pushGenerator(9);
		CorpseDust dust = new CorpseDust();
		dust.doPickUp(hero, hero.pos);
		CorpseDust.DustGhostSpawner sp = hero.buff(CorpseDust.DustGhostSpawner.class);
		StringBuilder pw = new StringBuilder();
		String ex = "-";
		for (int i = 0; i < 6 && level.mobs.isEmpty(); i++) {
			try {
				sp.act();
			} catch (Throwable e) {
				ex = "EX";
			}
			pw.append(field(sp, "spawnPower")).append(',');
		}
		StringBuilder wr = new StringBuilder();
		for (Mob mob : level.mobs) wr.append(oname(mob)).append(':').append(mob.pos).append(',');
		line("XD", pw, ex, wr);
		Random.popGenerator();
		log("xd");
		CorpseDust.DustGhostSpawner s2 = new CorpseDust.DustGhostSpawner();
		setField(s2, "spawnPower", 3);
		Bundle sb = new Bundle();
		s2.storeInBundle(sb);
		CorpseDust.DustGhostSpawner s3 = new CorpseDust.DustGhostSpawner();
		s3.restoreFromBundle(reread(sb));
		line("XDB", sb, field(s3, "spawnPower"), s3.revivePersists);

		// TengusMask chosen
		world();
		Random.pushGenerator(10);
		TengusMask mask = new TengusMask();
		mask.collect(hero.belongings.backpack);
		setStatic(Item.class, "curUser", hero);
		mask.choose(HeroSubClass.GLADIATOR);
		line("XK", hero.subClass, hero.talents.size(), hero.talents.get(2).size(), heroState(), Random.Int(1000));
		Random.popGenerator();
		log("xk");

		// Amulet picked up the first time
		world();
		Statistics.amuletObtained = false;
		new Amulet().doPickUp(hero, hero.pos);
		line("XY", Statistics.amuletObtained, heroState());
		log("xy");

		// DwarfToken picked up with no quest
		world();
		new DwarfToken().doPickUp(hero, hero.pos);
		line("XW", heroState());
		log("xw");

		// EscapeCrystal storing the hero's belongings and giving them back
		world();
		WornShortsword sword = new WornShortsword();
		sword.collect(hero.belongings.backpack);
		new Torch().collect(hero.belongings.backpack);
		Dungeon.gold = 123;
		Dungeon.energy = 45;
		EscapeCrystal crystal = new EscapeCrystal();
		crystal.storeHeroBelongings(hero);
		line("XC", "stored", heroState(), bundle(crystal));
		Bundle cb = new Bundle();
		cb.put("item", crystal);
		EscapeCrystal back = (EscapeCrystal) reread(cb).get("item");
		back.restoreHeroBelongings(hero, new DarkGold());
		StringBuilder inv = new StringBuilder();
		for (Item i : hero.belongings.backpack.items) inv.append(itemState(i)).append(',');
		line("XC", "restored", heroState(), inv, back.storedItems == null);
		log("xc");
	}

}
