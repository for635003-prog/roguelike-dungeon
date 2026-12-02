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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.LiquidMetal;
import com.shatteredpixel.shatteredpixeldungeon.items.Recipe;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.Embers;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.MetalShard;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.*;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.*;
import com.shatteredpixel.shatteredpixeldungeon.items.spells.*;
import com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfBlink;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.WornDartTrap;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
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
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

// Prints what the original's exotic scrolls and spells give, for tests/spec/scrolls_spells.spec.luau,
// which makes the same calls on the port. The original is the build of tools/oracle/levelgen
// (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-scrolls-spells.sh > tests/fixtures/scrolls_spells.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// Headless there is no scene and no level: the hero's sprite is RecSprite (as ConsumablesOracle's),
// which records what the items ask of it. The effects run here are the ones that need neither:
// Recycle under seeds, MagicalInfusion.upgradeItem, WildEnergy.affectTarget and
// BeaconOfReturning.setBeacon. The targeted spells that read the level (PhaseShift, TelekineticGrab,
// ReclaimTrap), CurseInfusion (its first line bursts a CellEmitter, which needs the scene),
// UnstableSpell's cast and the exotic scrolls' doRead (they read scrolls and windows that need the
// scene) are compared by their fields, text, values, saves and recipes only.
public class ScrollsSpellsOracle {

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

	static String esc(String s) {
		if (s == null) return "null";
		return s.replace("\\", "\\\\").replace("\n", "\\n");
	}

	static int fb(float f) {
		return Float.floatToIntBits(f);
	}

