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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalGuardian;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalSpire;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalWisp;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalCore;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalSentry;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalSpinner;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollGeomancer;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollGuard;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollSapper;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.Pickaxe;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.MiningLevel;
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

// Runs the original's mining-level mobs (CrystalWisp, CrystalGuardian, CrystalSpire, GnollGuard,
// GnollSapper, GnollGeomancer, FungalCore, FungalSentry, FungalSpinner; compiled unchanged from
// ../spd-reference by tools/oracle/levelgen) headless and prints, one record per line, what
// tests/spec/mining_mobs.spec.luau compares with the port:
//
//   bash tools/oracle/run-mining-mobs.sh > tests/fixtures/mining_mobs.txt
//
// The records are described where they are made. The test level is a MiningLevel of W x H with
// walls around and one EmptyRoom over all of it, whose drop() logs what is dropped. Every character
// has a sprite that takes the calls and shows nothing (a MobSprite with a Group for a parent, never
// visible); the hero sees nothing. tools/oracle/stubs-traps's CellEmitter (an emitter that starts
// nothing) is compiled ahead of the original, as headless the original's fails at once. The hero
// is a Warrior of level 30 with nothing on it. Dungeon.depth is 13. Floats are printed as
// Double.toString of the float.
public class MiningMobsOracle {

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

	static final String[] NAMES = { "CrystalWisp", "CrystalGuardian", "CrystalSpire", "GnollGuard", "GnollSapper",
			"GnollGeomancer", "FungalCore", "FungalSentry", "FungalSpinner" };

