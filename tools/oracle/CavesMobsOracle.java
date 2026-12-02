import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.CorrosiveGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Web;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Corruption;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.ArmoredBrute;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Brute;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM200;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM201;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Shaman;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Spinner;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.CavesLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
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

// Runs the original's caves mobs (Bat, Brute, ArmoredBrute, the three Shamans, Spinner, DM200,
// DM201; compiled unchanged from ../spd-reference by tools/oracle/levelgen) headless and prints, one
// record per line, what tests/spec/caves_mobs.spec.luau compares with the port:
//
//   bash tools/oracle/run-caves-mobs.sh > tests/fixtures/caves_mobs.txt
//
//   mob SEED Name k=v ... bundle=JSON next=N    the constructor under the seed, fields, storeInBundle
//   roll SEED Name dmg=.. acc=.. dr=.. next=N   damageRoll x5, attackSkill(null), drRoll x5 ("+rage":
//                                               with the brute's rage buff on)
//   chance Name count=C lootChance=F            lootChance() with the mob's LimitedDrops counter at C
//   loot SEED Name item=Class qty=Q level=L drops=a,b,c next=N   createLoot() under the seed
//   drop SEED Name lvl=L [log] next=N           rollToDropLoot() for a hero of level L
//   random SEED Class next=N                    Shaman.random()
//   restore Name bundle=JSON                    storeInBundle after restoreFromBundle of a changed bundle
//   (and the behaviour records described where they are made, further down)
//
// The test level is a CavesLevel of W x H with walls around and one EmptyRoom over all of it, whose
// drop() logs what is dropped and gives a heap whose sprite logs drop(). Every character has a
// sprite that takes the calls and shows nothing (a MobSprite with a Group for a parent, never
// visible), so the mobs use their abilities at once, as they do when nobody sees them; the hero sees
// nothing. tools/oracle/stubs-traps's CellEmitter (an emitter that starts nothing) is compiled ahead
// of the original, as headless the original's fails at once. The hero is a Warrior of level 30 with
// nothing on it, unless a record says otherwise. Dungeon.depth is 12. Floats are printed as
// Double.toString of the float.
public class CavesMobsOracle {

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

	static final String[] NAMES = { "Bat", "Brute", "ArmoredBrute", "RedShaman", "BlueShaman", "PurpleShaman",
			"Spinner", "DM200", "DM201" };

	static Class<?> cls(String name) {
		switch (name) {
			case "Bat": return Bat.class;
			case "Brute": return Brute.class;
			case "ArmoredBrute": return ArmoredBrute.class;
			case "RedShaman": return Shaman.RedShaman.class;
			case "BlueShaman": return Shaman.BlueShaman.class;
			case "PurpleShaman": return Shaman.PurpleShaman.class;
			case "Spinner": return Spinner.class;
			case "DM200": return DM200.class;
			case "DM201": return DM201.class;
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
		Dungeon.LimitedDrops.BAT_HP.count = count;
		Dungeon.LimitedDrops.SHAMAN_WAND.count = count;
		Dungeon.LimitedDrops.DM200_EQUIP.count = count;
	}

	static String drops() {
		return Dungeon.LimitedDrops.BAT_HP.count + "," + Dungeon.LimitedDrops.SHAMAN_WAND.count + ","
				+ Dungeon.LimitedDrops.DM200_EQUIP.count;
	}

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
	}

