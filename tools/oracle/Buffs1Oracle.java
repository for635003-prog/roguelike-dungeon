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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RipperDemon;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Wraith;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogDzewa;
import com.shatteredpixel.shatteredpixeldungeon.effects.FloatingText;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.AntiMagic;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.ui.ActionIndicator;
import com.shatteredpixel.shatteredpixeldungeon.ui.BuffIndicator;
import com.shatteredpixel.shatteredpixeldungeon.ui.HeroIcon;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.noosa.Image;
import com.watabou.noosa.audio.Sample;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

// Runs the original's buffs Adrenaline to Hex and ShieldBuff (compiled unchanged from ../spd-reference
// by tools/oracle/levelgen) through scripted cases on test characters, and prints one JSON object
// per line: the constants the cases need (BuffIndicator, HeroIcon, FloatingText and CharSprite's
// statics, AntiMagic.RESISTS), then every case's steps with what the original did at each step
// (its result, the buffs on the character with their times and fields, icon and text, saves, and
// the sprite, hero and log calls made during the step). tests/spec/buffs1.spec.luau replays every
// case's steps on the port and compares each step. Built from BuffsOracle.java (the buffs HoldFast
// to WellFed), whose harness it shares.
//
//   bash tools/oracle/run-buffs1.sh > tests/fixtures/buffs1.txt
//
// The characters are a Char subclass (TestChar) and a Hero subclass (TestHero), both mirrored in
// the spec. TestHero takes talents from a table and records damage, interrupt() and updateHT()
// instead of running Hero's own versions, which belong to the hero package: the cases check what
// the buffs ask of the hero, not what the hero does with it. Their sprites record what is asked of
// them instead of drawing. A Mob subclass (TestMob) stands on the level for the buffs that look at
// its mobs. Not reached, as they need a running scene or classes the port does not have yet:
// Berserk going berserk (SpellSprite needs the sprite's parent; its rage is run from the state a
// save restores) and dying while raging (the hero's death and the rankings), the combo moves'
// attacks and the cell listener, FireImbue's and FrostImbue's procs (the sprite's emitter),
// Blazing's fire on death and FireImbue on grass (they need a whole Level), GravityChaosTracker
// throwing characters (WandOfBlastWave is not ported), Frost and Burning destroying the hero's
// items (the backpack belongs to the hero package), AscensionChallenge on a floor the hero ascends
// to (it respawns mobs), HeroDisguise on a hero sprite, and a combo of 10 (its badge shows a
// scene).
public class Buffs1Oracle {

	static final String GAME_VERSION = "4.0.3";
	static final int GAME_VERSION_CODE = 932;

	static final int W = 7, H = 7;

	static final List<String> LOG = new ArrayList<>();
	static final StringBuilder OUT = new StringBuilder();

	static void log(String s) {
		LOG.add(s);
	}

	// ---------------- the test characters ----------------

	public static class TestChar extends Char {
		public final String tag;
		public int dmgMin = 1, dmgMax = 4;

		public TestChar(String tag) {
			this.tag = tag;
			alignment = Alignment.ENEMY;
			HP = HT = 20;
		}

		@Override
		public String name() {
			return tag;
		}

		@Override
		public int damageRoll() {
			return Random.NormalIntRange(dmgMin, dmgMax);
		}

		public void prop(Property p) {
			properties.add(p);
		}

		public void pass(float time) {
			spend(time);
		}
	}

	// a mob as the buffs see one; its swarm alert range is set by the cases (Mob's own comes from
	// when it last saw the hero, which is the mobs package's to check)
	public static class TestMob extends Mob {
		public final String tag;
		public int alert = 0;

		public TestMob(String tag) {
			this.tag = tag;
			HP = HT = 20;
		}

		@Override
		public String name() {
			return tag;
		}

		@Override
		public int swarmAlertRange() {
			return alert;
		}

		public void prop(Property p) {
			properties.add(p);
		}

		public void pass(float time) {
			spend(time);
		}

		// the AI state as its class's simple name, and where the mob is heading
		public String ai() {
			return state.getClass().getSimpleName() + " " + target;
		}
	}

	public static class TestHero extends Hero {
		public final Map<String, Integer> points = new HashMap<>();

		@Override
		public int pointsInTalent(Talent talent) {
			Integer n = points.get(talent.name());
			return n == null ? 0 : n;
		}

		@Override
		public void damage(int dmg, Object src) {
			log("H damage " + dmg + " " + nameOf(src));
			HP -= dmg;
		}

		@Override
		public void interrupt() {
			log("H interrupt");
		}

		@Override
		public void updateHT(boolean boostHP) {
			log("H updateHT " + boostHP);
		}
	}

	public static class RecSprite extends CharSprite {
		final String tag;

		public RecSprite(String tag) {
			super();
			this.tag = tag;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			log(tag + " status " + Integer.toHexString(color) + " " + icon + " " + text);
		}

		@Override
		public void die() {
			log(tag + " die");
		}

		@Override
		public void bloodBurstA(PointF from, int damage) {
			log(tag + " blood " + damage);
		}

		@Override
		public void flash() {
			log(tag + " flash");
		}

		@Override
		public void add(State state) {
			log(tag + " add " + state.name());
		}

		@Override
		public void remove(State state) {
			log(tag + " remove " + state.name());
		}

		@Override
		public void aura(int color, int nRays) {
			log(tag + " aura " + Integer.toHexString(color) + " " + nRays);
		}

		@Override
		public void clearAura() {
			log(tag + " clearAura");
		}

		@Override
		public void idle() {
			log(tag + " idle");
		}