	static Class<?> cls(String name) {
		switch (name) {
			case "CrystalWisp": return CrystalWisp.class;
			case "CrystalGuardian": return CrystalGuardian.class;
			case "CrystalSpire": return CrystalSpire.class;
			case "GnollGuard": return GnollGuard.class;
			case "GnollSapper": return GnollSapper.class;
			case "GnollGeomancer": return GnollGeomancer.class;
			case "FungalCore": return FungalCore.class;
			case "FungalSentry": return FungalSentry.class;
			case "FungalSpinner": return FungalSpinner.class;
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
		@Override public void attack(int cell, com.watabou.utils.Callback callback) { log("attack " + cell); }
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

	public static class TestLevel extends MiningLevel {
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


	static boolean contains(int[] a, int v) {
		for (int x : a) if (x == v) return true;
		return false;
	}

	static String ints(int[] a) {
		if (a == null) return "null";
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < a.length; i++) s.append(i > 0 ? "," : "").append(a[i]);
		return s.length() == 0 ? "-" : s.toString();
	}

	// the cells of a list of lists, as a|b|c with each list comma separated
	@SuppressWarnings("unchecked")
	static String lists(Object o) {
		StringBuilder s = new StringBuilder();
		for (ArrayList<Integer> l : (ArrayList<ArrayList<Integer>>) o) {
			if (s.length() > 0) s.append('|');
			StringBuilder t = new StringBuilder();
			for (int c : l) t.append(t.length() > 0 ? "," : "").append(c);
			s.append(t.length() == 0 ? "-" : t.toString());
		}
		return s.length() == 0 ? "none" : s.toString();
	}

	// the GnollRockFall buffs on a character: their cells and when they fall (cooldown x100)
	static String rockFalls(Char ch) {
		StringBuilder s = new StringBuilder();
		for (GnollGeomancer.GnollRockFall b : ch.buffs(GnollGeomancer.GnollRockFall.class)) {
			try {
				s.append(s.length() > 0 ? ";" : "").append(ints((int[]) field(b, "rockPositions"))).append("@")
						.append(Math.round(b.cooldown() * 100));
			} catch (Exception e) {
				throw new RuntimeException(e);
			}
		}
		return s.length() == 0 ? "none" : s.toString();
	}

	// ---------------- fields, rolls, loot ----------------

	//   mob SEED Name HP= HT= def= EXP= maxLvl= lootChance= loot= props= imm= res= baseSpeed= flying=
	//       state= sprite= prio= view= next= bundle=   the constructor under the seed and storeInBundle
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
						+ " sprite=" + sprite.substring(sprite.lastIndexOf('.') + 1) + " prio=" + field(m, "actPriority")
						+ " view=" + m.viewDistance + " next=" + next + " bundle=" + b.toString());
			}
		}
	}

	//   roll SEED Name dmg=.. acc=.. dr=.. next=N   damageRoll x5, attackSkill(null), drRoll x5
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

	//   guardroll SEED dy=D dmg=.. next=N   GnollGuard.damageRoll x5 with its enemy D cells off
	static void guardRolls() throws Exception {
		for (long seed : new long[] { 21, 22 }) {
			for (int dy : new int[] { 1, 2 }) {
				world();
				GnollGuard g = (GnollGuard) place(new GnollGuard(), cell(5, 5));
				setField(g, "enemy", target(cell(5, 5 + dy)));
				Random.pushGenerator(seed);
				StringBuilder dmg = new StringBuilder();
				for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(g.damageRoll());
				int next = probe();
				emit("guardroll " + seed + " dy=" + dy + " dmg=" + dmg + " next=" + next);
			}
		}
		Actor.clear();
	}

	//   loot SEED Name item=Class qty=Q level=L next=N   createLoot() under the seed
	static void loots() throws Exception {
		for (long seed : new long[] { 11, 12, 13, 14, 15, 16 }) {
			for (String name : new String[] { "GnollGuard", "FungalSpinner" }) {
				Random.pushGenerator(seed);
				Generator.fullReset();
				Mob m = make(name);
				Item item = m.createLoot();
				int next = probe();
				emit("loot " + seed + " " + name + " item=" + item.getClass().getSimpleName() + " qty=" + item.quantity()
						+ " level=" + item.level() + " next=" + next);
			}
		}
	}

	//   restore Name bundle=JSON   storeInBundle after restoreFromBundle of a changed bundle (made under
	//   seed 5: the constructors draw a sprite colour or a cooldown)
	static void restores() throws Exception {
		for (String name : NAMES) {
			Random.pushGenerator(5);
			Mob m = make(name);
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			b.put("sapper_id", 7);
			b.put("ability_cooldown", 4);
			b.put("last_ability_was_rockfall", true);
			b.put("recovering", true);
			b.put("hits", 2);
			b.put("partner_id", 9);
			b.put("spawn_pos", 33);
			b.put("rock_to_pos", 55);
			b.put("web_cooldown", 4);
			b.put("last_enemy_pos", 77);
			if (name.equals("GnollGeomancer")) {
				b.put("rock_from_pos", new int[] { 12, -1, 14 });
				b.put("sapper_spawns", new int[] { 5, 6, -1 });
			} else {
				b.put("rock_from_pos", 44);
			}
			b.put("targeted_cells0", new int[] { 1, 2, 3 });
			b.put("targeted_cells1", new int[] { 4 });
			Mob back = make(name);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			Random.popGenerator();
			emit("restore " + name + " bundle=" + again.toString());
		}
	}

	// ---------------- behaviour ----------------

	//   fspin grass=G dmg=D HP=.. [log]   FungalSpinner.damage with G of its nine cells grass
	static void fungalSpinners() throws Exception {
		for (int g = 0; g <= 5; g++) {
			for (int dmg : new int[] { 3, 10, 17 }) {
				world();
				FungalSpinner s = (FungalSpinner) place(new FungalSpinner(), cell(5, 5));
				for (int k = 0; k < g; k++) {
					Dungeon.level.map[cell(5, 5) + com.watabou.utils.PathFinder.NEIGHBOURS9[k]] = k % 2 == 0 ? Terrain.HIGH_GRASS
							: Terrain.FURROWED_GRASS;
				}
				s.damage(dmg, new Rat());
				emit("fspin grass=" + g + " dmg=" + dmg + " HP=" + s.HP + " [" + LOG + "]");
			}
		}
		Actor.clear();
	}

	//   guard sapper=S dmg=D HP=.. has=B [log]   GnollGuard.damage, linked to a living sapper or not
	static void guards() throws Exception {
		for (int sap = 0; sap <= 1; sap++) {
			for (int dmg : new int[] { 3, 10, 21 }) {
				world();
				GnollGuard g = (GnollGuard) place(new GnollGuard(), cell(5, 5));
				if (sap == 1) {
					GnollSapper s = (GnollSapper) place(new GnollSapper(), cell(6, 6));
					s.linkPartner(g);
				}
				g.damage(dmg, new Rat());
				emit("guard sapper=" + sap + " dmg=" + dmg + " HP=" + g.HP + " has=" + g.hasSapper() + " [" + LOG + "]");
			}
		}
		Actor.clear();
	}

	//   guardcan x,y walls=W can=B   GnollGuard.canAttack from 5,5 against a rat at x,y
	static void guardReaches() throws Exception {
		int[][] walls = { {}, { cell(6, 5) }, { cell(5, 6), cell(6, 6) } };
		String[] wallNames = { "none", "6,5", "5,6+6,6" };
		for (int w = 0; w < walls.length; w++) {
			for (int y = 2; y <= 8; y++) {
				for (int x = 2; x <= 8; x++) {
					if ((x == 5 && y == 5) || contains(walls[w], cell(x, y))) continue;
					world(walls[w]);
					GnollGuard g = (GnollGuard) place(new GnollGuard(), cell(5, 5));
					Rat r = target(cell(x, y));
					Object can = call(g, "canAttack", new Class<?>[] { Char.class }, r);
					emit("guardcan " + x + "," + y + " walls=" + wallNames[w] + " can=" + can);
				}
			}
		}
		Actor.clear();
	}

	//   rockfall SEED source=Name range=R avoid=B ret=B rocks=.. [log] next=N
	//   GnollGeomancer.prepRockFallAttack on a rat at 10,10 from a source at 10,13, with a barricade at
	//   12,12 and a sapper at 9,10
	static void rockFalls() throws Exception {
		for (long seed : new long[] { 61, 62, 63, 64 }) {
			for (String src : new String[] { "GnollSapper", "GnollGeomancer" }) {
				for (int[] ra : new int[][] { { 2, 1 }, { 2, 0 }, { 6, 1 } }) {
					world();
					Dungeon.level.map[cell(12, 12)] = Terrain.BARRICADE;
					Dungeon.level.buildFlagMaps();
					Mob source = place(make(src), cell(10, 13));
					place(new GnollSapper(), cell(9, 10));
					Rat r = target(cell(10, 10));
					Random.pushGenerator(seed);
					boolean ret = GnollGeomancer.prepRockFallAttack(r, source, ra[0], ra[1] == 1);
					int next = probe();
					emit("rockfall " + seed + " source=" + src + " range=" + ra[0] + " avoid=" + (ra[1] == 1) + " ret="
							+ ret + " rocks=" + rockFalls(source) + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   rockthrow case=K busy=B aim=src,coll   GnollGeomancer.prepRockThrowAttack from a sapper at 5,5 on
	//   a rat at 12,12, with boulders where the case puts them and another sapper maybe throwing one
	static void rockThrows() throws Exception {
		int[][] boulders = { {}, { cell(8, 8) }, { cell(8, 8), cell(11, 11), cell(4, 12) },
				{ cell(11, 11), cell(13, 13), cell(12, 3) }, { cell(11, 12), cell(10, 12) } };
		for (int k = 0; k < boulders.length; k++) {
			for (int busy = 0; busy <= 1; busy++) {
				world();
				for (int c : boulders[k]) Dungeon.level.map[c] = Terrain.MINE_BOULDER;
				Dungeon.level.buildFlagMaps();
				GnollSapper s = (GnollSapper) place(new GnollSapper(), cell(5, 5));
				GnollSapper other = (GnollSapper) place(new GnollSapper(), cell(15, 3));
				if (busy == 1 && boulders[k].length > 0) other.throwingRockFromPos = boulders[k][0];
				Rat r = target(cell(12, 12));
				fov(s);
				com.shatteredpixel.shatteredpixeldungeon.mechanics.Ballistica aim = GnollGeomancer.prepRockThrowAttack(r, s);
				emit("rockthrow case=" + k + " busy=" + busy + " aim="
						+ (aim == null ? "null" : aim.sourcePos + "," + aim.collisionPos));
			}
		}
		Actor.clear();
	}

	//   spireaoe kind=K hp=H hx=X cells=a|b|c   CrystalSpire's diamondAOEAttack or lineAttack at HP H,
	//   the spire at 10,10 and the hero at X,14, a wall at 11,12 and a crystal at 10,12; 200 and 100
	//   sit exactly on the HP < 2*HT/3f and HP < HT/3f wave thresholds
	static void spireAoes() throws Exception {
		for (String kind : new String[] { "diamondAOEAttack", "lineAttack" }) {
			for (int hp : new int[] { 300, 200, 199, 150, 100, 99, 40 }) {
				for (int hx : new int[] { 10, 13 }) {
					world(cell(11, 12));
					Dungeon.level.map[cell(10, 12)] = Terrain.MINE_CRYSTAL;
					Dungeon.level.buildFlagMaps();
					Dungeon.hero.pos = cell(hx, 14);
					CrystalSpire s = (CrystalSpire) place(new CrystalSpire(), cell(10, 10));
					s.HP = hp;
					call(s, kind, new Class<?>[] {});
					emit("spireaoe kind=" + kind + " hp=" + hp + " hx=" + hx + " cells=" + lists(field(s, "targetedCells")));
				}
			}
		}
		Actor.clear();
	}

	//   gdown buffs=.. alive=B HP=.. recovering=B buffsAfter=..   a CrystalGuardian (no sprite) at HP 0
	//   asked isAlive(), with Cripple, Poison and Doom on it
	//   gproc HP=H dmg=D ret=R after=.. [log]   defenseProc while recovering
	//   gspeed enclosed=B open=B speed=..   speed() in open space and in an enclosed cell
	//   gact HP=H ret=B after=.. recovering=B cooldown=.. [log]   act() while recovering
	static void guardians() throws Exception {
		world();
		CrystalGuardian g = (CrystalGuardian) place(new CrystalGuardian(), cell(5, 5));
		g.sprite = null;
		Buff.affect(g, com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Cripple.class, 10f);
		Buff.affect(g, Poison.class).set(5);
		Buff.affect(g, com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Doom.class);
		String before = buffsOf(g);
		g.HP = 0;
		boolean alive = g.isAlive();
		emit("gdown buffs=" + before + " alive=" + alive + " HP=" + g.HP + " recovering=" + g.recovering()
				+ " buffsAfter=" + buffsOf(g));

		for (int hp : new int[] { 40, 3 }) {
			for (int dmg : new int[] { 2, 10 }) {
				world();
				g = (CrystalGuardian) place(new CrystalGuardian(), cell(5, 5));
				setField(g, "recovering", true);
				g.HP = hp;
				int ret = g.defenseProc(new Rat(), dmg);
				emit("gproc HP=" + hp + " dmg=" + dmg + " ret=" + ret + " after=" + g.HP + " [" + LOG + "]");
			}
		}

		for (int enclosed = 0; enclosed <= 1; enclosed++) {
			world(enclosed == 1 ? new int[] { cell(4, 5), cell(6, 5), cell(4, 4), cell(5, 4), cell(6, 4) } : new int[] {});
			g = (CrystalGuardian) place(new CrystalGuardian(), cell(5, 5));
			emit("gspeed enclosed=" + (enclosed == 1) + " open=" + Dungeon.level.openSpace[cell(5, 5)] + " speed="
					+ f(g.speed()));
		}

		for (int hp : new int[] { 50, 97 }) {
			world();
			g = (CrystalGuardian) place(new CrystalGuardian(), cell(5, 5));
			setField(g, "recovering", true);
			g.HP = hp;
			Object ret = call(g, "act", new Class<?>[] {});
			emit("gact HP=" + hp + " ret=" + ret + " after=" + g.HP + " recovering=" + g.recovering() + " cooldown="
					+ Math.round(g.cooldown() * 100) + " [" + LOG + "]");
		}
		Actor.clear();
	}

	//   geodmg HP=H dmg=D after=.. final=B alive=B cd=.. buffs=.. [log]   GnollGeomancer.damage (hunting,
	//   its sapper spawns used up, so it carves nothing)
	static void geomancerDamage() throws Exception {
		for (int hp : new int[] { 150, 120, 101, 60, 51, 45 }) {
			for (int dmg : new int[] { 5, 40 }) {
				world();
				GnollGeomancer g = (GnollGeomancer) place(new GnollGeomancer(), cell(10, 10));
				g.state = g.HUNTING;
				setField(g, "sapperSpawns", new int[] { -1, -1, -1 });
				setField(g, "abilityCooldown", 4);
				g.HP = hp;
				g.damage(dmg, new Rat());
				emit("geodmg HP=" + hp + " dmg=" + dmg + " after=" + g.HP + " final=" + field(g, "inFinalBracket")
						+ " alive=" + g.isAlive() + " cd=" + field(g, "abilityCooldown") + " buffs=" + buffsOf(g) + " [" + LOG
						+ "]");
			}
		}

		//   geocd cd0=C dmg=D cd=..   the int abilityCooldown -= dmg/10f from C (at or below zero, where the
		//   (int) cast truncates toward zero), at full HP so no bracket changes
		for (int cd0 : new int[] { 4, 1, 0, -1 }) {
			for (int dmg : new int[] { 5, 15, 25 }) {
				world();
				GnollGeomancer g = (GnollGeomancer) place(new GnollGeomancer(), cell(10, 10));
				g.state = g.HUNTING;
				setField(g, "sapperSpawns", new int[] { -1, -1, -1 });
				setField(g, "abilityCooldown", cd0);
				g.damage(dmg, new Rat());
				emit("geocd cd0=" + cd0 + " dmg=" + dmg + " cd=" + field(g, "abilityCooldown"));
			}
		}
		Actor.clear();
	}

	//   inv Name case=C effect=Class ret=B   isInvulnerable (case 1: the geomancer's rock armour on, the
	//   guardian recovering)
	static void invulnerables() throws Exception {
		Class<?>[] effects = { Pickaxe.class, Rat.class, Hero.class, CrystalSpire.class, Poison.class };
		for (String name : new String[] { "CrystalSpire", "GnollGeomancer", "CrystalGuardian", "GnollGuard" }) {
			for (int c = 0; c <= 1; c++) {
				world();
				Mob m = place(make(name), cell(5, 5));
				if (c == 1) {
					if (m instanceof GnollGeomancer) Buff.affect(m, GnollGeomancer.RockArmor.class).setShield(25);
					if (m instanceof CrystalGuardian) setField(m, "recovering", true);
				}
				for (Class<?> e : effects) {
					emit("inv " + name + " case=" + c + " effect=" + e.getSimpleName() + " ret=" + m.isInvulnerable(e));
				}
			}
		}
		Actor.clear();
	}

	//   wispzap SEED dy=D ret=B HP=.. cooldown=.. [log] next=N   CrystalWisp.doAttack on a rat D cells off
	//   wisppass crystals=N passable=N   modifyPassable over the level's passable map with N crystals
	static void wisps() throws Exception {
		for (long seed : new long[] { 51, 52, 53, 54 }) {
			for (int dy : new int[] { 3, 1 }) {
				world();
				CrystalWisp m = (CrystalWisp) place(new CrystalWisp(), cell(5, 5));
				Rat r = target(cell(5, 5 + dy));
				setField(m, "enemy", r);
				Random.pushGenerator(seed);
				Object ret = call(m, "doAttack", new Class<?>[] { Char.class }, r);
				int next = probe();
				emit("wispzap " + seed + " dy=" + dy + " ret=" + ret + " HP=" + r.HP + " cooldown="
						+ Math.round(m.cooldown() * 100) + " [" + LOG + "] next=" + next);
			}
		}
		for (int n : new int[] { 0, 3 }) {
			world();
			for (int k = 0; k < n; k++) Dungeon.level.map[cell(3 + k, 3)] = Terrain.MINE_CRYSTAL;
			Dungeon.level.buildFlagMaps();
			CrystalWisp m = (CrystalWisp) place(new CrystalWisp(), cell(5, 5));
			boolean[] p = m.modifyPassable(Dungeon.level.passable.clone());
			int count = 0;
			for (boolean b : p) if (b) count++;
			emit("wisppass crystals=" + n + " passable=" + count);
		}
		Actor.clear();
	}

	//   sentry x,y walls=W can=B   FungalSentry.canAttack from 5,5
	//   sentryproc dmg=D ret=R buffs=..   FungalSentry.attackProc on a rat already poisoned for 2
	static void sentries() throws Exception {
		int[][] walls = { {}, { cell(5, 7) } };
		String[] wallNames = { "none", "5,7" };
		for (int w = 0; w < walls.length; w++) {
			for (int[] p : new int[][] { { 5, 6 }, { 5, 9 }, { 8, 8 }, { 9, 6 }, { 2, 12 } }) {
				world(walls[w]);
				FungalSentry s = (FungalSentry) place(new FungalSentry(), cell(5, 5));
				Rat r = target(cell(p[0], p[1]));
				Object can = call(s, "canAttack", new Class<?>[] { Char.class }, r);
				emit("sentry " + p[0] + "," + p[1] + " walls=" + wallNames[w] + " can=" + can);
			}
		}
		for (int dmg : new int[] { 4, 9 }) {
			world();
			FungalSentry s = (FungalSentry) place(new FungalSentry(), cell(5, 5));
			Rat r = target(cell(5, 6));
			Buff.affect(r, Poison.class).set(2);
			int ret = s.attackProc(r, dmg);
			emit("sentryproc dmg=" + dmg + " ret=" + ret + " buffs=" + buffsOf(r));
		}
		Actor.clear();
	}

	//   sapperact SEED cd=C boulders=B barricade=B ret=B from=.. to=.. cdAfter=.. rockfall=B rocks=..
	//   time=.. [log] next=N   one turn of a hunting GnollSapper at 5,5 that sees a rat at 5,9
	static void sapperActs() throws Exception {
		//   sapdmg cd0=C dmg=D HP=.. cd=..   GnollSapper.damage: the int abilityCooldown -= dmg/10f from C
		for (int cd0 : new int[] { 4, 3, 0, -1 }) {
			for (int dmg : new int[] { 5, 15, 25 }) {
				world();
				GnollSapper s = (GnollSapper) place(new GnollSapper(), cell(5, 5));
				setField(s, "abilityCooldown", cd0);
				s.damage(dmg, new Rat());
				emit("sapdmg cd0=" + cd0 + " dmg=" + dmg + " HP=" + s.HP + " cd=" + field(s, "abilityCooldown"));
			}
		}

		for (long seed : new long[] { 81, 82, 83 }) {
			for (int cd : new int[] { 0, 3 }) {
				for (int boulders = 0; boulders <= 1; boulders++) {
					for (int barricade = 0; barricade <= 1; barricade++) {
						world();
						if (boulders == 1) {
							Dungeon.level.map[cell(7, 9)] = Terrain.MINE_BOULDER;
							Dungeon.level.map[cell(3, 7)] = Terrain.MINE_BOULDER;
						}
						if (barricade == 1) Dungeon.level.map[cell(6, 10)] = Terrain.BARRICADE;
						Dungeon.level.buildFlagMaps();
						GnollSapper s = (GnollSapper) place(new GnollSapper(), cell(5, 5));
						s.spawnPos = s.pos;
						s.state = s.HUNTING;
						Rat r = target(cell(5, 9));
						setField(s, "enemy", r);
						setField(s, "abilityCooldown", cd);
						fov(s);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						boolean ret = s.state.act(true, false);
						int next = probe();
						emit("sapperact " + seed + " cd=" + cd + " boulders=" + boulders + " barricade=" + barricade + " ret="
								+ ret + " from=" + s.throwingRockFromPos + " to=" + s.throwingRockToPos + " cdAfter="
								+ field(s, "abilityCooldown") + " rockfall=" + field(s, "lastAbilityWasRockfall") + " rocks="
								+ rockFalls(s) + " time=" + Math.round(s.cooldown() * 100) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   geoact SEED hp=H armor=B cd=C ret=B from=.. to=.. cdAfter=.. rocks=.. time=.. [log] next=N   one
	//   turn of a hunting GnollGeomancer at 10,10 that sees a rat at 10,14, boulders about
	static void geomancerActs() throws Exception {
		for (long seed : new long[] { 91, 92 }) {
			for (int hp : new int[] { 150, 80, 30 }) {
				for (int armor = 0; armor <= 1; armor++) {
					for (int cd : new int[] { 0, 1 }) {
						world();
						for (int c : new int[] { cell(8, 13), cell(12, 15), cell(11, 11), cell(6, 16) }) {
							Dungeon.level.map[c] = Terrain.MINE_BOULDER;
						}
						Dungeon.level.buildFlagMaps();
						GnollGeomancer g = (GnollGeomancer) place(new GnollGeomancer(), cell(10, 10));
						g.state = g.HUNTING;
						g.HP = hp;
						if (armor == 1) Buff.affect(g, GnollGeomancer.RockArmor.class).setShield(25);
						Rat r = target(cell(10, 14));
						setField(g, "enemy", r);
						setField(g, "abilityCooldown", cd);
						fov(g);
						LOG.setLength(0);
						Random.pushGenerator(seed);
						boolean ret = g.state.act(true, false);
						int next = probe();
						emit("geoact " + seed + " hp=" + hp + " armor=" + armor + " cd=" + cd + " ret=" + ret + " from="
								+ ints((int[]) field(g, "throwingRocksFromPos")) + " to=" + field(g, "throwingRockToPos")
								+ " cdAfter=" + field(g, "abilityCooldown") + " rocks=" + rockFalls(g) + " time="
								+ Math.round(g.cooldown() * 100) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   spireact SEED hits=H cd=C ret=B rat=pos:HP guardian=pos:HP:buffs crystals=.. cdAfter=.. cells=..
	//   time=.. [log] next=N   one act() of a CrystalSpire at 10,10 whose queued attack covers a rat at
	//   10,12 and a crystal guardian (no sprite) at 12,10; the hero at 10,15
	@SuppressWarnings("unchecked")
	static void spireActs() throws Exception {
		for (long seed : new long[] { 71, 72, 73 }) {
			for (int hits : new int[] { 0, 3 }) {
				for (float cd : new float[] { 0f, 2.5f }) {
					world();
					Dungeon.hero.pos = cell(10, 15);
					CrystalSpire s = (CrystalSpire) place(new CrystalSpire(), cell(10, 10));
					Rat r = target(cell(10, 12));
					CrystalGuardian g = (CrystalGuardian) place(new CrystalGuardian(), cell(12, 10));
					g.sprite = null;
					setField(s, "hits", hits);
					setField(s, "abilityCooldown", cd);
					ArrayList<ArrayList<Integer>> tc = (ArrayList<ArrayList<Integer>>) field(s, "targetedCells");
					tc.add(new ArrayList<>(java.util.Arrays.asList(cell(10, 12), cell(12, 10), cell(10, 10), cell(9, 9))));
					tc.add(new ArrayList<>(java.util.Arrays.asList(cell(9, 12))));
					LOG.setLength(0);
					Random.pushGenerator(seed);
					Object ret = call(s, "act", new Class<?>[] {});
					int next = probe();
					StringBuilder crystals = new StringBuilder();
					for (int i = 0; i < Dungeon.level.length(); i++) {
						if (Dungeon.level.map[i] == Terrain.MINE_CRYSTAL) crystals.append(crystals.length() > 0 ? "," : "").append(i);
					}
					emit("spireact " + seed + " hits=" + hits + " cd=" + f(cd) + " ret=" + ret + " rat=" + r.pos + ":" + r.HP
							+ " guardian=" + g.pos + ":" + g.HP + ":" + buffsOf(g) + " crystals=" + crystals + " cdAfter="
							+ f((Float) field(s, "abilityCooldown")) + " cells=" + lists(tc) + " time="
							+ Math.round(s.cooldown() * 100) + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("mining-mobs-oracle-profile");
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
			Dungeon.depth = 13;
			world();

			constructors();
			rolls();
			guardRolls();
			loots();
			restores();
			fungalSpinners();
			guards();
			guardReaches();
			rockFalls();
			rockThrows();
			spireAoes();
			guardians();
			geomancerDamage();
			invulnerables();
			wisps();
			sentries();
			sapperActs();
			geomancerActs();
			spireActs();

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
