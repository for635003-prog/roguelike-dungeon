import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bandit;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollExile;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.HermitCrab;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Thief;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;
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

// Runs the original's floor 1-5 mobs that the levelgen package ported (Thief, Bandit, GnollExile,
// HermitCrab; compiled unchanged from ../spd-reference by tools/oracle/levelgen) headless and prints,
// one record per line, what tests/spec/floor_mobs.spec.luau compares with the port:
//
//   bash tools/oracle/run-floor-mobs.sh > tests/fixtures/floor_mobs.txt
//
//   mob SEED Name k=v ... bundle=JSON next=N    the constructor under the seed (the Thief draws its
//                                               loot category there), its fields and storeInBundle
//   roll SEED Name dmg=.. acc=.. dr=.. next=N   damageRoll x5, attackSkill(null), drRoll x5
//   chance Name count=C lootChance=F            lootChance() with LimitedDrops.THEIF_MISC at C
//   speed Name item=I speed=F attackDelay=F     speed() and attackDelay() without (0) or with (1) an item
//   loot SEED Name item=Class qty=Q level=L theif=C next=N   createLoot() under the seed
//   drop SEED Name lvl=L item=I [log] next=N    rollToDropLoot() for a hero of level L under the seed
//                                               (a Thief holding a Gold when I is 1)
//   reach Name x,y walls=.. canAttack=B         canAttack() of an exile at 5,5 against a rat at x,y
//   restore Name bundle=JSON                    storeInBundle after restoreFromBundle of a changed bundle
//
// The test level is MobsOracle's: a SewerLevel of W x H with walls around and one EmptyRoom over all
// of it, whose drop() logs what is dropped and gives a heap whose sprite logs drop(). The hero is a
// Warrior with nothing on it. Floats are printed as Double.toString of the float.
public class FloorMobsOracle {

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

	static final Class<?>[] MOBS = { Thief.class, Bandit.class, GnollExile.class, HermitCrab.class };

