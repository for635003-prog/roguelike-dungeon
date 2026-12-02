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

// Runs the original's buffs HoldFast to WellFed (compiled unchanged from ../spd-reference by
// tools/oracle/levelgen) through scripted cases on test characters, and prints one JSON object per
// line: the constants the cases need (BuffIndicator, HeroIcon, FloatingText and CharSprite's
// statics, AntiMagic.RESISTS), then every case's steps with what the original did at each step
// (its result, the buffs on the character with their times and fields, icon and text, saves, and
// the sprite, hero and log calls made during the step). tests/spec/buffs2.spec.luau replays every
// case's steps on the port and compares each step.
//
//   bash tools/oracle/run-buffs2.sh > tests/fixtures/buffs2.txt
//
// The characters are a Char subclass (TestChar) and a Hero subclass (TestHero), both mirrored in
// the spec. TestHero takes talents from a table and records damage, interrupt() and updateHT()
// instead of running Hero's own versions, which belong to the hero package: the cases check what
// the buffs ask of the hero, not what the hero does with it. Their sprites record what is asked of
// them instead of drawing. A Mob subclass (TestMob) stands on the level for the buffs that look at
// its mobs, beside the original's Ghoul, RipperDemon, YogDzewa.Larva and Wraith for
// MonkEnergy.gainEnergy. Effects that need a running scene (Poison's splash on a character with a
// sprite, Momentum's and the monk abilities' actions, SuperNovaTracker's blast, the image
// PrismaticGuard summons next to the closest enemy) are not reached.
public class BuffsOracle {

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
		Class<?>[] all = { HoldFast.class, Hunger.class, Invisibility.class, Invulnerability.class, Levitation.class,
				LifeLink.class, Light.class, LockedFloor.class, LostInventory.class, MagicImmune.class,
				MagicalSight.class, MagicalSleep.class, MindVision.class, Momentum.class, MonkEnergy.class, Ooze.class,
				Paralysis.class, Paralysis.ParalysisResist.class, PhysicalEmpower.class, PinCushion.class,
				Poison.class, Preparation.class, PrismaticGuard.class, Recharging.class, Regeneration.class,
				RevealedArea.class, Roots.class, ScrollEmpower.class, Shadows.class, Sleep.class, Slow.class,
				SnipersMark.class, SoulMark.class, Speed.class, Stamina.class, SuperNovaTracker.class,
				SuperNovaTracker.NovaBombImmune.class, SwarmIntelTracker.class, Terror.class, TimeStasis.class,
				ToxicImbue.class, Vertigo.class, Vulnerable.class, WandEmpower.class, Weakness.class, WellFed.class,
				MonkEnergy.MonkAbility.UnarmedAbilityTracker.class, MonkEnergy.MonkAbility.FlurryEmpowerTracker.class,
				MonkEnergy.MonkAbility.FlurryCooldownTracker.class, MonkEnergy.MonkAbility.Focus.FocusBuff.class,
				MonkEnergy.MonkAbility.Meditate.MeditateResistance.class, ThrowingStone.class };
		for (Class<?> c : all) CLASSES.put(c.getSimpleName(), c);
	}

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
				+ ",\"alive\":" + ch.isAlive() + ",\"rest\":" + rest + ",\"lost\":" + lost + ",\"buffs\":["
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
		if (s.equals("T") && t.isInstance(target)) return target;
		if (s.equals("T2") && t.isInstance(target2)) return target2;
		if (s.equals("H") && t.isInstance(hero)) return hero;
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

	static final String[] FLAVOURS = { "Vertigo", "Vulnerable", "Weakness", "Slow", "Stamina", "SoulMark", "Speed",
			"Recharging", "Roots", "Terror", "MindVision", "MagicalSight", "Levitation", "Invisibility",
			"Invulnerability", "Paralysis", "MagicImmune", "SnipersMark", "Sleep", "RevealedArea", "LifeLink",
			"NovaBombImmune", "UnarmedAbilityTracker", "FlurryEmpowerTracker", "FlurryCooldownTracker",
			"MeditateResistance" };

	static void flavour(String c, String on, String... setup) throws Exception {
		List<String> s = new ArrayList<>();
		s.add("on " + on);
		s.addAll(Arrays.asList(setup));
		s.addAll(Arrays.asList("affect " + c + " 7.5", "state", "info", "affect " + c + " 2", "prolong " + c + " 1",
				"state", "info", "prolong " + c + " 30", "info", "bundle", "detach", "state"));
		run(c + " lifecycle on " + on, s.toArray(new String[0]));
	}

	static void cases() throws Exception {
		// every class as it is made, before it is attached
		for (String c : CLASSES.keySet()) {
			if (c.equals("ThrowingStone")) continue;
			run(c + " made", "on char", "make " + c, "fields", "base");
		}

		// the timed buffs through affect, prolong, a save and detach
		for (String c : FLAVOURS) {
			if (c.equals("RevealedArea")) {
				flavour(c, "char", "talent SEER_SHOT 2");
			} else if (c.equals("LifeLink")) {
				flavour(c, "char", "talent LIFE_LINK 2");
			} else {
				flavour(c, "char");
			}
		}
		flavour("Light", "hero", "levelview 4");
		flavour("TimeStasis", "hero");
		flavour("Invisibility", "hero");

		run("Recharging remainder", "on char", "affect Recharging 0.4", "call remainder", "affect Recharging 3",
				"call remainder");
		run("Roots on a flier", "on char", "fly", "affect Roots 5", "state");
		run("Levitation lifts roots", "on char", "other Roots 5", "affect Levitation 4", "state",
				"call detachesWithinDelay 3", "call detachesWithinDelay 5", "detach", "state");
		run("Terror recovers", "on char", "affect Terror 12", "call recover", "state", "set ignoreNextHit true",
				"call recover", "state", "call recover", "call recover", "state");
		run("Invisibility for an assassin", "on hero", "subclass ASSASSIN", "affect Invisibility 5", "state",
				"static Invisibility dispel T", "state");
		run("Invisibility stacks", "on char", "inv 1", "affect Invisibility 3", "state", "detach", "state");
		run("Invulnerability clears paralysis", "on char", "other Paralysis 5", "affect Invulnerability 3", "state",
				"immune Paralysis", "immunities");
		run("MagicImmune clears magic debuffs", "on char", "other Weakness 5", "other Vulnerable 5", "other Slow 5",
				"affect MagicImmune 10", "state", "immune Weakness", "immune Slow");
		run("MagicImmune on the hero", "on hero", "affect MagicImmune 4", "state", "detach", "state");
		run("MagicalSight", "on char", "affect MagicalSight 10", "immunities", "immune Paralysis");
		run("Light on the hero", "on hero", "levelview 4", "affect Light 20", "state", "call weaken 5", "state",
				"detach", "state");
		run("LifeLink both ways", "on char", "char2", "linkboth 10", "state", "state2", "hp 0", "detach", "state",
				"state2");
		run("TimeStasis on the hero", "on hero", "affect TimeStasis 3", "state", "affect TimeStasis 2", "state",
				"detach", "state");
		run("SnipersMark", "on char", "affect SnipersMark 4", "call set 7 0.25", "state", "call actionName",
				"call actionIcon", "call indicatorColor", "bundle");
		run("Paralysis resistance", "on char", "hp 15", "fov 16", "seed 4242", "affect Paralysis 10",
				"call processDamage 3", "state", "call processDamage 5", "state", "call processDamage 8", "state",
				"call processDamage 13", "state", "cur ParalysisResist", "state", "call immunities", "immune Paralysis",
				"act 12", "bundle");
		run("Paralysis breaks out of view", "on char", "hp 4", "seed 99", "affect Paralysis 10",
				"call processDamage 9", "state", "call processDamage 9", "state");
		run("ParalysisResist alone", "on char", "affect ParalysisResist", "set damage 23", "act 6", "info");

		run("MagicalSleep heals an ally", "on char", "ally", "hp 17", "affect MagicalSleep", "state", "act 4",
				"state");
		run("MagicalSleep on a healthy ally", "on char", "ally", "affect MagicalSleep", "state");
		run("MagicalSleep on an enemy", "on char", "affect MagicalSleep", "state", "act 2", "info", "detach",
				"state");
		run("MagicalSleep on the hero", "on hero", "hp 18", "affect MagicalSleep", "act 3", "state");
		run("MagicalSleep on the healthy hero", "on hero", "affect MagicalSleep", "state");

		run("Hunger grows", "on hero", "affect Hunger", "info", "call satisfy -296.5", "act 5", "info",
				"call hunger", "call isStarving", "bundle");
		run("Hunger starves", "on hero", "ht 200", "hp 200", "affect Hunger", "call affectHunger -449.5", "act 12",
				"info", "call isStarving");
		run("Hunger overflows", "on hero", "ht 200", "hp 200", "affect Hunger", "call affectHunger -440",
				"call affectHunger -100", "state", "call affectHunger 30", "state", "call affectHunger -5 true",
				"call affectHunger 1000", "state", "call affectHunger 7 true", "state", "bundle");
		run("Hunger in shadows", "on hero", "affect Hunger", "call satisfy -298", "other Shadows", "cur Shadows",
				"call prolong", "cur Hunger", "act 4");
		run("Hunger paused on a locked floor", "on hero", "affect Hunger", "locked", "act 2", "state");
		run("Hunger while well fed", "on hero", "affect Hunger", "other WellFed", "cur WellFed", "call reset",
				"cur Hunger", "act 2", "call affectHunger -10.5", "state", "call affectHunger 5", "state");
		run("Hunger on a character", "on char", "affect Hunger", "act 2", "state");
		// a turn at a time from whole levels, as in play: newLevel lands on HUNGRY and STARVING exactly
		run("Hunger at the thresholds", "on hero", "affect Hunger", "call satisfy -299", "act 2", "info",
				"call satisfy -148", "act 2", "info", "state");
		run("Hunger fed to the thresholds", "on hero", "affect Hunger", "call satisfy -300", "info",
				"call affectHunger -150", "state", "info");

		run("Regeneration", "on hero", "hp 5", "affect Regeneration", "act 22", "info");
		run("Regeneration to full", "on hero", "hp 19", "affect Regeneration", "act 11");
		run("Regeneration on a locked floor", "on hero", "hp 5", "other LockedFloor", "cur LockedFloor",
				"set left 0.5", "affect Regeneration", "act 11", "static Regeneration regenOn");
		run("Regeneration while starving", "on hero", "hp 5", "other Hunger", "cur Hunger",
				"call affectHunger -450", "affect Regeneration", "act 12", "bundle");

		run("LockedFloor", "on hero", "locked", "affect LockedFloor", "act 3", "call addTime 10", "state",
				"call removeTime 60", "call regenOn", "info", "bundle", "unlocked", "act 1", "state");
		run("LockedFloor with stronger bosses", "challenge 256", "on hero", "affect LockedFloor", "state",
				"call addTime 100", "state");

		run("LostInventory", "on hero", "affect LostInventory", "state", "info", "detach", "state");

		run("Ooze in the sewers", "on char", "depth 3", "affect Ooze", "call set 6", "call totalIncomingDMG", "info",
				"act 7");
		run("Ooze against Goo", "on char", "depth 5", "affect Ooze", "call set 4", "call totalIncomingDMG", "act 5");
		run("Ooze deeper", "on char", "depth 11", "affect Ooze", "call set 3.5", "call totalIncomingDMG", "act 4");
		run("Ooze washed off", "on char", "depth 2", "water 16", "affect Ooze", "call set 5", "act 2");
		run("Ooze over water while flying", "on char", "depth 4", "water 16", "fly", "affect Ooze", "call set 3",
				"act 4");
		run("Ooze extended", "on char", "depth 4", "affect Ooze", "call set 5", "call extend 3.5", "info", "bundle");

		run("Poison", "on char", "nosprite", "affect Poison", "call set 7", "call set 3", "call totalIncomingDMG",
				"info", "act 8", "state");
		run("Poison extended", "on char", "nosprite", "affect Poison", "call set 4.5", "call extend 2.5",
				"call totalIncomingDMG", "call delay 2", "state", "info", "bundle");

		run("ToxicImbue", "on char", "nosprite", "other Poison", "affect ToxicImbue", "state", "immunities",
				"immune Poison", "call set 2", "info", "act 8", "state");
		run("ToxicImbue extended", "on char", "affect ToxicImbue", "call set 10", "call extend 2.5", "info",
				"bundle");

		run("WellFed", "on char", "hp 10", "affect WellFed", "call reset", "set left 37", "act 22", "info",
				"call extend 2.5", "bundle");
		run("WellFed on a diet", "challenge 1", "on char", "affect WellFed", "call reset", "state", "info");
		run("WellFed runs out", "on hero", "hp 19", "affect WellFed", "set left 0", "act 2", "state");

		run("PhysicalEmpower", "on char", "talent STRENGTHENING_MEAL 2", "affect PhysicalEmpower", "call set 3 2",
				"call set 1 5", "call set 2 2", "info", "bundle");
		run("WandEmpower", "on char", "affect WandEmpower", "call set 4 2", "call set 2 1", "info", "bundle");
		run("ScrollEmpower", "on char", "affect ScrollEmpower", "call reset 2", "call reset 1", "info", "call use",
				"info", "call use", "state", "bundle");

		run("Shadows", "on hero", "affect Shadows", "call prolong", "state", "info", "bundle", "act 3", "state");
		run("Shadows next to an enemy", "on hero", "mob Test 17", "make Shadows", "attach", "state",
				"mobalign ALLY", "attach", "state");
		run("Shadows broken by an enemy", "on hero", "mob Test 10", "affect Shadows", "set left 5", "act 1",
				"mobpos 17", "mobalign ALLY", "act 1", "mobalign ENEMY", "act 1", "state");

		run("SwarmIntelTracker", "on char", "affect SwarmIntelTracker", "act 2", "info", "set leftAtZero 2.5",
				"bundle", "set alertRange 3", "info");
		run("SwarmIntelTracker sees a swarm", "on char", "mob Test 10", "mobalert 6", "mobspend 0.5",
				"affect SwarmIntelTracker", "act 1", "info", "charfov 10", "act 1", "info", "mob Test 11",
				"mobalert 9", "mobspend 2", "act 1", "charfov 11", "act 1", "info", "charpass 1.5", "nofov", "act 3",
				"info", "act 1", "info", "bundle");

		run("HoldFast for a warrior", "on hero", "affect HoldFast", "set pos 24", "talent HOLD_FAST 2", "seed 11",
				"call armorBonus", "call armorBonus", "static HoldFast buffDecayFactor T", "info", "act 1", "state",
				"bundle", "pos 25", "act 1", "state");
		run("HoldFast for a mage", "on hero", "class MAGE", "affect HoldFast", "set pos 24", "talent HOLD_FAST 3",
				"seed 12", "call armorBonus", "static HoldFast buffDecayFactor T", "talent HOLD_FAST 1",
				"static HoldFast buffDecayFactor T", "pos 23", "static HoldFast buffDecayFactor T", "state");

		run("PrismaticGuard", "on hero", "lvl 5", "affect PrismaticGuard", "call set 7", "act 3", "info",
				"call maxHP", "static PrismaticGuard maxHP H", "call isEmpowered", "bundle",
				"set powerOfManyTurns 3", "info", "act 4", "info");

		run("PinCushion", "on char", "affect PinCushion", "item a ThrowingStone 3", "split b a 1", "stick b",
				"stick a", "items", "info", "item c ThrowingStone 2", "stick c", "items", "bundle", "grab", "items",
				"grab", "state");

		run("Preparation", "on hero", "inv 1", "talent ENHANCED_LETHALITY 1", "talent ASSASSINS_REACH 2",
				"affect Preparation", "act 1", "info", "call attackLevel", "act 2", "info", "act 2", "info", "act 4",
				"info", "call attackLevel", "char2", "hp2 3", "call canKO T2", "hp2 9", "call canKO T2",
				"prop2 MINIBOSS", "call canKO T2", "seed 31", "call damageRoll T2", "call damageRoll T2", "bundle",
				"inv 0", "act 1", "state");

		run("Momentum", "on char", "affect Momentum", "call gainStack", "call gainStack", "info", "act 1", "act 1",
				"state", "inv 1", "talent SPEEDY_STEALTH 2", "act 1", "set freerunTurns 4",
				"set freerunCooldown 18", "info", "call speedMultiplier", "call evasionBonus 6 2", "act 2", "info",
				"set freerunTurns 0", "info", "call actionName", "call actionIcon", "call indicatorColor", "bundle",
				"call freerunning");
		run("Momentum fades", "on char", "affect Momentum", "set momentumStacks 7", "act 6", "info",
				"talent SPEEDY_STEALTH 3", "inv 1", "set freerunTurns 3", "call speedMultiplier");

		run("MonkEnergy", "on hero", "affect MonkEnergy", "set energy 4.5", "set cooldown 2", "info", "act 2",
				"info", "call energyCap", "lvl 30", "call energyCap", "call abilitiesEmpowered H",
				"talent MONASTIC_VIGOR 3", "call abilitiesEmpowered H", "call abilityUsed ab:Focus", "state",
				"ability Flurry", "ability Focus", "ability Dash", "ability DragonKick", "ability Meditate",
				"call actionName", "call actionIcon", "call indicatorColor", "bundle");
		run("MonkEnergy empowered", "on hero", "affect MonkEnergy", "set energy 12", "ability Flurry",
				"ability DragonKick", "ability Meditate", "call indicatorColor", "call abilityUsed ab:Meditate",
				"info");
		run("FocusBuff", "on char", "affect FocusBuff", "info", "state");

		// MonkEnergy.gainEnergy: what each kill gives, the cap, and when the action is offered
		run("MonkEnergy gains from kills", "on hero", "affect MonkEnergy", "mob Test 10", "gain", "action",
				"mobprop BOSS", "gain", "mob Test 11", "mobprop MINIBOSS", "gain", "mobprop BOSS", "gain", "state");
		run("MonkEnergy gains half", "on hero", "affect MonkEnergy", "mob Ghoul 10", "gain", "action",
				"mob RipperDemon 11", "gain", "action", "mob Larva 12", "gain", "mob Wraith 9", "gain");
		run("MonkEnergy gains past the cap in an ability", "on hero", "affect MonkEnergy", "set energy 9.5",
				"other UnarmedAbilityTracker", "cur MonkEnergy", "mob Test 10", "mobprop BOSS", "gain",
				"cur UnarmedAbilityTracker", "detach", "cur MonkEnergy", "gain");
		run("MonkEnergy gains while cooling down", "on hero", "affect MonkEnergy", "set cooldown 2", "mob Test 10",
				"gain", "action", "set cooldown 0", "gain", "action");
		run("MonkEnergy gains on a locked floor", "on hero", "other LockedFloor", "cur LockedFloor", "set left 0.5",
				"affect MonkEnergy", "mob Test 10", "gain", "action", "cur LockedFloor", "set left 1",
				"cur MonkEnergy", "gain", "action");
		run("MonkEnergy gains unencumbered", "on hero", "affect MonkEnergy", "mob Test 10",
				"talent UNENCUMBERED_SPIRIT 3", "gain", "armor 1", "set energy 0", "gain", "armor 2", "set energy 0",
				"gain", "armor 3", "set energy 0", "gain", "armor 4", "set energy 0", "gain", "weapon 1",
				"set energy 0", "gain", "weapon 2", "set energy 0", "gain", "weapon 3", "set energy 0", "gain",
				"weapon 4", "set energy 0", "gain", "weapon stone", "set energy 0", "gain",
				"talent UNENCUMBERED_SPIRIT 2", "armor 1", "weapon 1", "set energy 0", "gain", "armor 3", "weapon 3",
				"set energy 0", "gain", "talent UNENCUMBERED_SPIRIT 1", "armor 1", "weapon 2", "set energy 0", "gain",
				"armor 4", "weapon 4", "set energy 0", "gain", "mobprop MINIBOSS", "armor 1", "weapon 1",
				"set energy 0", "gain");

		run("SuperNovaTracker", "on char", "nosprite", "affect SuperNovaTracker", "state", "set depth 2", "act 2", "state",
				"set harmsAllies false", "set pos 17", "bundle");
		run("NovaBombImmune", "on char", "affect NovaBombImmune 1", "immunities");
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
		Path profile = java.nio.file.Files.createTempDirectory("buffs2-oracle-profile");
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
					s.forEach(BuffsOracle::deleteTree);
				}
			}
			java.nio.file.Files.deleteIfExists(p);
		} catch (java.io.IOException e) {
			// a temporary profile left behind does no harm
		}
	}
}
