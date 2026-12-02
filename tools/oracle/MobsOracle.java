import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.RatKing;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Sheep;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.SparseArray;
import java.lang.reflect.Method;
import java.util.HashMap;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.TreeSet;

// Runs the original's Mob, MobSpawner and the sewer mobs (compiled unchanged from ../spd-reference
// by tools/oracle/levelgen) headless and prints, one record per line, what tests/spec/mobs.spec.luau
// compares with the port:
//
//   bash tools/oracle/run-mobs.sh > tests/fixtures/mobs.txt
//
//   rot SEED DEPTH Name,Name,...              MobSpawner.getMobRotation(depth) under the seed
//   mob Name k=v ... bundle=JSON              constructor fields and storeInBundle at depth 3
//   roll SEED Name dmg=.. acc=.. dr=.. next=N damageRoll x5, attackSkill(null), drRoll x5, next Int
//   chance Name k=v ... lootChance=D          lootChance() with the LimitedDrops counters given
//   loot SEED Name item=Class qty=Q next=N    createLoot() under the seed
//   stat ...                                  level- and depth-scaled numbers (Goo, mimics, ...)
//   drop SEED Name lvl=L [log] next=N         rollToDropLoot() for a hero of level L under the seed
//   prize SEED Type depth=D level=.. HP=.. pos=.. items=Class:qty:lvl,... next=N
//                                             Mimic.spawnAt(pos, Type, true) under the seed
//   statue SEED useDecks Type weapon=Class next=N   Statue.random(useDecks) under the seed
//   ghost SEED depth=D spawned=.. [pos=.. type=.. armor=.. weapon=..] next=N   Ghost.Quest.spawn
//   spawner SEED depth=D mobs=Class@pos:STATE,... cooldown=C champion=K limit=L,LARGE next=N
//                                             MobSpawner.act, then mobLimit() under the seed
//   ai NAME SEED turn:STATE,pos,target,enemySeen,cooldown*100,[sprite log] ... next=N
//                                             a Rat's (a CrystalMimic's) act() turn by turn
//
// The test level (tests/spec/mobs.spec.luau builds the same one) is a SewerLevel of W x H with
// walls around and one EmptyRoom over all of it; its drop() logs what is dropped and gives a heap
// whose sprite logs drop() (with no scene the original's own heap would have no sprite). The mob's
// sprite logs the AI's sprite calls. The hero never acts; an AI case stops before the mob stands
// next to him, since attacking him needs the hero package, which is not ported.
//
// Floats are printed as Double.toString of the float. The hero is a Warrior with nothing on it, as
// the port's tests give; sprites are never made (no scene), so nothing that needs one is run.
public class MobsOracle {

	static final StringBuilder OUT = new StringBuilder();

	static void emit(String s) {
		OUT.append(s).append('\n');
	}

