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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AscensionChallenge;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Charm;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Acidic;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DemonSpawner;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Eye;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RipperDemon;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Scorpio;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Succubus;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogDzewa;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.HallsLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.EyeSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.RipperSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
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
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.TreeSet;

// Runs the original's halls mobs (Succubus, Eye, Scorpio, Acidic, DemonSpawner, RipperDemon and
// Yog-Dzewa's Larva, YogRipper, YogEye, YogScorpio; compiled unchanged from ../spd-reference by
// tools/oracle/levelgen) headless and prints, one record per line, what
// tests/spec/halls_mobs.spec.luau compares with the port:
//
//   bash tools/oracle/run-halls-mobs.sh > tests/fixtures/halls_mobs.txt
//
//   mob SEED Name k=v ... bundle=JSON next=N    the constructor under the seed, fields, storeInBundle
//   roll SEED Name dmg=.. acc=.. dr=.. next=N   damageRoll x5, attackSkill(null), drRoll x5
//   chance Name lootChance=F                    lootChance()
//   loot SEED Name item=Class qty=Q [log] next=N   createLoot() under the seed, the mob at 5,5
//   drop SEED Name lvl=L [log] next=N           rollToDropLoot() for a hero of level L
//   restore Name bundle=JSON                    storeInBundle after restoreFromBundle of a changed bundle
//   (and the behaviour records described where they are made, further down)
//
// The test level is a HallsLevel of W x H with walls around and one EmptyRoom over all of it, whose
// drop() logs what is dropped and gives a heap whose sprite logs drop(). Every character has a
// sprite that takes the calls and shows nothing (never visible), so the mobs use their abilities at
// once, as they do when nobody sees them; the hero sees nothing. The Eye's and the RipperDemon's
// sprites are their own classes made without a constructor (their abilities cast to them), and a
// jump lands at once. tools/oracle/stubs-traps's CellEmitter (an emitter that starts nothing) is
// compiled ahead of the original, as headless the original's fails at once. The hero is a Warrior
// of level 30 with nothing on it, unless a record says otherwise. Dungeon.depth is 22. Floats are
// printed as Double.toString of the float.
public class HallsMobsOracle {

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

	static final String[] NAMES = { "Succubus", "Eye", "Scorpio", "Acidic", "DemonSpawner", "RipperDemon", "Larva",
			"YogRipper", "YogEye", "YogScorpio" };