		@Override
		public void showAlert() {
			log(tag + " alert");
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

	public static class TestLevel extends Level {
		@Override
		protected boolean build() {
			return true;
		}

		@Override
		protected void createMobs() {
		}

		@Override
		protected void createItems() {
		}

		@Override
		public void occupyCell(Char ch) {
			log("occupy " + tagOf(ch) + " " + ch.pos);
		}
	}

	static String tagOf(Char ch) {
		if (ch instanceof TestChar) return ((TestChar) ch).tag;
		if (ch instanceof Hero) return "H";
		return "?";
	}

	static String nameOf(Object o) {
		if (o == null) return "null";
		if (o instanceof Class) return ((Class<?>) o).getSimpleName();
		return o.getClass().getSimpleName();
	}

	// ---------------- the classes the cases name ----------------

	static final Map<String, Class<?>> CLASSES = new LinkedHashMap<>();
	static {
		Class<?>[] all = { Adrenaline.class, AdrenalineSurge.class, AllyBuff.class, Amok.class, ArcaneArmor.class,
				ArtifactRecharge.class, AscensionChallenge.class, AscensionChallenge.AscensionBuffBlocker.class,
				Awareness.class, Barkskin.class, Barrier.class, Berserk.class, Bleeding.class, Bless.class,
				Blindness.class, BlobImmunity.class, Burning.class, ChampionEnemy.class, ChampionEnemy.Blazing.class,
				ChampionEnemy.Projecting.class, ChampionEnemy.AntiMagic.class, ChampionEnemy.Giant.class,
				ChampionEnemy.Blessed.class, ChampionEnemy.Growing.class, Charm.class, Chill.class, Combo.class,
				Combo.ParryTracker.class, Combo.RiposteTracker.class, Corrosion.class, Corruption.class,
				CounterBuff.class, Cripple.class, Daze.class, Degrade.class, Doom.class, Dread.class, Drowsy.class,
				EnhancedRings.class, FireImbue.class, Foresight.class, Frost.class, FrostImbue.class, Fury.class,
				GravityChaosTracker.class, GreaterHaste.class, Haste.class, Healing.class, HeroDisguise.class, Hex.class,
				ShieldBuff.class,
				// not this package's, named by the cases
				Buff.class, HoldFast.class, MagicalSleep.class, Terror.class, Weakness.class,
				com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm.class };
		for (Class<?> c : all) CLASSES.put(c.getSimpleName(), c);
	}

	// the classes that are not made by the "made" cases: abstract, or not this package's
	static final java.util.Set<String> NOT_MADE = java.util.Set.of("AllyBuff", "ChampionEnemy", "ShieldBuff", "Buff",
			"HoldFast", "MagicalSleep", "Terror", "Weakness", "Chasm");

	static Class<?> cls(String name) {
		Class<?> c = CLASSES.get(name);
		if (c == null) throw new RuntimeException("no class " + name);
		return c;
	}

	// ---------------- output ----------------

	static String q(String s) {
		StringBuilder b = new StringBuilder("\"");
		for (char c : s.toCharArray()) {
			if (c == '"' || c == '\\') b.append('\\').append(c);
			else if (c == '\n') b.append("\\n");
			else if (c < 0x20) b.append(String.format("\\u%04x", (int) c));
			else b.append(c);
		}
		return b.append('"').toString();
	}

	// floats as "f:" and Float.toString, so the spec reads them back exactly
	static String f(float x) {
		return q("f:" + Float.toString(x));
	}

	static String strs(List<String> list) {
		StringBuilder b = new StringBuilder("[");
		for (int i = 0; i < list.size(); i++) {
			if (i > 0) b.append(',');
			b.append(q(list.get(i)));
		}
		return b.append(']').toString();
	}

	static String fmt(Object o) {
		if (o == null) return q("null");
		if (o instanceof Integer || o instanceof Long || o instanceof Short || o instanceof Byte) return o.toString();
		if (o instanceof Float) return f((Float) o);
		if (o instanceof Double) return f((float) (double) (Double) o);
		if (o instanceof Boolean) return o.toString();
		if (o instanceof String) return q((String) o);
		if (o instanceof Enum) return q(((Enum<?>) o).name());
		if (o instanceof Class) return q(((Class<?>) o).getSimpleName());
		if (o instanceof Collection) {
			List<String> names = new ArrayList<>();
			for (Object x : (Collection<?>) o) names.add(nameOf(x));
			java.util.Collections.sort(names);
			return strs(names);
		}
		return q(o.getClass().getSimpleName());
	}

	// the buff's own fields, from its class up to Buff (not Buff's): ints, floats, booleans
	static String fields(Object b) {
		List<String> out = new ArrayList<>();
		for (Class<?> c = b.getClass(); c != null && c != Buff.class && c != Object.class; c = c.getSuperclass()) {
			for (Field fl : c.getDeclaredFields()) {
				int m = fl.getModifiers();
				if (Modifier.isStatic(m) || fl.isSynthetic()) continue;
				Class<?> t = fl.getType();
				if (t != int.class && t != float.class && t != boolean.class) continue;
				fl.setAccessible(true);
				try {
					out.add(q(fl.getName()) + ":" + fmt(fl.get(b)));
				} catch (IllegalAccessException e) {
					throw new RuntimeException(e);
				}
			}
		}
		return "{" + String.join(",", out) + "}";
	}

	static Field ACTOR_PRIO;

	static String base(Buff b) {
		try {
			return "{\"type\":" + q(b.type.name()) + ",\"announced\":" + b.announced + ",\"revive\":"
					+ b.revivePersists + ",\"prio\":" + ACTOR_PRIO.getInt(b) + "}";
		} catch (IllegalAccessException e) {
			throw new RuntimeException(e);
		}
	}

	static String state(Char ch) {
		List<String> buffs = new ArrayList<>();
		for (Buff b : ch.buffs()) {
			buffs.add("[" + q(nameOf(b)) + "," + f(b.cooldown()) + "," + fields(b) + "]");
		}
		boolean rest = ch instanceof Hero && ((Hero) ch).resting;
		boolean lost = ch instanceof Hero && ((Hero) ch).belongings.lostInventory();
		return "{\"hp\":" + ch.HP + ",\"ht\":" + ch.HT + ",\"para\":" + ch.paralysed + ",\"invis\":" + ch.invisible
				+ ",\"rooted\":" + ch.rooted + ",\"flying\":" + ch.flying + ",\"view\":" + ch.viewDistance
				+ ",\"alive\":" + ch.isAlive() + ",\"shield\":" + ch.shielding() + ",\"rest\":" + rest + ",\"lost\":" + lost + ",\"buffs\":["
				+ String.join(",", buffs) + "]}";
	}

	static String info(Buff b) {
		Image img = new Image();
		b.tintIcon(img);
		String hero = b.heroMessage();
		return "{\"icon\":" + b.icon() + ",\"fade\":" + f(b.iconFadePercent()) + ",\"text\":" + q(b.iconTextDisplay())
				+ ",\"name\":" + q(b.name()) + ",\"desc\":" + q(b.desc()) + ",\"hero\":"
				+ q(hero == null ? "null" : hero) + ",\"tint\":[" + f(img.rm) + "," + f(img.gm) + "," + f(img.bm)
				+ "," + f(img.am) + "," + f(img.ra) + "," + f(img.ga) + "," + f(img.ba) + "," + f(img.aa)
				+ "],\"base\":" + base(b) + "}";
	}

	static String items(PinCushion p) {
		List<String> out = new ArrayList<>();
		for (Item i : p.getStuckItems()) out.add("[" + q(nameOf(i)) + "," + i.quantity() + "]");
		return "[" + String.join(",", out) + "]";
	}

	// ---------------- running a case ----------------

	static TestLevel level;
	static TestHero hero;
	static Char target, target2;
	static Buff cur;
	static Mob mob;
	static Map<String, Item> itemVars = new HashMap<>();
	static boolean seeded;

	static TestLevel makeLevel() {
		TestLevel l = new TestLevel();
		l.setSize(W, H);
		for (int i = 0; i < l.length(); i++) {
			int x = i % W, y = i / W;
			boolean wall = x == 0 || y == 0 || x == W - 1 || y == H - 1;
			l.map[i] = wall ? Terrain.WALL : Terrain.EMPTY;
			l.passable[i] = !wall;
			l.solid[i] = wall;
		}
		l.mobs = new HashSet<>();
		l.heaps = new com.watabou.utils.SparseArray<>();
		l.blobs = new HashMap<>();
		// the terrain's flags (walls block sight, so Dungeon.observe stays on the map)
		l.buildFlagMaps();
		l.cleanWalls();
		return l;
	}

	static TestChar makeChar(String tag, int pos) {
		TestChar c = new TestChar(tag);
		c.pos = pos;
		c.sprite = new RecSprite(tag);
		return c;
	}

	static void reset() {
		Actor.clear();
		Actor.resetNextID();
		level = makeLevel();
		Dungeon.level = level;
		Dungeon.depth = 1;
		Dungeon.branch = 0;
		Dungeon.challenges = 0;
		hero = new TestHero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.pos = 24;
		hero.sprite = new RecSprite("H");
		Dungeon.hero = hero;
		target = null;
		target2 = null;
		cur = null;
		mob = null;
		ActionIndicator.action = null;
		itemVars.clear();
		seeded = false;
		LOG.clear();
	}

	static Object arg(String s, Class<?> t) {
		if (s.equals("null")) return null;
		if (t == int.class || t == Integer.class) return Integer.parseInt(s);
		if (t == float.class || t == Float.class) return Float.parseFloat(s);
		if (t == boolean.class || t == Boolean.class) {
			if (!s.equals("true") && !s.equals("false")) throw new IllegalArgumentException(s);
			return Boolean.parseBoolean(s);
		}
		if (t == String.class) return s;
		if (t.isEnum()) {
			for (Object c : t.getEnumConstants()) {
				if (((Enum<?>) c).name().equals(s)) return c;
			}
			throw new IllegalArgumentException(s + " as " + t);
		}
		if (s.equals("T") && t.isInstance(target)) return target;
		if (s.equals("T2") && t.isInstance(target2)) return target2;
		if (s.equals("H") && t.isInstance(hero)) return hero;
		if (s.equals("M") && t.isInstance(mob)) return mob;
		if (s.startsWith("ab:")) {
			for (MonkEnergy.MonkAbility a : MonkEnergy.MonkAbility.abilities) {
				if (a.getClass().getSimpleName().equals(s.substring(3)) && t.isInstance(a)) return a;
			}
		}
		if (t == Class.class && CLASSES.containsKey(s)) return CLASSES.get(s);
		throw new IllegalArgumentException(s + " as " + t);
	}

	static Method findMethod(Class<?> c, String name, String[] args, Object[] out) {
		for (Class<?> k = c; k != null; k = k.getSuperclass()) {
			for (Method m : k.getDeclaredMethods()) {
				if (!m.getName().equals(name) || m.getParameterCount() != args.length) continue;
				Class<?>[] ps = m.getParameterTypes();
				try {
					for (int i = 0; i < args.length; i++) out[i] = arg(args[i], ps[i]);
				} catch (IllegalArgumentException e) {
					continue;
				}
				m.setAccessible(true);
				return m;
			}
		}
		throw new RuntimeException("no method " + name + "/" + args.length + " on " + c.getSimpleName());
	}

	static Object invoke(Object self, Class<?> c, String name, String[] args) throws Exception {
		Object[] vals = new Object[args.length];
		Method m = findMethod(c, name, args, vals);
		try {
			return m.invoke(self, vals);
		} catch (java.lang.reflect.InvocationTargetException e) {
			throw new RuntimeException(e.getCause());
		}
	}

	static Field findField(Class<?> c, String name) {
		for (Class<?> k = c; k != null; k = k.getSuperclass()) {
			try {
				Field fl = k.getDeclaredField(name);
				fl.setAccessible(true);
				return fl;
			} catch (NoSuchFieldException e) {
				// up a class
			}
		}
		throw new RuntimeException("no field " + name + " on " + c.getSimpleName());
	}

	@SuppressWarnings("unchecked")
	static Buff affect(String how, String name, String dur) {
		Class<? extends Buff> c = (Class<? extends Buff>) cls(name);
		if (how.equals("append")) {
			if (dur == null) return Buff.append(target, c);
			return Buff.append(target, (Class<FlavourBuff>) (Class<?>) c, Float.parseFloat(dur));
		} else if (how.equals("prolong")) {
			return Buff.prolong(target, (Class<FlavourBuff>) (Class<?>) c, Float.parseFloat(dur));
		}
		if (dur == null) return Buff.affect(target, c);
		return Buff.affect(target, (Class<FlavourBuff>) (Class<?>) c, Float.parseFloat(dur));
	}

	static String act(int n) throws Exception {
		List<String> out = new ArrayList<>();
		for (int i = 0; i < n; i++) {
			Object r = invoke(cur, cur.getClass(), "act", new String[0]);
			out.add("[" + r + "," + state(target) + "]");
		}
		return "[" + String.join(",", out) + "]";
	}

	static String bundle() throws Exception {
		Bundle b = new Bundle();
		cur.storeInBundle(b);
		String json = b.toString();
		Buff r = (Buff) cur.getClass().getDeclaredConstructor().newInstance();
		r.restoreFromBundle(b);
		Bundle again = new Bundle();
		r.storeInBundle(again);
		return "{\"json\":" + q(json) + ",\"restored\":" + fields(r) + ",\"again\":" + q(again.toString()) + "}";
	}

	static String step(String line) throws Exception {
		String[] t = line.split(" ");
		String[] rest = Arrays.copyOfRange(t, 1, t.length);
		switch (t[0]) {
			case "on":
				if (t[1].equals("hero")) {
					target = hero;
				} else {
					target = makeChar("A", 16);
				}
				return null;
			case "char2":
				// on the actor list, so LifeLink finds it by id
				target2 = makeChar("B", 17);
				Actor.add(target2);
				return null;
			case "addme":
				// on the actor list, as every character in play is
				Actor.add(target);
				return null;
			case "blocker":
				// another character on the actor list, in the way
				Actor.add(makeChar("C", Integer.parseInt(t[1])));
				return null;
			case "nosprite":
				target.sprite = null;
				return null;
			case "ally":
				target.alignment = Char.Alignment.ALLY;
				return null;
			case "hp":
				target.HP = Integer.parseInt(t[1]);
				return null;
			case "ht":
				target.HT = Integer.parseInt(t[1]);
				return null;
			case "hp2":
				target2.HP = Integer.parseInt(t[1]);
				return null;
			case "prop2":
				((TestChar) target2).prop(Char.Property.valueOf(t[1]));
				return null;
			case "inv":
				target.invisible = Integer.parseInt(t[1]);
				return null;
			case "fly":
				target.flying = true;
				return null;
			case "pos":
				target.pos = Integer.parseInt(t[1]);
				return null;
			case "lvl":
				hero.lvl = Integer.parseInt(t[1]);
				return null;
			case "talent":
				hero.points.put(t[1], Integer.parseInt(t[2]));
				return null;
			case "class":
				hero.heroClass = HeroClass.valueOf(t[1]);
				return null;
			case "subclass":
				hero.subClass = HeroSubClass.valueOf(t[1]);
				return null;
			case "depth":
				Dungeon.depth = Integer.parseInt(t[1]);
				return null;
			case "challenge":
				Dungeon.challenges = Integer.parseInt(t[1]);
				return null;
			case "water":
				level.water[Integer.parseInt(t[1])] = true;
				return null;
			case "fov":
				level.heroFOV[Integer.parseInt(t[1])] = true;
				return null;
			case "locked":
				level.locked = true;
				return null;
			case "unlocked":
				level.locked = false;
				return null;
			case "levelview":
				level.viewDistance = Integer.parseInt(t[1]);
				return null;
			case "seed":
				Random.pushGenerator(Long.parseLong(t[1]));
				seeded = true;
				return null;
			case "affect":
			case "append":
			case "prolong":
				cur = affect(t[0], t[1], t.length > 2 ? t[2] : null);
				return fmt(cur);
			case "other":
				return fmt(affect("affect", t[1], t.length > 2 ? t[2] : null));
			case "cur":
				cur = target.buff((Class<? extends Buff>) cls(t[1]));
				return String.valueOf(cur != null);
			case "make":
				cur = (Buff) cls(t[1]).getDeclaredConstructor().newInstance();
				return null;
			case "attach":
				return String.valueOf(cur.attachTo(target));
			case "call":
				return fmt(invoke(cur, cur.getClass(), t[1], Arrays.copyOfRange(t, 2, t.length)));
			case "static":
				return fmt(invoke(null, cls(t[1]), t[2], Arrays.copyOfRange(t, 3, t.length)));
			case "set": {
				Field fl = findField(cur.getClass(), t[1]);
				fl.set(cur, arg(t[2], fl.getType()));
				return null;
			}
			case "act":
				return act(Integer.parseInt(t[1]));
			case "state":
				return state(target);
			case "state2":
				return state(target2);
			case "fields":
				return fields(cur);
			case "base":
				return base(cur);
			case "info":
				return info(cur);
			case "bundle":
				return bundle();
			case "detach":
				cur.detach();
				return state(target);
			case "immune":
				return String.valueOf(target.isImmune(cls(t[1])));
			case "resist":
				return f(target.resist(cls(t[1])));
			case "immunities":
				return fmt(cur.immunities());
			case "linkboth": {
				float d = Float.parseFloat(t[1]);
				LifeLink a = Buff.affect(target, LifeLink.class, d);
				a.object = target2.id();
				LifeLink b = Buff.affect(target2, LifeLink.class, d);
				b.object = target.id();
				cur = a;
				return null;
			}
			case "item": {
				Item i = (Item) cls(t[2]).getDeclaredConstructor().newInstance();
				i.quantity(Integer.parseInt(t[3]));
				itemVars.put(t[1], i);
				return null;
			}
			case "split":
				itemVars.put(t[1], itemVars.get(t[2]).split(Integer.parseInt(t[3])));
				return null;
			case "stick":
				((PinCushion) cur).stick((com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.MissileWeapon) itemVars.get(t[1]));
				return null;
			case "items":
				return items((PinCushion) cur);
			case "grab": {
				Item i = ((PinCushion) cur).grabOne();
				return "[" + q(nameOf(i)) + "," + i.quantity() + "]";
			}
			case "ability": {
				MonkEnergy.MonkAbility a = (MonkEnergy.MonkAbility) arg("ab:" + t[1], MonkEnergy.MonkAbility.class);
				String prompt = a.targetingPrompt();
				return "[" + q(a.name()) + "," + q(a.desc()) + "," + a.energyCost() + "," + a.usable((MonkEnergy) cur)
						+ "," + q(prompt == null ? "null" : prompt) + "]";
			}
			case "mob":
				// a mob on the level's list, as every mob in play is
				switch (t[1]) {
					case "Test":
						mob = new TestMob("M");
						break;
					case "Ghoul":
						mob = new Ghoul();
						break;
					case "RipperDemon":
						mob = new RipperDemon();
						break;
					case "Larva":
						mob = new YogDzewa.Larva();
						break;
					case "Wraith":
						mob = new Wraith();
						break;
					default:
						throw new RuntimeException("no mob " + t[1]);
				}
				mob.pos = Integer.parseInt(t[2]);
				level.mobs.add(mob);
				return null;
			case "mobprop":
				((TestMob) mob).prop(Char.Property.valueOf(t[1]));
				return null;
			case "mobalign":
				mob.alignment = Char.Alignment.valueOf(t[1]);
				return null;
			case "mobpos":
				mob.pos = Integer.parseInt(t[1]);
				return null;
			case "mobalert":
				((TestMob) mob).alert = Integer.parseInt(t[1]);
				return null;
			case "mobsprite":
				mob.sprite = new RecSprite("M");
				return null;
			case "mobai":
				return q(((TestMob) mob).ai());
			case "mobspend":
				((TestMob) mob).pass(Float.parseFloat(t[1]));
				return null;
			case "charpass":
				((TestChar) target).pass(Float.parseFloat(t[1]));
				return null;
			case "charfov": {
				if (target.fieldOfView == null || target.fieldOfView.length != level.length()) {
					target.fieldOfView = new boolean[level.length()];
				}
				target.fieldOfView[Integer.parseInt(t[1])] = true;
				return null;
			}
			case "nofov":
				target.fieldOfView = null;
				return null;
			case "armor":
				hero.belongings.armor = new Armor(Integer.parseInt(t[1]));
				return null;
			case "weapon":
				if (t[1].equals("stone")) {
					hero.belongings.weapon = new ThrowingStone();
				} else {
					WornShortsword w = new WornShortsword();
					w.tier = Integer.parseInt(t[1]);
					hero.belongings.weapon = w;
				}
				return null;
			case "champ":
				if (t.length > 1) {
					Dungeon.mobsToChampion = Float.parseFloat(t[1]);
					return null;
				}
				return f(Dungeon.mobsToChampion);
			case "statem":
				return state(mob);
			case "moves": {
				Combo combo = (Combo) cur;
				List<String> out = new ArrayList<>();
				for (Combo.ComboMove m : Combo.ComboMove.values()) {
					out.add("[" + q(m.title()) + "," + q(m.desc(combo.getComboCount())) + "," + combo.canUseMove(m) + "]");
				}
				return "[" + String.join(",", out) + "]";
			}
			case "gain":
				((MonkEnergy) cur).gainEnergy(mob);
				return fields(cur);
			case "action":
				return fmt(ActionIndicator.action);
			default:
				throw new RuntimeException("no step " + line);
		}
	}

	static void run(String name, String... steps) throws Exception {
		reset();
		List<String> outs = new ArrayList<>();
		for (String s : steps) {
			LOG.clear();
			String o = step(s);
			outs.add("{\"step\":" + q(s) + ",\"out\":" + (o == null ? "null" : o) + ",\"log\":" + strs(LOG) + "}");
		}
		String next = "null";
		if (seeded) {
			next = String.valueOf(Random.Int(1000000));
			Random.popGenerator();
		}
		OUT.append("{\"kind\":\"case\",\"name\":" + q(name) + ",\"steps\":[" + String.join(",", outs) + "],\"next\":"
				+ next + "}\n");
	}

	// ---------------- the cases ----------------

	static final String[] FLAVOURS = { "Adrenaline", "Amok", "Awareness", "Bless", "Blindness", "BlobImmunity",
			"Charm", "Chill", "Cripple", "Daze", "Degrade", "Drowsy", "EnhancedRings", "Foresight", "Frost", "FrostImbue",
			"Haste", "Hex", "ParryTracker" };

	static void flavour(String c, String on, String... setup) throws Exception {
		List<String> s = new ArrayList<>();
		s.add("on " + on);
		s.addAll(Arrays.asList(setup));
		s.addAll(Arrays.asList("affect " + c + " 7.5", "state", "info", "affect " + c + " 2", "prolong " + c + " 1",
				"state", "info", "prolong " + c + " 30", "info", "bundle", "detach", "state"));
		run(c + " lifecycle on " + on, s.toArray(new String[0]));
	}

	static void cases() throws Exception {
		// every class as it is made, before it is attached (GravityChaosTracker draws its length as it
		// is made, so it is made under a seed)
		for (String c : CLASSES.keySet()) {
			if (NOT_MADE.contains(c)) continue;
			if (c.equals("GravityChaosTracker")) {
				run(c + " made", "on char", "seed 77", "make " + c, "fields", "base");
			} else {
				run(c + " made", "on char", "make " + c, "fields", "base");
			}
		}

		// the timed buffs through affect, prolong, a save and detach
		for (String c : FLAVOURS) {
			if (c.equals("EnhancedRings")) {
				flavour(c, "char", "talent ENHANCED_RINGS 2");
			} else {
				flavour(c, "char");
			}
		}
		flavour("EnhancedRings", "hero", "talent ENHANCED_RINGS 3");
		flavour("Degrade", "hero");

		// HeroDisguise saves a HeroClass constant, and HeroClass is not ported: its save is not compared
		run("HeroDisguise", "on char", "affect HeroDisguise 30", "state", "info", "prolong HeroDisguise 1", "info",
				"detach", "state");
		run("Chill puts out fire and slows", "on char", "other Burning", "cur Burning", "call reignite T",
				"affect Chill 4", "state", "call speedFactor", "info", "affect Chill 3.5", "call speedFactor", "info");
		run("Frost freezes and leaves a chill in water", "on char", "other Burning", "other Chill 3", "affect Frost 5",
				"state", "immune Chill", "immunities", "info", "water 16", "detach", "state");
		run("Frost on dry land", "on char", "affect Frost 5", "inv 0", "detach", "state");
		run("FrostImbue clears the cold", "on char", "other Chill 3", "affect FrostImbue 6", "state", "immunities",
				"immune Frost");
		run("Drowsy falls asleep", "on char", "affect Drowsy 1", "act 1", "state");
		run("Drowsy on the immune", "on char", "other MagicalSleep", "affect Drowsy 3", "state");
		run("Charm recovers", "on char", "affect Charm 12", "call recover null", "state", "set ignoreNextHit true",
				"call recover null", "state", "set ignoreHeroAllies true", "call recover H", "state", "bundle");
		run("Degrade reduces levels", "static Degrade reduceLevel -2", "static Degrade reduceLevel 0",
				"static Degrade reduceLevel 1", "static Degrade reduceLevel 3", "static Degrade reduceLevel 4",
				"static Degrade reduceLevel 7", "static Degrade reduceLevel 12", "static Degrade reduceLevel 30");

		run("Burning", "on char", "seed 5", "depth 7", "affect Burning", "call reignite T", "call totalIncomingDMG",
				"info", "act 3", "state", "bundle", "call extend 2.5", "info");
		run("Burning washed out", "on char", "seed 6", "affect Burning", "call reignite T 3", "act 1", "water 16",
				"act 1", "state");
		run("Burning over water while flying", "on char", "seed 8", "water 16", "fly", "affect Burning",
				"call reignite T", "act 2", "state");
		run("Burning without a sprite", "on char", "nosprite", "ht 200", "hp 200", "seed 9", "depth 12", "affect Burning",
				"call reignite T 4", "act 5", "state");
		run("Burning on the hero", "on hero", "seed 10", "affect Burning", "call reignite H", "act 4", "state");

		run("Bleeding", "on char", "seed 7", "affect Bleeding", "call set 6", "info", "call totalIncomingDMG",
				"call level", "act 6", "state", "bundle");
		run("Bleeding from a chasm", "on char", "seed 12", "affect Bleeding", "call set 9 Chasm", "call extend 1.5",
				"info", "bundle", "call set 2", "call level");
		run("Bleeding out of sight", "on char", "seed 14", "affect Bleeding", "call set 4", "act 3");

		run("Corrosion", "on char", "depth 6", "affect Corrosion", "call set 3.5 2", "call totalIncomingDMG", "info",
				"act 5", "state", "bundle");
		run("Corrosion deeper", "on char", "ht 200", "hp 200", "depth 14", "affect Corrosion", "call set 6 4",
				"call extend 2", "call totalIncomingDMG", "act 4", "info");

		run("Corruption", "on char", "ht 150", "hp 140", "other Weakness 5", "other Bless 5", "affect Corruption",
				"state", "act 3", "state", "call totalIncomingDMG", "info", "bundle", "static Corruption corruptionHeal T",
				"state");

		run("Healing", "on char", "hp 5", "affect Healing", "call setHeal 12 0.25 1", "info", "act 4", "state",
				"bundle");
		run("Healing combines sources", "on char", "hp 2", "affect Healing", "call setHeal 6 0 2",
				"call setHeal 4 0.5 1", "call increaseHeal 3", "info", "act 2", "state");
		run("Healing the hero to full", "on hero", "hp 15", "affect Healing", "call setHeal 10 0 3", "act 3",
				"state");

		run("Barrier", "on char", "affect Barrier", "call setShield 30", "info", "act 6", "state", "call incShield 2",
				"fields", "call absorbDamage 10", "state", "bundle", "call setShield 3", "fields", "call decShield 2",
				"call delay 2", "state", "info");
		run("Barrier runs out", "on char", "affect Barrier", "call setShield 2", "act 3", "state");
		run("Barrier on a hold fast warrior", "on hero", "affect Barrier", "call setShield 25", "other HoldFast",
				"cur HoldFast", "set pos 24", "talent HOLD_FAST 2", "cur Barrier", "act 4", "state");
		run("Shields absorb damage", "on char", "affect Barrier", "call setShield 4", "append Barrier",
				"call setShield 6", "static ShieldBuff processDamage T 7 null", "state",
				"static ShieldBuff processDamage T 9 null", "state");

		// the order shields are used in: Berserk's (priority -1) after the Barrier (0), though it came first
		run("Shields absorb damage by priority", "on hero", "affect Berserk", "call setShield 6", "affect Barrier",
				"call setShield 3", "static ShieldBuff processDamage H 5 null", "state",
				"static ShieldBuff processDamage H 2 null", "state");

		run("Berserk", "on hero", "hp 10", "affect Berserk", "call damage 8", "info", "call damage 30", "info",
				"action", "act 4", "info", "call damageFactor 10", "call enchantFactor 0.5", "call currentShieldBoost",
				"call maxShieldBoost", "call berserking", "bundle", "call actionName", "call actionIcon",
				"call indicatorColor");
		run("Berserk fades", "on hero", "hp 4", "talent ENDLESS_RAGE 3", "talent ENRAGED_CATALYST 2",
				"affect Berserk", "call damage 40", "info", "call enchantFactor 0.25", "set powerLossBuffer 0",
				"act 6", "info", "call currentShieldBoost", "fields", "detach", "action");

		run("Combo", "on hero", "char2", "affect Combo", "call hit T2", "info", "call hit T2", "info", "action",
				"call getHighestMove", "call indicatorColor", "moves", "act 2", "info", "hp2 0", "call hit T2", "info",
				"talent CLEAVE 2", "call hit T2", "info", "call getComboCount", "bundle", "call actionName",
				"call actionIcon", "act 40", "state");
		run("Combo moves", "on hero", "talent ENHANCED_COMBO 3", "char2", "affect Combo", "call hit T2",
				"call hit T2", "call hit T2", "moves", "call hit T2", "call hit T2", "call hit T2", "call hit T2", "moves",
				"call hit T2", "call hit T2", "moves", "call indicatorColor", "info", "talent ENHANCED_COMBO 1", "moves");
		// raging, as a save restores it: going berserk itself shows a SpellSprite, which needs a scene.
		// Hold fast halves the decay, so the turns that lose a point are drawn
		run("Berserk raging", "on hero", "hp 10", "talent HOLD_FAST 1", "other HoldFast", "cur HoldFast",
				"set pos 24", "affect Berserk", "call setShield 4", "other Barrier", "cur Barrier", "call setShield 2",
				"cur Berserk", "set state BERSERK", "set power 1.1", "set turnRecovery 2", "info", "seed 31",
				"act 14", "info", "bundle", "act 3", "bundle", "call recover 1", "fields");
		run("Berserk raging with no shield", "on hero", "affect Berserk", "set state BERSERK", "set power 1",
				"act 1", "info", "bundle");
		run("Berserk recovers", "on hero", "talent DEATHLESS_FURY 1", "affect Berserk", "set state RECOVERING",
				"set levelRecovery 2.5", "info", "call recover 1", "info", "fields", "act 2", "fields",
				"call recover 2", "bundle", "set state RECOVERING", "set levelRecovery 1", "set turnRecovery 5",
				"call recover 0.5", "fields", "call recover 3", "info", "bundle", "act 2", "bundle",
				"call recover 1", "fields");

		run("ParryTracker ends the combo", "on hero", "other Combo", "affect ParryTracker 1", "state", "detach",
				"state");
		run("ParryTracker after a parry", "on hero", "other Combo", "affect ParryTracker 1", "set parried true",
				"detach", "state");

		run("Growing", "on char", "affect Growing", "info", "act 3", "info", "call meleeDamageFactor",
				"call damageTakenFactor", "call evasionAndAccuracyFactor", "bundle");
		run("Blazing", "on char", "char2", "affect Blazing", "info", "immune Burning", "call meleeDamageFactor",
				"call onAttackProc T2", "state2");
		run("Blazing next to water", "on char", "char2", "water 17", "affect Blazing", "call onAttackProc T2",
				"state2");
		run("Projecting", "on char", "char2", "affect Projecting", "call canAttackWithExtraReach T2", "pos 40",
				"call canAttackWithExtraReach T2", "call meleeDamageFactor", "info");
		run("Giant", "on char", "char2", "affect Giant", "call canAttackWithExtraReach T2", "pos 31",
				"call canAttackWithExtraReach T2", "pos 38", "call canAttackWithExtraReach T2", "call damageTakenFactor");
		// in play the champion and every other character are on the actor list: the others block the
		// way, the champion's own tile does not
		run("Giant among others", "on char", "pos 15", "addme", "char2", "blocker 16", "affect Giant",
				"call canAttackWithExtraReach T2", "blocker 9", "call canAttackWithExtraReach T2", "blocker 23",
				"call canAttackWithExtraReach T2");
		run("Projecting among others", "on char", "pos 15", "addme", "char2", "blocker 9", "blocker 16",
				"blocker 23", "affect Projecting", "call canAttackWithExtraReach T2", "blocker 22",
				"call canAttackWithExtraReach T2");
		run("AntiMagic and Blessed", "on char", "affect AntiMagic", "call damageTakenFactor", "info",
				"immune AllyBuff", "other Blessed", "cur Blessed", "call evasionAndAccuracyFactor");
		run("Champions rolled", "seed 13", "challenge 128", "mob Test 10", "champ 1",
				"static ChampionEnemy rollForChampion M", "statem", "champ", "mob Test 11",
				"static ChampionEnemy rollForChampion M", "statem", "champ", "depth 15", "champ 0.5", "mob Test 12",
				"static ChampionEnemy rollForChampion M", "statem", "champ", "mob Test 9", "champ 1",
				"static ChampionEnemy rollForChampion M", "statem", "champ", "mob Test 8", "champ 0",
				"static ChampionEnemy rollForChampion M", "statem", "champ");
		run("Champions without the challenge", "seed 15", "mob Test 10", "champ 1",
				"static ChampionEnemy rollForChampion M", "statem", "champ");

		run("AscensionChallenge", "on hero", "affect AscensionChallenge", "info", "set stacks 9", "info", "act 3",
				"state", "bundle", "set stacks 4.5", "info", "act 1", "fields",
				"static AscensionChallenge statModifier T", "static AscensionChallenge modifyHeroSpeed 3",
				"static AscensionChallenge qualifiedForPacifist", "mob Test 10",
				"static AscensionChallenge enemySpeedModifier M", "static AscensionChallenge processEnemyKill M",
				"static AscensionChallenge AscensionCorruptResist M", "static AscensionChallenge beckonEnemies");
		run("AscensionChallenge says", "on hero", "affect AscensionChallenge", "depth 3", "set stacks 5",
				"call saySwitch", "set stacks 9", "set stacksLowered true", "call saySwitch", "set stacks 2.5",
				"call saySwitch", "set stacks 1", "call saySwitch", "depth 1", "call saySwitch", "depth 5",
				"set justAscended true", "call saySwitch", "fields", "call onLevelSwitch", "fields");
		run("AscensionChallenge on a boss floor", "on hero", "depth 10", "affect AscensionChallenge",
				"set stacks 9", "act 2", "state");
		run("no AscensionChallenge", "on hero", "mob Test 10", "static AscensionChallenge statModifier M",
				"static AscensionChallenge modifyHeroSpeed 3", "static AscensionChallenge qualifiedForPacifist",
				"static AscensionChallenge AscensionCorruptResist M", "static AscensionChallenge enemySpeedModifier M");
		run("AscensionChallenge thresholds", "on hero", "affect AscensionChallenge", "set stacks 6",
				"static AscensionChallenge modifyHeroSpeed 1.5", "set stacks 5.5",
				"static AscensionChallenge modifyHeroSpeed 1.5", "mob Test 10", "set stacks 4",
				"static AscensionChallenge enemySpeedModifier M", "set stacks 3.5",
				"static AscensionChallenge enemySpeedModifier M", "set stacks 2", "mob Test 80", "mobsprite",
				"static AscensionChallenge beckonEnemies", "mobai", "mobpos 87", "static AscensionChallenge beckonEnemies",
				"mobai", "set stacks 1.5", "mobpos 94", "static AscensionChallenge beckonEnemies", "mobai");
		// a ghoul takes half a stack: the message comes when the stacks are under 8 and their half
		// changes its whole part
		run("AscensionChallenge kills", "on hero", "affect AscensionChallenge", "mob Ghoul 10", "set stacks 10.5",
				"static AscensionChallenge processEnemyKill M", "fields", "static AscensionChallenge processEnemyKill M",
				"fields", "set stacks 8", "static AscensionChallenge processEnemyKill M", "fields",
				"static AscensionChallenge processEnemyKill M", "static AscensionChallenge processEnemyKill M",
				"fields", "static AscensionChallenge processEnemyKill M", "static AscensionChallenge processEnemyKill M",
				"fields", "set stacks 0.25",
				"static AscensionChallenge processEnemyKill M", "fields", "static AscensionChallenge statModifier M",
				"static AscensionChallenge AscensionCorruptResist M");
		run("AscensionBuffBlocker", "on char", "affect AscensionBuffBlocker", "info");

		run("GravityChaosTracker", "on char", "seed 21", "affect GravityChaosTracker", "fields", "info", "act 3",
				"fields", "set positiveOnly true", "info", "bundle", "set left 1", "act 1", "state");

		run("AdrenalineSurge", "on char", "affect AdrenalineSurge", "call reset 2 50.5", "info", "call boost",
				"act 1", "state", "info", "call delay 3", "bundle", "act 1", "state");
		run("ArcaneArmor", "on hero", "lvl 7", "affect ArcaneArmor", "call set 3 2", "call set 2 1", "info",
				"call set 4 3", "call level", "act 2", "state", "bundle", "call delay 1.5", "info");
		run("ArcaneArmor on a character", "on char", "affect ArcaneArmor", "call set 2 1", "info", "act 2",
				"state");
		run("ArtifactRecharge", "on hero", "affect ArtifactRecharge", "call set 3.5", "call set 2", "call extend 1",
				"call left", "info", "act 6", "state", "set ignoreHornOfPlenty true", "bundle",
				"static ArtifactRecharge chargeArtifacts H 2");
		run("Barkskin", "on char", "affect Barkskin", "call set 5 2", "call set 4 1", "info", "act 3", "state",
				"bundle", "static Barkskin currentLevel T", "static Barkskin conditionallyAppend T 3 2",
				"static Barkskin conditionallyAppend T 7 1", "state", "static Barkskin currentLevel T");
		run("Barkskin on the hero", "on hero", "lvl 6", "talent BARKSKIN 2", "affect Barkskin", "call set 4 1",
				"info", "lvl 13", "info");
		run("CounterBuff", "on char", "affect CounterBuff", "call countUp 2.5", "call countDown 1", "call count",
				"bundle", "static Buff count T CounterBuff 3", "cur CounterBuff", "call count");
		run("Doom", "on char", "affect Doom", "info", "state", "inv 1", "detach", "state");
		run("Doom seen", "on char", "affect Doom", "detach");
		run("Dread", "on char", "other Terror 5", "affect Dread", "state", "immune Terror", "fov 16", "act 3",
				"info", "call extend 2.5", "call recover", "info", "bundle", "call recover", "call recover",
				"call recover", "call recover", "state");
		run("FireImbue", "on char", "other Burning", "cur Burning", "call reignite T", "affect FireImbue", "state",
				"immune Burning", "call set 3", "call extend 1.5", "info", "act 5", "state", "bundle");
		run("Fury", "on char", "hp 8", "affect Fury", "act 1", "state", "hp 11", "act 1", "state", "info");
		run("GreaterHaste", "on hero", "talent LETHAL_HASTE 2", "affect GreaterHaste", "call set 4",
				"call extend 1.5", "info", "act 2", "call spendMove", "state", "bundle", "call spendMove", "state");
	}

	// ---------------- the constants the spec needs ----------------

	static String statics(Class<?> c) throws IllegalAccessException {
		List<String> out = new ArrayList<>();
		for (Field fl : c.getDeclaredFields()) {
			int m = fl.getModifiers();
			if (Modifier.isStatic(m) && Modifier.isPublic(m) && fl.getType() == int.class) {
				out.add(q(fl.getName()) + ":" + fl.getInt(null));
			}
		}
		return "{" + String.join(",", out) + "}";
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("buffs1-oracle-profile");
		int code = 0;
		// GLog echoes every line to System.out: the fixture goes to the real stdout at the end
		java.io.PrintStream stdout = System.out;
		System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = GAME_VERSION;
			Game.versionCode = GAME_VERSION_CODE;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			// the port has the English text only; without this the system's language is used
			SPDSettings.language(Languages.ENGLISH);
			// past the tutorial, so Hunger runs
			SPDSettings.intro(false);
			Sample.INSTANCE.enable(false);
			// Levitation asks ShatteredPixelDungeon.scene() (Game.scene(), which reads Game.instance)
			// whether a GameScene is up: a game with no scene says no, as LevelCoreOracle has it
			Field uf = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			uf.setAccessible(true);
			sun.misc.Unsafe unsafe = (sun.misc.Unsafe) uf.get(null);
			Game.instance = (Game) unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);

			ACTOR_PRIO = Actor.class.getDeclaredField("actPriority");
			ACTOR_PRIO.setAccessible(true);

			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					log("glog " + text);
					return false;
				}
			});

			List<String> resists = new ArrayList<>();
			for (Class<?> c : AntiMagic.RESISTS) resists.add(c.getSimpleName());
			java.util.Collections.sort(resists);
			OUT.append("{\"kind\":\"consts\",\"BuffIndicator\":" + statics(BuffIndicator.class) + ",\"HeroIcon\":"
					+ statics(HeroIcon.class) + ",\"FloatingText\":" + statics(FloatingText.class)
					+ ",\"CharSprite\":" + statics(CharSprite.class) + ",\"antiMagic\":" + strs(resists)
					+ ",\"width\":" + W + ",\"height\":" + H + "}\n");

			cases();

			OutputStream o = stdout;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		} finally {
			deleteTree(profile);
		}
		// the headless application's loop thread is not a daemon
		System.exit(code);
	}

	static void deleteTree(Path p) {
		try {
			if (java.nio.file.Files.isDirectory(p)) {
				try (java.util.stream.Stream<Path> s = java.nio.file.Files.list(p)) {
					s.forEach(Buffs1Oracle::deleteTree);
				}
			}
			java.nio.file.Files.deleteIfExists(p);
		} catch (java.io.IOException e) {
			// a temporary profile left behind does no harm
		}
	}
}
