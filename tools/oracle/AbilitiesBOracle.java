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
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.huntress.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.duelist.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.*;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MissileSprite;
import com.shatteredpixel.shatteredpixeldungeon.ui.QuickSlotButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.InventoryPane;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Goo;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BeamingRay;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.DivineIntervention;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.LifeLinkSpell;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Stasis;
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

// Prints what the original gives for the huntress's, duelist's and cleric's armor abilities, for
// tests/spec/abilities_b.spec.luau. The original is the build of tools/oracle/levelgen
// (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-abilities-b.sh > tests/fixtures/abilities_b.txt
// Lines are tab-separated; text has its backslashes, tabs and newlines escaped; floats are
// Float.toString.
//   A   per ability: name, short and full descriptions, icon, talents, prompt, targeting, base cost,
//       chargeUse with 0-4 points of Heroic Energy
//   B   chargeUse and the prompt under the abilities' own modifiers (a spirit hawk up, Elimination
//       Match, a powered ally)
//   C   activations on a test level under three seeds each: the hero, the class armor's charge, the
//       chars, new mobs, the level, the log and the next int
//   T*  the nested classes: HawkAlly, naturesPowerTracker, DuelParticipant and SpectatorFreeze,
//       AfterImage, AscendBuff, PowerBuff and LightAlly; Trinity's charge costs, texts, targeting
//       and save
//   TS* the cleric's spells meeting these abilities: AscendBuff's end taking DivineShields, PowerBuff
//       paused by BeamingRayBoost and LifeLinkSpellBuff, Power of Many with a Stasis ally
// Headless there is no scene. The view is replaced where it would stop the logic or draw from the
// game's generator, as in AbilitiesOracle: every sprite is a RecSprite (draws nothing; jump() calls
// its callback at once; attack(cell, callback) keeps the callback, which runs when the animation
// would end); the hero's sprite is not visible; a sprite's parent group makes a MagicMissile or a
// MissileSprite that only keeps its callback, and keeps a Delayer it is given; the oracle then calls
// those callbacks, the delayers' onComplete and the plain actors an ability adds, one at a time, in
// the order they were made. CellEmitter is the view stub of stubs-wands. TargetHealthIndicator.instance
// is one made without its constructor and AttackIndicator.instance a new one, both made again for
// every case, and QuickSlotButton.lastTarget is cleared. Cases that add mobs through GameScene.add
// (Spirit Hawk, Feint, Power of Many) run with a GameScene made without create(), every Group field a
// new Group, so the new mobs get their own sprites and are added as actors, as in the game.
public class AbilitiesBOracle {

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

	// a MissileSprite (made without its constructor) that only keeps its callback
	public static class FakeMissileSprite extends MissileSprite {
		void keep(Object to, Callback cb) {
			log("missile sprite " + to + (cb == null ? "" : " cb"));
			if (cb != null) PENDING.add(cb);
		}

		@Override
		public void reset(int from, int to, Item item, Callback listener) {
			keep(to, listener);
		}

		@Override
		public void reset(Visual from, int to, Item item, Callback listener) {
			keep(to, listener);
		}

		@Override
		public void reset(int from, Visual to, Item item, Callback listener) {
			keep("visual", listener);
		}

		@Override
		public void reset(Visual from, Visual to, Item item, Callback listener) {
			keep("visual", listener);
		}

