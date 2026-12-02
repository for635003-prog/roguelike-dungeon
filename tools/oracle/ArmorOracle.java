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
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Daze;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hex;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.Waterskin;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.*;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.*;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.*;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.*;
import com.shatteredpixel.shatteredpixeldungeon.items.journal.*;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.*;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfIdentify;
import com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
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
import java.util.Collections;
import java.util.List;

// Prints what the original's armor, glyphs, curses, keys, bags and journal pages give, for
// tests/spec/armor.spec.luau, glyphs.spec.luau and armor_misc.spec.luau, which make the same calls
// on the port. The original is the build of tools/oracle/levelgen (../spd-reference compiled
// unchanged, run headless on JDK 17):
//   bash tools/oracle/run-armor.sh > tests/fixtures/armor.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// The world is a 16x16 SewerLevel of empty floor walled round, with a new Hero (a Rogue, 10
// strength, no talents) in a corner; local badges are reset in each world. Glyph procs run
// between two TChars (plain Chars with a fixed attack and defence skill) whose sprite is
// RecSprite, which records status texts and hands out new Emitters.
//
// Not reached headless: CellEmitter (GameScene.emitter() is null with no scene), so Entanglement
// and Overgrowth throw a NullPointerException after their effect and the line says EX;
// AntiEntropy's Freezing reaches it only on cells the hero sees, so its cases see none.
// Displacement's teleport needs the camera, so its defender is immovable and the teleport refuses
// it. Also out of reach: WandOfBlastWave's push of Repulsion (an actor that only acts with a
// sprite), the windows of ClassArmor and Armor.doEquip, ClassArmor's abilities, Multiplicity's
// MirrorImage (the hero branch; MirrorImage is not ported yet) and the new mob's appearance
// (ScrollOfTeleportation.appear needs its sprite, so the spawn line says EX after the mob is on
// the level). The interface size is set to 0 (mobile) for Guidebook, as the headless original has
// no screen.
public class ArmorOracle {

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

	static String gname(Armor.Glyph g) {
		return g == null ? "-" : name(g.getClass());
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
		public int acc = 10, def = 10;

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
			return acc;
		}

		@Override
		public int defenseSkill(Char enemy) {
			return def;
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("armor-profile");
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

	static final Class<?>[] ARMORS = { ClothArmor.class, LeatherArmor.class, MailArmor.class, ScaleArmor.class,
			PlateArmor.class, WarriorArmor.class, MageArmor.class, RogueArmor.class, HuntressArmor.class,
			DuelistArmor.class, ClericArmor.class };

	static final Class<?>[] TIERS = { ClothArmor.class, LeatherArmor.class, MailArmor.class, ScaleArmor.class,
			PlateArmor.class };

	static final Class<?>[] GLYPHS = { Obfuscation.class, Swiftness.class, Viscosity.class, Potential.class,
			Brimstone.class, Stone.class, Entanglement.class, Repulsion.class, Camouflage.class, Flow.class,
			Affection.class, AntiMagic.class, Thorns.class, AntiEntropy.class, Corrosion.class, Displacement.class,
			Metabolism.class, Multiplicity.class, Stench.class, Overgrowth.class, Bulk.class };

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
		Document.unload();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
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
		hero.sprite = new RecSprite(false);
		Dungeon.hero = hero;
		Actor.add(hero);
		setStatic(Item.class, "curUser", null);
		setStatic(Item.class, "curItem", null);
		LOG.clear();
	}

	static void setStatic(Class<?> c, String n, Object v) throws Exception {
		Field f = c.getDeclaredField(n);
		f.setAccessible(true);
		f.set(null, v);
	}

	static TChar tchar(Char.Alignment a, int pos) {
		TChar c = new TChar(a);
		c.pos = pos;
		c.sprite = new RecSprite(false);
		Actor.add(c);
		return c;
	}

	static Armor make(Class<?> c) {
		return (Armor) Reflection.newInstance(c);
	}

	static void run() throws Exception {
		Dungeon.hero = null;
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		for (Field f : ItemSpriteSheet.class.getFields()) {
			if (f.getType() == int.class) line("IS", f.getName(), f.getInt(null));
		}
		line("BI", "DEFERRED", BuffIndicator.DEFERRED);
		stats();
		evasion();
		classUpgrade();
		randoms();
		inscribes();
		upgrades();
		glyphNames();
		procs();
		multiplicity();
		heroProcs();
		statics();
		viscosity();
		stone();
		keys();
		bags();
		journal();
	}