	static Object field(Object o, String n) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field f = c.getDeclaredField(n);
				f.setAccessible(true);
				return f.get(o);
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(n);
	}

	static void setField(Object o, String n, Object v) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field f = c.getDeclaredField(n);
				f.setAccessible(true);
				f.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(n);
	}

	// a protected or private method, as the original's own code calls it
	static Object call(Object o, String n, Class<?>[] types, Object... args) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				java.lang.reflect.Method m = c.getDeclaredMethod(n, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchMethodException(n);
	}

	// the log since the last call, one EL line each; Badges' announcements are left out, as
	// ConsumablesOracle leaves them out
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

	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			parent = new Group();
			// SpellSprite.show and Transmuting.show return at once for a sprite that is not visible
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
		public void turnTo(int from, int to) {
		}

		@Override
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("scrolls-spells-profile");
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
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					LOG.add("glog " + text);
					return false;
				}
			});

			// GLog's own listener prints every message to the console: keep them out of the fixture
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

	static final Class<?>[] EXOTICS = { ScrollOfAntiMagic.class, ScrollOfChallenge.class, ScrollOfDivination.class,
			ScrollOfDread.class, ScrollOfEnchantment.class, ScrollOfForesight.class, ScrollOfMetamorphosis.class,
			ScrollOfMysticalEnergy.class, ScrollOfPassage.class, ScrollOfPrismaticImage.class,
			ScrollOfPsionicBlast.class, ScrollOfSirensSong.class };
	static final Class<?>[] SPELLS = { BeaconOfReturning.class, CurseInfusion.class, MagicalInfusion.class,
			PhaseShift.class, ReclaimTrap.class, Recycle.class, SummonElemental.class, TelekineticGrab.class,
			UnstableSpell.class, WildEnergy.class };

	static Hero hero;

	static Hero newHero(int pos) {
		Actor.clear();
		Hero h = new Hero();
		h.sprite = new RecSprite();
		h.pos = pos;
		Dungeon.hero = h;
		h.belongings.backpack.items.clear();
		Actor.add(h);
		return h;
	}

	static void labels(long seed) {
		Random.pushGenerator(seed);
		Scroll.initLabels();
		Potion.initColors();
		Random.popGenerator();
	}

	static void run() throws Exception {
		Statistics.reset();
		Notes.reset();
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		Dungeon.challenges = 0;
		Dungeon.depth = 1;
		Dungeon.branch = 0;

		maps();
		stats();
		states();
		recipes();
		recycle();
		infusion();
		wildEnergy();
		beacon();
	}

	// ---------- ExoticScroll's maps, in their order ----------

	static void maps() {
		for (Map.Entry<Class<? extends Scroll>, Class<? extends ExoticScroll>> e : ExoticScroll.regToExo.entrySet()) {
			line("RE", name(e.getKey()), name(e.getValue()));
		}
		for (Map.Entry<Class<? extends ExoticScroll>, Class<? extends Scroll>> e : ExoticScroll.exoToReg.entrySet()) {
			line("ER", name(e.getKey()), name(e.getValue()));
		}
	}

	// ---------- every class: fields, value, text, save ----------

	static void stat(Item it, String state) throws Exception {
		String c = name(it.getClass());
		String tf = Integer.toString(fb((Float) field(it, "talentFactor")));
		String tc = Integer.toString(fb((Float) field(it, "talentChance")));
		ItemSprite.Glowing g = it.glowing();
		line("S", c, state, it.image(), it.icon, it.stackable, it.defaultAction(), it.unique, it.bones,
				it.isUpgradable(), it.isIdentified(), tf, tc, it.value(), it.energyVal(),
				g == null ? "-" : g.color + "/" + fb(g.period));
		line("SA", c, state, String.join(",", it.actions(hero)));
		line("SN", c, state, esc(it.name()));
		line("SD", c, state, esc(it.desc()));
		line("SI", c, state, esc(it.info()));
		Bundle b = new Bundle();
		b.put("item", it);
		line("SB", c, state, b.toString());
	}

	static void stats() throws Exception {
		hero = newHero(0);
		labels(6);
		for (Class<?> c : EXOTICS) {
			Item it = (Item) c.newInstance();
			it.quantity(3);
			stat(it, "u");
			it.identify();
			stat(it, "k");
		}
		// an anonymous exotic is always known
		labels(6);
		ScrollOfDread anon = new ScrollOfDread();
		anon.anonymize();
		stat(anon, "a");
		for (Class<?> c : SPELLS) {
			Item it = (Item) c.newInstance();
			it.quantity(3);
			stat(it, "k");
		}
		// values and energy at every quantity a recipe gives
		for (Class<?> c : SPELLS) {
			for (int q : new int[] { 1, 2, 4, 5, 6, 7, 8, 11, 12, 13 }) {
				Item it = (Item) c.newInstance();
				it.quantity(q);
				line("V", name(c), q, it.value(), it.energyVal());
			}
		}
		for (Class<?> c : EXOTICS) {
			Item it = (Item) c.newInstance();
			it.quantity(2);
			line("V", name(c), 2, it.value(), it.energyVal());
		}
	}

	// ---------- the states the text, glow and save depend on ----------

	static void states() throws Exception {
		// a beacon with its tracker on the hero
		hero = newHero(0);
		BeaconOfReturning b = new BeaconOfReturning();
		hero.belongings.backpack.items.add(b);
		BeaconOfReturning.BeaconTracker t = Buff.affect(hero, BeaconOfReturning.BeaconTracker.class);
		t.returnDepth = 3;
		t.returnBranch = 0;
		t.returnPos = 77;
		stat(b, "tracked");
		Bundle tb = new Bundle();
		tb.put("buff", t);
		line("BB", "BeaconTracker", tb.toString());
		Bundle back = new Bundle();
		back.put("buff", t);
		BeaconOfReturning.BeaconTracker t2 = (BeaconOfReturning.BeaconTracker) back.get("buff");
		line("RT", "BeaconTracker", t2.returnDepth, t2.returnBranch, t2.returnPos);

		// a pre-v3.3.0 beacon: the destination on the item
		hero = newHero(0);
		BeaconOfReturning old = new BeaconOfReturning();
		old.returnDepth = 4;
		old.returnBranch = 1;
		old.returnPos = 12;
		stat(old, "legacy");
		Bundle ob = new Bundle();
		ob.put("item", old);
		BeaconOfReturning old2 = (BeaconOfReturning) ob.get("item");
		line("RT", "BeaconOfReturning", old2.returnDepth, old2.returnBranch, old2.returnPos);
		BeaconOfReturning unset = (BeaconOfReturning) ((Bundle) bundleOf(new BeaconOfReturning())).get("item");
		line("RT", "BeaconOfReturning", unset.returnDepth, unset.returnBranch, unset.returnPos);

		// a reclaim trap holding a trap
		hero = newHero(0);
		ReclaimTrap r = new ReclaimTrap();
		hero.belongings.backpack.items.add(r);
		ReclaimTrap.ReclaimedTrap rt = Buff.affect(hero, ReclaimTrap.ReclaimedTrap.class);
		setField(rt, "trap", WornDartTrap.class);
		stat(r, "trap");
		Bundle rb = new Bundle();
		rb.put("buff", rt);
		line("BB", "ReclaimedTrap", rb.toString());
		Bundle rback = new Bundle();
		rback.put("buff", rt);
		line("RT", "ReclaimedTrap", name((Class<?>) field(rback.get("buff"), "trap")));

		// a summon elemental imbued with each item, as a save brings it back
		hero = newHero(0);
		for (String e : new String[] { "AllyNewBornElemental", "FireElemental", "FrostElemental", "ShockElemental",
				"ChaosElemental" }) {
			Bundle sb = bundleOf(new SummonElemental());
			sb.getBundle("item").put("summon_class",
					Class.forName("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Elemental$" + e));
			stat((Item) sb.get("item"), e);
		}
	}

	static Bundle bundleOf(Item it) {
		Bundle b = new Bundle();
		b.put("item", it);
		return b;
	}

	// ---------- recipes: which match, their cost and output, and what brewing leaves ----------

	static Item of(Class<?> c, int q) throws Exception {
		Item it = (Item) c.newInstance();
		it.quantity(q);
		if (it instanceof Scroll) it.identify();
		return it;
	}

	static void recipe(String tag, Object... spec) throws Exception {
		ArrayList<Item> ing = new ArrayList<>();
		for (int i = 0; i < spec.length; i += 2) ing.add(of((Class<?>) spec[i], (Integer) spec[i + 1]));
		ArrayList<Recipe> found = Recipe.findRecipes(ing);
		for (Recipe r : found) {
			Item s = r.sampleOutput(ing);
			line("R", tag, name(r.getClass()), r.cost(ing), name(s.getClass()), s.quantity());
		}
		if (found.isEmpty()) line("R", tag, "-");
		// what brewing the last match gives, and what is left of the ingredients
		for (Recipe r : found) {
			// ScrollToStone's brew asks Game for the scene (another package's recipe, checked there)
			if (r instanceof Scroll.ScrollToStone) continue;
			ArrayList<Item> fresh = new ArrayList<>();
			for (int i = 0; i < spec.length; i += 2) fresh.add(of((Class<?>) spec[i], (Integer) spec[i + 1]));
			Item o = r.brew(fresh);
			StringBuilder left = new StringBuilder();
			for (Item i : fresh) left.append(i.quantity()).append(',');
			line("RB", tag, name(r.getClass()), name(o.getClass()), o.quantity(), left);
		}
	}

	static void recipes() throws Exception {
		hero = newHero(0);
		labels(6);
		for (Class<?> c : Generator.Category.SCROLL.classes) {
			recipe(name(c), c, 1);
			recipe(name(c) + "x2", c, 2);
		}
		for (Class<?> c : EXOTICS) recipe(name(c), c, 1);
		recipe("metal10", LiquidMetal.class, 10);
		recipe("metal9", LiquidMetal.class, 9);
		recipe("metal25", LiquidMetal.class, 25);
		recipe("embers", Embers.class, 1);
		recipe("curse", ScrollOfRemoveCurse.class, 1, MetalShard.class, 1);
		recipe("reclaim", ScrollOfMagicMapping.class, 1, MetalShard.class, 1);
		recipe("wild", ScrollOfRecharging.class, 1, MetalShard.class, 1);
		recipe("wild2", ScrollOfRecharging.class, 2, MetalShard.class, 3);
		recipe("shardfirst", MetalShard.class, 1, ScrollOfRecharging.class, 1);
		recipe("unstable", ScrollOfIdentify.class, 1, StoneOfBlink.class, 1);
		recipe("unstable_exo", ScrollOfDivination.class, 1, StoneOfBlink.class, 1);
		recipe("unstable_rev", StoneOfBlink.class, 2, ScrollOfTerror.class, 1);
		recipe("two_stones", StoneOfBlink.class, 1, StoneOfBlink.class, 1);
		recipe("potion_stone", PotionOfHealing.class, 1, StoneOfBlink.class, 1);
	}

	// ---------- effects that need no level and no scene ----------

	static void setStatic(Class<?> c, String n, Object v) throws Exception {
		Field f = c.getDeclaredField(n);
		f.setAccessible(true);
		f.set(null, v);
	}

	static String pack() {
		StringBuilder s = new StringBuilder();
		for (Item i : hero.belongings.backpack.items) {
			s.append(name(i.getClass())).append('x').append(i.quantity()).append(',');
		}
		return s.toString();
	}

	static String npe(Runnable r) {
		try {
			r.run();
			return "ok";
		} catch (NullPointerException e) {
			// GameScene's statics reach for the missing cell selector, after the last line of logic
			return "npe";
		}
	}

	static void recycle() throws Exception {
		Class<?>[] sources = { ScrollOfIdentify.class, ScrollOfDivination.class, PotionOfHealing.class,
				Sungrass.Seed.class, StoneOfBlink.class };
		for (long seed : new long[] { 1, 2, 3, 42, 77 }) {
			for (Class<?> c : sources) {
				hero = newHero(0);
				labels(6);
				Recycle rc = new Recycle();
				rc.quantity(2);
				hero.belongings.backpack.items.add(rc);
				Item src = of(c, 1);
				hero.belongings.backpack.items.add(src);
				setStatic(Item.class, "curUser", hero);
				setStatic(Item.class, "curItem", rc);
				LOG.clear();
				Random.pushGenerator(seed);
				Generator.fullReset();
				String end = npe(() -> {
					try {
						call(rc, "onItemSelected", new Class<?>[] { Item.class }, src);
					} catch (java.lang.reflect.InvocationTargetException e) {
						if (e.getCause() instanceof NullPointerException) throw (NullPointerException) e.getCause();
						throw new RuntimeException(e.getCause());
					} catch (Exception e) {
						throw new RuntimeException(e);
					}
				});
				int next = Random.Int(1000);
				Random.popGenerator();
				line("RC", seed, name(c), end, next, pack());
				log("RC" + seed + name(c));
			}
		}
	}

	static void infusion() throws Exception {
		for (long seed : new long[] { 1, 5 }) {
			hero = newHero(0);
			Statistics.upgradesUsed = 0;
			setStatic(Item.class, "curUser", hero);
			MagicalInfusion mi = new MagicalInfusion();
			WornShortsword w = new WornShortsword();
			w.identify();
			ClothArmor a = new ClothArmor();
			a.identify();
			a.cursed = true;
			LOG.clear();
			Random.pushGenerator(seed);
			Item rw = mi.upgradeItem(w);
			Item ra = mi.upgradeItem(a);
			int next = Random.Int(1000);
			Random.popGenerator();
			line("MI", seed, name(rw.getClass()), rw.level(), rw.cursed, name(ra.getClass()), ra.level(), ra.cursed,
					Statistics.upgradesUsed, next);
			log("MI" + seed);
		}
	}

	static void wildEnergy() throws Exception {
		for (long seed : new long[] { 1, 9 }) {
			hero = newHero(0);
			WildEnergy we = new WildEnergy();
			we.quantity(2);
			hero.belongings.backpack.items.add(we);
			setStatic(Item.class, "curUser", hero);
			setStatic(Item.class, "curItem", we);
			LOG.clear();
			Random.pushGenerator(seed);
			call(we, "affectTarget",
					new Class<?>[] { com.shatteredpixel.shatteredpixeldungeon.mechanics.Ballistica.class, Hero.class },
					null, hero);
			int next = Random.Int(1000);
			Random.popGenerator();
			Buff rech = hero.buff(com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Recharging.class);
			Buff art = hero.buff(com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ArtifactRecharge.class);
			line("WE", seed, fb(rech.cooldown()), fb((Float) field(art, "left")), field(art, "ignoreHornOfPlenty"),
					we.quantity(), fb((Float) field(hero, "time")), next, pack());
			log("WE" + seed);
		}
	}

	static void beacon() throws Exception {
		hero = newHero(55);
		Dungeon.depth = 2;
		Dungeon.branch = 0;
		Notes.reset();
		BeaconOfReturning b = new BeaconOfReturning();
		hero.belongings.backpack.items.add(b);
		setStatic(Item.class, "curUser", hero);
		LOG.clear();
		call(b, "setBeacon", new Class<?>[] { Hero.class }, hero);
		BeaconOfReturning.BeaconTracker t = hero.buff(BeaconOfReturning.BeaconTracker.class);
		line("BC", 1, t.returnDepth, t.returnBranch, t.returnPos, fb((Float) field(hero, "time")),
				Notes.getRecords(Notes.LandmarkRecord.class).size());
		log("BC1");
		hero.pos = 60;
		Dungeon.depth = 3;
		call(b, "setBeacon", new Class<?>[] { Hero.class }, hero);
		t = hero.buff(BeaconOfReturning.BeaconTracker.class);
		line("BC", 2, t.returnDepth, t.returnBranch, t.returnPos, fb((Float) field(hero, "time")),
				Notes.getRecords(Notes.LandmarkRecord.class).size());
		log("BC2");
		stat(b, "set");
		Dungeon.depth = 1;
	}
}