		@Override
		public void reset(PointF from, PointF to, Item item, Callback listener) {
			keep("point", listener);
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

		@Override
		public void jump(int from, int to, float height, float duration, Callback callback) {
			// Feint's short jump: its callback runs when the animation would end
			log("jump " + from + ">" + to + " later");
			PENDING.add(callback);
		}

		@Override
		public void attack(int cell, Callback callback) {
			log("attack " + cell);
			if (callback != null) PENDING.add(callback);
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

	// the fog and the wall-blocking map of the bare scene: made without their constructors, they
	// take the updates Dungeon.observe and the hawk send them and draw nothing
	public static class QuietFog extends com.shatteredpixel.shatteredpixeldungeon.tiles.FogOfWar {
		QuietFog() {
			super(1, 1);
		}

		@Override
		public synchronized void updateFog() {}

		@Override
		public synchronized void updateFog(com.watabou.utils.Rect update) {}

		@Override
		public synchronized void updateFog(int cell, int radius) {}

		@Override
		public synchronized void updateFogArea(int x, int y, int w, int h) {}
	}

	public static class QuietWalls extends com.shatteredpixel.shatteredpixeldungeon.tiles.WallBlockingTilemap {
		@Override
		public synchronized void updateMap() {}

		@Override
		public synchronized void updateMapCell(int cell) {}

		@Override
		public synchronized void updateArea(int cell, int radius) {}

		@Override
		public synchronized void updateArea(int x, int y, int w, int h) {}
	}

	// GameScene.scene: one made without create(), every Group field a new Group, a quiet fog and
	// wall-blocking map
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
		setField(gs, "fog", unsafe().allocateInstance(QuietFog.class));
		setField(gs, "wallBlocking", unsafe().allocateInstance(QuietWalls.class));
		sc.set(null, gs);
	}

	// the HUD statics an ability reaches, made again for every case: TargetHealthIndicator.instance
	// (made without its constructor), AttackIndicator.instance (a new one), QuickSlotButton's and
	// InventoryPane's last targets cleared
	static void resetUi() throws Exception {
		TargetHealthIndicator.instance = (TargetHealthIndicator) unsafe().allocateInstance(TargetHealthIndicator.class);
		QuickSlotButton.lastTarget = null;
		InventoryPane.lastTarget = null;
		Field inst = AttackIndicator.class.getDeclaredField("instance");
		inst.setAccessible(true);
		inst.set(null, new AttackIndicator());
	}

	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.";
	static final String[] ABILITIES = { "huntress.SpectralBlades", "huntress.NaturesPower", "huntress.SpiritHawk",
			"duelist.Challenge", "duelist.ElementalStrike", "duelist.Feint", "cleric.AscendedForm",
			"cleric.PowerOfMany", "cleric.Trinity" };

	static ArmorAbility ability(String name) throws Exception {
		return (ArmorAbility) Class.forName(PKG + name).getDeclaredConstructor().newInstance();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("abilities-b-oracle-profile");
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
			// a Game with no scene up (ElementalStrike.desc asks Game.scene())
			Game.instance = (Game) unsafe().allocateInstance(Game.class);
			// a camera to shake (PixelScene.shake asks Camera.main)
			com.watabou.noosa.Camera.main = new com.watabou.noosa.Camera(0, 0, 100, 100, 1);
			resetUi();

			texts();
			costs();
			activations();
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

	// ---------- A, B: texts and costs ----------

	static String talents(ArmorAbility a) {
		StringBuilder s = new StringBuilder();
		for (Talent t : a.talents()) s.append(s.length() > 0 ? "," : "").append(t.name());
		return s.toString();
	}

	static void texts() throws Exception {
		Actor.clear();
		makeLevel();
		for (String name : ABILITIES) {
			Hero h = heroOnLevel("DUELIST", "-", HERO_POS);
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

	// a spirit hawk at 3,4 (its own sprite)
	static SpiritHawk.HawkAlly hawk(int pos) {
		SpiritHawk.HawkAlly hk = new SpiritHawk.HawkAlly();
		hk.pos = pos;
		hk.sprite = new RecSprite();
		hk.sprite.ch = hk;
		Dungeon.level.mobs.add(hk);
		Actor.add(hk);
		return hk;
	}

	// a light ally with a PowerBuff, made for a hero of level 5
	static PowerOfMany.LightAlly lightAlly(int pos) {
		PowerOfMany.LightAlly la = new PowerOfMany.LightAlly(5);
		la.pos = pos;
		la.sprite = new RecSprite();
		la.sprite.ch = la;
		Dungeon.level.mobs.add(la);
		Actor.add(la);
		Buff.affect(la, PowerOfMany.PowerBuff.class, 100f);
		return la;
	}

	// ability, talents, flags: K a spirit hawk up, E EliminationMatchTracker, L a powered light ally,
	// P a powered allied rat, G an empowered prismatic guard
	static final String[] COSTS = { "huntress.SpiritHawk - -", "huntress.SpiritHawk - K",
			"huntress.SpiritHawk HEROIC_ENERGY=3 K", "duelist.Challenge ELIMINATION_MATCH=1 -",
			"duelist.Challenge ELIMINATION_MATCH=1 E", "duelist.Challenge ELIMINATION_MATCH=3 E",
			"duelist.Challenge ELIMINATION_MATCH=4,HEROIC_ENERGY=2 E", "duelist.Challenge - E",
			"cleric.PowerOfMany - -", "cleric.PowerOfMany - L", "cleric.PowerOfMany HEROIC_ENERGY=2 P",
			"cleric.Trinity HEROIC_ENERGY=1 -" };

	static void costs() throws Exception {
		for (String c : COSTS) {
			String[] p = c.split(" ");
			Actor.clear();
			makeLevel();
			Random.pushGenerator(4321L);
			Hero h = heroOnLevel("DUELIST", p[1], HERO_POS);
			if (p[2].contains("K")) hawk(cell(3, 4));
			if (p[2].contains("E")) Buff.affect(h, Challenge.EliminationMatchTracker.class, 3f);
			if (p[2].contains("L")) lightAlly(cell(3, 4));
			if (p[2].contains("P")) {
				Char r = placeMobs(cell(3, 4) + ":20:20:A").get(0);
				Buff.affect(r, PowerOfMany.PowerBuff.class, 100f);
			}
			ArmorAbility a = ability(p[0]);
			line("B", c, Float.toString(a.chargeUse(h)), a.targetingPrompt(), a.useTargeting());
			Random.popGenerator();
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- C: activations ----------

	// ElementalStrike's effects go over the chars of Actor.chars(), a HashSet Java orders by identity
	// hash: with more than one char in the cone the order of their draws differs between JVM runs,
	// so each case stands one char that is not an ally in the cone. CONE: one enemy beside the aimed
	// cell, which is empty (no primary target), and an ally behind the hero; PRIMARY: the aimed enemy.
	static final String CONE = "6,4:30:30:E/3,5:20:20:A";
	static final String PRIMARY = "5,4:30:30:E/3,5:20:20:A";

	// ability, class, talents, hero x,y, target x,y (or null), mobs (x,y:HP:HT:flags joined by /),
	// options joined by ";": rooted, scene, lvl=N, hp=N, wep=Name:lvl:enchantment (a melee weapon,
	// the enchantment as "enchantments.Blazing" or "curses.Annoying"), kinetic=N (ConservedDamage
	// with that bonus), hawk=x,y (a spirit hawk), light=x,y (a powered light ally), pow=x,y (a
	// powered allied rat), duel (the hero already dueling), elim (EliminationMatchTracker),
	// dark=x,y (a cell the hero does not see)
	static final String[] CASES = {
			// 0-7 SpectralBlades
			"huntress.SpectralBlades HUNTRESS - 2,4 null - -",
			"huntress.SpectralBlades HUNTRESS - 2,4 2,4 - -",
			"huntress.SpectralBlades HUNTRESS - 2,4 6,4 - -",
			"huntress.SpectralBlades HUNTRESS - 2,4 6,4 5,4:20:20:E -",
			"huntress.SpectralBlades HUNTRESS FAN_OF_BLADES=2,PROJECTING_BLADES=1,SPIRIT_BLADES=2 2,4 6,4 5,4:20:20:E/5,3:20:20:E/6,5:20:20:E/4,4:20:20:A -",
			"huntress.SpectralBlades HUNTRESS PROJECTING_BLADES=2 2,4 10,2 10,2:20:20:E -",
			"huntress.SpectralBlades HUNTRESS - 2,4 10,2 10,2:20:20:E -",
			"huntress.SpectralBlades HUNTRESS FAN_OF_BLADES=4 2,4 6,4 5,4:20:20:E/5,3:20:20:E/5,5:20:20:E/6,2:20:20:E/6,6:20:20:E/7,4:20:20:E/4,3:20:20:E -",
			// 8 NaturesPower
			"huntress.NaturesPower HUNTRESS - 2,4 null - -",
			// 9-14 SpiritHawk
			"huntress.SpiritHawk HUNTRESS EAGLE_EYE=2,SWIFT_SPIRIT=3 2,4 null - scene",
			"huntress.SpiritHawk HUNTRESS - 1,1 null 2,1:20:20:E/1,2:20:20:E/2,2:20:20:E scene",
			"huntress.SpiritHawk HUNTRESS - 2,4 6,4 6,4:20:20:E hawk=3,4",
			"huntress.SpiritHawk HUNTRESS - 2,4 6,5 - hawk=3,4",
			"huntress.SpiritHawk HUNTRESS - 2,4 2,4 - hawk=3,4",
			"huntress.SpiritHawk HUNTRESS - 2,4 null - hawk=3,4",
			// 15-25 Challenge
			"duelist.Challenge DUELIST - 2,4 null - -",
			"duelist.Challenge DUELIST - 2,4 5,4 - -",
			"duelist.Challenge DUELIST - 2,4 5,4 5,4:20:20:A -",
			"duelist.Challenge DUELIST - 2,4 5,4 5,4:20:20:E/6,6:20:20:E/3,7:20:20:A -",
			"duelist.Challenge DUELIST CLOSE_THE_GAP=2,INVIGORATING_VICTORY=2,ELIMINATION_MATCH=1 2,4 6,4 6,4:20:20:E/7,7:20:20:E -",
			"duelist.Challenge DUELIST - 1,1 7,7 7,7:20:20:E -",
			"duelist.Challenge DUELIST - 2,4 9,4 9,4:20:20:E/8,4:20:20:E -",
			"duelist.Challenge DUELIST - 2,4 5,4 5,4:20:20:E duel",
			"duelist.Challenge DUELIST - 2,4 5,4 5,4:20:20:E dark=5,4",
			"duelist.Challenge DUELIST CLOSE_THE_GAP=1 2,4 6,4 6,4:20:20:E rooted",
			"duelist.Challenge DUELIST ELIMINATION_MATCH=2 2,4 4,4 4,4:20:20:E elim",
			// 26-56 ElementalStrike
			"duelist.ElementalStrike DUELIST - 2,4 null - -",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + PRIMARY + " -",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=2,DIRECTED_POWER=3 4,4 5,4 " + PRIMARY + " wep=Sword:0:-",
			"duelist.ElementalStrike DUELIST ELEMENTAL_REACH=2 4,4 5,4 " + CONE + " wep=Sword:1:enchantments.Blazing",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Chilling",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=1 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Kinetic;kinetic=9",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + PRIMARY + " wep=Sword:0:enchantments.Kinetic;kinetic=9",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Shocking",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=3 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Venomous",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=2 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Blocking",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Blooming",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 - wep=Sword:0:enchantments.Blooming",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Elastic",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Eldritch",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=4 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Lucky",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Projecting",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Unstable",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Vorpal",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=4 4,4 5,4 6,4:5:30:E wep=Sword:0:enchantments.Corrupting",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Crystal",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=4 4,4 5,4 6,4:3:30:E wep=Sword:0:enchantments.Grim",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=1 4,4 5,4 " + CONE + " wep=Sword:0:enchantments.Vampiric;hp=5",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=4 4,4 5,4 " + CONE + " wep=Sword:0:curses.Annoying",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Displacing",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Dazzling",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=2 4,4 5,4 " + CONE + " wep=Sword:0:curses.Explosive",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Friendly",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Polarized",
			"duelist.ElementalStrike DUELIST STRIKING_FORCE=2 4,4 5,4 " + CONE + " wep=Sword:0:curses.Pressurized",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Sacrificial",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Wayward",
			// 57-63 Feint
			"duelist.Feint DUELIST - 2,4 null - -",
			"duelist.Feint DUELIST - 2,4 4,4 - -",
			"duelist.Feint DUELIST - 2,4 3,4 - rooted",
			"duelist.Feint DUELIST - 1,1 0,1 - -",
			"duelist.Feint DUELIST - 2,4 3,4 3,4:20:20:E -",
			"duelist.Feint DUELIST - 2,4 2,5 4,4:20:20:EH/5,5:20:20:E/7,7:20:20:EH scene",
			"duelist.Feint DUELIST - 2,4 3,3 2,6:20:20:EH/3,6:20:20:E scene",
			// 64 AscendedForm
			"cleric.AscendedForm CLERIC - 2,4 null - -",
			// 65-74 PowerOfMany
			"cleric.PowerOfMany CLERIC - 2,4 null - -",
			"cleric.PowerOfMany CLERIC - 2,4 5,4 - dark=5,4",
			"cleric.PowerOfMany CLERIC - 2,4 5,4 5,4:20:20:E -",
			"cleric.PowerOfMany CLERIC - 2,4 2,4 - -",
			"cleric.PowerOfMany CLERIC HEROIC_ENERGY=2 2,4 5,4 5,4:20:20:A -",
			"cleric.PowerOfMany CLERIC - 2,4 5,4 - scene;lvl=7",
			"cleric.PowerOfMany CLERIC - 2,4 8,2 - -",
			"cleric.PowerOfMany CLERIC - 2,4 5,4 - pow=3,3",
			"cleric.PowerOfMany CLERIC - 2,4 6,4 6,4:20:20:E light=3,4",
			"cleric.PowerOfMany CLERIC - 2,4 null - light=3,4",
			// 75 Trinity
			"cleric.Trinity CLERIC - 2,4 null - -",
			// 76-79 ElementalStrike with Wondrous: a random cursed wand effect, twelve draws
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Wondrous",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Wondrous",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Wondrous",
			"duelist.ElementalStrike DUELIST - 4,4 5,4 " + CONE + " wep=Sword:0:curses.Wondrous" };

	static String mobSpecs(String s) {
		if (s.equals("-")) return "-";
		StringBuilder out = new StringBuilder();
		for (String m : s.split("/")) {
			String[] p = m.split(":", 2);
			out.append(out.length() > 0 ? "," : "").append(xy(p[0])).append(':').append(p[1]);
		}
		return out.toString();
	}

	// an identified melee weapon of a level, with an enchantment or curse ("-" for none) named from
	// items.weapon ("enchantments.Blazing", "curses.Annoying")
	static MeleeWeapon weapon(String name, int lvl, String ench) throws Exception {
		MeleeWeapon w = (MeleeWeapon) Class
				.forName("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee." + name)
				.getDeclaredConstructor().newInstance();
		w.level(lvl);
		if (!ench.equals("-")) w.enchant((Weapon.Enchantment) Class
				.forName("com.shatteredpixel.shatteredpixeldungeon.items.weapon." + ench)
				.getDeclaredConstructor().newInstance());
		w.identify();
		return w;
	}

	static void options(Hero h, String opts) throws Exception {
		if (opts.equals("-")) return;
		for (String o : opts.split(";")) {
			if (o.equals("rooted")) h.rooted = true;
			else if (o.equals("duel")) Buff.affect(h, Challenge.DuelParticipant.class);
			else if (o.equals("elim")) Buff.affect(h, Challenge.EliminationMatchTracker.class, 3f);
			else if (o.startsWith("lvl=")) h.lvl = Integer.parseInt(o.substring(4));
			else if (o.startsWith("hp=")) h.HP = Integer.parseInt(o.substring(3));
			else if (o.startsWith("wep=")) {
				String[] p = o.substring(4).split(":");
				h.belongings.weapon = weapon(p[0], Integer.parseInt(p[1]), p[2]);
			} else if (o.startsWith("kinetic=")) {
				Buff.affect(h, com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Kinetic.ConservedDamage.class)
						.setBonus(Integer.parseInt(o.substring(8)));
			} else if (o.startsWith("hawk=")) hawk(xy(o.substring(5)));
			else if (o.startsWith("light=")) lightAlly(xy(o.substring(6)));
			else if (o.startsWith("pow=")) {
				Char r = placeMobs(xy(o.substring(4)) + ":20:20:A").get(0);
				Buff.affect(r, PowerOfMany.PowerBuff.class, 100f);
			} else if (o.startsWith("dark=")) Dungeon.level.heroFOV[xy(o.substring(5))] = false;
		}
	}

	// what the hero holds that an ability left: Directed Power's boost, the furrow counter, conserved
	// kinetic damage
	static String heroExtra(Hero h) throws Exception {
		StringBuilder s = new StringBuilder();
		ElementalStrike.DirectedPowerTracker d = h.buff(ElementalStrike.DirectedPowerTracker.class);
		s.append(d == null ? "-" : Float.toString(d.enchBoost)).append(':');
		ElementalStrike.ElementalStrikeFurrowCounter f = h.buff(ElementalStrike.ElementalStrikeFurrowCounter.class);
		s.append(f == null ? "-" : Float.toString(f.count())).append(':');
		com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Kinetic.ConservedDamage k = h
				.buff(com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Kinetic.ConservedDamage.class);
		s.append(k == null ? "-" : Integer.toString(k.damageBonus()));
		return s.toString();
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
				resetUi();
				boolean withScene = c[6].contains("scene");
				scene(withScene);
				Random.pushGenerator(seed * 7777L + id);
				Generator.fullReset();
				Hero h = heroOnLevel(c[1], c[2], xy(c[3]));
				String mobs = mobSpecs(c[5]);
				List<Char> chars = placeMobs(mobs);
				options(h, c[6]);
				ClassArmor armor = new WarriorArmor();
				armor.charge = 100f;
				ArmorAbility a = ability(c[0]);
				h.armorAbility = a;
				int t = xy(c[4]);
				Integer target = t < 0 ? null : t;
				line("C", id, seed, CASES[id], mobs);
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
				line("CH", id, seed, charLine(h), h.pos, Float.toString(armor.charge), heroExtra(h), exc, pushes);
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
		hawks();
		naturesPower();
		duels();
		afterImages();
		ascend();
		lightAllies();
		trinity();
		spellsMeet();
		Actor.clear();
		Dungeon.hero = null;
	}

	// TH: HawkAlly by talents: its sight and speed, Swift Spirit's dodges, its rolls, Go for the Eyes,
	// its text, its time, its save and its end
	static void hawks() throws Exception {
		String[] talents = { "-", "EAGLE_EYE=1,SWIFT_SPIRIT=1,GO_FOR_THE_EYES=1", "GO_FOR_THE_EYES=2",
				"EAGLE_EYE=3,SWIFT_SPIRIT=2,GO_FOR_THE_EYES=3", "EAGLE_EYE=4,SWIFT_SPIRIT=4,GO_FOR_THE_EYES=4" };
		for (int i = 0; i < talents.length; i++) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			resetUi();
			Hero h = heroOnLevel("HUNTRESS", talents[i], HERO_POS);
			Random.pushGenerator(600L + i);
			SpiritHawk.HawkAlly hk = hawk(cell(3, 4));
			Char rat = placeMobs(cell(4, 4) + ":20:20:E").get(0);
			StringBuilder s = new StringBuilder();
			s.append(field(hk, "viewDistance")).append(',').append(Float.toString((Float) field(hk, "baseSpeed"))).append(',')
					.append(hk.HP).append('/').append(hk.HT).append(',').append(hk.defenseSkill).append(',')
					.append(hk.attackSkill(rat)).append(' ');
			for (int d = 0; d < 9; d++) s.append(hk.defenseSkill(rat)).append(',');
			s.append(' ');
			for (int d = 0; d < 4; d++) s.append(hk.damageRoll()).append(',');
			s.append(' ').append(hk.attackProc(rat, 7)).append(' ').append(charLine(rat));
			String desc = hk.description();
			Method spend = Actor.class.getDeclaredMethod("spend", float.class);
			spend.setAccessible(true);
			spend.invoke(hk, 30.5f);
			String left = Float.toString((Float) field(hk, "timeRemaining")) + ":" + Float.toString(hk.cooldown());
			Bundle b = new Bundle();
			hk.storeInBundle(b);
			SpiritHawk.HawkAlly back = new SpiritHawk.HawkAlly();
			back.restoreFromBundle(b);
			String saved = field(back, "dodgesUsed") + ":" + Float.toString((Float) field(back, "timeRemaining")) + ":"
					+ field(back, "viewDistance") + ":" + Float.toString((Float) field(back, "baseSpeed"));
			setField(hk, "timeRemaining", 0f);
			boolean res = (boolean) ACT.invoke(hk);
			line("TH", talents[i], s, desc, left, saved, res + ":" + charLine(hk) + ":" + Actor.all().contains(hk)
					+ ":" + Dungeon.level.mobs.contains(hk), LOG, Random.Int());
			Random.popGenerator();
		}
		// the hawk's description once it is not on the level
		Actor.clear();
		makeLevel();
		heroOnLevel("HUNTRESS", "SWIFT_SPIRIT=2", HERO_POS);
		line("THD", new SpiritHawk.HawkAlly().description());
	}

	// TN: naturesPowerTracker's extensions and its icon
	static void naturesPower() throws Exception {
		Actor.clear();
		makeLevel();
		Hero h = heroOnLevel("HUNTRESS", "-", HERO_POS);
		NaturesPower.naturesPowerTracker t = Buff.prolong(h, NaturesPower.naturesPowerTracker.class,
				NaturesPower.naturesPowerTracker.DURATION);
		StringBuilder s = new StringBuilder();
		s.append(t.icon()).append(':').append(Float.toString(t.iconFadePercent())).append(' ');
		for (int turns : new int[] { 3, 0, -2, 2, 5 }) {
			t.extend(turns);
			s.append(Float.toString(t.cooldown())).append(':').append(t.extensionsLeft).append(':')
					.append(Float.toString(t.iconFadePercent())).append(',');
		}
		line("TN", s);
	}

	static String chars(List<Char> cs) throws Exception {
		StringBuilder s = new StringBuilder();
		for (Char ch : cs) s.append(s.length() > 0 ? "," : "").append(charLine(ch));
		return s.toString();
	}

	// TC: a duel by Invigorating Victory and Elimination Match, ended three ways: K the target killed
	// (its buff, the hero's, then its own again act), A the target turned ally (its buff acts), L the
	// duel running out (the hero's buff acts eleven times); the buff's texts and save
	static void duels() throws Exception {
		String[] talents = { "-", "INVIGORATING_VICTORY=1", "INVIGORATING_VICTORY=3,ELIMINATION_MATCH=2",
				"INVIGORATING_VICTORY=4" };
		for (int i = 0; i < talents.length; i++) {
			for (String how : new String[] { "K", "A", "L" }) {
				Actor.clear();
				LOG.setLength(0);
				PENDING.clear();
				makeLevel();
				resetUi();
				Random.pushGenerator(700L + i * 10 + how.charAt(0));
				Generator.fullReset();
				Hero h = heroOnLevel("DUELIST", talents[i], HERO_POS);
				h.HP = 10;
				List<Char> cs = placeMobs(cell(5, 4) + ":20:20:E," + cell(6, 6) + ":20:20:E," + cell(3, 7) + ":20:20:A");
				ClassArmor armor = new WarriorArmor();
				armor.charge = 100f;
				Challenge a = new Challenge();
				h.armorAbility = a;
				Method act = ArmorAbility.class.getDeclaredMethod("activate", ClassArmor.class, Hero.class, Integer.class);
				act.setAccessible(true);
				act.invoke(a, armor, h, cs.get(0).pos);
				PENDING.clear();
				Challenge.DuelParticipant hb = h.buff(Challenge.DuelParticipant.class);
				Challenge.DuelParticipant eb = cs.get(0).buff(Challenge.DuelParticipant.class);
				hb.addDamage(8);
				String texts = hb.icon() + ":" + hb.iconTextDisplay() + ":" + Float.toString(hb.iconFadePercent()) + ":"
						+ hb.desc();
				String start = charLine(h) + "," + chars(cs);
				if (how.equals("K")) {
					cs.get(0).damage(100, h);
					ACT.invoke(eb);
					ACT.invoke(hb);
					ACT.invoke(eb);
				} else if (how.equals("A")) {
					cs.get(0).alignment = Char.Alignment.ALLY;
					ACT.invoke(eb);
				} else {
					for (int t = 0; t < 11 && hb.target != null; t++) ACT.invoke(hb);
				}
				Bundle b = new Bundle();
				hb.storeInBundle(b);
				Challenge.DuelParticipant back = new Challenge.DuelParticipant();
				back.restoreFromBundle(b);
				line("TC", talents[i], how, texts, start, charLine(h) + "," + chars(cs),
						field(back, "left") + ":" + field(back, "takenDmg"), LOG, Random.Int());
				Random.popGenerator();
			}
		}
	}

	// TF: AfterImage drawing an enemy's and an ally's attack with Feigned Retreat, Expose Weakness and
	// Counter Ability, its other overrides, its sync with the hero and its end
	static void afterImages() throws Exception {
		String[] talents = { "-", "FEIGNED_RETREAT=2", "EXPOSE_WEAKNESS=3,COUNTER_ABILITY=1",
				"FEIGNED_RETREAT=4,EXPOSE_WEAKNESS=4,COUNTER_ABILITY=2" };
		for (String tal : talents) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			resetUi();
			Hero h = heroOnLevel("DUELIST", tal, HERO_POS);
			Feint.AfterImage im = new Feint.AfterImage();
			im.pos = cell(3, 4);
			im.sprite = new RecSprite();
			im.sprite.ch = im;
			Dungeon.level.mobs.add(im);
			Actor.add(im);
			List<Char> cs = placeMobs(cell(4, 4) + ":20:20:EH," + cell(3, 3) + ":20:20:A");
			((Mob) cs.get(0)).aggro(im);
			StringBuilder s = new StringBuilder();
			s.append(im.defenseSkill(cs.get(0))).append(',').append(im.defenseSkill(cs.get(1))).append(',')
					.append(((Mob) cs.get(0)).isTargeting(im)).append(',')
					.append(im.add(new Bless())).append(',').append(im.name().isEmpty()).append(',')
					.append(im.description().isEmpty()).append(',').append(im.canInteract(h)).append(',');
			im.damage(5, cs.get(0));
			s.append(im.HP).append(',').append(im.isImmune(com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas.class));
			h.spend(1.5f);
			im.syncToHero(h);
			String sync = Float.toString(h.cooldown()) + ":" + Float.toString(im.cooldown());
			boolean res = (boolean) ACT.invoke(im);
			line("TF", tal, s, charLine(h) + "," + chars(cs), sync, res + ":" + Actor.all().contains(im) + ":"
					+ Dungeon.level.mobs.contains(im), LOG);
		}
	}

	// TA: AscendBuff: reset, extended, shielding a hit, its texts, its turns to the end and its save
	static void ascend() throws Exception {
		Actor.clear();
		LOG.setLength(0);
		makeLevel();
		resetUi();
		Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
		Random.pushGenerator(800L);
		AscendedForm.AscendBuff ab = Buff.affect(h, AscendedForm.AscendBuff.class);
		ab.reset();
		ab.extend(3);
		ab.spellCasts = 2;
		ab.flashCasts = 1;
		ab.divineInverventionCast = true;
		StringBuilder s = new StringBuilder();
		s.append(ab.icon()).append(':').append(ab.iconTextDisplay()).append(':')
				.append(Float.toString(ab.iconFadePercent())).append(':').append(ab.desc()).append(' ');
		h.damage(12, new Rat());
		s.append(charLine(h)).append(' ');
		h.damage(40, new Rat());
		s.append(charLine(h)).append(' ');
		Bundle b = new Bundle();
		ab.storeInBundle(b);
		AscendedForm.AscendBuff back = new AscendedForm.AscendBuff();
		back.restoreFromBundle(b);
		s.append(back.left).append(':').append(back.spellCasts).append(':').append(back.flashCasts).append(':')
				.append(back.divineInverventionCast).append(':').append(back.shielding()).append(' ');
		for (int t = 0; t < 14 && ab.target != null; t++) {
			ACT.invoke(ab);
			s.append(ab.left).append(',');
		}
		line("TA", s, charLine(h), LOG, Random.Int());
		Random.popGenerator();
	}

	// TP: LightAlly by hero level: its class, skills, rolls, speed by state, save, and its end without
	// a PowerBuff; PowerBuff's texts and its end
	static void lightAllies() throws Exception {
		for (int lvl : new int[] { 1, 12 }) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			resetUi();
			Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
			Random.pushGenerator(900L + lvl);
			PowerOfMany.LightAlly la = new PowerOfMany.LightAlly(lvl);
			la.pos = cell(5, 4);
			la.sprite = new RecSprite();
			la.sprite.ch = la;
			Dungeon.level.mobs.add(la);
			Actor.add(la);
			Char rat = placeMobs(cell(6, 4) + ":20:20:E").get(0);
			StringBuilder s = new StringBuilder();
			s.append(((HeroClass) field(la, "cls")).name()).append(',').append(la.HP).append('/').append(la.HT)
					.append(',').append(la.defenseSkill).append(',').append(la.attackSkill(rat)).append(' ');
			for (int i = 0; i < 4; i++) s.append(la.damageRoll()).append(',');
			for (int i = 0; i < 4; i++) s.append(la.drRoll()).append(',');
			s.append(' ').append(Float.toString(la.speed()));
			la.state = la.HUNTING;
			s.append(',').append(Float.toString(la.speed()));
			la.state = la.WANDERING;
			la.pos = cell(3, 4);
			s.append(',').append(Float.toString(la.speed()));
			la.pos = cell(6, 6);
			la.defendPos(cell(6, 6));
			s.append(',').append(Float.toString(la.speed()));
			la.followHero();
			la.targetChar(rat);
			Bundle b = new Bundle();
			la.storeInBundle(b);
			PowerOfMany.LightAlly back = new PowerOfMany.LightAlly();
			back.restoreFromBundle(b);
			String saved = ((HeroClass) field(back, "cls")).name() + ":" + back.defenseSkill + ":" + back.HP + "/" + back.HT;
			PowerOfMany.PowerBuff pb = Buff.affect(la, PowerOfMany.PowerBuff.class, 60f);
			String texts = pb.icon() + ":" + Float.toString(pb.iconFadePercent()) + ":" + (PowerOfMany.getPoweredAlly() == la);
			ACT.invoke(pb);
			String after = charLine(la) + ":" + (PowerOfMany.getPoweredAlly() == null);
			boolean res = (boolean) ACT.invoke(la);
			line("TP", lvl, s, saved, texts, after, res + ":" + charLine(la) + ":" + Actor.all().contains(la), LOG,
					Random.Int());
			Random.popGenerator();
		}
	}

	// the classes Trinity's costs and texts are asked for
	static final String[] TRINITY_CLASSES = { "weapon.enchantments.Blazing", "weapon.enchantments.Grim",
			"weapon.enchantments.Vampiric", "armor.glyphs.Thorns", "armor.glyphs.Stone", "armor.glyphs.AntiMagic",
			"wands.WandOfFireblast", "wands.WandOfRegrowth", "wands.WandOfMagicMissile", "weapon.missiles.Shuriken",
			"weapon.missiles.darts.PoisonDart", "rings.RingOfHaste", "artifacts.DriedRose", "artifacts.UnstableSpellbook",
			"artifacts.SkeletonKey", "artifacts.EtherealChains", "artifacts.TalismanOfForesight",
			"artifacts.TimekeepersHourglass", "artifacts.ChaliceOfBlood", "artifacts.HornOfPlenty",
			"artifacts.AlchemistsToolkit", "artifacts.MasterThievesArmband", "artifacts.SandalsOfNature",
			"potions.PotionOfHealing" };

	static Class<?> itemClass(String name) throws Exception {
		return Class.forName("com.shatteredpixel.shatteredpixeldungeon.items." + name);
	}

	// TT: Trinity's charge cost per effect class, by Heroic Energy; TTX: its texts (they ask the
	// cleric's spells for their levels); TTP: targetedPos with and without a mind form; TTB: its save;
	// TTA: activate with no form
	static void trinity() throws Exception {
		for (int he = 0; he <= 2; he += 2) {
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel("CLERIC", he == 0 ? "-" : "HEROIC_ENERGY=" + he, HERO_POS);
			h.armorAbility = new Trinity();
			StringBuilder s = new StringBuilder();
			for (String c : TRINITY_CLASSES) {
				s.append(s.length() > 0 ? "," : "").append(Float.toString(Trinity.trinityChargeUsePerEffect(itemClass(c))));
			}
			line("TT", he, s);
			for (String c : TRINITY_CLASSES) line("TTX", he, c, Trinity.trinityItemUseText(itemClass(c)));
		}
		Actor.clear();
		makeLevel();
		Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
		Trinity tr = new Trinity();
		h.armorAbility = tr;
		placeMobs(cell(4, 4) + ":20:20:E");
		String[] forms = { "-", "wands.WandOfMagicMissile", "weapon.missiles.Shuriken" };
		for (String f : forms) {
			setField(tr, "mindForm", f.equals("-") ? null : itemClass(f).getDeclaredConstructor().newInstance());
			StringBuilder s = new StringBuilder();
			for (String dst : new String[] { "6,4", "6,6", "2,4", "10,4", "1,1" }) {
				s.append(tr.targetedPos(h, xy(dst))).append(',');
			}
			line("TTP", f, s);
		}
		setField(tr, "mindForm", null);
		LOG.setLength(0);
		ClassArmor armor = new WarriorArmor();
		armor.charge = 100f;
		Method act = ArmorAbility.class.getDeclaredMethod("activate", ClassArmor.class, Hero.class, Integer.class);
		act.setAccessible(true);
		act.invoke(tr, armor, h, null);
		line("TTA", LOG, Float.toString(armor.charge));
		// the forms saved and restored
		Bundle b = new Bundle();
		tr.storeInBundle(b);
		Trinity empty = new Trinity();
		empty.restoreFromBundle(b);
		setField(tr, "bodyForm", new com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing());
		setField(tr, "mindForm", new com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLightning());
		setField(tr, "spiritForm", new com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfHaste());
		b = new Bundle();
		tr.storeInBundle(b);
		Trinity back = new Trinity();
		back.restoreFromBundle(b);
		line("TTB", simple(field(empty, "bodyForm")) + ":" + simple(field(empty, "mindForm")) + ":"
				+ simple(field(empty, "spiritForm")), simple(field(back, "bodyForm")) + ":"
				+ simple(field(back, "mindForm")) + ":" + simple(field(back, "spiritForm")));
	}

	// ---------- TS*: the cleric's spells meeting the cleric's abilities ----------

	static void spellsMeet() throws Exception {
		ascendShields();
		powerPaused();
		stasisAlly();
	}

	// TSA: AscendBuff with 2 turns left keeps every DivineShield; with 1 it ends and takes the
	// shields of every char with it, the hero's, an ally's and an enemy's
	static void ascendShields() throws Exception {
		for (int left : new int[] { 2, 1 }) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			resetUi();
			Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
			List<Char> ms = placeMobs(cell(4, 4) + ":20:20:A," + cell(6, 4) + ":20:20:E");
			AscendedForm.AscendBuff ab = Buff.affect(h, AscendedForm.AscendBuff.class);
			ab.reset();
			ab.left = left;
			Buff.affect(h, DivineIntervention.DivineShield.class).setShield(10);
			for (Char m : ms) Buff.affect(m, DivineIntervention.DivineShield.class).setShield(5);
			boolean res = (boolean) ACT.invoke(ab);
			line("TSA", left, res + ":" + ab.left + ":" + (ab.target == null), charLine(h), charLine(ms.get(0)),
					charLine(ms.get(1)), LOG);
		}
	}

	// TSP: PowerBuff on its last turn, alone, beside a BeamingRayBoost and beside a LifeLinkSpellBuff
	static void powerPaused() throws Exception {
		for (String with : new String[] { "-", "BeamingRayBoost", "LifeLinkSpellBuff" }) {
			Actor.clear();
			LOG.setLength(0);
			makeLevel();
			resetUi();
			heroOnLevel("CLERIC", "-", HERO_POS);
			Char ally = placeMobs(cell(5, 4) + ":20:20:A").get(0);
			PowerOfMany.PowerBuff pb = Buff.affect(ally, PowerOfMany.PowerBuff.class, 5f);
			if (with.equals("BeamingRayBoost")) Buff.affect(ally, BeamingRay.BeamingRayBoost.class, 3f);
			if (with.equals("LifeLinkSpellBuff")) Buff.affect(ally, LifeLinkSpell.LifeLinkSpellBuff.class, 3f);
			String before = charLine(ally);
			boolean res = (boolean) ACT.invoke(pb);
			line("TSP", with, before, res + ":" + charLine(ally), PowerOfMany.getPoweredAlly() == ally, LOG);
		}
	}

	// TSS: Power of Many while Stasis holds an ally: no ally, then a stasis ally; the prompt, and
	// activate on an empty cell
	static void stasisAlly() throws Exception {
		Actor.clear();
		LOG.setLength(0);
		makeLevel();
		resetUi();
		Hero h = heroOnLevel("CLERIC", "-", HERO_POS);
		PowerOfMany pom = new PowerOfMany();
		h.armorAbility = pom;
		String before = pom.targetingPrompt() + ":" + (Stasis.getStasisAlly() == null);
		Rat r = new Rat();
		r.alignment = Char.Alignment.ALLY;
		Buff b = Buff.prolong(h, Stasis.StasisBuff.class, 30f);
		setField(b, "stasisAlly", r);
		String after = pom.targetingPrompt() + ":" + (Stasis.getStasisAlly() == r);
		ClassArmor armor = new WarriorArmor();
		armor.charge = 100f;
		Method act = ArmorAbility.class.getDeclaredMethod("activate", ClassArmor.class, Hero.class, Integer.class);
		act.setAccessible(true);
		act.invoke(pom, armor, h, cell(5, 4));
		line("TSS", before, after, Float.toString(armor.charge), charLine(h), LOG);
	}
}