	static Mob make(Class<?> c) throws Exception {
		return (Mob) c.getDeclaredConstructor().newInstance();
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

	// ---------------- the test level and the hero ----------------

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

	// an ItemSprite's constructor loads the items texture, which nothing here needs
	static ItemSprite itemSprite() {
		try {
			Field u = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			u.setAccessible(true);
			return (ItemSprite) ((sun.misc.Unsafe) u.get(null)).allocateInstance(RecItemSprite.class);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	public static class TestLevel extends SewerLevel {
		void setRooms(Room r) {
			rooms = new ArrayList<>();
			rooms.add(r);
		}

		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + item.getClass().getSimpleName() + "x" + item.quantity() + " " + cell);
			Heap h = new Heap();
			h.sprite = itemSprite();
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
		hero.pos = pos;
		Dungeon.hero = hero;
		return hero;
	}

	// ---------------- records ----------------

	@SuppressWarnings("unchecked")
	static void constructors() throws Exception {
		for (long seed : new long[] { 1, 2, 3, 4 }) {
			for (Class<?> c : MOBS) {
				Random.pushGenerator(seed);
				Mob m = make(c);
				int next = Random.Int(1000);
				Random.popGenerator();
				TreeSet<String> props = new TreeSet<>();
				for (Object p : (HashSet<Object>) field(m, "properties")) props.add(p.toString());
				Bundle b = new Bundle();
				m.storeInBundle(b);
				emit("mob " + seed + " " + c.getSimpleName() + " HP=" + m.HP + " HT=" + m.HT + " def="
						+ m.defenseSkill + " EXP=" + m.EXP + " maxLvl=" + m.maxLvl + " lootChance="
						+ f((Float) field(m, "lootChance")) + " loot=" + lootOf(field(m, "loot")) + " props="
						+ String.join(",", props) + " baseSpeed=" + f((Float) field(m, "baseSpeed")) + " state="
						+ stateTag(m) + " next=" + next + " bundle=" + b.toString());
			}
		}
	}

	static void rolls() throws Exception {
		for (long seed : new long[] { 7, 8, 9 }) {
			for (Class<?> c : MOBS) {
				Mob m = make(c);
				Random.pushGenerator(seed);
				StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
				for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
				int acc = m.attackSkill(null);
				for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("roll " + seed + " " + c.getSimpleName() + " dmg=" + dmg + " acc=" + acc + " dr=" + dr
						+ " next=" + next);
			}
		}
	}

	static void chances() throws Exception {
		for (Class<?> c : MOBS) {
			for (int count = 0; count <= 3; count++) {
				Dungeon.LimitedDrops.THEIF_MISC.count = count;
				emit("chance " + c.getSimpleName() + " count=" + count + " lootChance=" + f(make(c).lootChance()));
			}
		}
		Dungeon.LimitedDrops.THEIF_MISC.count = 0;
	}

	static void speeds() throws Exception {
		for (Class<?> c : MOBS) {
			Mob m = make(c);
			emit("speed " + c.getSimpleName() + " item=0 speed=" + f(m.speed()) + " attackDelay=" + f(m.attackDelay()));
			if (m instanceof Thief) {
				((Thief) m).item = new Gold();
				emit("speed " + c.getSimpleName() + " item=1 speed=" + f(m.speed()) + " attackDelay="
						+ f(m.attackDelay()));
			}
		}
	}

	static void loots() throws Exception {
		for (long seed : new long[] { 11, 12, 13, 14, 15, 16 }) {
			for (Class<?> c : new Class<?>[] { Thief.class, Bandit.class }) {
				Dungeon.LimitedDrops.THEIF_MISC.count = 0;
				Random.pushGenerator(seed);
				Generator.fullReset();
				Mob m = make(c);
				Item item = m.createLoot();
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("loot " + seed + " " + c.getSimpleName() + " item=" + item.getClass().getSimpleName() + " qty="
						+ item.quantity() + " level=" + item.level() + " theif="
						+ Dungeon.LimitedDrops.THEIF_MISC.count + " next=" + next);
			}
		}
		Dungeon.LimitedDrops.THEIF_MISC.count = 0;
	}

	static void drops() throws Exception {
		for (long seed : new long[] { 31, 32, 33, 34, 35, 36, 37, 38 }) {
			for (Class<?> c : MOBS) {
				int maxLvl = make(c).maxLvl;
				for (int lvl : new int[] { maxLvl + 2, maxLvl + 3 }) {
					for (int item = 0; item <= (Thief.class.isAssignableFrom(c) ? 1 : 0); item++) {
						Dungeon.LimitedDrops.THEIF_MISC.count = 0;
						// walls by the mob, so the exile's items meet solid cells
						makeLevel(cell(4, 4), cell(5, 4), cell(6, 4));
						Hero hero = newHero(cell(10, 10));
						hero.lvl = lvl;
						LOG.setLength(0);
						Random.pushGenerator(seed);
						Generator.fullReset();
						Mob m = make(c);
						m.pos = cell(5, 5);
						if (item == 1) ((Thief) m).item = new Gold().quantity(7);
						m.rollToDropLoot();
						int next = Random.Int(1000);
						Random.popGenerator();
						emit("drop " + seed + " " + c.getSimpleName() + " lvl=" + lvl + " item=" + item + " [" + LOG
								+ "] next=" + next);
					}
				}
			}
		}
		Dungeon.LimitedDrops.THEIF_MISC.count = 0;
	}

	static final Method CAN_ATTACK;
	static {
		try {
			CAN_ATTACK = GnollExile.class.getDeclaredMethod("canAttack",
					com.shatteredpixel.shatteredpixeldungeon.actors.Char.class);
			CAN_ATTACK.setAccessible(true);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static void reaches() throws Exception {
		int[][] walls = { {}, { cell(6, 5) }, { cell(6, 4), cell(6, 5), cell(6, 6) } };
		String[] wallNames = { "none", "6,5", "6,4-6" };
		for (int w = 0; w < walls.length; w++) {
			for (int y = 2; y <= 8; y++) {
				for (int x = 2; x <= 8; x++) {
					if ((x == 5 && y == 5) || contains(walls[w], cell(x, y))) continue;
					makeLevel(walls[w]);
					GnollExile g = new GnollExile();
					g.pos = cell(5, 5);
					Rat r = new Rat();
					r.pos = cell(x, y);
					emit("reach GnollExile " + x + "," + y + " walls=" + wallNames[w] + " canAttack="
							+ CAN_ATTACK.invoke(g, r));
				}
			}
		}
	}

	static boolean contains(int[] a, int v) {
		for (int x : a) if (x == v) return true;
		return false;
	}

	static void restores() throws Exception {
		for (Class<?> c : MOBS) {
			Mob m = make(c);
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			if (m instanceof Thief) b.put("item", new Gold().quantity(5));
			if (m instanceof GnollExile) b.put(GnollExile.SEEN_NOTIF_CD, 17);
			Mob back = make(c);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			emit("restore " + c.getSimpleName() + " bundle=" + again.toString());
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("floor-mobs-oracle-profile");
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

			Dungeon.challenges = 0;
			Dungeon.depth = 4;
			newHero(0);

			constructors();
			rolls();
			chances();
			speeds();
			loots();
			drops();
			reaches();
			restores();

			OutputStream o = System.out;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}
}
