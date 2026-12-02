import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barrier;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Charm;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MagicImmune;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Paralysis;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Golem;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Monk;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Senior;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Succubus;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Warlock;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.CityLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.GhoulSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.GolemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import com.watabou.utils.SparseArray;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.TreeSet;

// Runs the original's city mobs (Ghoul with its GhoulLifeLink, Golem, Monk with its Focus, Senior,
// Warlock, Succubus; compiled unchanged from ../spd-reference by tools/oracle/levelgen) headless
// and prints, one record per line, what tests/spec/city_mobs.spec.luau compares with the port:
//
//   bash tools/oracle/run-city-mobs.sh > tests/fixtures/city_mobs.txt
//
//   mob SEED Name k=v ... bundle=JSON next=N    the constructor under the seed, fields, storeInBundle
//   roll SEED Name dmg=.. acc=.. dr=.. next=N   damageRoll x5, attackSkill(null), drRoll x5
//   chance Name count=C lootChance=F            lootChance() with the mob's LimitedDrops counter at C
//   loot SEED Name item=Class qty=Q level=L drops=a,b next=N   createLoot() under the seed
//   drop SEED Name lvl=L [log] drops=a,b next=N   rollToDropLoot() for a hero of level L
//   restore Name bundle=JSON                    storeInBundle after restoreFromBundle of a changed bundle
//   (and the behaviour records described where they are made, further down)
//
// The test level is a CityLevel of W x H with walls around and one EmptyRoom over all of it, whose
// drop() logs what is dropped and gives a heap whose sprite logs drop(). Every character has a
// sprite that takes the calls and shows nothing (a MobSprite with a Group for a parent, never
// visible; for ghouls and golems a GhoulSprite or GolemSprite made without its constructor, which
// loads textures), so the mobs use their abilities at once, as they do when nobody sees them.
// tools/oracle/stubs-traps's CellEmitter (an emitter that starts nothing) is compiled ahead of the
// original, as headless the original's fails at once. The hero is a Warrior of level 30 at 17,17
// with nothing on it, unless a record says otherwise. Dungeon.depth is 17. Floats are printed as
// Double.toString of the float.
public class CityMobsOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();
	static final int W = 20, H = 20;

	static void emit(String s) {
		OUT.append(s).append('\n');
	}

	static void log(String s) {
		if (LOG.length() > 0) LOG.append(';');
		LOG.append(s);
	}

	static String f(float x) {
		return Double.toString((double) x);
	}

	static Object field(Object o, String name) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field fl = c.getDeclaredField(name);
				fl.setAccessible(true);
				return fl.get(o);
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(name);
	}

	static void setField(Object o, String name, Object v) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field fl = c.getDeclaredField(name);
				fl.setAccessible(true);
				fl.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(name);
	}

	static Object call(Object o, String name, Class<?>[] types, Object... args) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Method m = c.getDeclaredMethod(name, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchMethodException(name);
	}

	static final String[] NAMES = { "Ghoul", "Golem", "Monk", "Senior", "Warlock", "Succubus" };

	static Class<?> cls(String name) {
		switch (name) {
			case "Ghoul": return Ghoul.class;
			case "Golem": return Golem.class;
			case "Monk": return Monk.class;
			case "Senior": return Senior.class;
			case "Warlock": return Warlock.class;
			case "Succubus": return Succubus.class;
		}
		throw new IllegalArgumentException(name);
	}

	static Mob make(String name) throws Exception {
		return (Mob) cls(name).getDeclaredConstructor().newInstance();
	}

	static String lootOf(Object loot) {
		if (loot == null) return "null";
		if (loot instanceof Generator.Category) return "cat:" + ((Generator.Category) loot).name();
		if (loot instanceof Class) return "cls:" + ((Class<?>) loot).getSimpleName();
		return "item:" + loot.getClass().getSimpleName();
	}

	static String stateTag(Mob m) {
		if (m.state == m.SLEEPING) return "SLEEPING";
		if (m.state == m.HUNTING) return "HUNTING";
		if (m.state == m.WANDERING) return "WANDERING";
		if (m.state == m.FLEEING) return "FLEEING";
		if (m.state == m.PASSIVE) return "PASSIVE";
		return "?";
	}

	static void setDrops(int count) {
		Dungeon.LimitedDrops.GOLEM_EQUIP.count = count;
		Dungeon.LimitedDrops.WARLOCK_HP.count = count;
	}

	static String drops() {
		return Dungeon.LimitedDrops.GOLEM_EQUIP.count + "," + Dungeon.LimitedDrops.WARLOCK_HP.count;
	}

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
	}

	static boolean contains(int[] a, int v) {
		for (int x : a) if (x == v) return true;
		return false;
	}

	// ---------------- the test level, the sprites and the hero ----------------

	public static class RecSprite extends MobSprite {
		public RecSprite() {
			super();
			parent = new Group();
			visible = false;
		}

		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) {
			log("status " + text);
		}
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public Emitter bottomEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	// a GhoulSprite or GolemSprite made without its constructor (which loads textures), taking the
	// calls as RecSprite does and logging crumple() and teleParticles()
	public static class RecGhoulSprite extends GhoulSprite {
		@Override public void crumple() { log("crumple"); }
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) { log("status " + text); }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public Emitter bottomEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { log("idle"); }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void interruptMotion() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	public static class RecGolemSprite extends GolemSprite {
		@Override public void teleParticles(boolean value) { log("teleParticles " + value); }
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) { log("status " + text); }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public Emitter bottomEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void interruptMotion() { }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	// the sprite a city mob gets: its own class's for ghouls and golems
	static com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite spriteFor(Char m) {
		com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite s;
		if (m instanceof Ghoul) s = (RecGhoulSprite) unsafeMake(RecGhoulSprite.class);
		else if (m instanceof Golem) s = (RecGolemSprite) unsafeMake(RecGolemSprite.class);
		else return new RecSprite();
		s.parent = new Group();
		s.visible = false;
		s.alive = true;
		s.exists = true;
		return s;
	}

	public static class RecItemSprite extends ItemSprite {
		@Override public void drop() { log("sprite drop"); }
		@Override public void drop(int from) { log("sprite drop " + from); }
	}

	static Object unsafeMake(Class<?> c) {
		try {
			Field u = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			u.setAccessible(true);
			return ((sun.misc.Unsafe) u.get(null)).allocateInstance(c);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	public static class TestLevel extends CityLevel {
		void setRooms(Room r) {
			rooms = new ArrayList<>();
			rooms.add(r);
		}

		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + item.getClass().getSimpleName() + "x" + item.quantity() + " " + cell);
			Heap h = new Heap();
			h.sprite = (ItemSprite) unsafeMake(RecItemSprite.class);
			return h;
		}
	}

	static int cell(int x, int y) {
		return x + y * W;
	}

	static TestLevel makeLevel(int... walls) {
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
		}
		for (int c : walls) l.map[c] = Terrain.WALL;
		l.buildFlagMaps();
		l.cleanWalls();
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		l.setRooms(room);
		Dungeon.level = l;
		return l;
	}

	static Hero newHero(int pos) {
		Hero hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.lvl = 30;
		hero.pos = pos;
		hero.sprite = new RecSprite();
		hero.fieldOfView = new boolean[W * H];
		Dungeon.hero = hero;
		Actor.add(hero);
		return hero;
	}

	static Mob place(Mob m, int pos) {
		m.pos = pos;
		m.sprite = spriteFor(m);
		m.fieldOfView = new boolean[W * H];
		Dungeon.level.mobs.add(m);
		Actor.add(m);
		return m;
	}

	static void fov(Mob m) {
		m.fieldOfView = new boolean[Dungeon.level.length()];
		Dungeon.level.updateFieldOfView(m, m.fieldOfView);
	}

	// a fresh level and hero, nothing acting
	static TestLevel world(int... walls) {
		Actor.clear();
		// no record kills enough for a badge (the port's badge validators are stubs)
		Statistics.enemiesSlain = 0;
		TestLevel l = makeLevel(walls);
		newHero(cell(17, 17));
		LOG.setLength(0);
		return l;
	}

	// a rat that does not die from what a record does to it
	static Rat target(int pos) throws Exception {
		Rat r = (Rat) place(new Rat(), pos);
		r.HP = r.HT = 500;
		return r;
	}

	static int probe() {
		int next = Random.Int(1000);
		Random.popGenerator();
		return next;
	}

	// ---------------- fields, rolls, loot ----------------

	@SuppressWarnings("unchecked")
	static void constructors() throws Exception {
		for (long seed : new long[] { 1, 2, 3 }) {
			for (String name : NAMES) {
				Random.pushGenerator(seed);
				Mob m = make(name);
				int next = probe();
				TreeSet<String> props = new TreeSet<>();
				for (Object p : (HashSet<Object>) field(m, "properties")) props.add(p.toString());
				TreeSet<String> imm = new TreeSet<>(), res = new TreeSet<>();
				for (Object c : (HashSet<Object>) field(m, "immunities")) imm.add(((Class<?>) c).getSimpleName());
				for (Object c : (HashSet<Object>) field(m, "resistances")) res.add(((Class<?>) c).getSimpleName());
				Bundle b = new Bundle();
				m.storeInBundle(b);
				emit("mob " + seed + " " + name + " HP=" + m.HP + " HT=" + m.HT + " def=" + m.defenseSkill + " EXP="
						+ m.EXP + " maxLvl=" + m.maxLvl + " lootChance=" + f((Float) field(m, "lootChance")) + " loot="
						+ lootOf(field(m, "loot")) + " props=" + String.join(",", props) + " imm="
						+ String.join(",", imm) + " res=" + String.join(",", res) + " baseSpeed="
						+ f((Float) field(m, "baseSpeed")) + " flying=" + m.flying + " state=" + stateTag(m)
						+ " sprite=" + ((Class<?>) field(m, "spriteClass")).getSimpleName()
						+ " weight=" + f(m.spawningWeight()) + " delay=" + f(m.attackDelay())
						+ " next=" + next + " bundle=" + b.toString());
			}
		}
	}

	static void rolls() throws Exception {
		world();
		for (long seed : new long[] { 7, 8, 9 }) {
			for (String name : NAMES) {
				Mob m = make(name);
				Random.pushGenerator(seed);
				StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
				for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
				int acc = m.attackSkill(null);
				for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
				int next = probe();
				emit("roll " + seed + " " + name + " dmg=" + dmg + " acc=" + acc + " dr=" + dr + " next=" + next);
			}
		}
	}

	static void chances() throws Exception {
		for (String name : NAMES) {
			for (int count = 0; count <= 3; count++) {
				setDrops(count);
				emit("chance " + name + " count=" + count + " lootChance=" + f(make(name).lootChance()));
			}
		}
		setDrops(0);
	}

	static void loots() throws Exception {
		for (long seed : new long[] { 11, 12, 13, 14, 15, 16, 17, 18 }) {
			for (String name : NAMES) {
				for (int count : new int[] { 0, 7 }) {
					setDrops(count);
					Random.pushGenerator(seed);
					Generator.fullReset();
					Mob m = make(name);
					Item item = m.createLoot();
					int next = probe();
					emit("loot " + seed + " " + name + " count=" + count + " item=" + item.getClass().getSimpleName()
							+ " qty=" + item.quantity() + " level=" + item.level() + " drops=" + drops() + " next=" + next);
				}
			}
		}
		setDrops(0);
	}

	static void dropLoot() throws Exception {
		for (long seed : new long[] { 31, 32, 33, 34, 35, 36 }) {
			for (String name : NAMES) {
				int maxLvl = make(name).maxLvl;
				for (int lvl : new int[] { 1, maxLvl + 3 }) {
					setDrops(0);
					world();
					Dungeon.hero.lvl = lvl;
					Random.pushGenerator(seed);
					Generator.fullReset();
					Mob m = make(name);
					m.pos = cell(5, 5);
					m.rollToDropLoot();
					int next = probe();
					emit("drop " + seed + " " + name + " lvl=" + lvl + " [" + LOG + "] drops=" + drops() + " next=" + next);
				}
			}
		}
		setDrops(0);
		Actor.clear();
	}

	static void restores() throws Exception {
		for (String name : NAMES) {
			Mob m = make(name);
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			b.put("partner_id", 41);
			b.put("times_downed", 2);
			b.put("teleporting", true);
			b.put("self_cooldown", 33);
			b.put("enemy_cooldown", 7);
			b.put("focus_cooldown", 4.75f);
			b.put("blink_cd", 5);
			Mob back = make(name);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			emit("restore " + name + " bundle=" + again.toString());
		}
	}

	// ---------------- behaviour: Ghoul ----------------

	static final int[] BOX = { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5), cell(4, 6), cell(5, 6), cell(6, 6) };

	static Ghoul otherGhoul(Ghoul g) {
		for (Mob m : Dungeon.level.mobs) if (m != g && m instanceof Ghoul) return (Ghoul) m;
		return null;
	}

	//   ghoulact SEED state=S walls=W ret=B now=S pos=P child=C/S linked=B mobs=N [log] next=N
	//   Ghoul.act() for a ghoul with no partner yet at 5,5, asleep or wandering, in the open or boxed in
	//   with one way out (6,5)
	static void ghoulActs() throws Exception {
		for (long seed : new long[] { 21, 22, 23 }) {
			for (String st : new String[] { "SLEEPING", "WANDERING" }) {
				for (String walls : new String[] { "none", "box" }) {
					world(walls.equals("box") ? BOX : new int[0]);
					Ghoul g = (Ghoul) place(new Ghoul(), cell(5, 5));
					g.state = st.equals("SLEEPING") ? g.SLEEPING : g.WANDERING;
					Random.pushGenerator(seed);
					boolean ret = (Boolean) call(g, "act", new Class<?>[0]);
					int next = probe();
					Ghoul c = otherGhoul(g);
					String child = c == null ? "-" : c.pos + "/" + stateTag(c);
					boolean linked = c != null && (Integer) field(c, "partnerID") == g.id()
							&& (Integer) field(g, "partnerID") == c.id();
					emit("ghoulact " + seed + " state=" + st + " walls=" + walls + " ret=" + ret + " now=" + stateTag(g)
							+ " pos=" + g.pos + " child=" + child + " linked=" + linked + " mobs="
							+ Dungeon.level.mobs.size() + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   ghouldie SEED cause=C dy=D seen=B linked=B downed=N inMobs=B alive=B active=B host=buffs
	//   turns=T [log] next=N   a ghoul at 5,5 dying with another ghoul D cells below it, which has
	//   looked around (seen) or not
	static void ghoulDies() throws Exception {
		for (long seed : new long[] { 41, 42 }) {
			for (String cause : new String[] { "null", "chasm", "rat" }) {
				for (int dy : new int[] { 2, 6 }) {
					for (int seen = 0; seen <= 1; seen++) {
						world();
						Ghoul a = (Ghoul) place(new Ghoul(), cell(5, 5));
						Ghoul b = (Ghoul) place(new Ghoul(), cell(5, 5 + dy));
						Rat r = target(cell(9, 9));
						if (seen == 1) fov(b);
						LOG.setLength(0);
						Object src = cause.equals("null") ? null
								: cause.equals("chasm") ? com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm.class : r;
						Random.pushGenerator(seed);
						a.die(src);
						int next = probe();
						Ghoul.GhoulLifeLink link = b.buff(Ghoul.GhoulLifeLink.class);
						emit("ghouldie " + seed + " cause=" + cause + " dy=" + dy + " seen=" + seen + " linked="
								+ field(a, "beingLifeLinked") + " downed=" + field(a, "timesDowned") + " inMobs="
								+ Dungeon.level.mobs.contains(a) + " alive=" + a.isAlive() + " active=" + a.isActive()
								+ " host=" + buffsOf(b) + " turns=" + (link == null ? "-" : field(link, "turnsToRevive"))
								+ " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   lifelink SEED case=C steps=turns:HP:pos:alive,... host=buffs inMobs=B [log] next=N
	//   a ghoul at 5,5 downed beside another at 5,7, then the link acting turn by turn while it is on its
	//   host (or the one it moved to):
	//   "open" (nothing in the way), "blocked" (a rat on the downed ghoul's cell), "ally" (the host
	//   turned ally), "far" (the host moved off out of sight and range), "edge" and "near" (the host
	//   moved out of sight, exactly 4 cells away at 9,7 and 3 cells away at 8,7), "twice" (downed a
	//   second time)
	static void lifeLinks() throws Exception {
		for (long seed : new long[] { 61, 62 }) {
			for (String c : new String[] { "open", "blocked", "ally", "far", "edge", "near", "twice" }) {
				world();
				Ghoul a = (Ghoul) place(new Ghoul(), cell(5, 5));
				Ghoul b = (Ghoul) place(new Ghoul(), cell(5, 7));
				if (c.equals("twice")) setField(a, "timesDowned", 1);
				Random.pushGenerator(seed);
				a.die(null);
				Ghoul.GhoulLifeLink link = b.buff(Ghoul.GhoulLifeLink.class);
				if (c.equals("blocked")) target(cell(5, 5));
				if (c.equals("ally")) b.alignment = Char.Alignment.ALLY;
				if (c.equals("far") || c.equals("edge") || c.equals("near")) {
					b.pos = c.equals("far") ? cell(15, 15) : c.equals("edge") ? cell(9, 7) : cell(8, 7);
					b.fieldOfView = new boolean[W * H];
				}
				StringBuilder steps = new StringBuilder();
				for (int i = 0; i < 14 && link != null && link.target != null && link.target.buff(Ghoul.GhoulLifeLink.class) == link; i++) {
					link.act();
					steps.append(i > 0 ? "," : "").append(field(link, "turnsToRevive")).append(':').append(a.HP)
							.append(':').append(a.pos).append(':').append(a.isAlive());
				}
				int next = probe();
				emit("lifelink " + seed + " case=" + c + " steps=" + steps + " host=" + buffsOf(b) + " inMobs="
						+ Dungeon.level.mobs.contains(a) + " linked=" + field(a, "beingLifeLinked") + " [" + LOG
						+ "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   ghoulwander SEED pstate=S pdist=D ret=B pos=P target=T [log] next=N   Ghoul's
	//   Wandering.continueWandering with a partner in state S whose target is D cells from the ghoul
	static void ghoulWanders() throws Exception {
		for (long seed : new long[] { 71, 72 }) {
			for (String ps : new String[] { "WANDERING", "HUNTING", "none" }) {
				for (int pd : new int[] { 1, 4 }) {
					world();
					Ghoul g = (Ghoul) place(new Ghoul(), cell(5, 5));
					g.state = g.WANDERING;
					setField(g, "target", cell(12, 12));
					if (!ps.equals("none")) {
						Ghoul p = (Ghoul) place(new Ghoul(), cell(9, 5));
						p.state = ps.equals("WANDERING") ? p.WANDERING : p.HUNTING;
						setField(p, "target", cell(5 + pd, 5));
						setField(g, "partnerID", p.id());
					}
					fov(g);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					Object ret = call(g.state, "continueWandering", new Class<?>[0]);
					int next = probe();
					emit("ghoulwander " + seed + " pstate=" + ps + " pdist=" + pd + " ret=" + ret + " pos=" + g.pos
							+ " target=" + field(g, "target") + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	// ---------------- behaviour: Golem ----------------

	static final int[][] GOLEM_ENEMIES = { { 12, 10 }, { 10, 13 }, { 14, 14 }, { 9, 11 }, { 6, 10 } };
	static final int[] GOLEM_WALLS = { cell(11, 9), cell(11, 10), cell(11, 11), cell(9, 9) };

	//   golemtele ex,ey walls=W immune=B pos=P cd=C time=T [log]   Golem.teleportEnemy() from 10,10
	static void golemTeles() throws Exception {
		for (int[] e : GOLEM_ENEMIES) {
			for (String walls : new String[] { "none", "some" }) {
				for (int immune = 0; immune <= 1; immune++) {
					world(walls.equals("some") ? GOLEM_WALLS : new int[0]);
					if (walls.equals("some") && contains(GOLEM_WALLS, cell(e[0], e[1]))) continue;
					Golem g = (Golem) place(new Golem(), cell(10, 10));
					Rat r = target(cell(e[0], e[1]));
					if (immune == 1) Buff.affect(r, MagicImmune.class, 5f);
					setField(g, "enemy", r);
					LOG.setLength(0);
					g.teleportEnemy();
					emit("golemtele " + e[0] + "," + e[1] + " walls=" + walls + " immune=" + immune + " pos=" + r.pos
							+ " cd=" + field(g, "enemyTeleCooldown") + " time=" + Math.round(g.cooldown() * 100) + " ["
							+ LOG + "]");
				}
			}
		}
		Actor.clear();
	}

	//   golemcan tx,ty walls=W cd=C can=B   Golem.canTele(cell) from 10,10
	static void golemCans() throws Exception {
		int[] ring = new int[16];
		int k = 0;
		for (int x = 8; x <= 12; x++) {
			ring[k++] = cell(x, 8);
			ring[k++] = cell(x, 12);
		}
		for (int y = 9; y <= 11; y++) {
			ring[k++] = cell(8, y);
			ring[k++] = cell(12, y);
		}
		int[][] walls = { {}, GOLEM_WALLS, java.util.Arrays.copyOf(ring, k) };
		String[] names = { "none", "some", "ring" };
		for (int w = 0; w < walls.length; w++) {
			for (int[] t : new int[][] { { 14, 10 }, { 10, 15 }, { 3, 3 }, { 11, 10 } }) {
				if (contains(walls[w], cell(t[0], t[1]))) continue;
				for (int cd : new int[] { 0, 4 }) {
					world(walls[w]);
					Golem g = (Golem) place(new Golem(), cell(10, 10));
					setField(g, "enemyTeleCooldown", cd);
					emit("golemcan " + t[0] + "," + t[1] + " walls=" + names[w] + " cd=" + cd + " can="
							+ call(g, "canTele", new Class<?>[] { int.class }, cell(t[0], t[1])));
				}
			}
		}
		Actor.clear();
	}

	//   golemhunt SEED dx=D walls=W cd=C ret=B pos=P enemy=E ecd=C [log] next=N   one turn of a hunting
	//   Golem (act(true, false)) against a rat D cells to its right
	static void golemHunts() throws Exception {
		for (long seed : new long[] { 81, 82, 83, 84, 85, 86 }) {
			for (int dx : new int[] { 1, 2, 4, 7 }) {
				for (String walls : new String[] { "none", "col" }) {
					for (int cd : new int[] { 0, 6 }) {
						int[] wl = walls.equals("col")
								? new int[] { cell(9, 7), cell(9, 8), cell(9, 9), cell(9, 10), cell(9, 11), cell(9, 12), cell(9, 13) }
								: new int[0];
						world(wl);
						Golem g = (Golem) place(new Golem(), cell(5, 10));
						g.state = g.HUNTING;
						Rat r = target(cell(5 + dx, 10));
						if (contains(wl, r.pos)) continue;
						setField(g, "enemy", r);
						setField(g, "enemyTeleCooldown", cd);
						fov(g);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						boolean ret = g.state.act(g.fieldOfView[r.pos], false);
						int next = probe();
						emit("golemhunt " + seed + " dx=" + dx + " walls=" + walls + " cd=" + cd + " ret=" + ret + " pos="
								+ g.pos + " enemy=" + r.pos + " HP=" + r.HP + " ecd=" + field(g, "enemyTeleCooldown")
								+ " now=" + stateTag(g) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   golemwander SEED target=T walls=W scd=C ret=B pos=P target=T tele=B time=T [log] next=N
	//   Golem's Wandering.continueWandering from 5,5 towards a target (boxed in: it cannot get closer)
	static void golemWanders() throws Exception {
		for (long seed : new long[] { 91, 92 }) {
			for (String t : new String[] { "far", "self", "none" }) {
				for (String walls : new String[] { "none", "box" }) {
					for (int scd : new int[] { 0, 5 }) {
						int[] wl = walls.equals("box") ? new int[] { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5),
								cell(6, 5), cell(4, 6), cell(5, 6), cell(6, 6) } : new int[0];
						world(wl);
						Golem g = (Golem) place(new Golem(), cell(5, 5));
						g.state = g.WANDERING;
						setField(g, "target", t.equals("far") ? cell(14, 14) : t.equals("self") ? g.pos : -1);
						setField(g, "selfTeleCooldown", scd);
						fov(g);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						Object ret = call(g.state, "continueWandering", new Class<?>[0]);
						int next = probe();
						emit("golemwander " + seed + " target=" + t + " walls=" + walls + " scd=" + scd + " ret=" + ret
								+ " pos=" + g.pos + " now=" + field(g, "target") + " tele=" + field(g, "teleporting") + " time="
								+ Math.round(g.cooldown() * 100) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   golemact SEED target=T ret=B pos=P tele=B scd=C ecd=C [log] next=N   Golem.act() while teleporting
	//   to a target cell: open, taken by the hero, or a cell that is not open space (beside walls)
	static void golemActs() throws Exception {
		for (long seed : new long[] { 101, 102, 103 }) {
			for (String t : new String[] { "open", "hero", "corner" }) {
				world();
				Golem g = (Golem) place(new Golem(), cell(5, 5));
				setField(g, "teleporting", true);
				setField(g, "selfTeleCooldown", 3);
				setField(g, "enemyTeleCooldown", 3);
				setField(g, "target", t.equals("open") ? cell(12, 12) : t.equals("hero") ? Dungeon.hero.pos : cell(1, 1));
				LOG.setLength(0);
				Random.pushGenerator(seed);
				boolean ret = (Boolean) call(g, "act", new Class<?>[0]);
				int next = probe();
				emit("golemact " + seed + " target=" + t + " ret=" + ret + " pos=" + g.pos + " tele="
						+ field(g, "teleporting") + " scd=" + field(g, "selfTeleCooldown") + " ecd="
						+ field(g, "enemyTeleCooldown") + " time=" + Math.round(g.cooldown() * 100) + " [" + LOG
						+ "] next=" + next);
			}
		}
		Actor.clear();
	}

	// ---------------- behaviour: Monk, Senior ----------------

	//   monkcd Name start=S spend=a move=b walk=c   focusCooldown from S after spend(1.5), then
	//   move(step, false), then move(step, true)
	static void monkCooldowns() throws Exception {
		for (String name : new String[] { "Monk", "Senior" }) {
			for (float start : new float[] { 0f, 4.5f, 7.25f }) {
				world();
				Monk m = (Monk) place(make(name), cell(5, 5));
				setField(m, "focusCooldown", start);
				call(m, "spend", new Class<?>[] { float.class }, 1.5f);
				float a = (Float) field(m, "focusCooldown");
				m.move(cell(5, 6), false);
				float b = (Float) field(m, "focusCooldown");
				m.move(cell(5, 7), true);
				float c = (Float) field(m, "focusCooldown");
				emit("monkcd " + name + " start=" + f(start) + " spend=" + f(a) + " move=" + f(b) + " walk=" + f(c));
			}
		}
		Actor.clear();
	}

	//   monkdef Name focus=B paralysed=P state=S def=D   Monk.defenseSkill(null)
	static void monkDefenses() throws Exception {
		for (String name : new String[] { "Monk", "Senior" }) {
			for (int focus = 0; focus <= 1; focus++) {
				for (int par = 0; par <= 1; par++) {
					for (String st : new String[] { "SLEEPING", "HUNTING" }) {
						world();
						Monk m = (Monk) place(make(name), cell(5, 5));
						if (focus == 1) Buff.affect(m, Monk.Focus.class);
						m.paralysed = par;
						m.state = st.equals("SLEEPING") ? m.SLEEPING : m.HUNTING;
						emit("monkdef " + name + " focus=" + focus + " paralysed=" + par + " state=" + st + " def="
								+ m.defenseSkill(null));
					}
				}
			}
		}
		Actor.clear();
	}

	//   monkparry SEED focus=B verb=V cd=C buffs=.. [log] next=N   Monk.defenseVerb()
	static void monkParries() throws Exception {
		for (long seed : new long[] { 111, 112, 113, 114 }) {
			for (int focus = 0; focus <= 1; focus++) {
				world();
				Monk m = (Monk) place(new Monk(), cell(5, 5));
				if (focus == 1) Buff.affect(m, Monk.Focus.class);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				String verb = m.defenseVerb();
				int next = probe();
				emit("monkparry " + seed + " focus=" + focus + " verb=" + verb.replace(' ', '_') + " cd="
						+ f((Float) field(m, "focusCooldown")) + " buffs=" + buffsOf(m) + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   monkact SEED Name cd=C ret=B pos=P cd=C buffs=.. state=S [log] next=N   Monk.act() for a hunting
	//   monk at 12,12 with the hero in sight
	static void monkActs() throws Exception {
		for (long seed : new long[] { 121, 122, 123 }) {
			for (String name : new String[] { "Monk", "Senior" }) {
				for (float cd : new float[] { 0f, 2f }) {
					world();
					Monk m = (Monk) place(make(name), cell(12, 12));
					m.state = m.HUNTING;
					setField(m, "focusCooldown", cd);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					boolean ret = (Boolean) call(m, "act", new Class<?>[0]);
					int next = probe();
					emit("monkact " + seed + " " + name + " start=" + f(cd) + " ret=" + ret + " pos=" + m.pos + " cd="
							+ f((Float) field(m, "focusCooldown")) + " buffs=" + buffsOf(m) + " state=" + stateTag(m)
							+ " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	// ---------------- behaviour: Warlock ----------------

	//   wzap SEED on=T dy=D ret=B HP=H buffs=.. time=T [log] next=N   Warlock.doAttack on a rat or the
	//   hero D cells below it
	static void warlockZaps() throws Exception {
		for (long seed : new long[] { 131, 132, 133, 134, 135, 136 }) {
			for (String on : new String[] { "rat", "hero" }) {
				for (int dy : new int[] { 3, 1 }) {
					world();
					Mob m = place(new Warlock(), cell(5, 5));
					Char t;
					if (on.equals("rat")) {
						t = target(cell(5, 5 + dy));
					} else {
						t = Dungeon.hero;
						t.pos = cell(5, 5 + dy);
						t.HP = t.HT = 400;
					}
					setField(m, "enemy", t);
					Random.pushGenerator(seed);
					Object ret = call(m, "doAttack", new Class<?>[] { Char.class }, t);
					int next = probe();
					emit("wzap " + seed + " on=" + on + " dy=" + dy + " ret=" + ret + " HP=" + t.HP + " buffs="
							+ buffsOf(t) + " time=" + Math.round(m.cooldown() * 100) + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   wreach x,y walls=W canAttack=B   Warlock.canAttack from 5,5 against a rat at x,y
	static void warlockReaches() throws Exception {
		int[][] walls = { {}, { cell(6, 5) }, { cell(5, 7), cell(6, 6), cell(4, 6) } };
		String[] wallNames = { "none", "6,5", "5,7+6,6+4,6" };
		for (int w = 0; w < walls.length; w++) {
			for (int y = 2; y <= 9; y++) {
				for (int x = 2; x <= 9; x++) {
					if ((x == 5 && y == 5) || contains(walls[w], cell(x, y))) continue;
					world(walls[w]);
					Mob m = place(new Warlock(), cell(5, 5));
					Rat r = target(cell(x, y));
					emit("wreach " + x + "," + y + " walls=" + wallNames[w] + " canAttack="
							+ call(m, "canAttack", new Class<?>[] { Char.class }, r));
				}
			}
		}
		Actor.clear();
	}

	// ---------------- behaviour: Succubus ----------------

	//   succproc SEED charmed=C hp=H dmg=D ret=R HP=H buffs=.. shield=S tbuffs=.. obj=B ign=B [log] next=N
	//   Succubus.attackProc on a rat below it at 5,6, which is charmed already (C=1) or not, with the
	//   succubus at H HP; obj and ign are the charm's object (the succubus's id) and ignoreNextHit.
	//   The charmed cases draw nothing, so they run under one seed
	static void succubusProcs() throws Exception {
		int[][] cases = { { 0, 80, 3 }, { 1, 80, 3 }, { 1, 79, 0 }, { 1, 78, 0 }, { 1, 76, 0 }, { 1, 70, 3 }, { 1, 50, 10 }, { 1, 72, 3 } };
		for (long seed = 141; seed <= 152; seed++) {
			for (int[] c : cases) {
				// only the uncharmed case draws from the generator
				if (c[0] == 1 && seed > 141) continue;
				world();
				Succubus m = (Succubus) place(new Succubus(), cell(5, 5));
				Rat r = target(cell(5, 6));
				if (c[0] == 1) Buff.affect(r, Charm.class, 5f);
				m.HP = c[1];
				LOG.setLength(0);
				Random.pushGenerator(seed);
				int ret = m.attackProc(r, c[2]);
				int next = probe();
				Barrier bar = m.buff(Barrier.class);
				Charm ch = r.buff(Charm.class);
				emit("succproc " + seed + " charmed=" + c[0] + " hp=" + c[1] + " dmg=" + c[2] + " ret=" + ret + " HP=" + m.HP
						+ " buffs=" + buffsOf(m) + " shield=" + (bar == null ? "-" : bar.shielding()) + " tbuffs="
						+ buffsOf(r) + " obj=" + (ch != null && ch.object == m.id()) + " ign="
						+ (ch != null && ch.ignoreNextHit) + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   succblink SEED case=C ret=B pos=P cd=C time=T [log] next=N   Succubus.getCloser(target) from 5,5
	//   with its field of view worked out (it sees 6 cells, Light.DISTANCE): "open" (to 10,5), "taken"
	//   (a rat on 10,5), "wall" (to 10,5, a wall), "chasm" (10,5 is a chasm), "pit" (10,5 and its eight
	//   neighbours are chasms), "close" (to 7,5), "far" (to 12,5, out of its sight), "diag" (to 9,9),
	//   "cooldown" (to 10,5 with the blink cooling down), "rooted" (to 10,5, rooted), "blind" (to 10,5
	//   with nothing in sight)
	static void succubusBlinks() throws Exception {
		String[] cases = { "open", "taken", "wall", "chasm", "pit", "close", "far", "diag", "cooldown", "rooted", "blind" };
		for (long seed : new long[] { 151, 152, 153, 154 }) {
			for (String c : cases) {
				TestLevel l = world(c.equals("wall") ? new int[] { cell(10, 5) } : new int[0]);
				int to = c.equals("close") ? cell(7, 5) : c.equals("far") ? cell(12, 5) : c.equals("diag") ? cell(9, 9) : cell(10, 5);
				if (c.equals("chasm") || c.equals("pit")) {
					for (int dy = -1; dy <= 1; dy++)
						for (int dx = -1; dx <= 1; dx++)
							if (c.equals("pit") || (dx == 0 && dy == 0)) l.map[cell(10 + dx, 5 + dy)] = Terrain.CHASM;
					l.buildFlagMaps();
				}
				Succubus m = (Succubus) place(new Succubus(), cell(5, 5));
				if (c.equals("taken")) target(to);
				if (c.equals("cooldown")) setField(m, "blinkCooldown", 3);
				if (c.equals("rooted")) m.rooted = true;
				if (!c.equals("blind")) fov(m);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				Object ret = call(m, "getCloser", new Class<?>[] { int.class }, to);
				int next = probe();
				emit("succblink " + seed + " case=" + c + " ret=" + ret + " pos=" + m.pos + " cd=" + field(m, "blinkCooldown")
						+ " time=" + Math.round(m.cooldown() * 100) + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("city-mobs-oracle-profile");
		PrintStreamHolder.real = System.out;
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
			Camera.main = new Camera(0, 0, 100, 100, 1);
			// Level.drop asks whether a GameScene is up (Game.instance): a game with no scene says no;
			// Hero.interrupt resets the held keys of GameScene.cellSelector
			Game.instance = (Game) unsafeMake(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
			Field sel = GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			sel.set(null, unsafeMake(CellSelector.class));
			Badges.loadGlobal();
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					log("glog " + text.trim());
					return false;
				}
			});

			Dungeon.challenges = 0;
			Dungeon.depth = 17;
			world();

			constructors();
			rolls();
			chances();
			loots();
			dropLoot();
			restores();
			ghoulActs();
			ghoulDies();
			lifeLinks();
			ghoulWanders();
			golemTeles();
			golemCans();
			golemHunts();
			golemWanders();
			golemActs();
			monkCooldowns();
			monkDefenses();
			monkParries();
			monkActs();
			warlockZaps();
			warlockReaches();
			succubusProcs();
			succubusBlinks();

			OutputStream o = PrintStreamHolder.real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	static class PrintStreamHolder {
		static java.io.PrintStream real;
	}
}
