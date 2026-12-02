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
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.AscendedForm;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.PowerOfMany;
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
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.*;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.HolyTome;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MissileSprite;

// Prints what the original gives for the Cleric's spells, for tests/spec/cleric_spells.spec.luau.
// The original is the build of tools/oracle/levelgen (../spd-reference compiled unchanged, run
// headless on JDK 17):
//   bash tools/oracle/run-cleric-spells.sh > tests/fixtures/cleric_spells.txt
// Lines are tab-separated; text has its backslashes, tabs and newlines escaped; floats are
// Float.toString.
//   A   every spell for each subclass with every spell talent at 1-3 points: name, short and full
//       descriptions, icon, targeting, charge use, castable
//   AJ  Judgement's description for an ascended hero with JUDGEMENT at 1-3 after 0-5 spell casts
//   L  ClericSpell.getSpellList per tier for several heroes
//   B   charge use and castability under the spells' own conditions (the priest's cooldown, a light
//       wall up, a held ally, the item Recall Inscription remembers, the lance's cooldown)
//   C   casts on a test level under two seeds each: the hero, the tome (level, charge, partial
//       charge, exp), the chars, new mobs, the held ally, the level, the log and the next int; CA
//       after a cast by an ascended hero: AscendBuff's turns left, spell and flash casts and whether
//       Divine Intervention was cast
//   T*  the nested buffs and blobs: HolyWepBuff/HolyArmBuff extension (TW), icons and fades (TF),
//       saves (TS, TU, TB), SpiritFormBuff's ring of might and artifact (TP), Illuminated's text (TI),
//       Smite's bonus damage (TM), DivineShield with no ascended hero (TD) and with one (TE), the
//       light wall (TL), and hallowed terrain over ten turns (TH)
// The view is AbilitiesOracle's (copied here): every sprite is a RecSprite, a sprite's parent keeps
// missiles' callbacks; here it also keeps a sprite attack's callback and a MissileSprite's
// (FakeMissileSprite), and the oracle runs them first made first. CellEmitter is the stub of
// stubs-wands; AttackIndicator is the stub of stubs-cleric (it logs the target and hands it to
// QuickSlotButton, as the original's does, without the indicator's image). Cases that put a held
// ally back on the level run with a GameScene made without create() whose fog and wall map update
// nothing. The Cleric's armor abilities come in as their buffs: an ascended hero is one with a reset
// AscendedForm.AscendBuff, an empowered ally a mob with PowerOfMany.PowerBuff. Trinity's window, which
// BodyForm, MindForm and SpiritForm show, is not made here (it needs fonts headless).
public class ClericSpellsOracle {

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
			if (MissileSprite.class.isAssignableFrom(c)) {
				try {
					return (Gizmo) unsafe().allocateInstance(FakeMissileSprite.class);
				} catch (Exception e) {
					throw new RuntimeException(e);
				}
			}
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
		@Override
		public void attack(int cell, Callback callback) {
			log("attack " + cell);
			PENDING.add(callback);
		}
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

	// ---------- the cleric's own view parts ----------

	// a MissileSprite that only keeps its callback (HolyLance's lance)
	public static class FakeMissileSprite extends MissileSprite {
		void keep(Callback cb) {
			log("lance" + (cb == null ? "" : " cb"));
			if (cb != null) PENDING.add(cb);
		}

		@Override public void reset(int from, int to, Item item, Callback listener) { keep(listener); }
		@Override public void reset(Visual from, int to, Item item, Callback listener) { keep(listener); }
		@Override public void reset(int from, Visual to, Item item, Callback listener) { keep(listener); }
		@Override public void reset(Visual from, Visual to, Item item, Callback listener) { keep(listener); }
		@Override public void reset(PointF from, PointF to, Item item, Callback listener) { keep(listener); }
	}

	// a fog and a wall map that update nothing, for the scene made without create()
	public static class NoFog extends com.shatteredpixel.shatteredpixeldungeon.tiles.FogOfWar {
		NoFog() { super(1, 1); }
		@Override public synchronized void updateFog() { log("fog"); }
		@Override public synchronized void updateFog(com.watabou.utils.Rect update) { }
		@Override public synchronized void updateFogArea(int x, int y, int w, int h) { }
		@Override public synchronized void updateFog(int cell, int radius) { }
	}