	static Object field(Object o, String name) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field f = c.getDeclaredField(name);
				f.setAccessible(true);
				return f.get(o);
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
				Field f = c.getDeclaredField(name);
				f.setAccessible(true);
				f.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(name);
	}

	static String f(float x) {
		return Double.toString((double) x);
	}

	static final Class<?>[] MOBS = {
		Rat.class, Albino.class, Snake.class, Gnoll.class, Crab.class, Slime.class, CausticSlime.class,
		Swarm.class, Goo.class, Piranha.class, PhantomPiranha.class, Mimic.class, GoldenMimic.class,
		CrystalMimic.class, EbonyMimic.class, Statue.class, ArmoredStatue.class, Bee.class, Wraith.class,
		FetidRat.class, GnollTrickster.class, GreatCrab.class, RatKing.class, Ghost.class, Sheep.class,
	};

	static Mob make(Class<?> c) throws Exception {
		return (Mob) c.getDeclaredConstructor().newInstance();
	}

	static String lootOf(Object loot) {
		if (loot == null) return "null";
		if (loot instanceof Generator.Category) return "cat:" + ((Generator.Category) loot).name();
		if (loot instanceof Class) return "cls:" + ((Class<?>) loot).getSimpleName();
		return "item:" + loot.getClass().getSimpleName() + "x" + ((Item) loot).quantity();
	}

	static void rotations() {
		long[] seeds = {1, 2, 3, 42, 1234, 99991};
		for (long seed : seeds) {
			for (int depth = 1; depth <= 26; depth++) {
				Random.pushGenerator(seed);
				ArrayList<Class<? extends Mob>> rot = MobSpawner.getMobRotation(depth);
				StringBuilder s = new StringBuilder();
				for (Class<? extends Mob> c : rot) {
					if (s.length() > 0) s.append(',');
					s.append(c.getSimpleName());
				}
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("rot " + seed + " " + depth + " " + s + " next=" + next);
			}
		}
	}

	// level-dependent mobs get their level the way the game gives it, so their numbers are not 0
	static void prepare(Mob m) {
		if (m instanceof Mimic) ((Mimic) m).setLevel(3);
		if (m instanceof Bee) ((Bee) m).spawn(3);
		if (m instanceof Wraith) ((Wraith) m).adjustStats(3);
	}

	@SuppressWarnings("unchecked")
	static void constructors() throws Exception {
		for (Class<?> c : MOBS) {
			Mob m = make(c);
			prepare(m);
			TreeSet<String> props = new TreeSet<>();
			for (Object p : (HashSet<Object>) field(m, "properties")) props.add(p.toString());
			Bundle b = new Bundle();
			m.storeInBundle(b);
			emit("mob " + c.getSimpleName() + " HP=" + m.HP + " HT=" + m.HT + " def=" + m.defenseSkill
					+ " EXP=" + m.EXP + " maxLvl=" + m.maxLvl + " lootChance=" + f((Float) field(m, "lootChance"))
					+ " loot=" + lootOf(field(m, "loot")) + " props=" + String.join(",", props)
					+ " flying=" + m.flying + " baseSpeed=" + f((Float) field(m, "baseSpeed")) + " viewDistance=" + m.viewDistance
					+ " alignment=" + m.alignment + " bundle=" + b.toString());
		}
	}

	static boolean noWeapon(Class<?> c) {
		return c == Statue.class || c == ArmoredStatue.class;
	}

	static void rolls() throws Exception {
		long[] seeds = {7, 8, 9};
		for (long seed : seeds) {
			for (Class<?> c : MOBS) {
				if (noWeapon(c)) continue;
				Mob m = make(c);
				prepare(m);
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
			Mob m = make(c);
			prepare(m);
			emit("chance " + c.getSimpleName() + " gen=0 count=0 lootChance=" + f(m.lootChance()));
		}
		for (int count = 0; count <= 3; count++) {
			Dungeon.LimitedDrops.SLIME_WEP.count = count;
			emit("chance Slime gen=0 count=" + count + " lootChance=" + f(new Slime().lootChance()));
			Dungeon.LimitedDrops.SWARM_HP.count = count;
			for (int gen = 0; gen <= 2; gen++) {
				Swarm s = new Swarm();
				setField(s, "generation", gen);
				emit("chance Swarm gen=" + gen + " count=" + count + " lootChance=" + f(s.lootChance()));
			}
		}
		Dungeon.LimitedDrops.SLIME_WEP.count = 0;
		Dungeon.LimitedDrops.SWARM_HP.count = 0;
	}

	static void loots() throws Exception {
		Class<?>[] which = {Snake.class, Gnoll.class, Swarm.class};
		long[] seeds = {11, 12, 13, 14};
		for (long seed : seeds) {
			for (Class<?> c : which) {
				Dungeon.LimitedDrops.SWARM_HP.count = 0;
				Mob m = make(c);
				Random.pushGenerator(seed);
				Generator.fullReset();
				Item item = m.createLoot();
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("loot " + seed + " " + c.getSimpleName() + " item=" + item.getClass().getSimpleName() + " qty="
						+ item.quantity() + " level=" + item.level() + " swarmHp=" + Dungeon.LimitedDrops.SWARM_HP.count
						+ " next=" + next);
			}
		}
		Dungeon.LimitedDrops.SWARM_HP.count = 0;
	}

	static void stats() throws Exception {
		// Goo at full and at half health, with and without a pump-up
		for (int hp : new int[]{100, 50}) {
			for (int pumped : new int[]{0, 1}) {
				Goo g = new Goo();
				g.HP = hp;
				setField(g, "pumpedUp", pumped);
				int acc = g.attackSkill(null);
				int def = g.defenseSkill(null);
				Random.pushGenerator(5);
				int dmg = g.damageRoll();
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("stat Goo hp=" + hp + " pumped=" + pumped + " acc=" + acc + " def=" + def + " dmg=" + dmg
						+ " pumpedAfter=" + field(g, "pumpedUp") + " next=" + next);
			}
		}
		// mimics by level, hidden and revealed
		Class<?>[] mimics = {Mimic.class, GoldenMimic.class, CrystalMimic.class, EbonyMimic.class};
		for (Class<?> c : mimics) {
			for (int lvl = 0; lvl <= 8; lvl++) {
				Mimic m = (Mimic) make(c);
				m.setLevel(lvl);
				StringBuilder s = new StringBuilder();
				for (Char.Alignment a : new Char.Alignment[]{Char.Alignment.NEUTRAL, Char.Alignment.ENEMY}) {
					m.alignment = a;
					Random.pushGenerator(lvl + 100);
					int d1 = m.damageRoll(), d2 = m.damageRoll(), r1 = m.drRoll();
					int next = Random.Int(1000);
					Random.popGenerator();
					s.append(" ").append(a).append("=").append(d1).append(",").append(d2).append(",").append(r1)
							.append(",").append(next).append(",").append(m.attackSkill(null));
				}
				emit("stat " + c.getSimpleName() + " lvl=" + lvl + " level=" + field(m, "level") + " HP=" + m.HP
						+ " def=" + m.defenseSkill + s);
			}
		}
		for (int lvl = 0; lvl <= 8; lvl++) {
			Wraith w = new Wraith();
			w.adjustStats(lvl);
			Bee b = new Bee();
			b.spawn(lvl);
			emit("stat Wraith lvl=" + lvl + " def=" + w.defenseSkill + " acc=" + w.attackSkill(null) + " | Bee HT="
					+ b.HT + " def=" + b.defenseSkill + " acc=" + b.attackSkill(null));
		}
		for (int depth = 1; depth <= 6; depth++) {
			Dungeon.depth = depth;
			Piranha p = new Piranha();
			Statue s = new Statue();
			ArmoredStatue a = new ArmoredStatue();
			emit("stat depth=" + depth + " Piranha HP=" + p.HP + " def=" + p.defenseSkill + " acc="
					+ p.attackSkill(null) + " Statue HP=" + s.HP + " def=" + s.defenseSkill + " ArmoredStatue HP="
					+ a.HP + " def=" + a.defenseSkill);
		}
		Dungeon.depth = 3;
		// Slime's damage compression
		StringBuilder sl = new StringBuilder();
		for (int dmg = 1; dmg <= 30; dmg++) {
			Slime s = new Slime();
			s.HP = s.HT = 1000;
			s.damage(dmg, new Object());
			sl.append(dmg > 1 ? "," : "").append(1000 - s.HP);
		}
		emit("stat Slime taken=" + sl);
	}

	// ---------------- the test level, the sprites and their log ----------------

	static final int W = 20, H = 20;
	static final StringBuilder LOG = new StringBuilder();

	static void log(String s) {
		if (LOG.length() > 0) LOG.append(';');
		LOG.append(s);
	}

	public static class RecSprite extends CharSprite {
		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + Integer.toHexString(color) + " " + text);
		}

		@Override
		public void showAlert() {
			log("alert");
		}

		@Override
		public void hideAlert() {
		}

		@Override
		public void showInvestigate() {
			log("investigate");
		}

		@Override
		public void hideInvestigate() {
		}

		@Override
		public void showLost() {
			log("lost");
		}

		@Override
		public void hideLost() {
		}

		@Override
		public void idle() {
			log("idle");
		}

		@Override
		public void move(int from, int to) {
			log("move " + from + " " + to);
		}

		@Override
		public void place(int cell) {
			log("place " + cell);
		}

		@Override
		public void turnTo(int from, int to) {
			log("turn " + from + " " + to);
		}

		@Override
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public void aura(int color, int nRays) {
		}

		@Override
		public void clearAura() {
		}

		@Override
		public PointF center() {
			return new PointF();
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

	// an ItemSprite's constructor loads the items texture, which nothing here needs
	static ItemSprite itemSprite() {
		try {
			Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			f.setAccessible(true);
			return (ItemSprite) ((sun.misc.Unsafe) f.get(null)).allocateInstance(RecItemSprite.class);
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

	static Room ROOM;

	// walls around, an EmptyRoom over all of it, and walls at the given cells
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
		ROOM = new EmptyRoom();
		ROOM.set(0, 0, W - 1, H - 1);
		l.setRooms(ROOM);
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

	static int cell(int x, int y) {
		return x + y * W;
	}

	static final Method ACT;
	static {
		try {
			ACT = Actor.class.getDeclaredMethod("act");
			ACT.setAccessible(true);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static String stateTag(Mob m) {
		if (m.state == m.SLEEPING) return "SLEEPING";
		if (m.state == m.HUNTING) return "HUNTING";
		if (m.state == m.INVESTIGATING) return "INVESTIGATING";
		if (m.state == m.WANDERING) return "WANDERING";
		if (m.state == m.FLEEING) return "FLEEING";
		if (m.state == m.PASSIVE) return "PASSIVE";
		return "?";
	}

	// ---------------- rollToDropLoot ----------------

	static void drops() throws Exception {
		Class<?>[] which = {Rat.class, Snake.class, Gnoll.class, CausticSlime.class};
		long[] seeds = {31, 32, 33, 34, 35, 36};
		// Slime's tier-2 weapons are not ported: with 20 dropped its loot chance is all but 0
		Dungeon.LimitedDrops.SLIME_WEP.count = 20;
		for (long seed : seeds) {
			for (Class<?> c : which) {
				int maxLvl = make(c).maxLvl;
				for (int lvl = maxLvl + 1; lvl <= maxLvl + 4; lvl++) {
					TestLevel l = makeLevel();
					if (c == CausticSlime.class) {
						// a chasm by the slime: neither solid nor passable, so the blob may land on it
						l.map[cell(2, 1)] = Terrain.CHASM;
						l.buildFlagMaps();
					}
					Hero hero = newHero(cell(10, 10));
					hero.lvl = lvl;
					Mob m = make(c);
					// the slime stands in a corner, so the blob's cell loop meets walls
					m.pos = c == CausticSlime.class ? cell(1, 1) : cell(5, 5);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					Generator.fullReset();
					m.rollToDropLoot();
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("drop " + seed + " " + c.getSimpleName() + " lvl=" + lvl + " [" + LOG + "] next=" + next);
				}
			}
		}
		Dungeon.LimitedDrops.SLIME_WEP.count = 0;
	}

	// ---------------- Mimic.spawnAt, Statue.random, Ghost.Quest.spawn ----------------

	static String itemsOf(List<Item> items) {
		StringBuilder s = new StringBuilder();
		for (Item i : items) {
			if (s.length() > 0) s.append(',');
			s.append(i.getClass().getSimpleName()).append(':').append(i.quantity()).append(':').append(i.level());
		}
		return s.toString();
	}

	@SuppressWarnings("unchecked")
	static void prizes() throws Exception {
		Class<?>[] mimics = {Mimic.class, GoldenMimic.class, CrystalMimic.class, EbonyMimic.class};
		int[] depths = {1, 2, 3, 4, 6, 7, 11, 13, 19, 23};
		newHero(cell(10, 10));
		for (long seed = 41; seed <= 56; seed++) {
			for (Class<?> c : mimics) {
				for (int depth : depths) {
					Dungeon.depth = depth;
					Random.pushGenerator(seed);
					Generator.fullReset();
					Mimic m = Mimic.spawnAt(cell(4, 4), c, true, new Item[0]);
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("prize " + seed + " " + c.getSimpleName() + " depth=" + depth + " level=" + field(m, "level")
							+ " HP=" + m.HP + " pos=" + m.pos + " items=" + itemsOf((List<Item>) field(m, "items"))
							+ " next=" + next);
				}
			}
		}
		Dungeon.depth = 3;
	}

	static void statues() throws Exception {
		newHero(cell(10, 10));
		for (long seed = 51; seed <= 80; seed++) {
			for (boolean useDecks : new boolean[]{true, false}) {
				Random.pushGenerator(seed);
				Generator.fullReset();
				Statue s = Statue.random(useDecks);
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("statue " + seed + " " + useDecks + " " + s.getClass().getSimpleName() + " weapon="
						+ s.weapon().getClass().getSimpleName() + " next=" + next);
			}
		}
	}

	static void ghosts() throws Exception {
		Field type = Ghost.Quest.class.getDeclaredField("type");
		type.setAccessible(true);
		for (long seed = 61; seed <= 76; seed++) {
			for (int depth = 1; depth <= 4; depth++) {
				Dungeon.depth = depth;
				TestLevel l = makeLevel();
				newHero(cell(10, 10));
				Ghost.Quest.reset();
				Random.pushGenerator(seed);
				Generator.fullReset();
				Ghost.Quest.spawn(l, ROOM);
				int next = Random.Int(1000);
				Random.popGenerator();
				StringBuilder s = new StringBuilder();
				s.append("ghost ").append(seed).append(" depth=").append(depth).append(" spawned=").append(!l.mobs.isEmpty());
				for (Mob m : l.mobs) {
					s.append(" pos=").append(m.pos).append(" type=").append(type.getInt(null));
					s.append(" armor=").append(Ghost.Quest.armor.getClass().getSimpleName());
					s.append(" weapon=").append(Ghost.Quest.weapon.getClass().getSimpleName());
				}
				s.append(" next=").append(next);
				emit(s.toString());
			}
		}
		Ghost.Quest.reset();
		Dungeon.depth = 3;
	}

	// ---------------- MobSpawner.act and Level.spawnMob ----------------

	static void spawners() throws Exception {
		for (long seed = 81; seed <= 92; seed++) {
			for (int depth = 2; depth <= 4; depth++) {
				Dungeon.depth = depth;
				TestLevel l = makeLevel();
				Actor.clear();
				Actor.add(newHero(cell(2, 2)));
				Dungeon.mobsToChampion = 3;
				MobSpawner sp = new MobSpawner();
				Random.pushGenerator(seed);
				ACT.invoke(sp);
				int next = Random.Int(1000);
				Random.popGenerator();
				Random.pushGenerator(seed);
				int limit = l.mobLimit();
				l.feeling = Level.Feeling.LARGE;
				int limitLarge = l.mobLimit();
				Random.popGenerator();
				StringBuilder s = new StringBuilder();
				for (Mob m : l.mobs) {
					if (s.length() > 0) s.append(',');
					s.append(m.getClass().getSimpleName()).append('@').append(m.pos).append(':').append(stateTag(m));
				}
				emit("spawner " + seed + " depth=" + depth + " mobs=" + s + " cooldown=" + f(sp.cooldown())
						+ " champion=" + f(Dungeon.mobsToChampion) + " limit=" + limit + "," + limitLarge + " next=" + next);
			}
		}
		Actor.clear();
		Dungeon.depth = 3;
	}

	// ---------------- the AI, a turn at a time ----------------

	static final String[] AI_CASES = {
		"sleep 2", "sleep 4", "sleep 7", "wander 3", "wander 5", "wander 8", "flee 3", "fleeHidden 3",
		"lost 4", "passive 3", "stealth 4", "stealth 6", "towards 5", "towards 7", "crystalHidden 3",
	};

	static void ai(String name, int dist, long seed) throws Exception {
		makeLevel(cell(9, 5), cell(9, 6), cell(9, 7));
		Actor.clear();
		Hero hero = newHero(cell(4, 10));
		Actor.add(hero);
		Mob m = name.equals("crystalHidden") ? new CrystalMimic() : new Rat();
		if (m instanceof Mimic) {
			((Mimic) m).setLevel(3);
			m.alignment = Char.Alignment.ENEMY;
		}
		m.pos = hero.pos + dist;
		m.sprite = new RecSprite();
		// the hero sees the whole room (a mob's sprite is visible where he sees, and stealth-gameplay
		// movement adds a shadow to the scene for a hidden one)
		java.util.Arrays.fill(Dungeon.level.heroFOV, true);
		Dungeon.level.mobs.add(m);
		Actor.add(m);
		switch (name) {
			case "wander":
				m.state = m.WANDERING;
				break;
			case "flee":
				m.state = m.FLEEING;
				break;
			case "fleeHidden":
			case "crystalHidden":
				m.state = m.FLEEING;
				hero.invisible = 1;
				setField(m, "enemy", hero);
				setField(m, "target", hero.pos);
				break;
			case "lost":
				m.state = m.HUNTING;
				hero.invisible = 1;
				setField(m, "target", hero.pos);
				break;
			case "passive":
				m.state = m.PASSIVE;
				break;
			case "stealth":
				m.activateSteathGameplayBehaviour();
				m.setupStealthGameplayWanderPositions(new int[]{m.pos, cell(14, 3), cell(14, 16)}, 1);
				m.state = m.WANDERING;
				break;
			case "towards":
				m.activateSteathGameplayBehaviour();
				m.setupStealthGameplayWanderPositions(new int[]{m.pos, cell(1, 13)}, 1);
				m.state = m.WANDERING;
				break;
			default:
				break;
		}
		StringBuilder out = new StringBuilder();
		Random.pushGenerator(seed);
		for (int turn = 0; turn < 14; turn++) {
			if (Dungeon.level.adjacent(m.pos, hero.pos)) break;
			LOG.setLength(0);
			ACT.invoke(m);
			out.append(' ').append(turn).append(':').append(stateTag(m)).append(',').append(m.pos).append(',')
					.append(field(m, "target")).append(',').append(field(m, "enemySeen")).append(',')
					.append(Math.round(m.cooldown() * 100)).append(",[").append(LOG).append(']');
		}
		int next = Random.Int(1000);
		Random.popGenerator();
		emit("ai " + name + "-" + dist + " " + seed + out + " next=" + next);
	}

	static void ais() throws Exception {
		for (String c : AI_CASES) {
			String[] w = c.split(" ");
			for (long seed = 101; seed <= 106; seed++) ai(w[0], Integer.parseInt(w[1]), seed);
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("mobs-oracle-profile");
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
			Dungeon.depth = 3;
			Hero hero = new Hero();
			hero.heroClass = HeroClass.WARRIOR;
			Dungeon.hero = hero;

			rotations();
			constructors();
			rolls();
			chances();
			loots();
			stats();
			drops();
			prizes();
			statues();
			ghosts();
			spawners();
			ais();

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