	// ---------- every armor: fields, numbers by level, value, text, save and actions ----------

	static void statLines(Armor a, String c, String st) throws Exception {
		line("ASM", c, st, a.level(), a.DRMin(), a.DRMax(), a.STRReq());
		line("AV", c, st, a.value());
		line("AN", c, st, esc(a.name()));
		line("AT", c, st, esc(a.title()));
		line("AI", c, st, esc(a.info()));
		line("AB", c, st, bundle(a));
		line("AA", c, st, String.join(",", a.actions(hero)));
		line("AS", c, st, esc(a.status()));
	}

	static void stats() throws Exception {
		for (Class<?> cl : ARMORS) {
			world();
			Armor a = make(cl);
			String c = name(cl);
			line("A", c, a.image(), a.tier, a.bones, a.levelKnown, a.cursedKnown, a.unique, a.stackable,
					a.defaultAction(), a.isUpgradable(), a.isIdentified());
			for (int lvl = 0; lvl <= 12; lvl++) {
				line("AL", c, lvl, a.DRMin(lvl), a.DRMax(lvl), a.STRReq(lvl));
			}
			line("AM", c, a.DRMin(), a.DRMax(), a.STRReq());
			statLines(a, c, "u");
			a.identify();
			statLines(a, c, "k");
			a.upgrade();
			a.upgrade();
			statLines(a, c, "up");

			a = make(cl);
			a.cursed = true;
			a.cursedKnown = true;
			statLines(a, c, "c");

			a = make(cl);
			a.inscribe(new Swiftness());
			a.identify();
			statLines(a, c, "g");

			a = make(cl);
			a.inscribe(new Bulk());
			a.cursed = true;
			a.cursedKnown = true;
			statLines(a, c, "cg");

			a = make(cl);
			a.inscribe(new Bulk());
			a.cursed = true;
			a.cursedKnown = false;
			statLines(a, c, "cgu");

			a = make(cl);
			a.augment = Armor.Augment.EVASION;
			a.identify();
			statLines(a, c, "ev");

			a = make(cl);
			a.augment = Armor.Augment.DEFENSE;
			a.identify();
			statLines(a, c, "df");

			a = make(cl);
			a.inscribe(new Bulk());
			a.cursed = true;
			a.curseInfusionBonus = true;
			a.masteryPotionBonus = true;
			a.level(7);
			a.identify();
			statLines(a, c, "ci");

			a = make(cl);
			a.glyphHardened = true;
			a.identify();
			statLines(a, c, "hd");
			log("A " + c);
		}
	}

	// ---------- evasion and speed factors: the hero at three strengths and another char ----------

	static void evasion() throws Exception {
		for (Class<?> cl : ARMORS) {
			world();
			TChar t = tchar(Char.Alignment.ALLY, A_POS);
			for (int lvl : new int[] { 0, 3 }) {
				for (Armor.Augment aug : Armor.Augment.values()) {
					Armor a = make(cl);
					a.level(lvl);
					a.augment = aug;
					for (int str : new int[] { 8, 10, 13 }) {
						hero.STR = str;
						line("AE", name(cl), lvl, aug.name(), "h" + str, fb(a.evasionFactor(hero, 10f)),
								fb(a.speedFactor(hero, 1f)));
					}
					line("AE", name(cl), lvl, aug.name(), "t", fb(a.evasionFactor(t, 10f)), fb(a.speedFactor(t, 1f)));
				}
			}
		}
	}

	// ---------- ClassArmor.upgrade for every hero class ----------