	public static class NoWalls extends com.shatteredpixel.shatteredpixeldungeon.tiles.WallBlockingTilemap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateArea(int x, int y, int w, int h) { }
		@Override public synchronized void updateArea(int cell, int radius) { }
	}

	// GameScene.scene as scene(true) makes it, with the fog and wall map that update nothing
	static void sceneWithFog() throws Exception {
		scene(true);
		Field sc = GameScene.class.getDeclaredField("scene");
		sc.setAccessible(true);
		Object gs = sc.get(null);
		Field fog = GameScene.class.getDeclaredField("fog");
		fog.setAccessible(true);
		fog.set(gs, unsafe().allocateInstance(NoFog.class));
		Field walls = GameScene.class.getDeclaredField("wallBlocking");
		walls.setAccessible(true);
		walls.set(gs, unsafe().allocateInstance(NoWalls.class));
	}

	// ---------- the cleric ----------

	static final String[] CLERIC_TALENTS = { "SATIATED_SPELLS", "HOLY_INTUITION", "SHIELD_OF_LIGHT",
			"RECALL_INSCRIPTION", "SUNRAY", "DIVINE_SENSE", "BLESS", "CLEANSE", "HOLY_LANCE", "HALLOWED_GROUND",
			"MNEMONIC_PRAYER", "LAY_ON_HANDS", "AURA_OF_PROTECTION", "WALL_OF_LIGHT", "DIVINE_INTERVENTION",
			"JUDGEMENT", "FLASH", "BODY_FORM", "MIND_FORM", "SPIRIT_FORM", "BEAMING_RAY", "LIFE_LINK", "STASIS" };

	static String allTalents(int pts) {
		StringBuilder s = new StringBuilder();
		for (String t : CLERIC_TALENTS) s.append(s.length() > 0 ? "," : "").append(t).append('=').append(pts);
		return s.toString();
	}

	static HolyTome tome(Hero h, int charge) throws Exception {
		HolyTome t = new HolyTome();
		setField(t, "charge", charge);
		setField(t, "chargeCap", 10);
		h.belongings.artifact = t;
		return t;
	}

	static String tomeLine(HolyTome t) throws Exception {
		return t.level() + ":" + field(t, "charge") + ":" + Float.toString((Float) field(t, "partialCharge")) + ":"
				+ field(t, "exp");
	}

	static String names(List<ClericSpell> spells) {
		StringBuilder s = new StringBuilder();
		for (ClericSpell sp : spells) s.append(s.length() > 0 ? "," : "").append(simple(sp));
		return s.length() == 0 ? "-" : s.toString();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("cleric-oracle-profile");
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
			Game.instance = (Game) unsafe().allocateInstance(Game.class);
			com.watabou.noosa.Camera.main = new com.watabou.noosa.Camera(0, 0, 100, 100, 1);
			AttackIndicator.log = LOG;

			texts();
			lists();
			costs();
			casts();
			trackers();

			OutputStream o = real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	// ---------- A: every spell's texts, cost and castability ----------

	static void texts() throws Exception {
		for (String sub : new String[] { "NONE", "PRIEST", "PALADIN" }) {
			for (int pts = 1; pts <= 3; pts++) {
				Actor.clear();
				makeLevel();
				Hero h = heroOnLevel("CLERIC", allTalents(pts), HERO_POS);
				h.subClass = HeroSubClass.valueOf(sub);
				h.lvl = 7;
				for (ClericSpell s : ClericSpell.getAllSpells()) {
					line("A", sub, pts, simple(s), s.name(), s.shortDesc(), s.desc(), s.icon(), s.targetingFlags(),
							s.usesTargeting(), Float.toString(s.chargeUse(h)), s.canCast(h));
				}
			}
		}
		// AJ: Judgement's text for an ascended hero after 0-5 spell casts
		for (int pts = 1; pts <= 3; pts++) {
			for (int casts = 0; casts <= 5; casts++) {
				Actor.clear();
				makeLevel();
				Hero h = heroOnLevel("CLERIC", "JUDGEMENT=" + pts, HERO_POS);
				Buff.affect(h, AscendedForm.AscendBuff.class).reset();
				h.buff(AscendedForm.AscendBuff.class).spellCasts = casts;
				line("AJ", pts, casts, Judgement.INSTANCE.desc());
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- L: the spell lists per tier ----------

	static final String[] LISTS = { "NONE -", "PRIEST " + allTalents(1), "PALADIN " + allTalents(2),
			"NONE HOLY_INTUITION=1,SUNRAY=2,CLEANSE=1,JUDGEMENT=1,STASIS=3",
			"PALADIN SHIELD_OF_LIGHT=1,BLESS=1,LAY_ON_HANDS=2,WALL_OF_LIGHT=1,BODY_FORM=2" };

	static void lists() throws Exception {
		for (String l : LISTS) {
			String[] p = l.split(" ");
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("CLERIC", p[1], HERO_POS);
			h.subClass = HeroSubClass.valueOf(p[0]);
			StringBuilder s = new StringBuilder();
			for (int tier = 1; tier <= Talent.MAX_TALENT_TIERS; tier++) {
				s.append(tier > 1 ? " " : "").append(names(ClericSpell.getSpellList(h, tier)));
			}
			line("L", l, s);
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- B: costs and castability under the spells' own conditions ----------

	// spell, talents, subclass, condition: cool (GuidingLightPriestCooldown), wall (a light wall up),
	// stasis (a StasisBuff), used=Class (UsedItemTracker of that item), lance (LanceCooldown)
	static final String[] COSTS = { "GuidingLight - PRIEST -", "GuidingLight - PRIEST cool", "GuidingLight - NONE -",
			"WallOfLight WALL_OF_LIGHT=1 PALADIN -", "WallOfLight WALL_OF_LIGHT=1 PALADIN wall",
			"Stasis STASIS=1 NONE -", "Stasis STASIS=1 NONE stasis", "HolyIntuition HOLY_INTUITION=1 NONE -",
			"HolyIntuition HOLY_INTUITION=2 NONE -", "HolyLance HOLY_LANCE=1 NONE lance",
			"RecallInscription RECALL_INSCRIPTION=1 NONE used=scrolls.ScrollOfIdentify",
			"RecallInscription RECALL_INSCRIPTION=1 NONE used=scrolls.ScrollOfTransmutation",
			"RecallInscription RECALL_INSCRIPTION=2 NONE used=stones.StoneOfAugmentation",
			"RecallInscription RECALL_INSCRIPTION=2 NONE used=stones.StoneOfEnchantment",
			"RecallInscription RECALL_INSCRIPTION=1 NONE used=stones.StoneOfBlink",
			"RecallInscription RECALL_INSCRIPTION=1 NONE used=scrolls.exotic.ScrollOfPassage",
			"RecallInscription RECALL_INSCRIPTION=1 NONE used=scrolls.exotic.ScrollOfMetamorphosis",
			"RecallInscription RECALL_INSCRIPTION=1 NONE used=scrolls.exotic.ScrollOfEnchantment",
			"BeamingRay BEAMING_RAY=1 NONE stasis", "LifeLinkSpell LIFE_LINK=1 NONE stasis",
			"Smite - PALADIN -", "Radiance - PRIEST -", "Radiance - PALADIN -",
			// the cleric's armor abilities: asc (an ascended hero), asc2 (one that cast Flash twice), dic
			// (one that cast Divine Intervention), pow (an ally empowered by Power of Many)
			"Flash FLASH=1 NONE -", "Flash FLASH=1 NONE asc", "Flash FLASH=2 NONE asc2",
			"DivineIntervention DIVINE_INTERVENTION=1 NONE -", "DivineIntervention DIVINE_INTERVENTION=1 NONE asc",
			"DivineIntervention DIVINE_INTERVENTION=2 NONE dic", "Judgement JUDGEMENT=1 NONE -",
			"Judgement JUDGEMENT=1 NONE asc", "BeamingRay BEAMING_RAY=1 NONE pow", "LifeLinkSpell LIFE_LINK=1 NONE pow",
			"Stasis STASIS=1 NONE pow", "BeamingRay BEAMING_RAY=1 NONE -" };

	static final String SPELLS = "com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.";
	static final String ITEMS = "com.shatteredpixel.shatteredpixeldungeon.items.";

	static ClericSpell spell(String name) throws Exception {
		return (ClericSpell) Class.forName(SPELLS + name).getField("INSTANCE").get(null);
	}

	@SuppressWarnings("unchecked")
	static void condition(Hero h, String c) throws Exception {
		if (c.equals("cool")) Buff.prolong(h, GuidingLight.GuidingLightPriestCooldown.class, 50f);
		else if (c.equals("wall")) GameScene.add(Blob.seed(cell(5, 5), 20, WallOfLight.LightWall.class));
		else if (c.equals("lance")) Buff.affect(h, HolyLance.LanceCooldown.class, 30f);
		else if (c.equals("stasis")) {
			Rat r = new Rat();
			r.alignment = Char.Alignment.ALLY;
			Buff.prolong(h, Stasis.StasisBuff.class, 60f);
			setField(h.buff(Stasis.StasisBuff.class), "stasisAlly", r);
		} else if (c.startsWith("used=")) {
			Buff.prolong(h, RecallInscription.UsedItemTracker.class, 10f).item =
					(Class<? extends Item>) Class.forName(ITEMS + c.substring(5));
		} else if (c.startsWith("asc") || c.equals("dic")) {
			AscendedForm.AscendBuff ab = Buff.affect(h, AscendedForm.AscendBuff.class);
			ab.reset();
			if (c.equals("asc2")) ab.flashCasts = 2;
			if (c.equals("dic")) ab.divineInverventionCast = true;
		} else if (c.equals("pow")) {
			List<Char> chars = placeMobs(mobSpecs("3,5:20:20:AO"));
			mobFlags(chars, mobSpecs("3,5:20:20:AO"));
		}
	}

	static void costs() throws Exception {
		for (String c : COSTS) {
			String[] p = c.split(" ");
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("CLERIC", p[1], HERO_POS);
			h.subClass = HeroSubClass.valueOf(p[2]);
			condition(h, p[3]);
			ClericSpell s = spell(p[0]);
			HolyTome t = tome(h, 10);
			line("B", c, Float.toString(s.chargeUse(h)), s.canCast(h), t.canCast(h, s), s.shortDesc());
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- C: casts on the test level ----------

	// spell, subclass, talents, hero x,y, target (x,y; null; "cast" for onCast; "item" for an item
	// spell), mobs (x,y:HP:HT:flags joined by /, flags as AbilitiesOracle's plus I illuminated, P
	// poisoned, R crippled), options joined by ',': lvl=N, charge=N, cool, holywep, holyarm, sat
	// (SatiatedSpellsTracker), stasis (an allied rat held), imm (the held ally immovable), scene,
	// item=c|u (a cursed or uncursed unknown dagger), recall=Class, sunblind (the target blinded by a recent ray), debuff (the hero
	// poisoned and weakened), buffs (the hero blessed, hasted and shielded), vd=N, asc (the hero
	// ascended: AscendBuff reset), casts=N and flash=N (its spell and flash casts); mob flags O (a
	// PowerOfMany.PowerBuff) and L (a LifeLinkSpellBuff)
	static final String[] CASES = {
			// 0-4 GuidingLight
			"GuidingLight NONE - 2,4 5,4 5,4:20:20:E -",
			"GuidingLight PRIEST - 2,4 5,4 5,4:20:20:E -",
			"GuidingLight NONE - 2,4 2,4 - -",
			"GuidingLight NONE - 2,4 6,5 - -",
			"GuidingLight PRIEST - 2,4 5,4 5,4:3:20:E cool",
			// 5-7 HolyWeapon, HolyWard and the paladin's extension
			"HolyWeapon NONE - 2,4 cast - -",
			"HolyWeapon PALADIN - 2,4 cast - holyarm",
			"HolyWard PALADIN - 2,4 cast - holywep",
			// 8-9 HolyIntuition
			"HolyIntuition NONE HOLY_INTUITION=2 2,4 item - item=c",
			"HolyIntuition NONE HOLY_INTUITION=1 2,4 item - item=u",
			// 10-12 ShieldOfLight
			"ShieldOfLight NONE SHIELD_OF_LIGHT=2 2,4 5,4 5,4:20:20:E -",
			"ShieldOfLight PRIEST SHIELD_OF_LIGHT=1 2,4 5,4 5,4:20:20:E -",
			"ShieldOfLight NONE SHIELD_OF_LIGHT=1 2,4 3,5 3,5:20:20:A -",
			// 13-14 RecallInscription
			"RecallInscription NONE RECALL_INSCRIPTION=1 2,4 cast 5,4:20:20:E/6,6:20:20:E recall=stones.StoneOfIntuition",
			"RecallInscription NONE RECALL_INSCRIPTION=2 2,4 cast - recall=stones.StoneOfAggression",
			// 15-17 Sunray
			"Sunray NONE SUNRAY=1 2,4 5,4 5,4:30:30:E -",
			"Sunray PRIEST SUNRAY=2 2,4 5,4 5,4:30:30:U -",
			"Sunray NONE SUNRAY=1 2,4 5,4 5,4:30:30:E sunblind",
			// 18 DivineSense
			"DivineSense NONE DIVINE_SENSE=2 2,4 cast - -",
			// 19-22 BlessSpell
			"BlessSpell NONE BLESS=1 2,4 2,4 - -",
			"BlessSpell PRIEST BLESS=2 2,4 3,5 3,5:10:20:A -",
			"BlessSpell PRIEST BLESS=2 2,4 5,4 5,4:20:20:E -",
			"BlessSpell NONE BLESS=1 2,4 3,5 3,5:18:20:A -",
			// 23 Cleanse
			"Cleanse NONE CLEANSE=3 2,4 cast 3,5:20:20:AP/5,4:20:20:E debuff",
			// 24 Radiance
			"Radiance PRIEST - 2,4 cast 5,4:30:30:E/6,5:30:30:EI/3,5:20:20:A vd=4",
			// 25-27 Smite
			"Smite PALADIN - 3,4 4,4 4,4:40:40:E lvl=6",
			"Smite PALADIN - 3,4 6,4 6,4:40:40:E -",
			"Smite PALADIN - 3,4 4,4 4,4:40:40:U -",
			// 28-30 LayOnHands
			"LayOnHands NONE LAY_ON_HANDS=2 2,4 2,4 - -",
			"LayOnHands NONE LAY_ON_HANDS=1 2,4 3,4 3,4:5:20:A -",
			"LayOnHands NONE LAY_ON_HANDS=1 2,4 5,4 5,4:5:20:A -",
			// 31 AuraOfProtection
			"AuraOfProtection NONE AURA_OF_PROTECTION=1 2,4 cast - -",
			// 32-34 WallOfLight
			"WallOfLight PALADIN WALL_OF_LIGHT=2 3,4 6,4 5,4:20:20:E -",
			"WallOfLight PALADIN WALL_OF_LIGHT=1 3,4 5,6 4,5:20:20:E -",
			"WallOfLight PALADIN WALL_OF_LIGHT=3 3,2 3,0 - -",
			// 35-37 HolyLance
			"HolyLance NONE HOLY_LANCE=1 2,4 6,4 6,4:80:80:E -",
			"HolyLance NONE HOLY_LANCE=2 2,4 6,4 6,4:80:80:U -",
			"HolyLance NONE HOLY_LANCE=1 2,4 6,5 - -",
			// 38 HallowedGround
			"HallowedGround NONE HALLOWED_GROUND=2 2,4 4,4 4,4:20:20:E/3,5:10:20:A -",
			// 39-40 MnemonicPrayer
			"MnemonicPrayer NONE MNEMONIC_PRAYER=2 2,4 5,4 5,4:30:30:EPR -",
			"MnemonicPrayer NONE MNEMONIC_PRAYER=1 2,4 2,4 - buffs",
			// 41-44 the spells of a held ally
			"Stasis NONE STASIS=1 2,4 cast - stasis,scene",
			"LifeLinkSpell NONE LIFE_LINK=2 2,4 cast - stasis",
			"BeamingRay PRIEST BEAMING_RAY=2 2,4 6,4 6,4:20:20:E stasis,scene",
			"BeamingRay NONE BEAMING_RAY=1 2,4 6,4 - stasis,scene",
			// 45 Satiated Spells
			"HolyWeapon NONE SATIATED_SPELLS=2 2,4 cast - sat",
			// 46 WallOfLight with a wall up: it ends early
			"WallOfLight PALADIN WALL_OF_LIGHT=1 3,4 cast - wall",
			// 47 HallowedGround on a wall
			"HallowedGround NONE HALLOWED_GROUND=1 2,4 0,4 - -",
			// 48-52 WallOfLight towards the five directions 32-34 do not reach: top left, top right
			// (one of the two inverted cases), bottom, bottom left (knocking a mob back) and left
			"WallOfLight PALADIN WALL_OF_LIGHT=2 4,5 2,3 - -",
			"WallOfLight PALADIN WALL_OF_LIGHT=2 4,5 6,3 - -",
			"WallOfLight PALADIN WALL_OF_LIGHT=2 4,5 4,8 - -",
			"WallOfLight PALADIN WALL_OF_LIGHT=2 4,5 2,7 3,6:20:20:E -",
			"WallOfLight PALADIN WALL_OF_LIGHT=2 4,5 1,5 - -",
			// 53-54 BeamingRay with an immovable held ally: half the range, 3 tiles out of it, 2 in it
			"BeamingRay NONE BEAMING_RAY=1 2,4 5,4 - stasis,imm,scene",
			"BeamingRay NONE BEAMING_RAY=1 2,4 4,4 - stasis,imm,scene",
			// 55-60 an ascended hero: Divine Intervention, Judgement after spells, Flash, and any spell
			// counting for the ascension. Judgement draws for each enemy in the order of Actor.chars(),
			// a HashSet Java orders by identity hash, so each of its cases stands one enemy in view
			"DivineIntervention NONE DIVINE_INTERVENTION=2 2,4 cast 3,5:20:20:A/5,4:20:20:E asc",
			"Judgement NONE JUDGEMENT=2 2,4 cast 4,4:60:60:E/3,5:20:20:A asc,casts=4",
			"Judgement PRIEST JUDGEMENT=1 2,4 cast 5,4:60:60:E asc",
			"Flash NONE FLASH=2 2,4 5,4 - asc,flash=1",
			"Flash NONE FLASH=1 2,4 6,5 - asc",
			"HolyWeapon NONE - 2,4 cast - asc,casts=2",
			// 61-72 an ally empowered by Power of Many (O), some linked by Life Link (L)
			"BlessSpell PRIEST BLESS=2 2,4 2,4 3,5:10:20:AOL -",
			"BlessSpell NONE BLESS=1 2,4 3,5 3,5:10:20:AOL -",
			"Cleanse NONE CLEANSE=2 2,4 cast 3,5:20:20:AOLP debuff",
			"DivineSense NONE DIVINE_SENSE=1 2,4 cast 3,5:20:20:AOL scene",
			"LayOnHands NONE LAY_ON_HANDS=2 2,4 2,4 3,5:5:20:AOL -",
			"ShieldOfLight NONE SHIELD_OF_LIGHT=1 2,4 5,4 5,4:20:20:E/3,5:20:20:AOL -",
			"HallowedGround NONE HALLOWED_GROUND=2 2,4 4,4 4,4:20:20:E/3,5:10:20:AOL -",
			"MnemonicPrayer NONE MNEMONIC_PRAYER=2 2,4 2,4 3,5:20:20:AOLI asc,buffs",
			"BeamingRay PRIEST BEAMING_RAY=2 2,4 6,4 3,5:20:20:AO/6,4:20:20:E scene",
			"LifeLinkSpell NONE LIFE_LINK=2 2,4 cast 3,5:20:20:AO -",
			"Stasis NONE STASIS=1 2,4 cast 3,5:20:20:AO scene",
			"HolyWeapon NONE SATIATED_SPELLS=2 2,4 cast 3,5:20:20:AOL sat",
			// 73-74 Judgement's spell-cast bonus where it does not divide: round(10*1/3f)=3, round(10*2/3f)=7
			"Judgement NONE JUDGEMENT=1 2,4 cast 4,4:60:60:E asc,casts=1",
			"Judgement NONE JUDGEMENT=1 2,4 cast 4,4:60:60:E asc,casts=2",
			// 75 Stasis on an empowered ally that is also poisoned and crippled: only the positive
			// PowerBuff is kept on the held ally
			"Stasis NONE STASIS=1 2,4 cast 3,5:20:20:AOPR scene" };

	@SuppressWarnings("unchecked")
	static void castOptions(Hero h, String opts, List<Char> chars) throws Exception {
		if (opts.equals("-")) return;
		for (String o : opts.split(",")) {
			if (o.startsWith("lvl=")) h.lvl = Integer.parseInt(o.substring(4));
			else if (o.equals("cool")) Buff.prolong(h, GuidingLight.GuidingLightPriestCooldown.class, 50f);
			else if (o.equals("holywep")) Buff.affect(h, HolyWeapon.HolyWepBuff.class, 30f);
			else if (o.equals("holyarm")) Buff.affect(h, HolyWard.HolyArmBuff.class, 30f);
			else if (o.equals("sat")) Buff.affect(h, Talent.SatiatedSpellsTracker.class);
			else if (o.equals("wall")) condition(h, "wall");
			else if (o.equals("stasis")) {
				Rat r = new Rat();
				r.alignment = Char.Alignment.ALLY;
				r.HP = 7;
				Buff.affect(r, Bless.class, 5f);
				Buff.prolong(h, Stasis.StasisBuff.class, 60f);
				setField(h.buff(Stasis.StasisBuff.class), "stasisAlly", r);
			} else if (o.equals("imm")) {
				// the held ally made immovable (Char.properties is protected)
				((java.util.HashSet<Char.Property>) field(Stasis.getStasisAlly(), "properties"))
						.add(Char.Property.IMMOVABLE);
			} else if (o.startsWith("recall=")) {
				Buff.prolong(h, RecallInscription.UsedItemTracker.class, 10f).item =
						(Class<? extends Item>) Class.forName(ITEMS + o.substring(7));
			} else if (o.equals("sunblind")) {
				for (Char ch : chars) {
					Buff.prolong(ch, Blindness.class, 2f);
					Buff.prolong(ch, Sunray.SunRayRecentlyBlindedTracker.class, 2f);
					Buff.affect(ch, Sunray.SunRayUsedTracker.class);
				}
			} else if (o.equals("debuff")) {
				Buff.affect(h, Poison.class).set(5f);
				Buff.affect(h, Weakness.class, 5f);
			} else if (o.equals("buffs")) {
				Buff.affect(h, Bless.class, 5f);
				Buff.affect(h, Haste.class, 3f);
				Buff.affect(h, Barrier.class).setShield(6);
			} else if (o.startsWith("vd=")) Dungeon.level.viewDistance = Integer.parseInt(o.substring(3));
			else if (o.equals("asc")) Buff.affect(h, AscendedForm.AscendBuff.class).reset();
			else if (o.startsWith("casts=")) h.buff(AscendedForm.AscendBuff.class).spellCasts =
					Integer.parseInt(o.substring(6));
			else if (o.startsWith("flash=")) h.buff(AscendedForm.AscendBuff.class).flashCasts =
					Integer.parseInt(o.substring(6));
		}
	}

	static void mobFlags(List<Char> chars, String specs) {
		if (specs.equals("-")) return;
		String[] s = specs.split(",");
		for (int i = 0; i < s.length; i++) {
			String f = s[i].split(":")[3];
			Char ch = chars.get(i);
			if (f.contains("I")) Buff.affect(ch, GuidingLight.Illuminated.class);
			if (f.contains("P")) Buff.affect(ch, Poison.class).set(4f);
			if (f.contains("R")) Buff.affect(ch, Cripple.class, 3f);
			if (f.contains("O")) Buff.affect(ch, PowerOfMany.PowerBuff.class, 100f);
			if (f.contains("L")) Buff.affect(ch, LifeLinkSpell.LifeLinkSpellBuff.class, 10f);
		}
	}

	static void casts() throws Exception {
		StringBuilder map = new StringBuilder();
		makeLevel();
		for (int t : MAP) map.append(map.length() > 0 ? "," : "").append(t);
		line("M", W, H, map);
		for (int id = 0; id < CASES.length; id++) {
			String[] c = CASES[id].split(" ");
			for (int seed = 1; seed <= 2; seed++) {
				Actor.clear();
				LOG.setLength(0);
				PENDING.clear();
				makeLevel();
				if (c[6].contains("scene")) sceneWithFog();
				Hero h = heroOnLevel("CLERIC", c[2], xy(c[3]));
				h.subClass = HeroSubClass.valueOf(c[1]);
				String mobs = mobSpecs(c[5]);
				List<Char> chars = placeMobs(mobs);
				mobFlags(chars, mobs);
				castOptions(h, c[6], chars);
				HolyTome tome = tome(h, 10);
				ClericSpell s = spell(c[0]);
				line("C", id, seed, CASES[id], mobs);
				Random.pushGenerator(seed * 7777L + id);
				Generator.fullReset();
				String exc = "-";
				try {
					if (c[4].equals("cast")) {
						s.onCast(tome, h);
					} else if (c[4].equals("item")) {
						Dagger d = new Dagger();
						d.cursed = c[6].contains("item=c");
						Method m = InventoryClericSpell.class.getDeclaredMethod("onItemSelected", HolyTome.class,
								Hero.class, Item.class);
						m.setAccessible(true);
						m.invoke(s, tome, h, d);
						log("item " + d.cursedKnown + " " + d.cursed);
					} else {
						int t = xy(c[4]);
						Method m = s.getClass().getDeclaredMethod("onTargetSelected", HolyTome.class, Hero.class,
								Integer.class);
						m.setAccessible(true);
						m.invoke(s, tome, h, t < 0 ? null : t);
					}
					drive();
				} catch (java.lang.reflect.InvocationTargetException e) {
					exc = where(e.getCause());
				} catch (Exception e) {
					exc = where(e);
				}
				String pushes = runPushes();
				line("CH", id, seed, charLine(h), h.pos, h.ready, tomeLine(tome), exc, pushes);
				for (Char ch : chars) line("CC", id, seed, charLine(ch));
				Char held = Stasis.getStasisAlly();
				line("CL", id, seed, levelState(), extra(chars), held == null ? "-" : charLine(held), LOG,
						Random.Int());
				AscendedForm.AscendBuff ab = h.buff(AscendedForm.AscendBuff.class);
				if (ab != null) line("CA", id, seed, ab.left, ab.spellCasts, ab.flashCasts, ab.divineInverventionCast);
				Random.popGenerator();
				scene(false);
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	static String mobSpecs(String s) {
		if (s.equals("-")) return "-";
		StringBuilder out = new StringBuilder();
		for (String m : s.split("/")) {
			String[] p = m.split(":", 2);
			out.append(out.length() > 0 ? "," : "").append(xy(p[0])).append(':').append(p[1]);
		}
		return out.toString();
	}

	// ---------- T: the nested buffs and blobs ----------

	static String fade(Buff b) {
		return b.icon() + ":" + Float.toString(b.iconFadePercent());
	}

	static void trackers() throws Exception {
		// TW: HolyWepBuff and HolyArmBuff, extended from several times left, for each subclass
		for (String sub : new String[] { "NONE", "PALADIN" }) {
			for (float left : new float[] { 10f, 50f, 80f }) {
				for (float ext : new float[] { 10f, 20f, 40f }) {
					Actor.clear();
					makeLevel();
					Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
					h.subClass = HeroSubClass.valueOf(sub);
					HolyWeapon.HolyWepBuff w = Buff.affect(h, HolyWeapon.HolyWepBuff.class, left);
					HolyWard.HolyArmBuff a = Buff.affect(h, HolyWard.HolyArmBuff.class, left);
					String before = fade(w) + "," + fade(a);
					w.extend(ext);
					a.extend(ext);
					line("TW", sub, Float.toString(left), Float.toString(ext), before, Float.toString(w.cooldown()),
							Float.toString(a.cooldown()), fade(w), fade(a), w.desc(), a.desc());
				}
			}
		}

		// TF: every other buff's icon and fade after a time, with the talents that set durations
		for (int pts = 1; pts <= 2; pts++) {
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("CLERIC", allTalents(pts), HERO_POS);
			StringBuilder s = new StringBuilder();
			Buff[] bs = { Buff.affect(h, GuidingLight.GuidingLightPriestCooldown.class, 20f),
					Buff.affect(h, ShieldOfLight.ShieldOfLightTracker.class, 3f),
					Buff.affect(h, RecallInscription.UsedItemTracker.class, 7f),
					Buff.affect(h, DivineSense.DivineSenseTracker.class, 30f),
					Buff.affect(h, AuraOfProtection.AuraBuff.class, 12f), Buff.affect(h, HolyLance.LanceCooldown.class, 9f),
					Buff.affect(h, BodyForm.BodyFormBuff.class, 6f), Buff.affect(h, SpiritForm.SpiritFormBuff.class, 11f),
					Buff.affect(h, BeamingRay.BeamingRayBoost.class, 4f),
					Buff.affect(h, LifeLinkSpell.LifeLinkSpellBuff.class, 5f), Buff.affect(h, Stasis.StasisBuff.class, 33f),
					Buff.affect(h, Smite.SmiteTracker.class, 1f), Buff.affect(h, Sunray.SunRayRecentlyBlindedTracker.class, 2f) };
			for (Buff b : bs) s.append(s.length() > 0 ? "," : "").append(simple(b)).append(':').append(fade(b))
					.append(':').append(b.type.name());
			line("TF", pts, s);
		}

		// TS: ShieldOfLightTracker and BeamingRayBoost saves
		{
			ShieldOfLight.ShieldOfLightTracker t = new ShieldOfLight.ShieldOfLightTracker();
			t.object = 17;
			Bundle b = new Bundle();
			t.storeInBundle(b);
			ShieldOfLight.ShieldOfLightTracker r = new ShieldOfLight.ShieldOfLightTracker();
			r.restoreFromBundle(b);
			BeamingRay.BeamingRayBoost bt = new BeamingRay.BeamingRayBoost();
			bt.object = 23;
			Bundle b2 = new Bundle();
			bt.storeInBundle(b2);
			BeamingRay.BeamingRayBoost br = new BeamingRay.BeamingRayBoost();
			br.restoreFromBundle(b2);
			line("TS", r.object, br.object);
		}

		// TU: UsedItemTracker's text and save for several items
		for (String item : new String[] { "scrolls.ScrollOfIdentify", "scrolls.ScrollOfTransmutation",
				"stones.StoneOfBlink", "stones.StoneOfAugmentation" }) {
			for (int pts = 1; pts <= 2; pts++) {
				Actor.clear();
				makeLevel();
				Hero h = heroOnLevel("CLERIC", "RECALL_INSCRIPTION=" + pts, HERO_POS);
				condition(h, "used=" + item);
				RecallInscription.UsedItemTracker t = h.buff(RecallInscription.UsedItemTracker.class);
				Bundle b = new Bundle();
				t.storeInBundle(b);
				RecallInscription.UsedItemTracker r = new RecallInscription.UsedItemTracker();
				r.restoreFromBundle(b);
				line("TU", item, pts, t.desc(), fade(t), simple(r.item), RecallInscription.INSTANCE.desc());
			}
		}

		// TB: BodyFormBuff with an enchantment, a glyph and nothing
		for (String eff : new String[] { "-", "weapon.enchantments.Blazing", "armor.glyphs.Stone" }) {
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("CLERIC", "BODY_FORM=2", HERO_POS);
			BodyForm.BodyFormBuff t = Buff.affect(h, BodyForm.BodyFormBuff.class, 8f);
			if (!eff.equals("-")) {
				t.setEffect((com.watabou.utils.Bundlable) Class.forName(ITEMS + eff).getDeclaredConstructor()
						.newInstance());
			}
			Bundle b = new Bundle();
			t.storeInBundle(b);
			BodyForm.BodyFormBuff r = new BodyForm.BodyFormBuff();
			r.restoreFromBundle(b);
			line("TB", eff, simple(t.enchant()), simple(t.glyph()), t.desc(), fade(t), simple(r.enchant()),
					simple(r.glyph()), BodyForm.duration());
		}

		// TP: SpiritFormBuff with a ring of might and an artifact
		for (String eff : new String[] { "rings.RingOfMight", "rings.RingOfAccuracy", "artifacts.HornOfPlenty", "-" }) {
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("CLERIC", "SPIRIT_FORM=3", HERO_POS);
			String ht = h.HP + "/" + h.HT;
			SpiritForm.SpiritFormBuff t = Buff.affect(h, SpiritForm.SpiritFormBuff.class, 20f);
			if (!eff.equals("-")) {
				t.setEffect((com.watabou.utils.Bundlable) Class.forName(ITEMS + eff).getDeclaredConstructor()
						.newInstance());
			}
			String mid = h.HP + "/" + h.HT;
			String ring = t.ring() == null ? "null" : simple(t.ring()) + ":" + t.ring().level();
			String art = t.artifact() == null ? "null" : simple(t.artifact()) + ":" + t.artifact().visiblyUpgraded();
			String desc = t.desc();
			t.detach();
			line("TP", eff, ht, mid, ring, art, desc, h.HP + "/" + h.HT, SpiritForm.ringLevel(), SpiritForm.artifactLevel());
		}

		// TI: Illuminated's text for each class and subclass
		for (String cls : new String[] { "CLERIC NONE", "CLERIC PRIEST", "WARRIOR NONE", "CLERIC PALADIN" }) {
			String[] p = cls.split(" ");
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel(p[0], "-", HERO_POS);
			h.subClass = HeroSubClass.valueOf(p[1]);
			GuidingLight.Illuminated il = new GuidingLight.Illuminated();
			line("TI", cls, il.desc(), il.icon(), il.type.name(), GuidingLight.INSTANCE.desc(), HolyWeapon.INSTANCE.desc());
		}

		// TM: Smite's bonus damage under seeds
		for (int lvl : new int[] { 1, 6, 13 }) {
			for (String m : new String[] { "E", "U" }) {
				Actor.clear();
				makeLevel();
				Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
				h.lvl = lvl;
				Char mob = placeMobs(cell(4, 4) + ":20:20:" + m).get(0);
				Random.pushGenerator(31L * lvl + m.length());
				StringBuilder s = new StringBuilder();
				for (int i = 0; i < 5; i++) s.append(i > 0 ? "," : "").append(Smite.bonusDmg(h, mob));
				line("TM", lvl, m, s, Random.Int());
				Random.popGenerator();
			}
		}

		// TD: DivineShield with no ascended hero
		{
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
			Char ally = placeMobs(cell(3, 5) + ":20:20:A").get(0);
			DivineIntervention.DivineShield d = Buff.affect(ally, DivineIntervention.DivineShield.class);
			d.setShield(60);
			String before = d.shielding() + ":" + field(d, "shielding");
			ACT.invoke(d);
			line("TD", before, d.target == null, ally.buffs().size(), LOG);
		}

		// TE: DivineShield with an ascended hero: it shields and stays, then the ascension's last turn
		// takes it away
		{
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
			AscendedForm.AscendBuff ab = Buff.affect(h, AscendedForm.AscendBuff.class);
			ab.reset();
			ab.left = 1;
			Char ally = placeMobs(cell(3, 5) + ":20:20:A").get(0);
			DivineIntervention.DivineShield d = Buff.affect(ally, DivineIntervention.DivineShield.class);
			d.setShield(60);
			String before = d.shielding() + ":" + field(d, "shielding");
			ACT.invoke(d);
			String kept = (d.target != null) + ":" + Float.toString(d.cooldown()) + ":" + d.shielding();
			ACT.invoke(ab);
			line("TE", before, kept, h.buff(AscendedForm.AscendBuff.class) == null, d.target == null,
					ally.buffs().size(), d.shielding(), LOG);
		}

		// TL: a light wall: seeded, its flags, three acts, then cleared
		{
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			heroOnLevel("CLERIC", "-", HERO_POS);
			Blob w = Blob.seed(cell(5, 5), 3, WallOfLight.LightWall.class);
			GameScene.add(w);
			Blob.seed(cell(5, 6), 2, WallOfLight.LightWall.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 4; i++) {
				s.append(w.volume).append(':').append(Dungeon.level.solid[cell(5, 5)]).append(':')
						.append(Dungeon.level.passable[cell(5, 6)]).append(' ');
				ACT.invoke(w);
			}
			Blob.seed(cell(4, 5), 5, WallOfLight.LightWall.class);
			s.append(Dungeon.level.solid[cell(4, 5)]).append(' ');
			w.fullyClear();
			s.append(w.volume).append(':').append(Dungeon.level.solid[cell(4, 5)]);
			line("TL", s, w.tileDesc(), w.alwaysVisible);
		}

		// TH: hallowed terrain around the hero, an ally and an enemy, acting ten times under seeds
		for (int seed = 1; seed <= 3; seed++) {
			for (int pts = 1; pts <= 3; pts += 2) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = heroOnLevel("CLERIC", "HALLOWED_GROUND=" + pts, HERO_POS);
				h.HP = 15;
				List<Char> chars = placeMobs(cell(3, 4) + ":10:20:A," + cell(2, 5) + ":20:20:E," + cell(3, 3) + ":20:20:A");
				Random.pushGenerator(555L * seed + pts);
				for (int i = 0; i < Dungeon.level.length(); i++) {
					if (Dungeon.level.distance(i, HERO_POS) <= 2 && !Dungeon.level.solid[i]) {
						GameScene.add(Blob.seed(i, 6, HallowedGround.HallowedTerrain.class));
					}
				}
				if (seed == 3) Buff.count(h, HallowedGround.HallowedFurrowTracker.class, 99);
				Blob b = Dungeon.level.blobs.get(HallowedGround.HallowedTerrain.class);
				for (int i = 0; i < 10; i++) ACT.invoke(b);
				StringBuilder s = new StringBuilder();
				for (Char ch : chars) s.append(charLine(ch)).append(',');
				line("TH", seed, pts, charLine(h), s, levelState(), b.tileDesc(), LOG, Random.Int());
				Random.popGenerator();
			}
		}

		Actor.clear();
		Dungeon.hero = null;
	}
}
