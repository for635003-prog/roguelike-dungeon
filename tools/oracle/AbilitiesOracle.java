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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.ArmorAbility;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.Ratmogrify;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.mage.WarpBeacon;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.DeathMark;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.ShadowClone;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.rogue.SmokeBomb;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.Endure;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.HeroicLeap;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Goo;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Snake;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Wraith;
import com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.effects.Pushing;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClassArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.WarriorArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfWarding;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MagesStaff;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MeleeWeapon;
import com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.AttackIndicator;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions;
import com.watabou.noosa.NinePatch;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.ui.TargetHealthIndicator;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.Visual;
import com.watabou.noosa.particles.Emitter;
import com.watabou.noosa.tweeners.Delayer;
import com.watabou.noosa.tweeners.Tweener;
import com.watabou.utils.Bundle;
import com.watabou.utils.Callback;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import com.watabou.utils.SparseArray;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.*;

// Prints what the original gives for the armor abilities, for tests/spec/abilities.spec.luau. The
// original is the build of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on
// JDK 17):
//   bash tools/oracle/run-abilities.sh > tests/fixtures/abilities.txt
// Lines are tab-separated; text has its backslashes, tabs and newlines escaped; floats are
// Float.toString.
//   A   per ability: name, short and full descriptions, icon, talents, prompt, targeting, base cost,
//       chargeUse with 0-4 points of Heroic Energy
//   B   chargeUse and the prompt under the abilities' own modifiers (Double Jump, Double Mark, Shadow
//       Step, a shadow clone up, Remote Beacon)
//   C   activations on a test level under three seeds each: the hero, the class armor's charge, the
//       chars, new mobs, the level, the log and the next int
//   T*  the nested classes: EndureTracker, DeathMarkTracker with Fear the Reaper and Deathly
//       Durability, TransmogRat (TRM: made an ally), NinjaLog, ShadowAlly (TSS: its speed; TSW:
//       with the hero's weapon and armor),
//       WarpBeaconTracker (with their saves)
//   W*  WarpBeacon's window: its texts, and each option through the anonymous WndOptions' onSelect
//       (made without its constructor: a WndOptions needs fonts), under two seeds
// Headless there is no scene. The view is replaced where it would stop the logic or draw from the
// game's generator: every sprite is a RecSprite (draws nothing; jump() calls its callback at once, as
// the animation ending would); the hero's sprite is not visible (SpellSprite.show then returns before
// it asks the scene for a sprite); a sprite's parent group makes a MagicMissile that only keeps its
// callback, and keeps a Delayer it is given; the oracle then calls those callbacks, the delayers'
// onComplete and the plain actors an ability adds, one at a time, in the order they were made (the
// order the animations would end, since each starts after the one before). CellEmitter is the view
// stub of stubs-wands (an emitter that starts nothing). TargetHealthIndicator.instance is one made
// without its constructor. Cases that spawn mobs through GameScene.add (Ratforcements, Shadow Clone)
// run with a GameScene made without create(), every Group field a new Group, so the new mobs get
// their own sprites and are added as actors, as in the game.
public class AbilitiesOracle {

	static final StringBuilder OUT = new StringBuilder();