	static void classUpgrade() throws Exception {
		for (HeroClass hc : HeroClass.values()) {
			world();
			hero.heroClass = hc;
			MailArmor m = new MailArmor();
			m.level(2);
			m.inscribe(new Thorns());
			m.augment = Armor.Augment.DEFENSE;
			m.glyphHardened = true;
			m.identify();
			ClassArmor ca = ClassArmor.upgrade(hero, m);
			line("CU", hc.name(), name(ca.getClass()), ca.level(), ca.tier, ca.augment.name(), gname(ca.glyph),
					ca.glyphHardened, ca.cursed, ca.levelKnown, ca.cursedKnown, fb(ca.charge), esc(ca.status()),
					ca.value());
			line("CUB", hc.name(), bundle(ca));
			line("CUN", hc.name(), esc(ca.name()), esc(ca.info()));
		}
		world();
		hero.heroClass = HeroClass.WARRIOR;
		ScaleArmor s = new ScaleArmor();
		s.level(1);
		s.inscribe(new Stench());
		s.cursed = true;
		ClassArmor ca = ClassArmor.upgrade(hero, s);
		line("CV", name(ca.getClass()), ca.level(), ca.tier, gname(ca.glyph), ca.cursed, ca.levelKnown,
				ca.cursedKnown, esc(ca.name()), esc(ca.info()));
		line("CVB", bundle(ca));
		log("CU");
	}

	// ---------- random(), inscribe() and upgrade() draws under seeds ----------

	static void randoms() throws Exception {
		for (Class<?> cl : TIERS) {
			world();
			for (long seed = 1; seed <= 20; seed++) {
				Armor a = make(cl);
				Random.pushGenerator(seed);
				a.random();
				int next = Random.Int(1000);
				Random.popGenerator();
				line("R", name(cl), seed, a.level(), a.cursed, gname(a.glyph), next);
			}
		}
	}

	@SuppressWarnings("unchecked")
	static void inscribes() throws Exception {
		world();
		for (long seed = 1; seed <= 20; seed++) {
			Armor a = new LeatherArmor();
			Random.pushGenerator(seed);
			a.inscribe();
			String g1 = gname(a.glyph);
			a.inscribe();
			String g2 = gname(a.glyph);
			String g3 = gname(Armor.Glyph.randomCurse());
			String g4 = gname(Armor.Glyph.random(Swiftness.class, Flow.class));
			String g5 = gname(Armor.Glyph.randomRare(Affection.class, AntiMagic.class, Thorns.class));
			String g6 = gname(Armor.Glyph.randomCurse(Bulk.class));
			int next = Random.Int(1000);
			Random.popGenerator();
			line("RI", seed, g1, g2, g3, g4, g5, g6, next);
		}
	}

	static void upgrades() throws Exception {
		for (String kind : new String[] { "good", "curse", "hard", "none", "plain" }) {
			world();
			for (int lvl = 2; lvl <= 9; lvl++) {
				for (long seed = 1; seed <= 4; seed++) {
					Armor a = new LeatherArmor();
					a.level(lvl);
					if (kind.equals("good") || kind.equals("hard")) a.inscribe(new Swiftness());
					if (kind.equals("hard")) a.glyphHardened = true;
					if (kind.equals("curse")) {
						a.inscribe(new AntiEntropy());
						a.cursed = true;
					}
					Random.pushGenerator(seed);
					if (kind.equals("none")) a.upgrade(true);
					else a.upgrade();
					int next = Random.Int(1000);
					Random.popGenerator();
					line("RU", kind, lvl, seed, a.level(), gname(a.glyph), a.glyphHardened, a.cursed, next);
				}
			}
		}
	}

	static void glyphNames() throws Exception {
		for (Class<?> cl : GLYPHS) {
			Armor.Glyph g = (Armor.Glyph) Reflection.newInstance(cl);
			line("GN", name(cl), esc(g.name()), esc(g.name("Foo")), esc(g.desc()), g.curse());
		}
		List<String> names = new ArrayList<>();
		for (Class<?> c : AntiMagic.RESISTS) names.add(c.getName().replaceAll("^.*\\.", ""));
		Collections.sort(names);
		line("GR", names.size(), String.join(",", names));
	}

	// ---------- glyph procs between two chars, under seeds ----------

	static void charLines(String tag, String who, Char ch) {
		for (Buff b : ch.buffs()) line(tag + "B", who, name(b.getClass()), bundle(b));
	}