	// every cell of a blob with something in it, as cell:amount
	static String blobCells(Class<? extends Blob> type) {
		Blob b = Dungeon.level.blobs.get(type);
		StringBuilder s = new StringBuilder();
		if (b != null) {
			for (int i = 0; i < Dungeon.level.length(); i++) {
				if (b.cur[i] > 0) s.append(s.length() > 0 ? "," : "").append(i).append(':').append(b.cur[i]);
			}
		}
		return s.length() == 0 ? "-" : s.toString();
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

	public static class TestLevel extends CavesLevel {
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
		m.sprite = new RecSprite();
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
				emit("mob " + seed + " " + name + " HP=" + m.HP + " HT=" + m.HT + " def=" + m.defenseSkill + " EXP="
						+ m.EXP + " maxLvl=" + m.maxLvl + " lootChance=" + f((Float) field(m, "lootChance")) + " loot="
						+ lootOf(field(m, "loot")) + " props=" + String.join(",", props) + " imm="
						+ String.join(",", imm) + " res=" + String.join(",", res) + " baseSpeed="
						+ f((Float) field(m, "baseSpeed")) + " flying=" + m.flying + " state=" + stateTag(m)
						+ " sprite=" + ((Class<?>) field(m, "spriteClass")).getName().substring(((Class<?>) field(m, "spriteClass")).getName().lastIndexOf('.') + 1)
						+ " next=" + next + " bundle=" + b.toString());
			}
		}
	}

	static void rolls() throws Exception {
		world();
		for (long seed : new long[] { 7, 8, 9 }) {
			for (String name : NAMES) {
				for (int rage = 0; rage <= (name.endsWith("Brute") ? 1 : 0); rage++) {
					Mob m = make(name);
					if (rage == 1) {
						if (name.equals("Brute")) Buff.affect(m, Brute.BruteRage.class);
						else Buff.affect(m, ArmoredBrute.ArmoredRage.class);
					}
					Random.pushGenerator(seed);
					StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
					for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
					int acc = m.attackSkill(null);
					for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
					int next = probe();
					emit("roll " + seed + " " + name + (rage == 1 ? "+rage" : "") + " dmg=" + dmg + " acc=" + acc
							+ " dr=" + dr + " next=" + next);
				}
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
		for (long seed : new long[] { 11, 12, 13, 14, 15, 16 }) {
			for (String name : NAMES) {
				setDrops(0);
				Random.pushGenerator(seed);
				Generator.fullReset();
				Mob m = make(name);
				Item item = m.createLoot();
				int next = probe();
				emit("loot " + seed + " " + name + " item=" + item.getClass().getSimpleName() + " qty=" + item.quantity()
						+ " level=" + item.level() + " drops=" + drops() + " next=" + next);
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
					// walls by the mob, so the metal shard meets solid cells
					world(cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5));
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

	static void randoms() {
		for (long seed = 1; seed <= 12; seed++) {
			Random.pushGenerator(seed);
			Class<?> c = Shaman.random();
			int next = probe();
			emit("random " + seed + " " + c.getSimpleName() + " next=" + next);
		}
	}

	static void restores() throws Exception {
		for (String name : NAMES) {
			Mob m = make(name);
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			b.put("has_raged", true);
			b.put("web_cooldown", 4);
			b.put("last_enemy_pos", 77);
			b.put("vent_cooldown", 12);
			Mob back = make(name);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			emit("restore " + name + " bundle=" + again.toString());
		}
	}

	// ---------------- behaviour ----------------

	//   bat HP=H dmg=D ret=R HP=.. [log]    Bat.attackProc on a rat, the bat at HP H
	static void bats() throws Exception {
		for (int hp : new int[] { 30, 25, 10 }) {
			for (int dmg : new int[] { 3, 5, 8, 20 }) {
				world();
				Bat b = (Bat) place(new Bat(), cell(5, 5));
				b.HP = hp;
				Rat r = target(cell(5, 6));
				int ret = b.attackProc(r, dmg);
				emit("bat HP=" + hp + " dmg=" + dmg + " ret=" + ret + " after=" + b.HP + " [" + LOG + "]");
			}
		}
		Actor.clear();
	}

	//   rage Name hp=H alive=B shields=s0,s1,... end=B [log]   a brute at HP H asked isAlive(), then its
	//   rage acting until it is gone
	static void rages() throws Exception {
		for (String name : new String[] { "Brute", "ArmoredBrute" }) {
			for (int hp : new int[] { 0, 5 }) {
				world();
				Brute m = (Brute) place(make(name), cell(5, 5));
				m.HP = 0;
				boolean alive = m.isAlive();
				m.HP = hp;
				StringBuilder shields = new StringBuilder();
				// buffs(Class) takes subclasses, as Brute.isAlive's search does; buff(Class) is the exact class
				Brute.BruteRage rage = null;
				for (Brute.BruteRage r : m.buffs(Brute.BruteRage.class)) rage = r;
				shields.append(rage == null ? -1 : rage.shielding());
				for (int i = 0; i < 40 && rage != null; i++) {
					rage.act();
					shields.append(',').append(rage.shielding());
					if (rage.shielding() <= 0) break;
				}
				emit("rage " + name + " hp=" + hp + " alive=" + alive + " shields=" + shields + " end=" + m.isAlive()
						+ " time=" + Math.round(m.cooldown() * 100) + " [" + LOG + "]");
			}
		}
		Actor.clear();
	}

	//   zap SEED Name dy=D ret=B HP=.. buffs=.. cooldown=.. [log] next=N   doAttack on a rat D cells off
	static void zaps() throws Exception {
		for (long seed : new long[] { 51, 52, 53, 54, 55, 56 }) {
			for (String name : new String[] { "RedShaman", "BlueShaman", "PurpleShaman" }) {
				for (int dy : new int[] { 3, 1 }) {
					world();
					Mob m = place(make(name), cell(5, 5));
					Rat r = target(cell(5, 5 + dy));
					setField(m, "enemy", r);
					Random.pushGenerator(seed);
					Object ret = call(m, "doAttack", new Class<?>[] { Char.class }, r);
					int next = probe();
					emit("zap " + seed + " " + name + " dy=" + dy + " ret=" + ret + " HP=" + r.HP + " buffs=" + buffsOf(r)
							+ " cooldown=" + Math.round(m.cooldown() * 100) + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   reach x,y walls=W canAttack=B   Shaman.canAttack from 5,5 against a rat at x,y
	static void reaches() throws Exception {
		int[][] walls = { {}, { cell(6, 5) }, { cell(5, 7), cell(6, 6), cell(4, 6) } };
		String[] wallNames = { "none", "6,5", "5,7+6,6+4,6" };
		for (int w = 0; w < walls.length; w++) {
			for (int y = 2; y <= 9; y++) {
				for (int x = 2; x <= 9; x++) {
					if ((x == 5 && y == 5) || contains(walls[w], cell(x, y))) continue;
					world(walls[w]);
					Mob m = place(new Shaman.RedShaman(), cell(5, 5));
					Rat r = target(cell(x, y));
					emit("reach " + x + "," + y + " walls=" + wallNames[w] + " canAttack="
							+ call(m, "canAttack", new Class<?>[] { Char.class }, r));
				}
			}
		}
		Actor.clear();
	}

	static boolean contains(int[] a, int v) {
		for (int x : a) if (x == v) return true;
		return false;
	}

	//   spin SEED ret=R buffs=.. state=S web=W next=N   Spinner.attackProc on a rat
	static void spins() throws Exception {
		for (long seed = 61; seed <= 68; seed++) {
			world();
			Spinner s = (Spinner) place(new Spinner(), cell(5, 5));
			s.state = s.HUNTING;
			setField(s, "webCoolDown", 5);
			Rat r = target(cell(5, 6));
			Random.pushGenerator(seed);
			int ret = s.attackProc(r, 10);
			int next = probe();
			emit("spin " + seed + " ret=" + ret + " buffs=" + buffsOf(r) + " state=" + stateTag(s) + " web="
					+ field(s, "webCoolDown") + " next=" + next);
		}
		Actor.clear();
	}

	static final int[][] ENEMIES = { { 10, 13 }, { 12, 12 }, { 10, 11 }, { 14, 10 }, { 10, 18 }, { 7, 15 } };
	static final int[][] MOVES = { { 0, 0 }, { 1, 0 }, { 0, -1 }, { -1, 1 }, { 2, 2 } };

	//   webpos ex,ey dx,dy state=S walls=W pos=P   Spinner.webPos() from 10,10, the enemy at ex,ey having
	//   been at ex+dx,ey+dy
	static void webPositions() throws Exception {
		int[][] walls = { {}, { cell(10, 12), cell(11, 11) } };
		String[] wallNames = { "none", "10,12+11,11" };
		for (int w = 0; w < walls.length; w++) {
			for (int[] e : ENEMIES) {
				if (contains(walls[w], cell(e[0], e[1]))) continue;
				for (int[] d : MOVES) {
					for (String st : new String[] { "HUNTING", "FLEEING" }) {
						world(walls[w]);
						Spinner s = (Spinner) place(new Spinner(), cell(10, 10));
						s.state = st.equals("HUNTING") ? s.HUNTING : s.FLEEING;
						Rat r = target(cell(e[0], e[1]));
						setField(s, "enemy", r);
						setField(s, "lastEnemyPos", cell(e[0] + d[0], e[1] + d[1]));
						emit("webpos " + e[0] + "," + e[1] + " " + d[0] + "," + d[1] + " state=" + st + " walls="
								+ wallNames[w] + " pos=" + s.webPos());
					}
				}
			}
		}
		Actor.clear();
	}

	//   web ex,ey dx,dy webs=cell:amount,... cooldown=C   Spinner.shootWeb() as webPos's FLEEING cases
	static void webs() throws Exception {
		for (int[] e : ENEMIES) {
			for (int[] d : MOVES) {
				world(cell(9, 13));
				Spinner s = (Spinner) place(new Spinner(), cell(10, 10));
				s.state = s.FLEEING;
				Rat r = target(cell(e[0], e[1]));
				setField(s, "enemy", r);
				setField(s, "lastEnemyPos", cell(e[0] + d[0], e[1] + d[1]));
				s.shootWeb();
				emit("web " + e[0] + "," + e[1] + " " + d[0] + "," + d[1] + " webs=" + blobCells(Web.class) + " cooldown="
						+ field(s, "webCoolDown"));
			}
		}
		Actor.clear();
	}

	//   spinact SEED state=S dx,dy poison=B cd=C ret=R state=.. pos=P webs=.. HP=.. [log] next=N
	//   one turn of a Spinner's HUNTING or FLEEING state (act(true, false)) against a rat at 10,13 that
	//   was at 10+dx,13+dy, its web cooldown at C
	static void spinActs() throws Exception {
		for (long seed : new long[] { 81, 82 }) {
			for (String st : new String[] { "HUNTING", "FLEEING" }) {
				for (int[] d : new int[][] { { 0, 0 }, { 1, 0 }, { 0, 2 } }) {
					for (int poison = 0; poison <= (st.equals("FLEEING") ? 1 : 0); poison++) {
						for (int cd : new int[] { 0, 3 }) {
							world();
							Spinner s = (Spinner) place(new Spinner(), cell(10, 10));
							s.state = st.equals("HUNTING") ? s.HUNTING : s.FLEEING;
							Rat r = target(cell(10, 13));
							if (poison == 1) Buff.affect(r, com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison.class).set(5);
							setField(s, "enemy", r);
							setField(s, "lastEnemyPos", cell(10 + d[0], 13 + d[1]));
							setField(s, "webCoolDown", cd);
							fov(s);
							LOG.setLength(0);
							Random.pushGenerator(seed);
							boolean ret = s.state.act(true, false);
							int next = probe();
							emit("spinact " + seed + " state=" + st + " " + d[0] + "," + d[1] + " poison=" + poison + " cd=" + cd
									+ " ret=" + ret + " now=" + stateTag(s) + " pos=" + s.pos + " webs=" + blobCells(Web.class)
									+ " web=" + field(s, "webCoolDown") + " HP=" + r.HP + " [" + LOG + "] next=" + next);
						}
					}
				}
			}
		}
		Actor.clear();
	}

	//   vent tx,ty cd=C walls=W can=B   DM200.canVent(cell) from 5,5 with its vent cooldown at C
	static void vents() throws Exception {
		int[][] walls = { {}, { cell(5, 7), cell(4, 7), cell(6, 7), cell(3, 7), cell(7, 7) },
				{ cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5), cell(6, 5), cell(4, 6), cell(5, 6), cell(6, 6) } };
		String[] wallNames = { "none", "row7", "boxed" };
		for (int w = 0; w < walls.length; w++) {
			for (int[] t : new int[][] { { 5, 9 }, { 9, 5 }, { 8, 12 }, { 5, 8 }, { 12, 12 } }) {
				for (int cd : new int[] { 0, -2, 3 }) {
					world(walls[w]);
					DM200 d = (DM200) place(new DM200(), cell(5, 5));
					setField(d, "ventCooldown", cd);
					emit("vent " + t[0] + "," + t[1] + " cd=" + cd + " walls=" + wallNames[w] + " can="
							+ call(d, "canVent", new Class<?>[] { int.class }, cell(t[0], t[1])));
				}
			}
		}
		Actor.clear();
	}

	//   dm200 SEED dx=D walls=W cd=C ret=B pos=P vent=V gas=cell:amount,... [log] next=N
	//   one turn of a hunting DM200 (act(true, false)) against a rat D cells to its right
	static void dm200s() throws Exception {
		// "chasm": column 7 is a chasm from top to bottom, which gas crosses and the DM200 cannot
		int[] col7 = new int[H - 2];
		for (int y = 1; y < H - 1; y++) col7[y - 1] = cell(7, y);
		int[][] walls = { {}, { cell(7, 3), cell(7, 4), cell(7, 5), cell(7, 6), cell(7, 7) }, col7 };
		String[] wallNames = { "none", "col7", "chasm" };
		for (long seed : new long[] { 71, 72, 73, 74 }) {
			for (int dx : new int[] { 1, 3, 6 }) {
				for (int w = 0; w < walls.length; w++) {
					for (int cd : new int[] { 0, 5 }) {
						TestLevel l = world(walls[w]);
						if (wallNames[w].equals("chasm")) {
							for (int c : walls[w]) l.map[c] = Terrain.CHASM;
							l.buildFlagMaps();
							l.cleanWalls();
						}
						DM200 d = (DM200) place(new DM200(), cell(5, 5));
						d.state = d.HUNTING;
						Rat r = target(cell(5 + dx, 5));
						setField(d, "enemy", r);
						setField(d, "ventCooldown", cd);
						fov(d);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						boolean ret = d.state.act(d.fieldOfView[r.pos], false);
						int next = probe();
						emit("dm200 " + seed + " dx=" + dx + " walls=" + wallNames[w] + " cd=" + cd + " ret=" + ret + " pos="
								+ d.pos + " vent=" + field(d, "ventCooldown") + " gas=" + blobCells(ToxicGas.class) + " HP="
								+ r.HP + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   dm201dmg src=S enemy=E threatened=B HP=H   DM201.damage(10, src)
	static void dm201Damages() throws Exception {
		for (String src : new String[] { "adjacent", "far", "corruption", "other" }) {
			for (String enemy : new String[] { "none", "adjacent", "far" }) {
				world();
				DM201 d = (DM201) place(new DM201(), cell(5, 5));
				Rat near = target(cell(5, 6)), far = target(cell(9, 9));
				if (!enemy.equals("none")) setField(d, "enemy", enemy.equals("adjacent") ? near : far);
				Object s = src.equals("adjacent") ? near : src.equals("far") ? far
						: src.equals("corruption") ? new Corruption() : new Object();
				d.damage(10, s);
				emit("dm201dmg src=" + src + " enemy=" + enemy + " threatened=" + field(d, "threatened") + " HP=" + d.HP);
			}
		}
		Actor.clear();
	}

	//   dm201 SEED threatened=B ret=B gas=cell:amount,... strength=S [log] next=N   one turn of a hunting
	//   DM201 (act(true, false)) against a rat three cells off, beside a wall
	static void dm201s() throws Exception {
		for (long seed : new long[] { 91, 92 }) {
			for (int threatened = 0; threatened <= 1; threatened++) {
				world(cell(9, 5), cell(9, 6));
				DM201 d = (DM201) place(new DM201(), cell(5, 5));
				d.state = d.HUNTING;
				Rat r = target(cell(8, 5));
				setField(d, "enemy", r);
				setField(d, "threatened", threatened == 1);
				fov(d);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				boolean ret = d.state.act(true, false);
				int next = probe();
				Blob g = Dungeon.level.blobs.get(CorrosiveGas.class);
				emit("dm201 " + seed + " threatened=" + threatened + " ret=" + ret + " now=" + field(d, "threatened")
						+ " pos=" + d.pos + " gas=" + blobCells(CorrosiveGas.class) + " strength="
						+ (g == null ? "-" : field(g, "strength")) + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("caves-mobs-oracle-profile");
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
			Dungeon.depth = 12;
			world();

			constructors();
			rolls();
			chances();
			loots();
			dropLoot();
			randoms();
			restores();
			bats();
			rages();
			zaps();
			reaches();
			spins();
			webPositions();
			webs();
			spinActs();
			vents();
			dm200s();
			dm201Damages();
			dm201s();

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