	static Class<?> cls(String name) {
		switch (name) {
			case "Succubus": return Succubus.class;
			case "Eye": return Eye.class;
			case "Scorpio": return Scorpio.class;
			case "Acidic": return Acidic.class;
			case "DemonSpawner": return DemonSpawner.class;
			case "RipperDemon": return RipperDemon.class;
			case "Larva": return YogDzewa.Larva.class;
			case "YogRipper": return YogDzewa.YogRipper.class;
			case "YogEye": return YogDzewa.YogEye.class;
			case "YogScorpio": return YogDzewa.YogScorpio.class;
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

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
	}

	// every mob on the level but the given ones, sorted, as Class@cell:STATE
	static String mobsOf(Mob... skip) {
		TreeSet<String> out = new TreeSet<>();
		outer:
		for (Mob m : Dungeon.level.mobs) {
			for (Mob s : skip) if (m == s) continue outer;
			out.add(m.getClass().getSimpleName() + "@" + m.pos + ":" + stateTag(m));
		}
		return out.isEmpty() ? "-" : String.join(",", out);
	}

	static int time(Actor a) {
		return Math.round(a.cooldown() * 100);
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
		@Override public void interruptMotion() { }
		@Override public void jump(int from, int to, float height, float duration, Callback callback) {
			log("jump " + from + " " + to);
			callback.call();
		}
	}

	// the Eye's own sprite class (Eye casts to it), made without its constructor (no textures
	// headless), with RecSprite's calls
	public static class RecEyeSprite extends EyeSprite {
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
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { log("turn " + from + " " + to); }
		@Override public void idle() { log("idle"); }
		@Override public void charge(int pos) { log("charge " + pos); }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public PointF center() { return new PointF(); }
		@Override public void interruptMotion() { }
	}

	// the RipperDemon's own sprite class (its leap casts to it), as RecEyeSprite
	public static class RecRipperSprite extends RipperSprite {
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showStatus(int color, String text, Object... args) {
			log("status " + text);
		}
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { log("lost"); }
		@Override public void hideLost() { }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void leapPrep(int cell) { log("prep " + cell); }
		@Override public void jump(int from, int to, float height, float duration, Callback callback) {
			log("jump " + from + " " + to);
			callback.call();
		}
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void attack(int cell) { log("attack " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public PointF center() { return new PointF(); }
		@Override public void interruptMotion() { }
	}

	static <T extends MobSprite> T bare(Class<T> c) {
		@SuppressWarnings("unchecked")
		T s = (T) unsafeMake(c);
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

	public static class TestLevel extends HallsLevel {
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
		if (m instanceof Eye) m.sprite = bare(RecEyeSprite.class);
		else if (m instanceof RipperDemon) m.sprite = bare(RecRipperSprite.class);
		else m.sprite = new RecSprite();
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
				String sprite = ((Class<?>) field(m, "spriteClass")).getName();
				emit("mob " + seed + " " + name + " HP=" + m.HP + " HT=" + m.HT + " def=" + m.defenseSkill + " EXP="
						+ m.EXP + " maxLvl=" + m.maxLvl + " lootChance=" + f((Float) field(m, "lootChance")) + " loot="
						+ lootOf(field(m, "loot")) + " props=" + String.join(",", props) + " imm="
						+ String.join(",", imm) + " res=" + String.join(",", res) + " baseSpeed="
						+ f((Float) field(m, "baseSpeed")) + " flying=" + m.flying + " state=" + stateTag(m)
						+ " view=" + m.viewDistance + " weight=" + f(m.spawningWeight())
						+ " sprite=" + sprite.substring(sprite.lastIndexOf('.') + 1)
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
				emit("roll " + seed + " " + name + " dmg=" + dmg + " acc=" + acc + " dr=" + dr + " delay="
						+ f(m.attackDelay()) + " next=" + next);
			}
		}
	}

	static void chances() throws Exception {
		for (String name : NAMES) {
			emit("chance " + name + " lootChance=" + f(make(name).lootChance()));
		}
	}

	static final String[] LOOTERS = { "Succubus", "Eye", "Scorpio", "Acidic", "DemonSpawner", "YogEye",
			"YogScorpio" };

	static void loots() throws Exception {
		for (long seed : new long[] { 11, 12, 13, 14, 15, 16, 17, 18 }) {
			for (String name : LOOTERS) {
				// walls by the mob, so the eye's dew meets solid cells
				world(cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5));
				Random.pushGenerator(seed);
				Generator.fullReset();
				Mob m = make(name);
				m.pos = cell(5, 5);
				Item item = m.createLoot();
				int next = probe();
				emit("loot " + seed + " " + name + " item=" + item.getClass().getSimpleName() + " qty=" + item.quantity()
						+ " [" + LOG + "] next=" + next);
			}
		}
	}

	static void dropLoot() throws Exception {
		for (long seed : new long[] { 31, 32, 33, 34 }) {
			for (String name : NAMES) {
				for (int lvl : new int[] { 1, 30 }) {
					world(cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5));
					Dungeon.hero.lvl = lvl;
					Random.pushGenerator(seed);
					Generator.fullReset();
					Mob m = make(name);
					m.pos = cell(5, 5);
					m.rollToDropLoot();
					int next = probe();
					emit("drop " + seed + " " + name + " lvl=" + lvl + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	static void restores() throws Exception {
		for (String name : NAMES) {
			Mob m = make(name);
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			b.put("blink_cd", 4);
			b.put("beamTarget", 77);
			b.put("beamCooldown", 2);
			b.put("beamCharged", true);
			b.put("spawn_cooldown", 12.5f);
			b.put("spawn_recorded", true);
			b.put("last_enemy_pos", 55);
			b.put("leap_pos", 66);
			b.put("leap_cd", 1.5f);
			Mob back = make(name);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			emit("restore " + name + " bundle=" + again.toString());
		}
	}

	// ---------------- behaviour ----------------

	static int shieldOf(Char ch) {
		com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barrier b =
				ch.buff(com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barrier.class);
		return b == null ? 0 : b.shielding();
	}

	//   succ SEED charmed=B hp=H dmg=D ret=R HP=.. shield=.. buffs=.. [log] next=N
	//   Succubus.attackProc on an adjacent rat, charmed by it or not
	static void succubi() throws Exception {
		for (long seed : new long[] { 41, 42, 43, 44 }) {
			for (boolean charmed : new boolean[] { false, true }) {
				for (int hp : new int[] { 80, 60, 30 }) {
					for (int dmg : new int[] { 5, 30 }) {
						world();
						Mob s = place(new Succubus(), cell(5, 5));
						s.HP = hp;
						Rat r = target(cell(5, 6));
						if (charmed) Buff.affect(r, Charm.class, 5f);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						int ret = s.attackProc(r, dmg);
						int next = probe();
						emit("succ " + seed + " charmed=" + charmed + " hp=" + hp + " dmg=" + dmg + " ret=" + ret + " HP="
								+ s.HP + " shield=" + shieldOf(s) + " buffs=" + buffsOf(r) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	static final int[][] BLINK_WALLS = { {}, { cell(9, 3), cell(9, 4), cell(9, 5), cell(9, 6), cell(9, 7) } };
	static final String[] BLINK_WALL_NAMES = { "none", "col9" };

	//   blink SEED to=x,y what=rat|empty|chasm walls=W cd=C ret=B pos=P cd=.. time=T [log] next=N
	//   a hunting Succubus's getCloser towards a cell
	static void blinks() throws Exception {
		int[][] tos = { { 12, 5 }, { 6, 5 }, { 12, 12 }, { 8, 5 } };
		for (long seed : new long[] { 51, 52, 53 }) {
			for (int[] to : tos) {
				for (String what : new String[] { "rat", "empty", "chasm" }) {
					for (int w = 0; w < BLINK_WALLS.length; w++) {
						for (int cd : new int[] { 0, 2 }) {
							TestLevel l = world(BLINK_WALLS[w]);
							int t = cell(to[0], to[1]);
							if (what.equals("chasm")) {
								l.map[t] = Terrain.CHASM;
								l.buildFlagMaps();
								l.cleanWalls();
							}
							Succubus s = (Succubus) place(new Succubus(), cell(5, 5));
							s.state = s.HUNTING;
							if (what.equals("rat")) target(t);
							setField(s, "blinkCooldown", cd);
							fov(s);
							LOG.setLength(0);
							Random.pushGenerator(seed);
							Object ret = call(s, "getCloser", new Class<?>[] { int.class }, t);
							int next = probe();
							emit("blink " + seed + " to=" + to[0] + "," + to[1] + " what=" + what + " walls="
									+ BLINK_WALL_NAMES[w] + " cd=" + cd + " ret=" + ret + " pos=" + s.pos + " after="
									+ field(s, "blinkCooldown") + " time=" + time(s) + " [" + LOG + "] next=" + next);
						}
					}
				}
			}
		}
		Actor.clear();
	}

	//   eyeaim x,y walls=W cd=C charged=B ret=B target=T   Eye.canAttack from 5,5 against a rat at x,y
	static void eyeAims() throws Exception {
		int[][] walls = { {}, { cell(5, 7) }, { cell(7, 7), cell(6, 5) } };
		String[] wallNames = { "none", "5,7", "7,7+6,5" };
		for (int w = 0; w < walls.length; w++) {
			for (int[] at : new int[][] { { 5, 6 }, { 5, 9 }, { 9, 9 }, { 8, 6 }, { 12, 5 }, { 3, 12 } }) {
				for (int cd : new int[] { 0, 1 }) {
					for (boolean charged : new boolean[] { false, true }) {
						world(walls[w]);
						Eye e = (Eye) place(new Eye(), cell(5, 5));
						Rat r = target(cell(at[0], at[1]));
						setField(e, "beamCooldown", cd);
						e.beamCharged = charged;
						fov(e);
						Object ret = call(e, "canAttack", new Class<?>[] { Char.class }, r);
						emit("eyeaim " + at[0] + "," + at[1] + " walls=" + wallNames[w] + " cd=" + cd + " charged="
								+ charged + " ret=" + ret + " target=" + field(e, "beamTarget"));
					}
				}
			}
		}
		Actor.clear();
	}

	//   eye SEED dy=D charged=B cd=C grass=B ret=B HP=.. charged=.. cd=.. target=.. time=T map=.. [log] next=N
	//   Eye.doAttack on a rat D cells below it, aimed by canAttack first
	static void eyes() throws Exception {
		for (long seed : new long[] { 61, 62, 63, 64 }) {
			for (int dy : new int[] { 1, 3 }) {
				for (boolean charged : new boolean[] { false, true }) {
					for (int cd : new int[] { 0, 2 }) {
						for (boolean grass : new boolean[] { false, true }) {
							TestLevel l = world();
							if (grass) {
								l.map[cell(5, 6)] = Terrain.GRASS;
								l.buildFlagMaps();
								l.cleanWalls();
							}
							Eye e = (Eye) place(new Eye(), cell(5, 5));
							Rat r = target(cell(5, 5 + dy));
							Rat behind = target(cell(5, 9));
							fov(e);
							setField(e, "enemy", r);
							call(e, "canAttack", new Class<?>[] { Char.class }, r);
							setField(e, "beamCooldown", cd);
							e.beamCharged = charged;
							LOG.setLength(0);
							Random.pushGenerator(seed);
							Object ret = call(e, "doAttack", new Class<?>[] { Char.class }, r);
							int next = probe();
							emit("eye " + seed + " dy=" + dy + " charged=" + charged + " cd=" + cd + " grass=" + grass
									+ " ret=" + ret + " HP=" + r.HP + "," + behind.HP + " now=" + e.beamCharged + " after="
									+ field(e, "beamCooldown") + " target=" + field(e, "beamTarget") + " time=" + time(e)
									+ " map=" + l.map[cell(5, 6)] + " [" + LOG + "] next=" + next);
						}
					}
				}
			}
		}
		Actor.clear();
	}

	//   eyedmg charged=B dmg=D HP=H   Eye.damage
	//   eyehunt SEED fov=B ret=B HP=.. charged=.. [log] next=N   a charged eye's Hunting.act
	static void eyeMore() throws Exception {
		for (boolean charged : new boolean[] { false, true }) {
			for (int dmg : new int[] { 3, 40, 41 }) {
				world();
				Eye e = (Eye) place(new Eye(), cell(5, 5));
				e.beamCharged = charged;
				e.damage(dmg, new Object());
				emit("eyedmg charged=" + charged + " dmg=" + dmg + " HP=" + e.HP);
			}
		}
		for (long seed : new long[] { 65, 66, 67 }) {
			for (boolean inFov : new boolean[] { false, true }) {
				world();
				Eye e = (Eye) place(new Eye(), cell(5, 5));
				e.state = e.HUNTING;
				Rat r = target(cell(5, 8));
				fov(e);
				setField(e, "enemy", r);
				call(e, "canAttack", new Class<?>[] { Char.class }, r);
				e.beamCharged = true;
				LOG.setLength(0);
				Random.pushGenerator(seed);
				boolean ret = e.state.act(inFov, false);
				int next = probe();
				emit("eyehunt " + seed + " fov=" + inFov + " ret=" + ret + " HP=" + r.HP + " now=" + e.beamCharged
						+ " seen=" + field(e, "enemySeen") + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   scaim x,y walls=W ret=B   Scorpio.canAttack from 5,5 against a rat at x,y
	//   sccloser SEED dx=D seen=B state=S ret=B pos=P [log] next=N   Scorpio.getCloser towards a rat
	//   scaggro fov=B enemy=B   Scorpio.aggro(rat) with the rat seen or not
	static void scorpios() throws Exception {
		int[][] walls = { {}, { cell(7, 5) } };
		String[] wallNames = { "none", "7,5" };
		for (int w = 0; w < walls.length; w++) {
			for (int[] at : new int[][] { { 5, 6 }, { 6, 6 }, { 9, 5 }, { 12, 9 }, { 5, 14 } }) {
				world(walls[w]);
				Mob s = place(new Scorpio(), cell(5, 5));
				Rat r = target(cell(at[0], at[1]));
				fov(s);
				Object ret = call(s, "canAttack", new Class<?>[] { Char.class }, r);
				emit("scaim " + at[0] + "," + at[1] + " walls=" + wallNames[w] + " ret=" + ret);
			}
		}
		for (long seed : new long[] { 71, 72 }) {
			for (int dx : new int[] { 1, 4 }) {
				for (boolean seen : new boolean[] { false, true }) {
					for (String st : new String[] { "HUNTING", "WANDERING" }) {
						world();
						Mob s = place(new Scorpio(), cell(8, 8));
						s.state = st.equals("HUNTING") ? s.HUNTING : s.WANDERING;
						Rat r = target(cell(8 + dx, 8));
						fov(s);
						setField(s, "enemy", r);
						setField(s, "enemySeen", seen);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						Object ret = call(s, "getCloser", new Class<?>[] { int.class }, r.pos);
						int next = probe();
						emit("sccloser " + seed + " dx=" + dx + " seen=" + seen + " state=" + st + " ret=" + ret + " pos="
								+ s.pos + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		for (boolean inFov : new boolean[] { false, true }) {
			world(cell(7, 5), cell(7, 4), cell(7, 6));
			Mob s = place(new Scorpio(), cell(5, 5));
			Rat r = target(inFov ? cell(5, 8) : cell(9, 5));
			fov(s);
			s.aggro(r);
			emit("scaggro fov=" + inFov + " enemy=" + (field(s, "enemy") == r));
		}
		Actor.clear();
	}

	//   acid what=attack|defense dx=D ret=R buffs=..   Acidic.attackProc / defenseProc with a rat
	static void acidics() throws Exception {
		for (String what : new String[] { "attack", "defense" }) {
			for (int dx : new int[] { 1, 3 }) {
				world();
				Mob a = place(new Acidic(), cell(5, 5));
				Rat r = target(cell(5 + dx, 5));
				Random.pushGenerator(5);
				int ret = what.equals("attack") ? a.attackProc(r, 10) : a.defenseProc(r, 10);
				int next = probe();
				emit("acid what=" + what + " dx=" + dx + " ret=" + ret + " buffs=" + buffsOf(r) + " next=" + next);
			}
		}
		Actor.clear();
	}

	//   spawner SEED depth=D cd=C asc=B blocked=B ret=B after=.. alive=.. mobs=.. [log] next=N
	//   one DemonSpawner.act; "blocked": rats on all eight cells around it
	//   spdmg dmg=D HP=.. cd=..   DemonSpawner.damage
	static void spawners() throws Exception {
		for (long seed : new long[] { 81, 82 }) {
			for (int depth = 21; depth <= 24; depth++) {
				for (float cd : new float[] { 0f, 1f, 25f, -30f }) {
					for (boolean asc : new boolean[] { false, true }) {
						for (boolean blocked : new boolean[] { false, true }) {
							if (blocked && (asc || depth != 22)) continue;
							world();
							Dungeon.depth = depth;
							Statistics.spawnersAlive = 0;
							if (asc) Buff.affect(Dungeon.hero, AscensionChallenge.class);
							DemonSpawner d = (DemonSpawner) place(new DemonSpawner(), cell(5, 5));
							setField(d, "spawnCooldown", cd);
							if (blocked) {
								for (int n : com.watabou.utils.PathFinder.NEIGHBOURS8) target(d.pos + n);
							}
							LOG.setLength(0);
							Random.pushGenerator(seed);
							boolean ret = (Boolean) call(d, "act", new Class<?>[0]);
							int next = probe();
							emit("spawner " + seed + " depth=" + depth + " cd=" + f(cd) + " asc=" + asc + " blocked="
									+ blocked + " ret=" + ret + " after=" + f((Float) field(d, "spawnCooldown"))
									+ " alive=" + Statistics.spawnersAlive + " time=" + time(d) + " mobs=" + mobsOf(d)
									+ " [" + LOG + "] next=" + next);
						}
					}
				}
			}
		}
		Dungeon.depth = 22;
		Statistics.spawnersAlive = 0;
		for (int dmg : new int[] { 5, 19, 20, 22, 40, 85, 200 }) {
			world();
			DemonSpawner d = (DemonSpawner) place(new DemonSpawner(), cell(5, 5));
			d.HP = d.HT = 500;
			d.damage(dmg, new Object());
			emit("spdmg dmg=" + dmg + " HP=" + d.HP + " cd=" + f((Float) field(d, "spawnCooldown")));
		}
		Actor.clear();
	}

	//   ripper SEED dx=D moved=B cd=C walls=W ret=B pos=P leap=L cd=.. time=T [log] next=N
	//   a hunting RipperDemon's turn with a rat D cells off ("moved": the rat was elsewhere last turn)
	//   leap SEED at=A what=W rooted=B ret=B pos=P leap=L cd=.. HP=.. buffs=.. [log] next=N
	//   the turn after: the leap to cell A (W: rat there, rat there boxed in, nothing there)
	static void rippers() throws Exception {
		for (long seed : new long[] { 91, 92, 93 }) {
			for (int dx : new int[] { 1, 3, 6 }) {
				for (boolean moved : new boolean[] { false, true }) {
					for (float cd : new float[] { 0f, 2f }) {
						for (int w = 0; w < 2; w++) {
							world(w == 0 ? new int[0] : new int[] { cell(8, 5) });
							RipperDemon m = (RipperDemon) place(new RipperDemon(), cell(5, 5));
							m.state = m.HUNTING;
							Rat r = target(cell(5 + dx, 5));
							setField(m, "enemy", r);
							setField(m, "lastEnemyPos", moved ? r.pos + W : r.pos);
							setField(m, "leapCooldown", cd);
							fov(m);
							LOG.setLength(0);
							Random.pushGenerator(seed);
							boolean ret = m.state.act(m.fieldOfView[r.pos], false);
							int next = probe();
							emit("ripper " + seed + " dx=" + dx + " moved=" + moved + " cd=" + f(cd) + " walls=" + w
									+ " ret=" + ret + " pos=" + m.pos + " leap=" + field(m, "leapPos") + " after="
									+ f((Float) field(m, "leapCooldown")) + " time=" + time(m) + " [" + LOG + "] next="
									+ next);
						}
					}
				}
			}
			for (int at : new int[] { cell(5, 9), cell(9, 9), cell(5, 1) }) {
				for (String what : new String[] { "rat", "boxed", "empty" }) {
					for (boolean rooted : new boolean[] { false, true }) {
						world();
						RipperDemon m = (RipperDemon) place(new RipperDemon(), cell(5, 5));
						m.state = m.HUNTING;
						Rat r = target(what.equals("empty") ? cell(12, 12) : at);
						r.alignment = Char.Alignment.ALLY;
						if (what.equals("boxed")) {
							for (int n : com.watabou.utils.PathFinder.NEIGHBOURS8) {
								if (Actor.findChar(at + n) == null && Dungeon.level.passable[at + n]) target(at + n);
							}
						}
						setField(m, "enemy", r);
						setField(m, "leapPos", at);
						m.rooted = rooted;
						fov(m);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						boolean ret = m.state.act(true, false);
						int next = probe();
						emit("leap " + seed + " at=" + at + " what=" + what + " rooted=" + rooted + " ret=" + ret
								+ " pos=" + m.pos + " leap=" + field(m, "leapPos") + " after="
								+ f((Float) field(m, "leapCooldown")) + " HP=" + r.HP + " buffs=" + buffsOf(r) + " ["
								+ LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("halls-mobs-oracle-profile");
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
			Dungeon.depth = 22;
			world();

			constructors();
			rolls();
			chances();
			loots();
			dropLoot();
			restores();
			succubi();
			blinks();
			eyeAims();
			eyes();
			eyeMore();
			scorpios();
			acidics();
			spawners();
			rippers();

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