	static void procs() throws Exception {
		for (Class<?> cl : GLYPHS) {
			for (int lvl : new int[] { 0, 3 }) {
				for (long seed = 1; seed <= 40; seed++) {
					world();
					TChar att, def;
					if (cl == Multiplicity.class) {
						// boxed in by walls and chars, so no mob is spawned
						def = tchar(Char.Alignment.ALLY, 1 + W);
						att = tchar(Char.Alignment.ENEMY, 2 + W);
						tchar(Char.Alignment.ENEMY, 1 + 2 * W);
						tchar(Char.Alignment.ENEMY, 2 + 2 * W);
					} else {
						att = tchar(Char.Alignment.ENEMY, A_POS);
						def = tchar(Char.Alignment.ALLY, D_POS);
					}
					if (cl == Displacement.class) {
						// an immovable defender: the teleport (ScrollOfTeleportation's) refuses it
						def.prop(Char.Property.IMMOVABLE);
					}
					if (cl == AntiEntropy.class) {
						// unseen cells: Freezing.affect then reaches no CellEmitter
						for (int i = 0; i < level.length(); i++) level.heroFOV[i] = false;
					}
					Armor a = new LeatherArmor();
					a.level(lvl);
					Armor.Glyph g = (Armor.Glyph) Reflection.newInstance(cl);
					Random.pushGenerator(seed);
					String r;
					try {
						r = Integer.toString(g.proc(a, att, def, 10));
					} catch (NullPointerException e) {
						r = "EX";
					}
					int next = Random.Int(1000);
					Random.popGenerator();
					String tag = name(cl) + " " + lvl + " " + seed;
					line("GP", tag, r, att.HP, att.pos, def.HP, def.pos, next);
					charLines("GP", tag + " a", att);
					charLines("GP", tag + " d", def);
					Blob gas = level.blobs.get(ToxicGas.class);
					if (gas != null) line("GPG", tag, gas.volume, gas.cur[def.pos]);
					for (com.shatteredpixel.shatteredpixeldungeon.plants.Plant p : level.plants.valueList()) {
						line("GPP", tag, name(p.getClass()), p.pos);
					}
					log("GP " + tag);
				}
			}
		}
	}

	// Multiplicity's spawn, with two free cells beside the defender (a TChar, so never the hero's
	// MirrorImage, whose class is not ported yet): against a Rat it duplicates the Rat, against a
	// TChar (not a Mob) the level makes a mob from its rotation. GameScene.add puts the mob on the
	// level (there is no scene), then ScrollOfTeleportation.appear meets the new mob's missing
	// sprite and throws: the line says EX.
	static void multiplicity() throws Exception {
		for (String kind : new String[] { "rat", "tchar" }) {
			for (long seed = 1; seed <= 200; seed++) {
				world();
				TChar def = tchar(Char.Alignment.ALLY, 1 + W);
				Char att;
				if (kind.equals("rat")) {
					com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat rat =
							new com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat();
					rat.pos = 2 + W;
					rat.HP = 3;
					rat.sprite = new RecSprite(false);
					Actor.add(rat);
					att = rat;
				} else {
					att = tchar(Char.Alignment.ENEMY, 2 + W);
				}
				Armor a = new LeatherArmor();
				Armor.Glyph g = new Multiplicity();
				Random.pushGenerator(seed);
				String r;
				try {
					r = Integer.toString(g.proc(a, att, def, 10));
				} catch (NullPointerException e) {
					r = "EX";
				}
				int next = Random.Int(1000);
				Random.popGenerator();
				String tag = kind + " " + seed;
				line("GM", tag, r, att.HP, def.HP, level.mobs.size(), next);
				for (com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob m : level.mobs) {
					line("GMM", tag, name(m.getClass()), m.pos, m.HP, m.HT, m.alignment, name(m.state.getClass()));
					charLines("GM", tag + " m", m);
				}
			}
		}
	}

	// the glyphs that act only for the hero, with the hero as defender
	static void heroProcs() throws Exception {
		for (Class<?> cl : new Class<?>[] { Potential.class, Metabolism.class, Thorns.class, Affection.class }) {
			for (long seed = 1; seed <= 30; seed++) {
				world();
				hero.HP = 5;
				TChar att = tchar(Char.Alignment.ENEMY, HERO_POS - 1);
				Armor a = new LeatherArmor();
				Armor.Glyph g = (Armor.Glyph) Reflection.newInstance(cl);
				Random.pushGenerator(seed);
				int r = g.proc(a, att, hero, 10);
				int next = Random.Int(1000);
				Random.popGenerator();
				String tag = name(cl) + " " + seed;
				line("GH", tag, r, att.HP, hero.HP, next);
				charLines("GH", tag + " a", att);
				charLines("GH", tag + " h", hero);
				log("GH " + tag);
			}
		}
	}

	// ---------- the glyphs' static helpers ----------

