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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Cripple;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Haste;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.*;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.*;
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
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

// Prints what the original's thrown weapons and darts give, for tests/spec/missiles.spec.luau,
// which makes the same calls on the port. The original is the build of tools/oracle/levelgen
// (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-missiles.sh > tests/fixtures/missiles.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// The world is a 16x16 SewerLevel of empty floor walled round, with a new Hero standing in a corner
// who is never the attacker (Hero and its talents belong to the hero package). Attackers and
// defenders are TChar, a plain Char; their sprite is RecSprite, which records the status texts the
// items and buffs show. Not reached headless: the throw itself (Item.cast needs MissileSprite and
// the scene), HeavyBoomerang's return (a MissileSprite), ForceCube's blast (WandOfBlastWave's
// effect), the Lightning of ShockingDart (the defender's sprite has no parent there), the
// tipping and cleaning windows, and everything that needs a Crossbow, a Mob or the hero as the
// attacker (surprise attacks, charged shots).
public class MissilesOracle {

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

	static void log(String tag) {
		for (String l : LOG) line("EL", tag, esc(l));
		LOG.clear();
	}

	public static class RecSprite extends CharSprite {
		public RecSprite(boolean withParent) {
			super();
			parent = withParent ? new Group() : null;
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
		public void place(int cell) {
			LOG.add("place " + cell);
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
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("missiles-profile");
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

	static final Class<?>[] CLASSES = { ThrowingStone.class, ThrowingKnife.class, ThrowingSpike.class,
			FishingSpear.class, ThrowingClub.class, Shuriken.class, ThrowingSpear.class, Kunai.class, Bolas.class,
			Javelin.class, Tomahawk.class, HeavyBoomerang.class, Trident.class, ThrowingHammer.class,
			ForceCube.class, Dart.class, AdrenalineDart.class, BlindingDart.class, ChillingDart.class,
			CleansingDart.class, DisplacingDart.class, HealingDart.class, HolyDart.class, IncendiaryDart.class,
			ParalyticDart.class, PoisonDart.class, RotDart.class, ShockingDart.class };

	static final long SET_ID = 77777777777L;

	static final int W = 16, H = 16;
	static final int HERO_POS = 13 + 13 * W, A_POS = 2 + 2 * W, D_POS = 3 + 2 * W;

	static Hero hero;
	static SewerLevel level;

	// a fresh world: the level, the hero, nothing else acting
	static void world() throws Exception {
		Actor.clear();
		Actor.resetNextID();
		Dungeon.depth = 1;
		Dungeon.branch = 0;
		Dungeon.challenges = 0;
		Dungeon.quickslot.reset();
		Statistics.reset();
		Notes.reset();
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
		lv.buildFlagMaps();
		lv.cleanWalls();
		for (int i = 0; i < lv.length(); i++) lv.heroFOV[i] = true;
		level = lv;
		Dungeon.level = lv;
		hero = new Hero();
		hero.pos = HERO_POS;
		Dungeon.hero = hero;
		Actor.add(hero);
		setStatic(Item.class, "curUser", null);
		setStatic(Item.class, "curItem", null);
		setStatic(Dart.class, "bow", null);
		TippedDart.lostDarts = 0;
		LOG.clear();
	}

	static void setStatic(Class<?> c, String n, Object v) throws Exception {
		Field f = c.getDeclaredField(n);
		f.setAccessible(true);
		f.set(null, v);
	}

	static TChar tchar(Char.Alignment a, int pos, boolean withParent) {
		TChar c = new TChar(a);
		c.pos = pos;
		c.sprite = new RecSprite(withParent);
		Actor.add(c);
		return c;
	}

	static MissileWeapon make(Class<?> c) {
		MissileWeapon w = (MissileWeapon) Reflection.newInstance(c);
		if (!(w instanceof Dart)) w.setID = SET_ID;
		return w;
	}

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

	static void run() throws Exception {
		Dungeon.hero = null;
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		for (Field f : ItemSpriteSheet.class.getFields()) {
			if (f.getType() == int.class) line("IS", f.getName(), f.getInt(null));
		}
		line("BI", "THROWN_WEP", BuffIndicator.THROWN_WEP);
		stats();
		castDelays();
		randoms();
		rolls();
		tipped();
		merges();
		durability();
		procs();
		shuriken();
		boomerang();
		oddNumbers();
	}

	// ---------- the roundings the cases above never reach: odd levels, odd damage, odd prices ----------

	static void oddNumbers() throws Exception {
		// Tomahawk's bleed by level: minBleed is 3 + lvl/2f, a half at odd levels
		world();
		Tomahawk t = (Tomahawk) make(Tomahawk.class);
		for (int lvl = 0; lvl <= 5; lvl++) {
			line("XB", lvl, fb(t.minBleed(lvl)), fb(t.maxBleed(lvl)));
		}
		// identified at odd levels: the bleed, the stats text rounding it, and a proc's Bleeding
		for (int lvl : new int[] { 1, 3 }) {
			for (long seed = 1; seed <= 3; seed++) {
				world();
				TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
				TChar d = tchar(Char.Alignment.ENEMY, D_POS, false);
				Tomahawk w = (Tomahawk) make(Tomahawk.class);
				w.level(lvl);
				w.identify();
				line("XS", lvl, seed, fb(w.minBleed()), fb(w.maxBleed()), esc(w.statsInfo()));
				Random.pushGenerator(seed);
				int r = w.proc(a, d, 10);
				int next = Random.Int(1000);
				Random.popGenerator();
				line("XP", lvl, seed, r, d.HP, next);
				for (Buff b : d.buffs()) {
					Bundle bb = new Bundle();
					bb.put("b", b);
					line("XPB", lvl, seed, name(b.getClass()), bb.toString());
				}
			}
		}
		// ForceCube halves the damage to allies with int division
		for (String kind : new String[] { "ally", "enemy" }) {
			for (int dmg : new int[] { 0, 1, 3, 7, 9, 11 }) {
				world();
				TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
				TChar d = tchar(kind.equals("ally") ? Char.Alignment.ALLY : Char.Alignment.ENEMY, D_POS, false);
				MissileWeapon w = make(ForceCube.class);
				Random.pushGenerator(1);
				int r = w.proc(a, d, dmg);
				int next = Random.Int(1000);
				Random.popGenerator();
				line("XF", kind, dmg, r, d.HP, next);
			}
		}
		// Dart's half price, Math.round(x/2f), on stacks whose full price is odd
		for (int q : new int[] { 1, 3, 5 }) {
			world();
			MissileWeapon u = make(Dart.class);
			u.quantity(q);
			MissileWeapon k = make(Dart.class);
			k.quantity(q);
			k.identify();
			MissileWeapon up = make(Dart.class);
			up.quantity(q);
			up.identify();
			up.upgrade();
			MissileWeapon c = make(Dart.class);
			c.quantity(q);
			c.cursed = true;
			c.cursedKnown = true;
			line("XV", q, u.value(), k.value(), up.value(), c.value());
		}
	}

	// ---------- every class: fields, numbers by level, value, text, save and actions ----------

	static void statLines(MissileWeapon w, String c, String st) throws Exception {
		line("SV", c, st, w.value());
		line("SN", c, st, esc(w.name()));
		line("ST", c, st, esc(w.title()));
		line("SI", c, st, esc(w.info()));
		Bundle b = new Bundle();
		b.put("item", w);
		line("SB", c, st, b.toString());
		line("SA", c, st, String.join(",", w.actions(hero)));
	}

	static void stats() throws Exception {
		for (Class<?> cl : CLASSES) {
			world();
			MissileWeapon w = make(cl);
			String c = name(cl);
			line("S", c, w.image(), field(w, "hitSound"), fb((Float) field(w, "hitSoundPitch")), w.tier,
					fb((Float) field(w, "baseUses")), field(w, "sticky"), w.bones, w.stackable, w.levelKnown,
					w.cursedKnown, w.usesTargeting, w.defaultQuantity(), w.quantity(), w.isUpgradable(),
					w.isIdentified(), w.defaultAction(), fb(w.durabilityLeft()),
					field(w, "useRoundingInDurabilityCalc"), fb(w.pickupDelay()));
			for (int lvl = 0; lvl <= 4; lvl++) {
				line("SL", c, lvl, w.min(lvl), w.max(lvl), w.STRReq(lvl), fb(w.durabilityPerUse(lvl)));
			}
			line("SM", c, w.min(), w.max(), w.STRReq(), fb(w.durabilityPerUse()));
			statLines(w, c, "u");
			w.identify();
			statLines(w, c, "k");
			w.upgrade();
			w.upgrade();
			statLines(w, c, "up");
			MissileWeapon cw = make(cl);
			cw.quantity(1);
			cw.cursed = true;
			cw.cursedKnown = true;
			statLines(cw, c, "c");
			log("S " + c);
		}
	}

	// ---------- castDelay at a character and at an empty cell ----------

	static void castDelays() throws Exception {
		for (Class<?> cl : CLASSES) {
			world();
			TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
			tchar(Char.Alignment.ENEMY, D_POS, false);
			MissileWeapon w = make(cl);
			line("CD", name(cl), fb(w.castDelay(a, D_POS)), fb(w.castDelay(a, D_POS + W)));
		}
	}

	// ---------- random(): level, curse and enchantment under seeds ----------

	static void randoms() throws Exception {
		for (Class<?> cl : CLASSES) {
			world();
			for (long seed = 1; seed <= 12; seed++) {
				MissileWeapon w = make(cl);
				Random.pushGenerator(seed);
				w.random();
				int next = Random.Int(1000);
				Random.popGenerator();
				line("R", name(cl), seed, w.level(), w.cursed,
						w.enchantment == null ? "-" : name(w.enchantment.getClass()), w.quantity(), next);
			}
		}
	}

	// ---------- damageRoll with an owner that is not the hero ----------

	static void rolls() throws Exception {
		for (Class<?> cl : CLASSES) {
			world();
			TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
			for (int lvl : new int[] { 0, 3 }) {
				MissileWeapon w = make(cl);
				w.level(lvl);
				Random.pushGenerator(lvl * 100 + 7);
				StringBuilder r = new StringBuilder();
				for (int i = 0; i < 6; i++) {
					if (i > 0) r.append(',');
					r.append(w.damageRoll(a));
				}
				Random.popGenerator();
				line("DR", name(cl), lvl, r);
			}
		}
	}

	// ---------- TippedDart.getTipped for every seed, randomTipped under seeds ----------

	static void tipped() throws Exception {
		world();
		for (Class<?> sc : Generator.Category.SEED.classes) {
			Plant.Seed s = (Plant.Seed) Reflection.newInstance(sc);
			for (int q = 1; q <= 3; q++) {
				TippedDart d = TippedDart.getTipped(s, q);
				line("T", name(sc), name(d.getClass()), d.quantity(), esc(d.name()), d.value());
			}
		}
		for (long seed = 1; seed <= 16; seed++) {
			Random.pushGenerator(seed);
			TippedDart d = TippedDart.randomTipped(2);
			int next = Random.Int(1000);
			Random.popGenerator();
			line("TR", seed, name(d.getClass()), d.quantity(), next);
		}
	}

	// ---------- merging two stacks: quantity, durability and the darts lost ----------

	static void merges() throws Exception {
		float[][] pairs = { { 30, 40 }, { 80, 90 }, { 100, 100 }, { 10, 100 } };
		for (Class<?> cl : new Class<?>[] { PoisonDart.class, RotDart.class, Dart.class, Javelin.class }) {
			for (float[] p : pairs) {
				world();
				MissileWeapon a = make(cl);
				MissileWeapon b = make(cl);
				a.quantity(2);
				b.quantity(2);
				setField(a, "durability", p[0]);
				setField(b, "durability", p[1]);
				a.merge(b);
				line("M", name(cl), fb(p[0]), fb(p[1]), a.quantity(), b.quantity(), fb(a.durabilityLeft()),
						TippedDart.lostDarts);
			}
		}
	}

	// ---------- decrementDurability, throw after throw ----------

	static void durability() throws Exception {
		for (Class<?> cl : CLASSES) {
			world();
			MissileWeapon w = make(cl);
			StringBuilder r = new StringBuilder();
			for (int i = 0; i < 8; i++) {
				call(w, "decrementDurability", new Class<?>[0]);
				if (i > 0) r.append(',');
				r.append(fb(w.durabilityLeft()));
			}
			line("DU", name(cl), r);
			log("DU " + name(cl));
		}
	}

	// ---------- proc on a defender: the damage returned, the defender and its buffs ----------

	// the defenders each class meets; "buffed" carries Bless, Haste and Cripple first
	static String[] kinds(Class<?> cl) {
		if (cl == HolyDart.class) return new String[] { "enemy", "ally", "undead" };
		if (cl == RotDart.class) return new String[] { "enemy", "ally", "boss" };
		if (cl == ChillingDart.class) return new String[] { "enemy", "ally", "water" };
		// an ally is cleansed by PotionOfCleansing, an exotic potion not ported yet
		if (cl == CleansingDart.class) return new String[] { "enemy", "buffed" };
		return new String[] { "enemy", "ally" };
	}

	// the defender's sprite: none where the original needs the scene for a sprite (Poison's splash,
	// ShockingDart's Lightning), one with a parent where the defender is moved (ScrollOfTeleportation
	// adds a tweener to it), a recorder otherwise
	static String spriteKind(Class<?> cl) {
		if (cl == PoisonDart.class || cl == ShockingDart.class) return "none";
		if (cl == DisplacingDart.class) return "parent";
		return "rec";
	}

	static void procs() throws Exception {
		for (Class<?> cl : CLASSES) {
			String c = name(cl);
			for (String kind : kinds(cl)) {
				for (long seed = 1; seed <= 2; seed++) {
					world();
					TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
					TChar d = tchar(kind.equals("ally") ? Char.Alignment.ALLY : Char.Alignment.ENEMY, D_POS,
							spriteKind(cl).equals("parent"));
					if (spriteKind(cl).equals("none")) d.sprite = null;
					if (kind.equals("undead")) d.prop(Char.Property.UNDEAD);
					if (kind.equals("boss")) d.prop(Char.Property.BOSS);
					if (kind.equals("water")) level.water[D_POS] = true;
					// CellEmitter (the scene) bursts where a teleported character stood in view
					if (cl == DisplacingDart.class) level.heroFOV[D_POS] = false;
					if (kind.equals("buffed")) {
						Buff.affect(d, Bless.class, 10f);
						Buff.affect(d, Haste.class, 5f);
						Buff.prolong(d, Cripple.class, 3f);
					}
					LOG.clear();
					MissileWeapon w = make(cl);
					Random.pushGenerator(seed);
					int r = w.proc(a, d, 10);
					int next = Random.Int(1000);
					Random.popGenerator();
					line("P", c, kind, seed, r, d.HP, d.pos, d.isAlive(), next);
					for (Buff b : d.buffs()) {
						Bundle bb = new Bundle();
						bb.put("b", b);
						line("PB", c, kind, seed, name(b.getClass()), bb.toString());
					}
					log("P " + c + " " + kind + " " + seed);
				}
			}
		}
	}

	// ---------- Shuriken's instant throws ----------

	static void shuriken() throws Exception {
		world();
		TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
		tchar(Char.Alignment.ENEMY, D_POS, false);
		Shuriken s = (Shuriken) make(Shuriken.class);
		line("SH", "none", fb(s.castDelay(a, D_POS)), fb(s.castDelay(a, D_POS + W)));
		Buff.affect(a, Shuriken.ShurikenInstantTracker.class, Shuriken.ShurikenInstantTracker.DURATION - 1);
		Shuriken.ShurikenInstantTracker t = a.buff(Shuriken.ShurikenInstantTracker.class);
		line("SH", "tracked", fb(s.castDelay(a, D_POS)), fb(s.castDelay(a, D_POS + W)), t.icon(),
				fb(t.iconFadePercent()), fb(t.cooldown()));
		Bundle b = new Bundle();
		b.put("b", t);
		line("SHB", b.toString());
	}

	// ---------- HeavyBoomerang: CircleBack counting down, saved and restored ----------

	static void boomerang() throws Exception {
		world();
		TChar a = tchar(Char.Alignment.ALLY, A_POS, false);
		TChar d = tchar(Char.Alignment.ENEMY, D_POS, false);
		HeavyBoomerang hb = (HeavyBoomerang) make(HeavyBoomerang.class);
		line("CB", "plain", fb(hb.pickupDelay()));
		setField(hb, "circlingBack", true);
		line("CB", "circling", fb(hb.pickupDelay()),
				fb((Float) call(hb, "adjacentAccFactor", new Class<?>[] { Char.class, Char.class }, a, d)));
		setField(hb, "circlingBack", false);
		HeavyBoomerang.CircleBack cb = Buff.append(hero, HeavyBoomerang.CircleBack.class);
		cb.setup(hb, 40, HERO_POS, 1, 0);
		for (int i = 0; i < 3; i++) {
			boolean r = cb.act();
			line("CB", "act", r, field(cb, "left"), fb(cb.cooldown()));
		}
		Dungeon.depth = 2;
		boolean r = cb.act();
		line("CB", "away", r, field(cb, "left"), fb(cb.cooldown()));
		Dungeon.depth = 1;
		Bundle b = new Bundle();
		b.put("b", cb);
		line("CBB", b.toString());
		HeavyBoomerang.CircleBack back = new HeavyBoomerang.CircleBack();
		back.restoreFromBundle(b.getBundle("b"));
		HeavyBoomerang got = (HeavyBoomerang) field(back, "boomerang");
		line("CB", "restored", back.returnPos(), back.activeDepth(), field(back, "thrownPos"),
				field(back, "returnBranch"), field(back, "left"), name(got.getClass()), got.setID);
	}
}