	static String esc(Object o) {
		if (o == null) return "null";
		if (o instanceof Float) return Float.toString((Float) o);
		return o.toString().replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t");
	}

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) OUT.append('\t');
			OUT.append(esc(parts[i]));
		}
		OUT.append('\n');
	}

	static String simple(Object o) {
		if (o == null) return "null";
		Class<?> c = o instanceof Class ? (Class<?>) o : o.getClass();
		return c.getName().replaceAll(".*[.$]", "");
	}

	static String where(Throwable e) {
		StackTraceElement[] st = e.getStackTrace();
		String at = st.length > 0 ? st[0].getClassName().replaceAll(".*[.]", "") + ":" + st[0].getLineNumber() : "?";
		return simple(e) + "@" + at;
	}

	static Object field(Object o, String name) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field f = k.getDeclaredField(name);
				f.setAccessible(true);
				return f.get(o);
			} catch (NoSuchFieldException e) {
				// up to the superclass
			}
		}
		throw new NoSuchFieldException(name);
	}

	static void setField(Object o, String name, Object v) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field f = k.getDeclaredField(name);
				f.setAccessible(true);
				f.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				// up to the superclass
			}
		}
		throw new NoSuchFieldException(name);
	}

	static sun.misc.Unsafe unsafe() throws Exception {
		Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		f.setAccessible(true);
		return (sun.misc.Unsafe) f.get(null);
	}

	static final StringBuilder LOG = new StringBuilder();

	static void log(String s) {
		if (LOG.length() > 0) LOG.append('|');
		LOG.append(s);
	}

	// ---------- the view ----------

	// what a sprite's parent was handed, in order: missiles with a callback, delayers
	static final List<Object> PENDING = new ArrayList<>();

	public static class FakeMissile extends MagicMissile {
		void keep(int type, Callback cb) {
			log("missile " + type + (cb == null ? "" : " cb"));
			if (cb != null) PENDING.add(cb);
		}

		@Override
		public void reset(int type, int from, int to, Callback callback) {
			keep(type, callback);
		}

		@Override
		public void reset(int type, Visual from, Visual to, Callback callback) {
			keep(type, callback);
		}

		@Override
		public void reset(int type, Visual from, int to, Callback callback) {
			keep(type, callback);
		}

		@Override
		public void reset(int type, PointF from, PointF to, Callback callback) {
			keep(type, callback);
		}
	}

	public static class CaptureGroup extends Group {
		@Override
		public synchronized Gizmo recycle(Class<? extends Gizmo> c) {
			if (MagicMissile.class.isAssignableFrom(c)) return new FakeMissile();
			return super.recycle(c);
		}

		@Override
		public synchronized Gizmo add(Gizmo g) {
			if (g instanceof Delayer) {
				log("delayer");
				PENDING.add(g);
			}
			return g;
		}
	}

	static final CaptureGroup PARENT = new CaptureGroup();

	// a CharSprite that draws nothing; its zap, operate and jump are logged, a jump lands at once
	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			parent = PARENT;
		}

		@Override public void showAlert() {}
		@Override public void hideAlert() {}
		@Override public void showLost() {}
		@Override public void showInvestigate() {}
		@Override public void interruptMotion() {}
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {}
		@Override public void add(State state) {}
		@Override public void remove(State state) {}
		@Override public void flash() {}
		@Override public void idle() {}
		@Override public void move(int from, int to) {}
		@Override public void turnTo(int from, int to) {}
		@Override public void killAndErase() { log("erase"); }
		@Override public void alpha(float a) {}
		@Override public void attack(int cell) {}
		@Override public Emitter emitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public Emitter centerEmitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public Emitter bottomEmitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public PointF center() { return new PointF(); }
		@Override public PointF destinationCenter() { return new PointF(); }
		@Override public void burst(int color, int n) {}
		@Override public void die() {}
		@Override public void place(int cell) {}
		@Override public void bloodBurstA(PointF from, int damage) {}
		@Override public boolean looping() { return false; }

		@Override
		public void zap(int cell) {
			log("zap " + cell);
		}

		@Override
		public void operate(int cell) {
			log("operate " + cell);
		}

		@Override
		public void jump(int from, int to, Callback callback) {
			log("jump " + from + ">" + to);
			callback.call();
		}
	}

	public static class RecItemSprite extends ItemSprite {
		@Override
		public void drop() {
			log("sprite drop");
		}

		@Override
		public void drop(int from) {
			log("sprite drop " + from);
		}
	}

	static ItemSprite itemSprite() {
		try {
			return (ItemSprite) unsafe().allocateInstance(RecItemSprite.class);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	// ---------- the test level ----------

	static final int W = 12, H = 10;

	public static class TestLevel extends SewerLevel {
		void setRooms(Room r) {
			rooms = new ArrayList<>();
			rooms.add(r);
		}

		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + simple(item) + "x" + item.quantity() + " " + cell);
			Heap h = new Heap();
			h.sprite = itemSprite();
			return h;
		}
	}

	static int cell(int x, int y) {
		return x + y * W;
	}

	static int xy(String s) {
		if (s.equals("null")) return -1;
		String[] p = s.split(",");
		return cell(Integer.parseInt(p[0]), Integer.parseInt(p[1]));
	}

	static int[] MAP;

	// walls around; a wall at x=8 with a door at y=4 and a secret door at y=6; water, grass, embers
	// and a barricade; every cell seen and visited by the hero
	static TestLevel makeLevel() {
		// kills and badges count from nothing in every case
		com.shatteredpixel.shatteredpixeldungeon.Statistics.reset();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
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
			if (x == 8 && y > 0 && y < H - 1) l.map[i] = Terrain.WALL;
		}
		l.map[cell(8, 4)] = Terrain.DOOR;
		l.map[cell(8, 6)] = Terrain.SECRET_DOOR;
		l.map[cell(3, 6)] = Terrain.WATER;
		l.map[cell(4, 6)] = Terrain.WATER;
		l.map[cell(5, 2)] = Terrain.BARRICADE;
		l.map[cell(6, 7)] = Terrain.HIGH_GRASS;
		l.map[cell(5, 7)] = Terrain.GRASS;
		l.map[cell(3, 8)] = Terrain.EMBERS;
		l.buildFlagMaps();
		l.cleanWalls();
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		l.setRooms(room);
		for (int i = 0; i < l.length(); i++) {
			l.heroFOV[i] = true;
			l.visited[i] = true;
		}
		Dungeon.level = l;
		MAP = l.map.clone();
		return l;
	}

	static final int HERO_POS = 2 + 4 * W;

	static Hero newHero(String cls) {
		Hero h = new Hero();
		h.heroClass = HeroClass.valueOf(cls);
		Dungeon.hero = h;
		return h;
	}

	// the hero on the level, with talents "NAME=points,..." in one tier
	static Hero heroOnLevel(String cls, String talents, int pos) {
		Hero h = newHero(cls);
		h.talents.clear();
		LinkedHashMap<Talent, Integer> tier = new LinkedHashMap<>();
		if (!talents.equals("-")) {
			for (String t : talents.split(",")) {
				String[] p = t.split("=");
				tier.put(Talent.valueOf(p[0]), Integer.parseInt(p[1]));
			}
		}
		h.talents.add(tier);
		h.pos = pos;
		h.sprite = new RecSprite();
		h.sprite.visible = false;
		h.sprite.ch = h;
		h.fieldOfView = new boolean[Dungeon.level.length()];
		Arrays.fill(h.fieldOfView, true);
		Actor.add(h);
		// Item.curUser (protected): set by ClassArmor.execute before an ability is used
		try {
			Field cu = Item.class.getDeclaredField("curUser");
			cu.setAccessible(true);
			cu.set(null, h);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
		return h;
	}

	// mob specs "pos:HP:HT:flags": E an enemy rat, A an allied rat, N an enemy snake, B Goo,
	// T a TransmogRat made from an enemy snake, W a ward, U a wraith (undead); H hunting
	static List<Char> placeMobs(String specs) throws Exception {
		List<Char> out = new ArrayList<>();
		if (specs.equals("-")) return out;
		for (String spec : specs.split(",")) {
			String[] p = spec.split(":");
			String f = p[3];
			Mob m;
			if (f.contains("W")) m = new WandOfWarding.Ward();
			else if (f.contains("N")) m = new Snake();
			else if (f.contains("B")) m = new Goo();
			else if (f.contains("U")) m = new Wraith();
			else if (f.contains("T")) {
				Snake s = new Snake();
				s.pos = Integer.parseInt(p[0]);
				Ratmogrify.TransmogRat r = new Ratmogrify.TransmogRat();
				r.setup(s);
				m = r;
			} else m = new Rat();
			m.pos = Integer.parseInt(p[0]);
			m.HT = Integer.parseInt(p[2]);
			m.HP = Integer.parseInt(p[1]);
			if (f.contains("A")) m.alignment = Char.Alignment.ALLY;
			if (f.contains("H")) m.state = m.HUNTING;
			m.sprite = new RecSprite();
			m.sprite.ch = m;
			Dungeon.level.mobs.add(m);
			Actor.add(m);
			out.add(m);
		}
		return out;
	}

	static String buffs(Char ch) throws Exception {
		StringBuilder s = new StringBuilder();
		for (Buff b : ch.buffs()) {
			if (s.length() > 0) s.append(';');
			s.append(simple(b)).append(':').append(Float.toString(b.cooldown()));
			if (b instanceof ShieldBuff) s.append(":s").append(((ShieldBuff) b).shielding());
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static String charLine(Char ch) throws Exception {
		return simple(ch) + "@" + ch.pos + ":" + ch.HP + "/" + ch.HT + ":" + ch.isAlive() + ":" + ch.alignment.name()
				+ ":" + Float.toString(ch.cooldown()) + ":" + buffs(ch);
	}

	static String levelState() {
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < MAP.length; i++) {
			if (Dungeon.level.map[i] != MAP[i]) s.append(s.length() > 0 ? "," : "").append(i).append('=')
					.append(Dungeon.level.map[i]);
		}
		s.append(" blobs");
		List<Blob> blobs = new ArrayList<>(Dungeon.level.blobs.values());
		blobs.sort(Comparator.comparing(b -> simple(b)));
		for (Blob b : blobs) {
			s.append(' ').append(simple(b)).append(':').append(b.volume).append(':');
			for (int i = 0; i < b.cur.length; i++) {
				if (b.cur[i] > 0) s.append(i).append('=').append(b.cur[i]).append(',');
			}
		}
		s.append(" plants");
		for (int i = 0; i < Dungeon.level.length(); i++) {
			Plant p = Dungeon.level.plants.get(i);
			if (p != null) s.append(' ').append(i).append('=').append(simple(p));
		}
		s.append(" mapped");
		for (int i = 0; i < Dungeon.level.length(); i++) {
			if (Dungeon.level.mapped[i]) s.append(' ').append(i);
		}
		return s.toString();
	}

	// mobs on the level that were not placed, and actors that are not chars
	static String extra(List<Char> chars) throws Exception {
		List<String> out = new ArrayList<>();
		for (Mob m : Dungeon.level.mobs) {
			if (!chars.contains(m)) out.add(charLine(m) + ":" + Actor.all().contains(m));
		}
		Collections.sort(out);
		return String.join(",", out);
	}

	// the Pushing actors left, run in the order of their chars' ids as their animations would end
	static String runPushes() throws Exception {
		List<Pushing> pushes = new ArrayList<>();
		for (Actor a : Actor.all()) {
			if (a instanceof Pushing) pushes.add((Pushing) a);
		}
		pushes.sort(Comparator.comparingInt(p -> {
			try {
				return ((Char) field(p, "ch")).id();
			} catch (Exception e) {
				throw new RuntimeException(e);
			}
		}));
		StringBuilder s = new StringBuilder();
		for (Pushing p : pushes) {
			Char ch = (Char) field(p, "ch");
			s.append(s.length() > 0 ? "," : "").append(simple(ch)).append('@').append(field(p, "from")).append('>')
					.append(field(p, "to"));
			Actor.remove(p);
			Callback cb = (Callback) field(p, "callback");
			if (cb != null) cb.call();
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static final Method ON_COMPLETE, ACT;
	static {
		try {
			ON_COMPLETE = Tweener.class.getDeclaredMethod("onComplete");
			ON_COMPLETE.setAccessible(true);
			ACT = Actor.class.getDeclaredMethod("act");
			ACT.setAccessible(true);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	// the missiles' callbacks and the delayers, first made first, then the plain actors an ability
	// added (lowest id first), until none is left
	static void drive() throws Exception {
		for (int guard = 0; guard < 100; guard++) {
			if (!PENDING.isEmpty()) {
				Object o = PENDING.remove(0);
				if (o instanceof Callback) ((Callback) o).call();
				else ON_COMPLETE.invoke(o);
				continue;
			}
			Actor plain = null;
			for (Actor a : Actor.all()) {
				if (!(a instanceof Char) && !(a instanceof Pushing) && !(a instanceof Blob) && !(a instanceof Buff)
						&& (plain == null || a.id() < plain.id())) plain = a;
			}
			if (plain == null) return;
			log("actor");
			ACT.invoke(plain);
		}
		throw new IllegalStateException("drive never ended");
	}

	// GameScene.scene: one made without create(), every Group field a new Group
	static void scene(boolean up) throws Exception {
		Field sc = GameScene.class.getDeclaredField("scene");
		sc.setAccessible(true);
		if (!up) {
			sc.set(null, null);
			return;
		}
		GameScene gs = (GameScene) unsafe().allocateInstance(GameScene.class);
		for (Field fl : GameScene.class.getDeclaredFields()) {
			if (!Modifier.isStatic(fl.getModifiers()) && fl.getType() == Group.class) {
				fl.setAccessible(true);
				fl.set(gs, new Group());
			}
		}
		sc.set(null, gs);
	}

	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.";
	static final String[] ABILITIES = { "warrior.HeroicLeap", "warrior.Shockwave", "warrior.Endure", "Ratmogrify",
			"mage.ElementalBlast", "mage.WildMagic", "mage.WarpBeacon", "rogue.SmokeBomb", "rogue.DeathMark",
			"rogue.ShadowClone" };

	static ArmorAbility ability(String name) throws Exception {
		return (ArmorAbility) Class.forName(PKG + name).getDeclaredConstructor().newInstance();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("abilities-oracle-profile");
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
			Messages.setup(Languages.ENGLISH);
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					log("glog " + text);
					return false;
				}
			});
			com.shatteredpixel.shatteredpixeldungeon.journal.Notes.reset();
			com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
			Dungeon.challenges = 0;
			Dungeon.depth = 3;
			Dungeon.branch = 0;
			Field sel = GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			sel.set(null, unsafe().allocateInstance(com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector.class));
			TargetHealthIndicator.instance = (TargetHealthIndicator) unsafe().allocateInstance(TargetHealthIndicator.class);
			// a Game with no scene up (ElementalBlast.desc asks Game.scene())
			Game.instance = (Game) unsafe().allocateInstance(Game.class);
			// a camera to shake (PixelScene.shake asks Camera.main)
			com.watabou.noosa.Camera.main = new com.watabou.noosa.Camera(0, 0, 100, 100, 1);

			texts();
			costs();
			activations();
			trackers();
			warps();

			OutputStream o = real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	// ---------- A: texts and costs ----------

	static String talents(ArmorAbility a) {
		StringBuilder s = new StringBuilder();
		for (Talent t : a.talents()) s.append(s.length() > 0 ? "," : "").append(t.name());
		return s.toString();
	}

	static void texts() throws Exception {
		Actor.clear();
		makeLevel();
		for (String name : ABILITIES) {
			Hero h = heroOnLevel("WARRIOR", "-", HERO_POS);
			ArmorAbility a = ability(name);
			StringBuilder costs = new StringBuilder();
			for (int he = 0; he <= 4; he++) {
				h.talents.get(0).put(Talent.HEROIC_ENERGY, he);
				costs.append(he > 0 ? "," : "").append(Float.toString(a.chargeUse(h)));
			}
			line("A", name, a.name(), a.shortDesc(), a.desc(), a.icon(), talents(a), a.targetingPrompt(),
					a.useTargeting(), field(a, "baseChargeUse"), costs);
			Actor.clear();
		}
		Dungeon.hero = null;
	}

	// ability, talents, flags: D DoubleJumpTracker, M DoubleMarkTracker, I invisible, C a clone up,
	// W a warp beacon placed
	static final String[] COSTS = { "warrior.HeroicLeap DOUBLE_JUMP=1 -", "warrior.HeroicLeap DOUBLE_JUMP=1 D",
			"warrior.HeroicLeap DOUBLE_JUMP=3 D", "warrior.HeroicLeap DOUBLE_JUMP=4,HEROIC_ENERGY=2 D",
			"warrior.HeroicLeap - D", "rogue.DeathMark DOUBLE_MARK=2 -", "rogue.DeathMark DOUBLE_MARK=2 M",
			"rogue.DeathMark DOUBLE_MARK=4,HEROIC_ENERGY=3 M", "rogue.SmokeBomb SHADOW_STEP=2 -",
			"rogue.SmokeBomb SHADOW_STEP=2 I", "rogue.SmokeBomb SHADOW_STEP=4,HEROIC_ENERGY=1 I", "rogue.SmokeBomb - I",
			"rogue.ShadowClone - -", "rogue.ShadowClone - C", "mage.WarpBeacon - -", "mage.WarpBeacon REMOTE_BEACON=1 -",
			"mage.WarpBeacon REMOTE_BEACON=1 W", "Ratmogrify RATSISTANCE=1 -" };

	static void costs() throws Exception {
		for (String c : COSTS) {
			String[] p = c.split(" ");
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("WARRIOR", p[1], HERO_POS);
			if (p[2].contains("D")) Buff.affect(h, HeroicLeap.DoubleJumpTracker.class, 3f);
			if (p[2].contains("M")) Buff.affect(h, DeathMark.DoubleMarkTracker.class, 0.01f);
			if (p[2].contains("I")) h.invisible = 1;
			if (p[2].contains("C")) {
				ShadowClone.ShadowAlly ally = new ShadowClone.ShadowAlly();
				ally.pos = cell(3, 4);
				Actor.add(ally);
			}
			if (p[2].contains("W")) new WarpBeacon.WarpBeaconTracker().attachTo(h);
			ArmorAbility a = ability(p[0]);
			line("B", c, Float.toString(a.chargeUse(h)), a.targetingPrompt(), a.useTargeting());
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- C: activations ----------

	// ability, class, talents, hero x,y, target x,y (or null), mobs (x,y:HP:HT:flags joined by /),
	// options joined by ',': rooted, invis, dj (DoubleJumpTracker), dm (DoubleMarkTracker), endure
	// (an EndureTracker already up), scene, lvl=N, staff=Wand (a MagesStaff with that wand),
	// wand=Wand:charges[:c] (in the backpack, identified, c cursed), str=N
	static final String[] CASES = {
			// 0-4 HeroicLeap
			"warrior.HeroicLeap WARRIOR - 2,4 6,4 - -",
			"warrior.HeroicLeap WARRIOR BODY_SLAM=3,IMPACT_WAVE=2,DOUBLE_JUMP=1 2,4 6,4 7,4:20:20:E/6,3:20:20:E/5,5:20:20:A -",
			"warrior.HeroicLeap WARRIOR IMPACT_WAVE=4,BODY_SLAM=1 2,4 5,4 5,4:20:20:E/6,4:20:20:E -",
			"warrior.HeroicLeap WARRIOR - 2,4 6,4 - rooted",
			"warrior.HeroicLeap WARRIOR DOUBLE_JUMP=2 2,4 10,4 - dj",
			// 5-8 Shockwave
			"warrior.Shockwave WARRIOR - 2,4 2,4 - -",
			"warrior.Shockwave WARRIOR - 2,4 6,4 4,4:30:30:E/5,3:30:30:E/6,6:30:30:E -",
			"warrior.Shockwave WARRIOR EXPANDING_WAVE=2,STRIKING_WAVE=3,SHOCK_FORCE=3 2,4 7,4 4,4:30:30:E/5,3:30:30:E/6,6:30:30:E/3,4:30:30:A str=14",
			"warrior.Shockwave WARRIOR STRIKING_WAVE=4,SHOCK_FORCE=4 2,4 5,5 4,5:30:30:E/3,5:30:30:N -",
			// 9-10 Endure
			"warrior.Endure WARRIOR - 2,4 null - -",
			"warrior.Endure WARRIOR SHRUG_IT_OFF=2 2,4 null - endure",
			// 11-17 Ratmogrify
			"Ratmogrify WARRIOR - 2,4 5,4 - -",
			"Ratmogrify WARRIOR - 2,4 2,4 - -",
			"Ratmogrify WARRIOR RATFORCEMENTS=3 2,4 2,4 3,4:20:20:E scene",
			"Ratmogrify WARRIOR - 2,4 5,4 5,4:20:20:E -",
			"Ratmogrify WARRIOR - 2,4 5,4 5,4:15:15:NH -",
			"Ratmogrify WARRIOR - 2,4 5,4 5,4:100:100:B -",
			"Ratmogrify WARRIOR RATLOMACY=2 2,4 5,4 5,4:15:15:T -",
			// 18-35 ElementalBlast
			"mage.ElementalBlast MAGE - 2,4 null - -",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=MagicMissile",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Lightning",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Disintegration",
			"mage.ElementalBlast MAGE BLAST_RADIUS=2 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Fireblast",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Corrosion",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=BlastWave",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=LivingEarth",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Frost",
			"mage.ElementalBlast MAGE BLAST_RADIUS=3 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=PrismaticLight",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:8:8:W/3,6:30:30:E staff=Warding",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:15:20:A staff=Transfusion",
			"mage.ElementalBlast MAGE - 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Corruption",
			"mage.ElementalBlast MAGE ELEMENTAL_POWER=2 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Regrowth",
			"mage.ElementalBlast MAGE ELEMENTAL_POWER=3,REACTIVE_BARRIER=2 2,4 null 4,4:30:30:E/3,6:30:30:E/4,3:30:30:E staff=MagicMissile",
			"mage.ElementalBlast MAGE REACTIVE_BARRIER=4,BLAST_RADIUS=1 2,4 null 4,4:30:30:E/3,6:30:30:E/2,5:20:20:A staff=Lightning",
			"mage.ElementalBlast MAGE ELEMENTAL_POWER=1 7,4 null 5,4:30:30:E/6,6:30:30:E staff=Frost",
			"mage.ElementalBlast MAGE - 4,7 null 5,5:30:30:E staff=Fireblast",
			// 36-40 WildMagic
			"mage.WildMagic MAGE - 2,4 6,4 6,4:40:40:E -",
			"mage.WildMagic MAGE - 2,4 2,4 - wand=MagicMissile:2",
			"mage.WildMagic MAGE - 2,4 6,4 6,4:40:40:E wand=MagicMissile:2,wand=Frost:1",
			"mage.WildMagic MAGE FIRE_EVERYTHING=2,CONSERVED_MAGIC=2 2,4 6,4 6,4:60:60:E wand=MagicMissile:3,wand=Frost:3",
			"mage.WildMagic MAGE CONSERVED_MAGIC=3 2,4 6,5 - wand=MagicMissile:1,wand=Frost:0",
			// 41-44 WarpBeacon
			"mage.WarpBeacon MAGE - 2,4 5,4 - -",
			"mage.WarpBeacon MAGE REMOTE_BEACON=1 2,4 5,4 - -",
			"mage.WarpBeacon MAGE REMOTE_BEACON=2 2,4 0,0 - -",
			"mage.WarpBeacon MAGE - 2,4 2,4 - -",
			// 45-49 SmokeBomb
			"rogue.SmokeBomb ROGUE - 2,4 6,4 3,4:20:20:EH/3,3:20:20:A/7,7:20:20:E -",
			"rogue.SmokeBomb ROGUE HASTY_RETREAT=2,BODY_REPLACEMENT=2 2,4 6,4 3,4:20:20:EH/3,3:20:20:A -",
			"rogue.SmokeBomb ROGUE SHADOW_STEP=2 2,4 6,4 3,4:20:20:EH invis",
			"rogue.SmokeBomb ROGUE - 2,4 9,4 - -",
			"rogue.SmokeBomb ROGUE - 2,4 6,4 - rooted",
			// 50-53 DeathMark
			"rogue.DeathMark ROGUE - 2,4 5,4 5,4:20:20:E -",
			"rogue.DeathMark ROGUE DOUBLE_MARK=2 2,4 5,4 5,4:20:20:E -",
			"rogue.DeathMark ROGUE DOUBLE_MARK=2 2,4 5,4 5,4:20:20:E dm",
			"rogue.DeathMark ROGUE - 2,4 5,4 5,4:20:20:A -",
			// 54-56 ShadowClone
			"rogue.ShadowClone ROGUE - 2,4 null - scene",
			"rogue.ShadowClone ROGUE PERFECT_COPY=2 2,4 null 3,4:20:20:E scene,lvl=6",
			"rogue.ShadowClone ROGUE - 1,1 null 2,1:20:20:E/1,2:20:20:E/2,2:20:20:E scene",
			// 57 DeathMark, no target
			"rogue.DeathMark ROGUE - 2,4 5,4 - -",
			// 58-59 HeroicLeap's Body Slam with armor on (its share of the hero's armor)
			"warrior.HeroicLeap WARRIOR BODY_SLAM=3 2,4 6,4 7,4:40:40:E/6,3:40:40:E/5,5:40:40:E armor=Mail:1,str=16",
			"warrior.HeroicLeap WARRIOR BODY_SLAM=1,IMPACT_WAVE=1 2,4 5,4 6,4:40:40:E armor=Scale:2,str=16",
			// 60-61 Blast Wave with Elemental Power: knockback (int) *= a multiplier that is not 1
			"mage.ElementalBlast MAGE ELEMENTAL_POWER=1 2,4 null 4,4:30:30:E/2,7:30:30:E/5,6:30:30:E staff=BlastWave",
			"mage.ElementalBlast MAGE ELEMENTAL_POWER=2 2,4 null 4,4:30:30:E/2,7:30:30:E/3,5:30:30:E staff=BlastWave",
			// 62-63 Wild Magic through cursed wands (CursedWand.cursedZap, then the delayer)
			"mage.WildMagic MAGE - 2,4 6,4 6,4:40:40:E wand=MagicMissile:2:c",
			"mage.WildMagic MAGE - 2,4 6,4 6,4:40:40:E wand=Frost:1:c,wand=MagicMissile:1",
			// 64 Transfusion on an undead (damage, not charm), with Elemental Power
			"mage.ElementalBlast MAGE ELEMENTAL_POWER=2 2,4 null 4,4:30:30:U/3,6:30:30:E staff=Transfusion",
			// 65-66 Wild Magic's third shots where a draw can equal Fire Everything's points
			"mage.WildMagic MAGE FIRE_EVERYTHING=1 2,4 6,4 6,4:80:80:E wand=MagicMissile:3,wand=Frost:3",
			"mage.WildMagic MAGE FIRE_EVERYTHING=2 2,4 6,4 6,4:80:80:E wand=MagicMissile:4,wand=Lightning:3" };

	static String mobSpecs(String s) {
		if (s.equals("-")) return "-";
		StringBuilder out = new StringBuilder();
		for (String m : s.split("/")) {
			String[] p = m.split(":", 2);
			out.append(out.length() > 0 ? "," : "").append(xy(p[0])).append(':').append(p[1]);
		}
		return out.toString();
	}

	static Wand wand(String name) throws Exception {
		return (Wand) Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOf" + name)
				.getDeclaredConstructor().newInstance();
	}

	// an identified armor "Mail" of a level, with a glyph ("-" for none)
	static Armor armor(String name, int lvl, String glyph) throws Exception {
		Armor a = (Armor) Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.armor." + name + "Armor")
				.getDeclaredConstructor().newInstance();
		a.level(lvl);
		if (!glyph.equals("-")) a.inscribe((Armor.Glyph) Class
				.forName("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs." + glyph)
				.getDeclaredConstructor().newInstance());
		a.identify();
		return a;
	}

	// an identified melee weapon of a level, with an enchantment ("-" for none)
	static MeleeWeapon weapon(String name, int lvl, String ench) throws Exception {
		MeleeWeapon w = (MeleeWeapon) Class
				.forName("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee." + name)
				.getDeclaredConstructor().newInstance();
		w.level(lvl);
		if (!ench.equals("-")) w.enchant((Weapon.Enchantment) Class
				.forName("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments." + ench)
				.getDeclaredConstructor().newInstance());
		w.identify();
		return w;
	}

	static void options(Hero h, String opts) throws Exception {
		if (opts.equals("-")) return;
		for (String o : opts.split(",")) {
			if (o.equals("rooted")) h.rooted = true;
			else if (o.equals("invis")) h.invisible = 1;
			else if (o.equals("dj")) Buff.affect(h, HeroicLeap.DoubleJumpTracker.class, 3f);
			else if (o.equals("dm")) Buff.affect(h, DeathMark.DoubleMarkTracker.class, 0.01f);
			else if (o.equals("endure")) Buff.prolong(h, Endure.EndureTracker.class, 4f);
			else if (o.startsWith("lvl=")) h.lvl = Integer.parseInt(o.substring(4));
			else if (o.startsWith("str=")) h.STR = Integer.parseInt(o.substring(4));
			else if (o.startsWith("armor=")) {
				String[] p = o.substring(6).split(":");
				h.belongings.armor = armor(p[0], Integer.parseInt(p[1]), "-");
			}
			else if (o.startsWith("staff=")) {
				MagesStaff staff = new MagesStaff(wand(o.substring(6)));
				staff.identify();
				h.belongings.weapon = staff;
			} else if (o.startsWith("wand=")) {
				String[] p = o.substring(5).split(":");
				Wand w = wand(p[0]);
				w.identify();
				w.curCharges = Integer.parseInt(p[1]);
				if (p.length > 2 && p[2].equals("c")) w.cursed = true;
				h.belongings.backpack.items.add(w);
			}
		}
	}

	static String wands(Hero h) {
		StringBuilder s = new StringBuilder();
		for (Wand w : h.belongings.getAllItems(Wand.class)) {
			s.append(s.length() > 0 ? "," : "").append(simple(w)).append(':').append(w.curCharges).append(':')
					.append(Float.toString(w.partialCharge));
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static void activations() throws Exception {
		StringBuilder map = new StringBuilder();
		makeLevel();
		for (int t : MAP) map.append(map.length() > 0 ? "," : "").append(t);
		line("M", W, H, map);
		for (int id = 0; id < CASES.length; id++) {
			String[] c = CASES[id].split(" ");
			for (int seed = 1; seed <= 3; seed++) {
				Actor.clear();
				LOG.setLength(0);
				PENDING.clear();
				makeLevel();
				boolean withScene = c[6].contains("scene");
				scene(withScene);
				Hero h = heroOnLevel(c[1], c[2], xy(c[3]));
				options(h, c[6]);
				String mobs = mobSpecs(c[5]);
				List<Char> chars = placeMobs(mobs);
				ClassArmor armor = new WarriorArmor();
				armor.charge = 100f;
				ArmorAbility a = ability(c[0]);
				h.armorAbility = a;
				int t = xy(c[4]);
				Integer target = t < 0 ? null : t;
				line("C", id, seed, CASES[id], mobs);
				Random.pushGenerator(seed * 7777L + id);
				Generator.fullReset();
				String exc = "-";
				try {
					Method act = ArmorAbility.class.getDeclaredMethod("activate", ClassArmor.class, Hero.class,
							Integer.class);
					act.setAccessible(true);
					act.invoke(a, armor, h, target);
					drive();
				} catch (java.lang.reflect.InvocationTargetException e) {
					exc = where(e.getCause());
				} catch (Exception e) {
					exc = where(e);
				}
				String pushes = runPushes();
				line("CH", id, seed, charLine(h), h.pos, Float.toString(armor.charge), wands(h), exc, pushes);
				for (Char ch : chars) line("CC", id, seed, charLine(ch));
				line("CL", id, seed, levelState(), extra(chars), LOG, Random.Int());
				Random.popGenerator();
				scene(false);
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- T: the nested classes ----------

	static void trackers() throws Exception {
		Method setInitialHP = DeathMark.DeathMarkTracker.class.getDeclaredMethod("setInitialHP", int.class);
		setInitialHP.setAccessible(true);

		// TE: EndureTracker; Sustained Retribution, Shrug It Off, Even the Odds with enemies near
		String[] endure = { "-", "SHRUG_IT_OFF=1", "SHRUG_IT_OFF=4", "SUSTAINED_RETRIBUTION=2",
				"SUSTAINED_RETRIBUTION=3,EVEN_THE_ODDS=2", "EVEN_THE_ODDS=4,SHRUG_IT_OFF=2" };
		for (String tal : endure) {
			for (int near = 0; near <= 2; near += 2) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = heroOnLevel("WARRIOR", tal, HERO_POS);
				if (near > 0) placeMobs(cell(3, 4) + ":20:20:E," + cell(4, 5) + ":20:20:E," + cell(6, 4) + ":20:20:E");
				Endure.EndureTracker e = Buff.prolong(h, Endure.EndureTracker.class, 12f);
				StringBuilder s = new StringBuilder();
				for (float d : new float[] { 10f, 7f, 3f, 0.5f }) {
					s.append(Float.toString(e.adjustDamageTaken(d))).append(',');
				}
				s.append(e.damageBonus).append(' ');
				e.endEnduring();
				s.append(e.damageBonus).append(':').append(e.hitsLeft).append(':').append(e.target != null)
						.append(':').append(e.icon()).append(' ');
				Bundle b = new Bundle();
				e.storeInBundle(b);
				Endure.EndureTracker r = new Endure.EndureTracker();
				r.restoreFromBundle(b);
				s.append(r.enduring).append(':').append(r.damageBonus).append(':').append(r.hitsLeft).append(' ');
				for (int i = 0; i < 5 && e.target != null; i++) {
					s.append(Float.toString(e.damageFactor(10f))).append(',');
				}
				s.append(e.target != null).append(' ').append(Float.toString(new Endure.EndureTracker().damageFactor(4f)));
				line("TE", tal, near, s, e.desc(), LOG);
			}
		}

		// TD: DeathMarkTracker; the marked rat takes a killing blow, then the mark ends
		String[] marks = { "-", "FEAR_THE_REAPER=1", "FEAR_THE_REAPER=2,DEATHLY_DURABILITY=1",
				"FEAR_THE_REAPER=3,DEATHLY_DURABILITY=2", "FEAR_THE_REAPER=4,DEATHLY_DURABILITY=3", "DEATHLY_DURABILITY=3" };
		for (int id = 0; id < marks.length; id++) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			Hero h = heroOnLevel("ROGUE", marks[id], HERO_POS);
			List<Char> chars = placeMobs(cell(5, 4) + ":20:20:E," + cell(6, 4) + ":20:20:E," + cell(5, 5)
					+ ":20:20:A," + cell(9, 4) + ":20:20:E," + cell(6, 7) + ":20:20:E");
			Random.pushGenerator(4242L + id);
			Generator.fullReset();
			Char m = chars.get(0);
			DeathMark.DeathMarkTracker t = Buff.affect(m, DeathMark.DeathMarkTracker.class, DeathMark.DeathMarkTracker.DURATION);
			setInitialHP.invoke(t, 16);
			setInitialHP.invoke(t, 12);
			String marked = m.deathMarked + ":" + t.icon();
			m.damage(25, h);
			StringBuilder s = new StringBuilder();
			for (Char ch : chars) s.append(charLine(ch)).append(',');
			String mid = s.toString() + m.deathMarked;
			if (m.buff(DeathMark.DeathMarkTracker.class) != null) m.buff(DeathMark.DeathMarkTracker.class).detach();
			s.setLength(0);
			for (Char ch : chars) s.append(charLine(ch)).append(',');
			Bundle b = new Bundle();
			t.storeInBundle(b);
			DeathMark.DeathMarkTracker r = new DeathMark.DeathMarkTracker();
			r.restoreFromBundle(b);
			line("TD", marks[id], marked, mid, s, charLine(h), field(r, "initialHP"), LOG, Random.Int());
			Random.popGenerator();
		}
		// TDD: detachOnDeath, through a mob dying while marked
		for (int dd = 0; dd <= 3; dd++) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			Hero h = heroOnLevel("ROGUE", dd == 0 ? "-" : "DEATHLY_DURABILITY=" + dd, HERO_POS);
			Char m = placeMobs(cell(5, 4) + ":20:20:E").get(0);
			Random.pushGenerator(99L + dd);
			Generator.fullReset();
			DeathMark.DeathMarkTracker t = Buff.affect(m, DeathMark.DeathMarkTracker.class, DeathMark.DeathMarkTracker.DURATION);
			setInitialHP.invoke(t, 20);
			m.HP = 0;
			m.die(h);
			line("TDD", dd, charLine(m), m.deathMarked, charLine(h), LOG, Random.Int());
			Random.popGenerator();
		}

		// TR: TransmogRat made from a snake in each state; its rolls, save, and its end
		String[] states = { "SLEEPING", "HUNTING", "WANDERING" };
		for (int st = 0; st < states.length; st++) {
			for (int rs = 0; rs <= 4; rs += 2) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = heroOnLevel("WARRIOR", rs == 0 ? "-" : "RATSISTANCE=" + rs, HERO_POS);
				Snake s = new Snake();
				s.pos = cell(5, 4);
				s.HP = 3;
				if (st == 1) s.state = s.HUNTING;
				if (st == 2) s.state = s.WANDERING;
				Ratmogrify.TransmogRat r = new Ratmogrify.TransmogRat();
				r.setup(s);
				r.pos = s.pos;
				Random.pushGenerator(555L + st * 10 + rs);
				StringBuilder rolls = new StringBuilder();
				for (int i = 0; i < 6; i++) rolls.append(r.damageRoll()).append(',');
				for (int i = 0; i < 3; i++) rolls.append(r.drRoll()).append(',');
				rolls.append(r.attackSkill(h)).append(',').append(Float.toString(r.attackDelay()));
				line("TR", states[st], rs, r.HP + "/" + r.HT, r.defenseSkill, r.EXP, r.maxLvl, simple(r.state),
						r.name(), r.alignment.name(), rolls, Random.Int());
				Random.popGenerator();
				Bundle b = new Bundle();
				r.storeInBundle(b);
				Ratmogrify.TransmogRat back = new Ratmogrify.TransmogRat();
				back.restoreFromBundle(b);
				Mob orig = back.getOriginal();
				line("TRB", states[st], rs, field(back, "allied"), back.alignment.name(), back.defenseSkill, back.EXP,
						simple(orig), orig.HP + "/" + orig.HT, orig.pos, simple(back.state), Float.toString((Float) field(back, "timeLeft")));
			}
		}
		// TRA: a TransmogRat whose time is up turns back; one with time left acts as a mob
		for (int up = 0; up <= 1; up++) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			Hero h = heroOnLevel("WARRIOR", "-", HERO_POS);
			Char r0 = placeMobs(cell(6, 4) + ":12:15:T").get(0);
			Ratmogrify.TransmogRat r = (Ratmogrify.TransmogRat) r0;
			if (up == 1) setField(r, "timeLeft", 0f);
			Random.pushGenerator(77L + up);
			boolean res = (boolean) ACT.invoke(r);
			line("TRA", up, res, charLine(r), Actor.all().contains(r), extra(List.of(r)), Float.toString((Float) field(r, "timeLeft")), LOG, Random.Int());
			Random.popGenerator();
		}

		// TRM: a TransmogRat moved off its original's cell and made an ally (Ratlomacy), or not, then
		// spend(5): allied, alignment, time left, where its original is put, the same after a save, and
		// the original's buffs and alignment with the generator's next draw
		for (int ally = 0; ally <= 1; ally++) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			heroOnLevel("WARRIOR", "RATLOMACY=1", HERO_POS);
			Ratmogrify.TransmogRat r = (Ratmogrify.TransmogRat) placeMobs(cell(6, 4) + ":12:15:T").get(0);
			r.pos = cell(7, 4);
			// makeAlly enthralls the original (ScrollOfSirensSong.Enthralled) and rolls its loot: the
			// original's buffs and alignment after it, and the next draw of the generator
			Random.pushGenerator(91L);
			if (ally == 1) r.makeAlly();
			int next = Random.Int();
			Random.popGenerator();
			Method spend = Ratmogrify.TransmogRat.class.getDeclaredMethod("spend", float.class);
			spend.setAccessible(true);
			spend.invoke(r, 5f);
			Bundle b = new Bundle();
			r.storeInBundle(b);
			Ratmogrify.TransmogRat back = new Ratmogrify.TransmogRat();
			back.restoreFromBundle(b);
			line("TRM", ally, field(r, "allied"), r.alignment.name(), Float.toString((Float) field(r, "timeLeft")),
					charLine(r), r.getOriginal().pos, field(back, "allied"), back.alignment.name(),
					Float.toString((Float) field(back, "timeLeft")), buffs(r.getOriginal()),
					r.getOriginal().alignment.name(), next);
		}

		// TN: NinjaLog
		for (int br = 0; br <= 3; br++) {
			Actor.clear();
			makeLevel();
			heroOnLevel("ROGUE", br == 0 ? "-" : "BODY_REPLACEMENT=" + br, HERO_POS);
			SmokeBomb.NinjaLog n = new SmokeBomb.NinjaLog();
			Random.pushGenerator(31L + br);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 6; i++) s.append(n.drRoll()).append(',');
			line("TN", br, n.HP + "/" + n.HT, n.alignment.name(), n.defenseSkill, s, Random.Int());
			Random.popGenerator();
		}

		// TS: ShadowAlly by hero level and talents
		String[] clones = { "-", "PERFECT_COPY=1", "PERFECT_COPY=3,SHADOW_BLADE=2,CLONED_ARMOR=2",
				"SHADOW_BLADE=4,CLONED_ARMOR=4" };
		for (int ci = 0; ci < clones.length; ci++) {
			for (int lvl : new int[] { 1, 12 }) {
				Actor.clear();
				makeLevel();
				Hero h = heroOnLevel("ROGUE", clones[ci], HERO_POS);
				h.lvl = lvl;
				ShadowClone.ShadowAlly a = new ShadowClone.ShadowAlly(lvl);
				a.pos = cell(5, 4);
				a.sprite = new RecSprite();
				Dungeon.level.mobs.add(a);
				Actor.add(a);
				Random.pushGenerator(1000L + ci * 100 + lvl);
				StringBuilder s = new StringBuilder();
				for (int i = 0; i < 5; i++) s.append(a.damageRoll()).append(',');
				for (int i = 0; i < 5; i++) s.append(a.drRoll()).append(',');
				String sp = Float.toString(a.speed());
				a.state = a.HUNTING;
				sp += "," + Float.toString(a.speed());
				String inter = a.canInteract(h) + "," + a.attackSkill(h);
				a.pos = cell(3, 4);
				inter += "," + a.canInteract(h);
				Bundle b = new Bundle();
				a.storeInBundle(b);
				ShadowClone.ShadowAlly back = new ShadowClone.ShadowAlly();
				back.restoreFromBundle(b);
				line("TS", clones[ci], lvl, a.HP + "/" + a.HT, a.defenseSkill, s, sp, inter,
						back.HP + "/" + back.HT + ":" + back.defenseSkill, Random.Int());
				Random.popGenerator();
			}
		}

		// TSS: ShadowAlly's speed wandering and hunting, 1 to 3 cells from the hero, without and with a
		// cell to defend
		for (int d = 1; d <= 3; d++) {
			for (int def = 0; def <= 1; def++) {
				Actor.clear();
				makeLevel();
				heroOnLevel("ROGUE", "-", HERO_POS);
				ShadowClone.ShadowAlly a = new ShadowClone.ShadowAlly(1);
				a.pos = HERO_POS + d;
				a.sprite = new RecSprite();
				a.sprite.ch = a;
				Dungeon.level.mobs.add(a);
				Actor.add(a);
				if (def == 1) a.defendPos(cell(7, 4));
				String wandering = Float.toString(a.speed());
				a.state = a.HUNTING;
				line("TSS", d, def, wandering, Float.toString(a.speed()));
			}
		}

		// TSW: ShadowAlly with the hero holding a weapon (attack speed not 1) and wearing armor:
		// Shadow Blade's share of the hero's damage, Cloned Armor's of the hero's armor, and the procs
		// of the hero's weapon and armor on the clone's hits and on hits it takes
		String[] cloneTalents = { "SHADOW_BLADE=4,CLONED_ARMOR=4", "SHADOW_BLADE=2,CLONED_ARMOR=2",
				"SHADOW_BLADE=1,CLONED_ARMOR=3" };
		String[] gear = { "Gauntlet:0:Blazing:Mail:1:Thorns", "Glaive:1:-:Plate:0:Thorns", "Scimitar:2:Blazing:Leather:3:-",
				"Sword:0:-:Cloth:0:-" };
		for (int ci = 0; ci < cloneTalents.length; ci++) {
			for (int gi = 0; gi < gear.length; gi++) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = heroOnLevel("ROGUE", cloneTalents[ci], HERO_POS);
				h.lvl = 12;
				h.STR = 18;
				String[] g = gear[gi].split(":");
				h.belongings.weapon = weapon(g[0], Integer.parseInt(g[1]), g[2]);
				h.belongings.armor = armor(g[3], Integer.parseInt(g[4]), g[5]);
				ShadowClone.ShadowAlly a = new ShadowClone.ShadowAlly(12);
				a.pos = cell(5, 4);
				a.sprite = new RecSprite();
				a.sprite.ch = a;
				Dungeon.level.mobs.add(a);
				Actor.add(a);
				Char enemy = placeMobs(cell(6, 4) + ":60:60:E").get(0);
				Random.pushGenerator(2000L + ci * 10 + gi);
				Generator.fullReset();
				StringBuilder s = new StringBuilder();
				s.append(Float.toString(h.attackDelay())).append(' ');
				for (int i = 0; i < 5; i++) s.append(a.damageRoll()).append(',');
				s.append(' ');
				for (int i = 0; i < 5; i++) s.append(a.drRoll()).append(',');
				s.append(' ');
				for (int i = 0; i < 4; i++) s.append(a.attackProc(enemy, 10)).append(',');
				s.append(' ');
				for (int i = 0; i < 4; i++) s.append(a.defenseProc(enemy, 10)).append(',');
				line("TSW", cloneTalents[ci], gear[gi], s, charLine(a), charLine(enemy), LOG, Random.Int());
				Random.popGenerator();
			}
		}

		// TW: WarpBeaconTracker's save
		WarpBeacon.WarpBeaconTracker w = new WarpBeacon.WarpBeaconTracker();
		setField(w, "pos", 53);
		setField(w, "depth", 7);
		setField(w, "branch", 1);
		Bundle b = new Bundle();
		w.storeInBundle(b);
		WarpBeacon.WarpBeaconTracker wb = new WarpBeacon.WarpBeaconTracker();
		wb.restoreFromBundle(b);
		line("TW", field(wb, "pos"), field(wb, "depth"), field(wb, "branch"), wb.revivePersists);
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- W: WarpBeacon's window ----------

	// AttackIndicator.updateState checks the enemies the hero can attack and, when there are some,
	// picks one with Random.element and makes its sprite. With no HUD up, the indicator is one made
	// without its constructor whose candidates list logs and keeps nothing, so it never picks.
	static void freezeAttack() throws Exception {
		AttackIndicator ai = (AttackIndicator) unsafe().allocateInstance(AttackIndicator.class);
		setField(ai, "candidates", new ArrayList<Mob>() {
			@Override
			public boolean add(Mob m) {
				log("attack candidate " + m.pos);
				return false;
			}
		});
		setField(ai, "bg", unsafe().allocateInstance(NinePatch.class));
		Field inst = AttackIndicator.class.getDeclaredField("instance");
		inst.setAccessible(true);
		inst.set(null, ai);
	}

	// talents, beacon x,y, its depth, its branch, armor charge, hero HP (0: full), mobs, the option
	static final String[] WARPS = { "- 6,4 3 0 100 0 - 0", "- 6,4 3 0 100 0 - 1", "- 6,4 3 0 100 0 - 2",
			"- 6,4 5 0 100 0 - 0", "LONGRANGE_WARP=1 6,4 5 0 100 0 - 0", "LONGRANGE_WARP=1 6,4 5 0 50 0 - 0",
			"LONGRANGE_WARP=3,HEROIC_ENERGY=2 6,4 5 0 30 0 - 0", "LONGRANGE_WARP=2 6,4 1 0 40 0 - 0",
			"- 6,4 3 0 20 0 - 0", "- 6,4 3 1 100 0 - 0", "- 6,4 3 0 100 0 6,4:20:20:E 0",
			"TELEFRAG=1 6,4 3 0 100 0 6,4:30:30:E 0", "TELEFRAG=3 6,4 3 0 100 0 6,4:20:20:E 0",
			"TELEFRAG=2 6,4 3 0 100 4 6,4:30:30:E 0", "TELEFRAG=4 6,4 3 0 100 0 6,4:100:100:E 0",
			"- 6,4 3 0 100 0 6,4:8:8:W 0",
			"- 1,1 3 0 100 0 1,1:20:20:E/2,1:20:20:E/1,2:20:20:E/2,2:20:20:E 0", "- 2,4 3 0 100 0 - 0" };

	static void warps() throws Exception {
		// the window activate() opens: its title, text and options
		WarpBeacon wb = new WarpBeacon();
		line("WT", Messages.titleCase(wb.name()), Messages.get(WarpBeacon.class, "window_desc", 5),
				Messages.get(WarpBeacon.class, "window_tele"), Messages.get(WarpBeacon.class, "window_clear"),
				Messages.get(WarpBeacon.class, "window_cancel"));
		Class<?> anon = Class.forName(PKG + "mage.WarpBeacon$1");
		Method onSelect = anon.getDeclaredMethod("onSelect", int.class);
		onSelect.setAccessible(true);
		Field reset = Game.class.getDeclaredField("requestedReset");
		reset.setAccessible(true);
		for (int id = 0; id < WARPS.length; id++) {
			String[] c = WARPS[id].split(" ");
			for (int seed = 1; seed <= 2; seed++) {
				Actor.clear();
				LOG.setLength(0);
				PENDING.clear();
				makeLevel();
				Hero h = heroOnLevel("MAGE", c[0], HERO_POS);
				int hp = Integer.parseInt(c[5]);
				if (hp > 0) h.HP = hp;
				String mobs = mobSpecs(c[6]);
				List<Char> chars = placeMobs(mobs);
				ClassArmor armor = new WarriorArmor();
				armor.charge = Float.parseFloat(c[4]);
				WarpBeacon a = new WarpBeacon();
				h.armorAbility = a;
				WarpBeacon.WarpBeaconTracker t = new WarpBeacon.WarpBeaconTracker();
				setField(t, "pos", xy(c[1]));
				setField(t, "depth", Integer.parseInt(c[2]));
				setField(t, "branch", Integer.parseInt(c[3]));
				t.attachTo(h);
				freezeAttack();
				InterlevelScene.mode = null;
				InterlevelScene.returnDepth = -1;
				InterlevelScene.returnBranch = -1;
				InterlevelScene.returnPos = -1;
				reset.set(Game.instance, false);
				// the anonymous WndOptions without its constructor (no fonts headless), holding what
				// activate() hands it
				WndOptions w = (WndOptions) unsafe().allocateInstance(anon);
				setField(w, "this$0", a);
				setField(w, "val$tracker", t);
				setField(w, "val$hero", h);
				setField(w, "val$armor", armor);
				line("W", id, seed, WARPS[id], mobs);
				Random.pushGenerator(seed * 3131L + id);
				Generator.fullReset();
				String exc = "-";
				try {
					onSelect.invoke(w, Integer.parseInt(c[7]));
					drive();
				} catch (java.lang.reflect.InvocationTargetException e) {
					exc = where(e.getCause());
				}
				String pushes = runPushes();
				line("WH", id, seed, charLine(h), h.pos, Float.toString(armor.charge),
						h.buff(WarpBeacon.WarpBeaconTracker.class) != null, exc, pushes,
						InterlevelScene.mode + ":" + InterlevelScene.returnDepth + ":" + InterlevelScene.returnBranch
								+ ":" + InterlevelScene.returnPos + ":" + Game.switchingScene());
				for (Char ch : chars) line("WC", id, seed, charLine(ch));
				line("WL", id, seed, extra(chars), LOG, Random.Int());
				Random.popGenerator();
			}
		}
		reset.set(Game.instance, false);
		InterlevelScene.mode = null;
		Actor.clear();
		Dungeon.hero = null;
	}
}