	static void statics() throws Exception {
		world();
		TChar t = tchar(Char.Alignment.ALLY, A_POS);
		for (int lvl = -1; lvl <= 5; lvl++) {
			for (long seed = 1; seed <= 3; seed++) {
				Random.pushGenerator(seed);
				int v = AntiMagic.drRoll(t, lvl);
				int next = Random.Int(1000);
				Random.popGenerator();
				line("SD", lvl, seed, v, next);
			}
			line("SO", lvl, fb(Obfuscation.stealthBoost(t, lvl)));
		}
		for (String place : new String[] { "alone", "near", "far" }) {
			for (boolean vis : new boolean[] { false, true }) {
				for (int lvl : new int[] { -1, 0, 3, 7 }) {
					world();
					TChar o = tchar(Char.Alignment.ALLY, A_POS);
					o.sprite.visible = vis;
					if (place.equals("near")) tchar(Char.Alignment.ENEMY, A_POS + 2);
					if (place.equals("far")) tchar(Char.Alignment.ENEMY, 12 + 12 * W);
					Random.pushGenerator(lvl + 10);
					float v = Swiftness.speedBoost(o, lvl);
					int next = Random.Int(1000);
					Random.popGenerator();
					line("SS", place, vis, lvl, fb(v), next);
				}
			}
		}
		for (boolean vis : new boolean[] { false, true }) {
			for (int lvl : new int[] { -1, 0, 1, 4 }) {
				world();
				TChar o = tchar(Char.Alignment.ALLY, A_POS);
				o.sprite.visible = vis;
				com.shatteredpixel.shatteredpixeldungeon.levels.Level.set(A_POS, Terrain.WATER);
				Random.pushGenerator(lvl + 20);
				float wet = Flow.speedBoost(o, lvl);
				o.pos = A_POS + W;
				Flow.FlowTracker ft = o.buff(Flow.FlowTracker.class);
				float tracked = Flow.speedBoost(o, lvl);
				if (ft != null) ft.detach();
				float dry = Flow.speedBoost(o, lvl);
				int next = Random.Int(1000);
				Random.popGenerator();
				line("SF", vis, lvl, fb(wet), fb(tracked), fb(dry), ft == null ? "-" : bundle(ft), next);
			}
		}
		for (int terrain : new int[] { Terrain.EMPTY, Terrain.DOOR, Terrain.OPEN_DOOR }) {
			for (int lvl : new int[] { -1, 0, 2 }) {
				world();
				TChar o = tchar(Char.Alignment.ALLY, A_POS);
				com.shatteredpixel.shatteredpixeldungeon.levels.Level.set(A_POS, terrain);
				line("SB", terrain, lvl, fb(Bulk.speedBoost(o, lvl)));
			}
		}
		for (int lvl : new int[] { -1, 0, 1, 4 }) {
			world();
			TChar o = tchar(Char.Alignment.ALLY, A_POS);
			Camouflage.activate(o, lvl);
			Buff inv = o.buff(com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Invisibility.class);
			line("SC", lvl, inv == null ? "-" : bundle(inv));
		}
	}

	// ---------- Viscosity: deferring damage, and the deferred damage acting ----------

	static void viscosity() throws Exception {
		for (int lvl = 0; lvl <= 4; lvl++) {
			for (int dmg : new int[] { 0, 1, 3, 10, 17 }) {
				world();
				TChar t = tchar(Char.Alignment.ALLY, A_POS);
				Viscosity.ViscosityTracker vt = Buff.affect(t, Viscosity.ViscosityTracker.class);
				setField(vt, "level", lvl);
				int r = vt.deferDamage(dmg);
				Viscosity.DeferedDamage dd = t.buff(Viscosity.DeferedDamage.class);
				line("VD", lvl, dmg, r, dd == null ? "-" : bundle(dd));
				log("VD " + lvl + " " + dmg);
			}
		}
		world();
		TChar t = tchar(Char.Alignment.ALLY, A_POS);
		Viscosity.DeferedDamage dd = Buff.affect(t, Viscosity.DeferedDamage.class);
		dd.extend(25);
		dd.extend(3.5f);
		line("VX", esc(dd.desc()), dd.iconTextDisplay(), dd.icon(), dd.totalIncomingDMG(), bundle(dd));
		for (int i = 0; i < 6; i++) {
			dd.act();
			line("VA", i, t.HP, field(dd, "damage"), t.buff(Viscosity.DeferedDamage.class) != null);
		}
		log("VA");
	}

	// ---------- Stone: the hit chance turned into damage ----------

	static void stone() throws Exception {
		int[][] skills = { { 10, 10 }, { 20, 5 }, { 5, 20 }, { 0, 0 }, { 12, 0 }, { -3, 4 } };
		for (int[] s : skills) {
			for (int dmg : new int[] { 1, 7, 10, 33 }) {
				for (String variant : new String[] { "none", "bless", "hex", "daze" }) {
					world();
					TChar a = tchar(Char.Alignment.ENEMY, A_POS);
					TChar d = tchar(Char.Alignment.ALLY, D_POS);
					a.acc = s[0];
					d.def = s[1];
					if (variant.equals("bless")) Buff.affect(a, Bless.class, 5f);
					if (variant.equals("hex")) Buff.affect(d, Hex.class, 5f);
					if (variant.equals("daze")) {
						Buff.affect(a, Daze.class, 5f);
						Buff.affect(d, Bless.class, 5f);
					}
					int r = new Stone().proc(new LeatherArmor(), a, d, dmg);
					line("SN", s[0], s[1], dmg, variant, r, Stone.testingEvasion());
				}
			}
		}
	}

	// ---------- keys: depth, text, save, stacking and pick up ----------

	static final Class<?>[] KEYS = { IronKey.class, GoldenKey.class, CrystalKey.class, WornKey.class };

	static Key key(Class<?> c, int depth) throws Exception {
		return (Key) c.getConstructor(int.class).newInstance(depth);
	}

	static void keys() throws Exception {
		world();
		SPDSettings.supportNagged(true);
		for (Class<?> cl : KEYS) {
			String c = name(cl);
			Key d = (Key) Reflection.newInstance(cl);
			line("KD", c, d.depth);
			for (int depth : new int[] { 0, 3 }) {
				Key k = key(cl, depth);
				line("K", c, depth, k.image(), k.depth, k.stackable, k.unique, k.isUpgradable(), k.isIdentified(),
						k.value(), esc(k.name()), esc(k.title()), esc(k.info()));
				line("KB", c, depth, bundle(k));
				Bundle b = new Bundle();
				b.put("item", k);
				Key back = (Key) reread(b).get("item");
				line("KR", c, depth, name(back.getClass()), back.depth);
			}
			line("KS", c, key(cl, 3).isSimilar(key(cl, 3)), key(cl, 3).isSimilar(key(cl, 4)),
					key(cl, 3).isSimilar(new GoldenKey(3)));
		}
		for (Class<?> cl : KEYS) {
			world();
			Key k = key(cl, 2);
			k.quantity(2);
			boolean r = k.doPickUp(hero, hero.pos);
			line("KP", name(cl), r, Notes.keyCount(key(cl, 2)), Notes.keyCount(key(cl, 1)),
					Statistics.itemTypesDiscovered.contains(cl));
			log("KP " + name(cl));
		}
	}

	// ---------- bags: capacity, what each can hold, and what it grabs from the backpack ----------

	static final Class<?>[] BAGS = { Bag.class, VelvetPouch.class, PotionBandolier.class, ScrollHolder.class,
			MagicalHolster.class };

	// a fixed set id: the original draws one from SecureRandom
	static final long SET_ID = 77777777777L;

	static final String[] KINDS = { "potion", "scroll", "seed", "stone", "water", "knife", "armor", "key", "pouch" };

	static Item kind(String k) {
		switch (k) {
			case "potion": return new PotionOfHealing();
			case "scroll": return new ScrollOfIdentify();
			case "seed": return new Sungrass.Seed();
			case "stone": return new StoneOfAugmentation();
			case "water": return new Waterskin();
			case "knife": {
				ThrowingKnife knife = new ThrowingKnife();
				knife.setID = SET_ID;
				return knife;
			}
			case "armor": return new LeatherArmor();
			case "key": return new IronKey(1);
			default: return new VelvetPouch();
		}
	}

	static String names(Iterable<Item> items) {
		List<String> n = new ArrayList<>();
		for (Item i : items) n.add(name(i.getClass()) + "x" + i.quantity());
		return n.isEmpty() ? "-" : String.join(",", n);
	}

	static void bags() throws Exception {
		for (Class<?> cl : BAGS) {
			String c = name(cl);
			world();
			Bag b = (Bag) Reflection.newInstance(cl);
			line("B", c, b.image(), b.capacity(), b.value(), esc(b.name()), esc(b.info()), b.unique,
					b.defaultAction(), b.isUpgradable(), b.isIdentified(), bundle(b));
			for (String k : KINDS) line("BH", c, k, b.canHold(kind(k)));

			Bag full = (Bag) Reflection.newInstance(cl);
			for (int i = 0; i < full.capacity(); i++) full.items.add(new LeatherArmor());
			line("BF", c, full.canHold(new LeatherArmor()), full.canHold(new VelvetPouch()),
					full.canHold(full.items.get(0)));
			full.items.set(0, new PotionOfHealing());
			full.items.set(1, new Sungrass.Seed());
			full.items.set(2, new ThrowingKnife());
			line("BF2", c, full.canHold(new PotionOfHealing()), full.canHold(new Sungrass.Seed()),
					full.canHold(new ThrowingKnife()), full.canHold(new ScrollOfIdentify()));

			world();
			Bag pack = new Bag();
			pack.owner = hero;
			ThrowingKnife knife = null;
			for (String k : new String[] { "potion", "scroll", "seed", "stone", "water", "knife", "armor", "potion" }) {
				Item it = kind(k);
				if (it instanceof ThrowingKnife) knife = (ThrowingKnife) it;
				it.collect(pack);
			}
			line("BP", c, names(pack.items));
			Bag bag = (Bag) Reflection.newInstance(cl);
			boolean ok = bag.collect(pack);
			line("BG", c, ok, names(pack.items), names(bag.items), knife.holster, bag.owner == hero);
			line("BIT", c, names(pack), pack.contains(knife), pack.contains(new LeatherArmor()));
			line("BGB", c, bundle(bag));
			bag.detach(pack);
			line("BD", c, names(pack.items), knife.holster, bag.owner == null);
			log("B " + c);
		}
	}

	// ---------- journal pages: document, page, text, save and pick up ----------

	static void pageLines(String tag, DocumentPage p) {
		line(tag, name(p.getClass()), p.image(), esc(p.page()), p.document().name(), esc(p.name()), esc(p.title()),
				esc(p.desc()), p.isUpgradable(), p.isIdentified(), p.stackable, p.unique, bundle(p));
	}

	static void journal() throws Exception {
		world();
		GuidePage gp = new GuidePage();
		gp.page(Document.GUIDE_EXAMINING);
		pageLines("D", gp);
		AlchemyPage ap = new AlchemyPage();
		ap.page("Stones");
		pageLines("D", ap);
		for (Document doc : Document.values()) {
			DocumentPage p = RegionLorePage.pageForDoc(doc);
			p.page(p.document().pageNames().iterator().next());
			pageLines("DR " + doc.name(), p);
			Bundle b = new Bundle();
			b.put("item", p);
			DocumentPage back = (DocumentPage) reread(b).get("item");
			line("DRR", doc.name(), name(back.getClass()), esc(back.page()));
		}
		for (String which : new String[] { "guide", "alchemy", "lore" }) {
			world();
			DocumentPage p;
			if (which.equals("guide")) {
				p = new GuidePage();
				p.page(Document.GUIDE_SURPRISE_ATKS);
			} else if (which.equals("alchemy")) {
				p = new AlchemyPage();
				p.page("Potions");
			} else {
				p = new RegionLorePage.Sewers();
				p.page(p.document().pageNames().iterator().next());
			}
			boolean r = p.doPickUp(hero, hero.pos);
			line("DP", which, r, p.document().isPageFound(p.page()), p.document().isPageRead(p.page()));
			log("DP " + which);
		}
		world();
		// the mobile interface: the headless original has no screen for the full one
		SPDSettings.interfaceSize(0);
		Guidebook g = new Guidebook();
		line("DG", g.image(), esc(g.name()), esc(g.desc()), g.isUpgradable(), g.isIdentified(), bundle(g));
		boolean r = g.doPickUp(hero, hero.pos);
		List<String> found = new ArrayList<>();
		for (String page : Document.ADVENTURERS_GUIDE.pageNames()) {
			found.add(page + "=" + Document.ADVENTURERS_GUIDE.isPageFound(page));
		}
		line("DGP", r, String.join(",", found));
		log("DG");
	}
}
