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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Burning;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Chill;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.FlavourBuff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Frost;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.*;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.levels.PrisonBossLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.NecromancerSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.SpectralNecromancerSprite;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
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

// Runs the original's prison mobs (Skeleton, Guard, DM100, Necromancer and its NecroSkeleton,
// SpectralNecromancer, RotHeart, RotLasher, Tengu, and Elemental's five kinds and the newborn ones;
// compiled unchanged from ../spd-reference by tools/oracle/levelgen) headless and prints, one record
// per line, what tests/spec/prison_mobs.spec.luau compares with the port:
//
//   bash tools/oracle/run-prison-mobs.sh | grep -v '^\[GAME\]' > tests/fixtures/prison_mobs.txt
//
// (GLog writes the game log's lines to the same stream; the fixture leaves them out.)
//
//   mob SEED Name k=v ... bundle=JSON next=N    the constructor under the seed, fields, storeInBundle
//   roll SEED Name dmg=.. acc=.. dr=.. next=N   damageRoll x5, attackSkill(a rat 3 cells off), drRoll x5
//   ally SEED Name depth=D def=.. HT=.. dmg=.. acc=.. next=N   an elemental after setSummonedALly
//   chance Name count=C lootChance=F            lootChance() with the LimitedDrops counters at C
//   loot SEED Name item=Class qty=Q level=L drops=a,b,c next=N   createLoot() under the seed
//   drop SEED Name lvl=L [log] next=N           rollToDropLoot() for a hero of level L
//   random SEED Class next=N                    Elemental.random()
//   restore Name bundle=JSON                    storeInBundle after restoreFromBundle of a changed bundle
//   (and the behaviour records described where they are made, further down: Tengu's fire, shocker
//   and bomb as buffs already landed, his jumps and the traps of his cell, under a stub game scene
//   where a CellEmitter is burst)
//
// The test level is MobsOracle's: a SewerLevel of W x H with walls around and one EmptyRoom over all
// of it, whose drop() logs what is dropped and gives a heap whose sprite logs drop(). The hero is a
// Warrior with nothing on it. Dungeon.depth is 8. Floats are printed as Double.toString of the float.
public class PrisonMobsOracle {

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

	static final String[] NAMES = { "Skeleton", "Guard", "DM100", "Necromancer", "SpectralNecromancer",
			"NecroSkeleton", "RotHeart", "RotLasher", "Tengu", "FireElemental", "NewbornFireElemental",
			"AllyNewBornElemental", "FrostElemental", "ShockElemental", "ChaosElemental" };

	static Class<?> cls(String name) {
		switch (name) {
			case "Skeleton": return Skeleton.class;
			case "Guard": return Guard.class;
			case "DM100": return DM100.class;
			case "Necromancer": return Necromancer.class;
			case "SpectralNecromancer": return SpectralNecromancer.class;
			case "NecroSkeleton": return Necromancer.NecroSkeleton.class;
			case "RotHeart": return RotHeart.class;
			case "RotLasher": return RotLasher.class;
			case "Tengu": return Tengu.class;
			case "FireElemental": return Elemental.FireElemental.class;
			case "NewbornFireElemental": return Elemental.NewbornFireElemental.class;
			case "AllyNewBornElemental": return Elemental.AllyNewBornElemental.class;
			case "FrostElemental": return Elemental.FrostElemental.class;
			case "ShockElemental": return Elemental.ShockElemental.class;
			case "ChaosElemental": return Elemental.ChaosElemental.class;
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
		Dungeon.LimitedDrops.SKELE_WEP.count = count;
		Dungeon.LimitedDrops.GUARD_ARM.count = count;
		Dungeon.LimitedDrops.NECRO_HP.count = count;
	}

	static String drops() {
		return Dungeon.LimitedDrops.SKELE_WEP.count + "," + Dungeon.LimitedDrops.GUARD_ARM.count + ","
				+ Dungeon.LimitedDrops.NECRO_HP.count;
	}

	// ---------------- the test level, the sprites and the hero ----------------

	// a sprite that logs what the mobs' logic asks of it; never visible
	public static class RecSprite extends CharSprite {
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void showLost() { }
		@Override public void hideLost() { }
		@Override public void idle() { }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void turnTo(int from, int to) { }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void die() { log("die"); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void aura(int color, int nRays) { }
		@Override public void clearAura() { }
		@Override public PointF center() { return new PointF(); }
		@Override public com.watabou.noosa.particles.Emitter centerEmitter() {
			return new com.watabou.noosa.particles.Emitter();
		}
		@Override public com.watabou.noosa.particles.Emitter emitter() {
			return new com.watabou.noosa.particles.Emitter();
		}
		@Override public void flash() { }
	}

	public static class RecItemSprite extends ItemSprite {
		@Override public void drop() { log("sprite drop"); }
		@Override public void drop(int from) { log("sprite drop " + from); }
	}

	// a NecromancerSprite (or the spectral one) made without its constructor, which loads a texture
	public static class RecNecroSprite extends NecromancerSprite {
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void finishSummoning() { log("finish"); }
		@Override public void cancelSummoning() { log("cancel"); }
		@Override public void idle() { }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void turnTo(int from, int to) { }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public PointF center() { return new PointF(); }
	}

	public static class RecSpectralSprite extends SpectralNecromancerSprite {
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void finishSummoning() { log("finish"); }
		@Override public void cancelSummoning() { log("cancel"); }
		@Override public void idle() { }
		@Override public void move(int from, int to) { log("move " + from + " " + to); }
		@Override public void place(int cell) { log("place " + cell); }
		@Override public void turnTo(int from, int to) { }
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public PointF center() { return new PointF(); }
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

	public static class TestLevel extends SewerLevel {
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

	// the hero, whose interrupt() needs the game scene: it is logged instead
	public static class RecHero extends Hero {
		@Override
		public void interrupt() {
			log("interrupt");
		}
	}

	static Hero newHero(int pos) {
		Hero hero = new RecHero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.pos = pos;
		hero.sprite = new RecSprite();
		hero.sprite.visible = false;
		Dungeon.hero = hero;
		return hero;
	}

	// ---------------- fields, rolls, loot ----------------

	@SuppressWarnings("unchecked")
	static void constructors() throws Exception {
		for (long seed : new long[] { 1, 2, 3 }) {
			for (String name : NAMES) {
				Random.pushGenerator(seed);
				Mob m = make(name);
				int next = Random.Int(1000);
				Random.popGenerator();
				TreeSet<String> props = new TreeSet<>();
				for (Object p : (HashSet<Object>) field(m, "properties")) props.add(p.toString());
				TreeSet<String> imm = new TreeSet<>();
				for (Object c : (HashSet<Object>) field(m, "immunities")) imm.add(((Class<?>) c).getSimpleName());
				Bundle b = new Bundle();
				m.storeInBundle(b);
				emit("mob " + seed + " " + name + " HP=" + m.HP + " HT=" + m.HT + " def=" + m.defenseSkill + " EXP="
						+ m.EXP + " maxLvl=" + m.maxLvl + " lootChance=" + f((Float) field(m, "lootChance"))
						+ " loot=" + lootOf(field(m, "loot")) + " props=" + String.join(",", props) + " imm="
						+ String.join(",", imm) + " flying=" + m.flying + " viewDistance=" + m.viewDistance
						+ " state=" + stateTag(m) + " next=" + next + " bundle=" + b.toString());
			}
		}
	}

	static void rolls() throws Exception {
		makeLevel();
		for (long seed : new long[] { 7, 8, 9 }) {
			for (String name : NAMES) {
				for (int dy : new int[] { 3, 1 }) {
					if (dy == 1 && !name.equals("Tengu")) continue;
					Mob m = make(name);
					m.pos = cell(5, 5);
					Rat r = new Rat();
					r.pos = cell(5, 5 + dy);
					Random.pushGenerator(seed);
					StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
					for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
					int acc = m.attackSkill(r);
					for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("roll " + seed + " " + name + " dy=" + dy + " dmg=" + dmg + " acc=" + acc + " dr=" + dr
							+ " next=" + next);
				}
			}
		}
	}

	static final String[] ELEMENTALS = { "FireElemental", "NewbornFireElemental", "AllyNewBornElemental",
			"FrostElemental", "ShockElemental", "ChaosElemental" };

	static void allies() throws Exception {
		for (int depth : new int[] { 2, 8, 12, 17, 23 }) {
			Dungeon.depth = depth;
			for (String name : ELEMENTALS) {
				Random.pushGenerator(depth * 10L);
				Elemental e = (Elemental) make(name);
				e.setSummonedALly();
				StringBuilder dmg = new StringBuilder();
				for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(e.damageRoll());
				int acc = e.attackSkill(null);
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("ally " + depth * 10 + " " + name + " depth=" + depth + " def=" + e.defenseSkill + " HT=" + e.HT
						+ " dmg=" + dmg + " acc=" + acc + " next=" + next);
			}
		}
		Dungeon.depth = 8;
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

	static final String[] LOOTERS = { "Skeleton", "Guard", "DM100", "Necromancer", "SpectralNecromancer",
			"RotLasher", "FireElemental", "FrostElemental", "ShockElemental", "ChaosElemental" };

	static void loots() throws Exception {
		for (long seed : new long[] { 11, 12, 13, 14, 15 }) {
			for (String name : LOOTERS) {
				setDrops(0);
				Random.pushGenerator(seed);
				Generator.fullReset();
				Mob m = make(name);
				Item item = m.createLoot();
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("loot " + seed + " " + name + " item=" + item.getClass().getSimpleName() + " qty="
						+ item.quantity() + " level=" + item.level() + " drops=" + drops() + " next=" + next);
			}
		}
		setDrops(0);
	}

	static void dropLoot() throws Exception {
		for (long seed : new long[] { 31, 32, 33, 34, 35, 36 }) {
			for (String name : NAMES) {
				if (name.equals("Tengu") || name.equals("RotHeart")) continue;
				int maxLvl = make(name).maxLvl;
				for (int lvl : new int[] { 1, maxLvl + 3 }) {
					setDrops(0);
					makeLevel(cell(4, 4), cell(5, 4), cell(6, 4));
					Hero hero = newHero(cell(10, 10));
					hero.lvl = lvl;
					LOG.setLength(0);
					Random.pushGenerator(seed);
					Generator.fullReset();
					Mob m = make(name);
					m.pos = cell(5, 5);
					m.rollToDropLoot();
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("drop " + seed + " " + name + " lvl=" + lvl + " [" + LOG + "] next=" + next);
				}
			}
		}
		setDrops(0);
		newHero(0);
	}

	static void randoms() throws Exception {
		for (long seed = 1; seed <= 80; seed++) {
			Random.pushGenerator(seed);
			Class<? extends Elemental> c = Elemental.random();
			int next = Random.Int(1000);
			Random.popGenerator();
			emit("random " + seed + " " + c.getSimpleName() + " next=" + next);
		}
	}

	static void restores() throws Exception {
		for (String name : NAMES) {
			Mob m = make(name);
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			if (m instanceof Guard) b.put("chainsused", true);
			if (m instanceof Elemental) {
				b.put("cooldown", 7);
				b.put("summoned_ally", true);
			}
			if (m instanceof Elemental.NewbornFireElemental) b.put("targeting_pos", 44);
			if (m instanceof Necromancer) {
				b.put("summoning", true);
				b.put("summoning_pos", 61);
				b.put("first_summon", false);
				b.put("my_skeleton", 12);
			}
			if (m instanceof SpectralNecromancer) b.put("wraith_ids", new int[] { 4, 9 });
			if (m instanceof Tengu) {
				b.put("last_ability", 2);
				b.put("abilities_used", 3);
				b.put("arena_jumps", 1);
				b.put("ability_cooldown", 4);
			}
			Mob back = make(name);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			emit("restore " + name + " HT=" + back.HT + " def=" + back.defenseSkill + " bundle=" + again.toString());
		}
	}

	// ---------------- behaviour ----------------

	// a char's buffs as Name:cooldown*100, sorted
	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName() + ":" + Math.round(b.cooldown() * 100));
		return String.join(",", out);
	}

	static Mob place(Mob m, int pos) {
		m.pos = pos;
		m.sprite = new RecSprite();
		// unseen, so no effect needs a scene
		m.sprite.visible = false;
		Dungeon.level.mobs.add(m);
		Actor.add(m);
		return m;
	}

	static void fov(Mob m) {
		m.fieldOfView = new boolean[Dungeon.level.length()];
		Dungeon.level.updateFieldOfView(m, m.fieldOfView);
	}

	//   explode SEED cause [HP of each neighbour] [log] next=N   Skeleton.die beside four guards
	static void explosions() throws Exception {
		for (long seed : new long[] { 41, 42, 43, 44, 45 }) {
			for (String cause : new String[] { "none", "Chasm" }) {
				makeLevel();
				Actor.clear();
				newHero(cell(15, 15)).lvl = 30;
				Skeleton s = (Skeleton) place(new Skeleton(), cell(5, 5));
				int[] at = { cell(4, 5), cell(6, 6), cell(5, 4), cell(4, 4) };
				Guard[] gs = new Guard[at.length];
				for (int i = 0; i < at.length; i++) gs[i] = (Guard) place(new Guard(), at[i]);
				gs[3].HP = 2;
				LOG.setLength(0);
				Random.pushGenerator(seed);
				s.die(cause.equals("Chasm") ? com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm.class : null);
				int next = Random.Int(1000);
				Random.popGenerator();
				StringBuilder hp = new StringBuilder();
				for (Guard g : gs) hp.append(hp.length() > 0 ? "," : "").append(g.HP);
				emit("explode " + seed + " " + cause + " hp=" + hp + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   zap SEED Name dy=D ret=B HP=.. buffs=.. cooldown=.. [log] next=N   a ranged doAttack on a guard
	static final String[] ZAPPERS = { "DM100", "FireElemental", "FrostElemental", "ShockElemental" };

	static void zaps() throws Exception {
		for (long seed : new long[] { 51, 52, 53, 54, 55, 56 }) {
			for (String name : ZAPPERS) {
				for (int dy : new int[] { 3, 1 }) {
					makeLevel();
					Actor.clear();
					newHero(cell(15, 15));
					Mob m = place(make(name), cell(5, 5));
					if (m instanceof Elemental) setField(m, "rangedCooldown", -1);
					Guard g = (Guard) place(new Guard(), cell(5, 5 + dy));
					setField(m, "enemy", g);
					LOG.setLength(0);
					Random.pushGenerator(seed);
					Object ret = call(m, "doAttack", new Class<?>[] { Char.class }, g);
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("zap " + seed + " " + name + " dy=" + dy + " ret=" + ret + " HP=" + g.HP + " buffs=" + buffsOf(g)
							+ " cooldown=" + Math.round(m.cooldown() * 100) + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   charge SEED dx=D ret=B targeting=T cooldown=C ranged=R [log] next=N
	//   the newborn elemental's charged fireball as doAttack sets it up (the throw, in act() and zap(),
	//   bursts a CellEmitter, which needs the game scene)
	static void charges() throws Exception {
		for (long seed : new long[] { 61, 62, 63, 64, 65 }) {
			for (int dx : new int[] { 3, 4 }) {
				makeLevel(cell(7, 4));
				Actor.clear();
				newHero(cell(15, 15));
				Elemental.NewbornFireElemental e = (Elemental.NewbornFireElemental) place(
						new Elemental.NewbornFireElemental(), cell(5, 5));
				e.state = e.HUNTING;
				setField(e, "rangedCooldown", -1);
				Guard g = (Guard) place(new Guard(), cell(5 + dx, 5));
				setField(e, "enemy", g);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				Object ret = call(e, "doAttack", new Class<?>[] { Char.class }, g);
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("charge " + seed + " dx=" + dx + " ret=" + ret + " targeting=" + field(e, "targetingPos")
						+ " cooldown=" + Math.round(e.cooldown() * 100) + " ranged=" + field(e, "rangedCooldown") + " ["
						+ LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   harm SEED Name Buff ret=B HP=H next=N   Elemental.add of a buff it may be hurt by
	static void harms() throws Exception {
		makeLevel();
		for (long seed : new long[] { 71, 72, 73 }) {
			for (String name : new String[] { "FireElemental", "FrostElemental", "ShockElemental" }) {
				for (String buff : new String[] { "Frost", "Chill", "Burning" }) {
					Mob m = make(name);
					m.pos = cell(5, 5);
					m.sprite = new RecSprite();
					m.sprite.visible = false;
					Buff b = buff.equals("Frost") ? new Frost() : buff.equals("Chill") ? new Chill() : new Burning();
					Random.pushGenerator(seed);
					boolean ret = m.add(b);
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("harm " + seed + " " + name + " " + buff + " ret=" + ret + " HP=" + m.HP + " next=" + next);
				}
			}
		}
	}

	//   melee SEED Name water=W ally=A HP=a,b,c buffs=..|..|.. [log] next=N   meleeProc through attackProc
	static void melees() throws Exception {
		for (long seed : new long[] { 81, 82, 83, 84 }) {
			for (String name : new String[] { "FireElemental", "FrostElemental", "ShockElemental",
					"NewbornFireElemental" }) {
				for (int water = 0; water <= 1; water++) {
					for (int ally = 0; ally <= (name.startsWith("Newborn") ? 1 : 0); ally++) {
						TestLevel l = makeLevel();
						if (water == 1) {
							l.map[cell(5, 6)] = Terrain.WATER;
							l.buildFlagMaps();
						}
						Actor.clear();
						newHero(cell(15, 15));
						Elemental e = (Elemental) place(make(name), cell(5, 5));
						if (ally == 1) e.setSummonedALly();
						Guard[] gs = { (Guard) place(new Guard(), cell(5, 6)), (Guard) place(new Guard(), cell(6, 7)),
								(Guard) place(new Guard(), cell(9, 9)) };
						LOG.setLength(0);
						Random.pushGenerator(seed);
						int dmg = e.attackProc(gs[0], 10);
						int next = Random.Int(1000);
						Random.popGenerator();
						StringBuilder hp = new StringBuilder(), bs = new StringBuilder();
						for (Guard g : gs) {
							hp.append(hp.length() > 0 ? "," : "").append(g.HP);
							bs.append(bs.length() > 0 ? "|" : "").append(buffsOf(g));
						}
						emit("melee " + seed + " " + name + " water=" + water + " ally=" + ally + " dmg=" + dmg + " HP="
								+ hp + " buffs=" + bs + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	//   chain SEED case ret=B rat=P target=T used=B buffs=.. pos=P [log] next=N
	//   a hunting Guard's turn against a rat it sees (its chain, or Mob.Hunting when it cannot use it)
	static void chains() throws Exception {
		String[] cases = { "far3", "far4", "far5", "wall", "blocked", "used", "adjacent" };
		for (long seed : new long[] { 91, 92, 93 }) {
			for (String c : cases) {
				makeLevel(c.equals("wall") ? new int[] { cell(5, 7) } : new int[0]);
				Actor.clear();
				newHero(cell(15, 15));
				Guard g = (Guard) place(new Guard(), cell(5, 5));
				int dy = c.equals("far4") ? 4 : c.equals("far5") ? 5 : c.equals("adjacent") ? 1 : 3;
				Rat r = (Rat) place(new Rat(), cell(5, 5 + dy));
				if (c.equals("blocked")) place(new Rat(), cell(5, 6));
				if (c.equals("used")) setField(g, "chainsUsed", true);
				g.state = g.HUNTING;
				setField(g, "enemy", r);
				fov(g);
				LOG.setLength(0);
				Random.pushGenerator(seed);
				boolean ret = g.HUNTING.act(true, false);
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("chain " + seed + " " + c + " ret=" + ret + " rat=" + r.pos + " target=" + field(g, "target")
						+ " used=" + field(g, "chainsUsed") + " buffs=" + buffsOf(r) + " pos=" + g.pos + " cooldown="
						+ Math.round(g.cooldown() * 100) + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   necro SEED case turn:STATE,pos,summoning,summoningPos,skeleton,cooldown*100,[log] ... next=N
	//   a hunting Necromancer's turns (act()) against the hero four cells away
	static void necros() throws Exception {
		for (long seed : new long[] { 101, 102, 103, 104 }) {
			for (String c : new String[] { "open", "blocked" }) {
				makeLevel();
				Actor.clear();
				Hero hero = newHero(cell(9, 10));
				Actor.add(hero);
				Necromancer n = new Necromancer();
				n.pos = cell(5, 10);
				n.sprite = (CharSprite) unsafeMake(RecNecroSprite.class);
				Dungeon.level.mobs.add(n);
				Actor.add(n);
				n.state = n.HUNTING;
				StringBuilder out = new StringBuilder();
				Rat blocker = null;
				Random.pushGenerator(seed);
				for (int turn = 0; turn < 5; turn++) {
					LOG.setLength(0);
					call(n, "act", new Class<?>[0]);
					Object sk = field(n, "mySkeleton");
					out.append(' ').append(turn).append(':').append(stateTag(n)).append(',').append(n.pos).append(',')
							.append(n.summoning).append(',').append(n.summoningPos).append(',')
							.append(sk == null ? "-" : ((Mob) sk).pos + "/" + ((Mob) sk).HP).append(',')
							.append(Math.round(n.cooldown() * 100)).append(",[").append(LOG).append(']');
					if (turn == 0 && c.equals("blocked") && n.summoning) {
						blocker = (Rat) place(new Rat(), n.summoningPos);
					}
				}
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("necro " + seed + " " + c + out + " rat=" + (blocker == null ? -1 : blocker.pos) + " next=" + next);
			}
		}
		Actor.clear();
	}

	//   ability SEED HP=H jumps=J used=U uses=a,b,... cooldowns=a,b,... next=N   Tengu.canUseAbility x8
	static void abilities() throws Exception {
		makeLevel();
		for (long seed : new long[] { 111, 112, 113 }) {
			for (int hp : new int[] { 200, 100, 90 }) {
				for (int jumps = 0; jumps <= 4; jumps++) {
					for (int used = 0; used <= 3; used++) {
						Tengu t = new Tengu();
						t.HP = hp;
						setField(t, "arenaJumps", jumps);
						setField(t, "abilitiesUsed", used);
						StringBuilder uses = new StringBuilder(), cds = new StringBuilder();
						Random.pushGenerator(seed);
						for (int i = 0; i < 8; i++) {
							uses.append(i > 0 ? "," : "").append(t.canUseAbility() ? 1 : 0);
							cds.append(i > 0 ? "," : "").append(field(t, "abilityCooldown"));
						}
						int next = Random.Int(1000);
						Random.popGenerator();
						emit("ability " + seed + " HP=" + hp + " jumps=" + jumps + " used=" + used + " uses=" + uses
								+ " cooldowns=" + cds + " next=" + next);
					}
				}
			}
		}
	}

	//   tengu STATE hits=a,b,... HP=a,b,... actors=a,b,... lock=a,b,...   Tengu.damage on a PrisonBossLevel
	//   in that state (made without its map: damage reads only the state and the mobs), the hero
	//   holding a LockedFloor
	static void tenguHits() throws Exception {
		int[][] hitSets = { { 30, 30, 60, 5, 100, 40 }, { 10, 24, 1, 26, 80 } };
		for (String st : new String[] { "FIGHT_START", "FIGHT_ARENA" }) {
			for (int[] hits : hitSets) {
				PrisonBossLevel l = new PrisonBossLevel();
				l.mobs = new HashSet<>();
				setField(l, "state", PrisonBossLevel.State.valueOf(st));
				Dungeon.level = l;
				Actor.clear();
				Hero hero = newHero(0);
				setField(Buff.affect(hero, com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LockedFloor.class),
						"left", 10f);
				Tengu t = new Tengu();
				t.sprite = new RecSprite();
				t.sprite.visible = false;
				l.mobs.add(t);
				StringBuilder hs = new StringBuilder(), hp = new StringBuilder(), ac = new StringBuilder(),
						lock = new StringBuilder();
				for (int h : hits) {
					if (st.equals("FIGHT_START") && t.HP - h <= t.HT / 2) break;
					t.damage(h, new Item());
					hs.append(hs.length() > 0 ? "," : "").append(h);
					hp.append(hp.length() > 0 ? "," : "").append(t.HP);
					ac.append(ac.length() > 0 ? "," : "").append(Actor.all().size());
					Object lf = hero.buff(com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LockedFloor.class);
					lock.append(lock.length() > 0 ? "," : "").append(f((Float) field(lf, "left")));
				}
				emit("tengu " + st + " hits=" + hs + " HP=" + hp + " actors=" + ac + " lock=" + lock);
			}
		}
		Actor.clear();
	}

	//   heart SEED case HP=.. gas=V lasher=B quest=Q [log] next=N   the rot heart's defenseProc (its
	//   toxic gas, less with walls about), burning (it and its lasher are destroyed) and death
	static void hearts() throws Exception {
		for (long seed : new long[] { 121, 122 }) {
			for (String c : new String[] { "open", "walled", "burn", "die" }) {
				makeLevel(c.equals("walled") ? new int[] { cell(4, 4), cell(5, 4), cell(6, 4), cell(4, 5) } : new int[0]);
				Actor.clear();
				Hero hero = newHero(cell(15, 15));
				hero.lvl = 1;
				com.shatteredpixel.shatteredpixeldungeon.Statistics.questScores[1] = 0;
				RotHeart h = (RotHeart) place(new RotHeart(), cell(5, 5));
				// one lasher: the heart kills its lashers in the order of the level's HashSet of mobs,
				// which Java keys by identity hash, so no seed decides which of two would drop first
				RotLasher lasher = (RotLasher) place(new RotLasher(), cell(8, 8));
				Guard g = (Guard) place(new Guard(), cell(5, 6));
				LOG.setLength(0);
				Random.pushGenerator(seed);
				if (c.equals("burn")) h.damage(5, new Burning());
				else if (c.equals("die")) h.die(null);
				else h.defenseProc(g, 7);
				int next = Random.Int(1000);
				Random.popGenerator();
				Blob gas = Dungeon.level.blobs.get(com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas.class);
				emit("heart " + seed + " " + c + " HP=" + h.HP + " gas=" + (gas == null ? 0 : gas.cur[h.pos]) + " lasher="
						+ lasher.isAlive() + " quest="
						+ com.shatteredpixel.shatteredpixeldungeon.Statistics.questScores[1] + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	//   lasher SEED case HP=.. state=.. buffs=.. cooldown=.. [log] next=N   a rot lasher's turn (it heals
	//   when nothing is beside it) and its attackProc (it cripples)
	static void lashers() throws Exception {
		for (long seed : new long[] { 131, 132, 133 }) {
			for (String c : new String[] { "heal", "near", "proc" }) {
				makeLevel();
				Actor.clear();
				Hero hero = newHero(cell(c.equals("near") ? 6 : 15, c.equals("near") ? 5 : 15));
				Actor.add(hero);
				RotLasher r = (RotLasher) place(new RotLasher(), cell(5, 5));
				r.HP = 70;
				Guard g = (Guard) place(new Guard(), cell(5, 6));
				g.alignment = Char.Alignment.ALLY;
				LOG.setLength(0);
				Random.pushGenerator(seed);
				int dmg = 0;
				if (c.equals("proc")) dmg = r.attackProc(g, 10);
				else call(r, "act", new Class<?>[0]);
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("lasher " + seed + " " + c + " HP=" + r.HP + " dmg=" + dmg + " state=" + stateTag(r) + " buffs="
						+ buffsOf(g) + " cooldown=" + Math.round(r.cooldown() * 100) + " [" + LOG + "] next=" + next);
			}
		}
		Actor.clear();
	}

	// ---------------- Tengu's abilities, his jumps and the traps of his cell ----------------

	// The game scene these need is replaced by one made without its constructor: its emitters are a
	// plain Group (CellEmitter.get recycles one there) and its tilemaps and fog do nothing when the
	// map changes. It is set only around the calls that burst a CellEmitter (a FireBlob burning out,
	// Tengu's jump in his cell and the traps he lays there) and cleared at once after.
	public static class StubScene extends com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene {
		@Override public void addCustomTile(com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap v) { }
	}
	public static class StubTerrain extends com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTerrainTilemap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
	}
	public static class StubOcclusion extends com.shatteredpixel.shatteredpixeldungeon.tiles.WallOcclusionTilemap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
	}
	public static class StubGrid extends com.shatteredpixel.shatteredpixeldungeon.tiles.GridTileMap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
	}
	public static class StubFeatures extends com.shatteredpixel.shatteredpixeldungeon.tiles.TerrainFeaturesTilemap {
		public StubFeatures() { super(null, null); }
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
	}
	public static class StubRaised extends com.shatteredpixel.shatteredpixeldungeon.tiles.RaisedTerrainTilemap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
	}
	public static class StubWalls extends com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonWallsTilemap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
	}
	public static class StubBlocking extends com.shatteredpixel.shatteredpixeldungeon.tiles.WallBlockingTilemap {
		@Override public synchronized void updateMap() { }
		@Override public synchronized void updateMapCell(int cell) { }
		@Override public synchronized void updateArea(int cell, int radius) { }
		@Override public synchronized void updateArea(int x, int y, int w, int h) { }
	}
	public static class StubFog extends com.shatteredpixel.shatteredpixeldungeon.tiles.FogOfWar {
		public StubFog() { super(1, 1); }
		@Override public synchronized void updateFog() { }
		@Override public synchronized void updateFog(com.watabou.utils.Rect r) { }
		@Override public synchronized void updateFog(int cell, int radius) { }
		@Override public synchronized void updateFogArea(int x, int y, int w, int h) { }
	}

	static Object stubScene;

	static void scene(boolean on) throws Exception {
		Field f = com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene.class.getDeclaredField("scene");
		f.setAccessible(true);
		if (on && stubScene == null) {
			Object s = unsafeMake(StubScene.class);
			setField(s, "emitters", new com.watabou.noosa.Group());
			setField(s, "customTiles", new com.watabou.noosa.Group());
			setField(s, "customTilemaps", new ArrayList<>());
			setField(s, "tiles", unsafeMake(StubTerrain.class));
			setField(s, "occlusion", unsafeMake(StubOcclusion.class));
			setField(s, "visualGrid", unsafeMake(StubGrid.class));
			setField(s, "terrainFeatures", unsafeMake(StubFeatures.class));
			setField(s, "raisedTerrain", unsafeMake(StubRaised.class));
			setField(s, "walls", unsafeMake(StubWalls.class));
			setField(s, "wallBlocking", unsafeMake(StubBlocking.class));
			setField(s, "fog", unsafeMake(StubFog.class));
			stubScene = s;
		}
		f.set(null, on ? stubScene : null);
	}

	static void resetScores() {
		com.shatteredpixel.shatteredpixeldungeon.Statistics.bossScores[1] = 0;
		com.shatteredpixel.shatteredpixeldungeon.Statistics.qualifiedForBossChallengeBadge = true;
	}

	static String scores() {
		return com.shatteredpixel.shatteredpixeldungeon.Statistics.bossScores[1] + ","
				+ com.shatteredpixel.shatteredpixeldungeon.Statistics.qualifiedForBossChallengeBadge;
	}

	// a blob's cells that hold something, as cell:value in cell order
	static String blobCells(Class<? extends Blob> type) {
		Blob b = Dungeon.level.blobs.get(type);
		StringBuilder s = new StringBuilder();
		if (b == null || b.cur == null) return "-";
		for (int i = 0; i < b.cur.length; i++) {
			if (b.cur[i] != 0) s.append(s.length() > 0 ? "/" : "").append(i).append(':').append(b.cur[i]);
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static Hero sturdyHero(int pos) {
		Hero hero = newHero(pos);
		hero.HT = hero.HP = 500;
		Actor.add(hero);
		return hero;
	}

	//   fire SEED case turns=[cells|blob ...] buffs=rat;guard;hero scores=S,Q next=N
	//   Tengu's fire ability spreading from him one way (FireAbility.act each turn, then the FireBlob's
	//   act, as their priorities order them), burning out on a rat, a guard and the hero
	// direction, then Tengu, the rat, the guard, the hero and a wall, as x,y
	static final String[] FIRE_CASES = { "east", "southwest", "west", "northwest" };
	static final int[][] FIRE_SPOTS = {
			{ 3, 3, 10, 6, 10, 7, 12, 9, 8, 8, 10 },
			{ 6, 15, 4, 13, 6, 14, 9, 12, 9, 11, 8 },
			{ 7, 17, 14, 14, 14, 12, 16, 11, 13, 13, 13 },
			{ 0, 16, 16, 13, 13, 14, 11, 12, 15, 12, 12 } };

	static void fires() throws Exception {
		for (long seed : new long[] { 161, 162 }) {
			for (int k = 0; k < FIRE_CASES.length; k++) {
				String c = FIRE_CASES[k];
				int[] p = FIRE_SPOTS[k];
				// east also walls the cell below its wall
				makeLevel(k == 0 ? new int[] { cell(p[9], p[10]), cell(p[9], p[10] + 1) } : new int[] { cell(p[9], p[10]) });
				Actor.clear();
				resetScores();
				Hero hero = sturdyHero(cell(p[7], p[8]));
				Tengu t = (Tengu) place(new Tengu(), cell(p[1], p[2]));
				Rat rat = (Rat) place(new Rat(), cell(p[3], p[4]));
				Guard g = (Guard) place(new Guard(), cell(p[5], p[6]));
				Tengu.FireAbility f = Buff.append(t, Tengu.FireAbility.class);
				f.direction = p[0];
				StringBuilder out = new StringBuilder();
				Random.pushGenerator(seed);
				for (int turn = 0; turn < 9; turn++) {
					if (t.buff(Tengu.FireAbility.class) != null) f.act();
					Blob b = Dungeon.level.blobs.get(Tengu.FireAbility.FireBlob.class);
					if (b != null) {
						scene(true);
						try {
							b.act();
						} finally {
							scene(false);
						}
					}
					int[] cur = (int[]) field(f, "curCells");
					TreeSet<Integer> cells = new TreeSet<>();
					if (cur != null) for (int x : cur) cells.add(x);
					StringBuilder cs = new StringBuilder();
					for (int x : cells) cs.append(cs.length() > 0 ? "/" : "").append(x);
					out.append(out.length() > 0 ? " " : "").append(t.buff(Tengu.FireAbility.class) != null ? "on" : "off")
							.append('|').append(cs.length() == 0 ? "-" : cs).append('|')
							.append(blobCells(Tengu.FireAbility.FireBlob.class));
				}
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("fire " + seed + " " + c + " turns=[" + out + "] buffs=" + buffsOf(rat) + ";" + buffsOf(g) + ";"
						+ buffsOf(hero) + " scores=" + scores() + " next=" + next);
			}
		}
		Actor.clear();
	}

	//   shock SEED case turns=[ordinals|blob|HP ...] scores=S,Q next=N
	//   Tengu's shocker: ShockerAbility.act each turn (the first picks which way it shocks), then the
	//   ShockerBlob's act, hurting a rat, a guard and the hero beside it. The sprite's parent is a plain
	//   Group that the lightning is added to.
	static void shocks() throws Exception {
		for (long seed : new long[] { 171, 172, 173 }) {
			for (String c : new String[] { "open", "walled" }) {
				makeLevel(c.equals("walled") ? new int[] { cell(11, 10), cell(10, 11) } : new int[0]);
				Actor.clear();
				resetScores();
				Hero hero = sturdyHero(cell(11, 9));
				Tengu t = (Tengu) place(new Tengu(), cell(3, 3));
				t.sprite.parent = new com.watabou.noosa.Group();
				Rat rat = (Rat) place(new Rat(), cell(10, 9));
				Guard g = (Guard) place(new Guard(), cell(9, 11));
				Tengu.ShockerAbility s = Buff.append(t, Tengu.ShockerAbility.class);
				s.shockerPos = cell(10, 10);
				StringBuilder out = new StringBuilder();
				Random.pushGenerator(seed);
				for (int turn = 0; turn < 5; turn++) {
					s.act();
					Blob b = Dungeon.level.blobs.get(Tengu.ShockerAbility.ShockerBlob.class);
					if (b != null) b.act();
					out.append(out.length() > 0 ? " " : "").append(field(s, "shockingOrdinals")).append('|')
							.append(blobCells(Tengu.ShockerAbility.ShockerBlob.class)).append('|').append(rat.HP)
							.append(',').append(g.HP).append(',').append(hero.HP);
				}
				int next = Random.Int(1000);
				Random.popGenerator();
				emit("shock " + seed + " " + c + " turns=[" + out + "] scores=" + scores() + " next=" + next);
			}
		}
		Actor.clear();
	}

	//   bomb SEED case acts=timer/cooldown*100/attached,... HP=rat,guard,hero,far heap=.. scores=S,Q next=N
	//   Tengu's bomb counting down and going off: the blast hurts whatever is within two steps of it
	//   (walls lengthen the steps), less its armour, and takes the bomb items off the heap under it.
	//   Its smoke is already there (smokeEmitters holds one emitter), so act() bursts no CellEmitter.
	static void bombs() throws Exception {
		for (long seed : new long[] { 141, 142, 143, 144 }) {
			for (String c : new String[] { "open", "walled" }) {
				makeLevel(c.equals("walled") ? new int[] { cell(11, 9), cell(11, 10), cell(11, 11) } : new int[0]);
				Actor.clear();
				resetScores();
				Hero hero = sturdyHero(cell(12, 10));
				Tengu t = (Tengu) place(new Tengu(), cell(3, 3));
				Rat rat = (Rat) place(new Rat(), cell(10, 10));
				Guard g = (Guard) place(new Guard(), cell(9, 11));
				Rat far = (Rat) place(new Rat(), cell(13, 10));
				Heap h = new Heap();
				h.pos = cell(10, 10);
				h.drop(new Item());
				h.drop(new Tengu.BombAbility.BombItem());
				Dungeon.level.heaps.put(h.pos, h);
				Tengu.BombAbility b = Buff.append(t, Tengu.BombAbility.class);
				b.bombPos = cell(10, 10);
				@SuppressWarnings("unchecked")
				ArrayList<Object> smoke = (ArrayList<Object>) field(b, "smokeEmitters");
				smoke.add(new com.watabou.noosa.particles.Emitter());
				StringBuilder acts = new StringBuilder();
				Random.pushGenerator(seed);
				for (int k = 0; k < 4; k++) {
					LOG.setLength(0);
					b.act();
					acts.append(k > 0 ? "," : "").append(field(b, "timer")).append('/').append(Math.round(b.cooldown() * 100))
							.append('/').append(t.buff(Tengu.BombAbility.class) != null);
				}
				int next = Random.Int(1000);
				Random.popGenerator();
				Heap left = Dungeon.level.heaps.get(cell(10, 10));
				StringBuilder heap = new StringBuilder();
				if (left == null) heap.append("none");
				else for (Item i : left.items) heap.append(heap.length() > 0 ? "," : "").append(i.getClass().getSimpleName());
				emit("bomb " + seed + " " + c + " acts=" + acts + " HP=" + rat.HP + "," + g.HP + "," + hero.HP + "," + far.HP
						+ " heap=" + heap + " scores=" + scores() + " next=" + next);
			}
		}
		Actor.clear();
	}

	static final com.watabou.utils.Rect TENGU_CELL = new com.watabou.utils.Rect(6, 23, 15, 32);

	// a PrisonBossLevel of the original's size, made without its build: open floor in walls, with
	// Tengu's cell (its walls and the 7x7 floor inside) painted as build() paints it
	static PrisonBossLevel bossLevel(String state) throws Exception {
		PrisonBossLevel l = new PrisonBossLevel();
		l.mobs = new HashSet<>();
		l.heaps = new SparseArray<>();
		l.blobs = new HashMap<>();
		l.plants = new SparseArray<>();
		l.traps = new SparseArray<>();
		l.transitions = new ArrayList<>();
		l.customTiles = new ArrayList<>();
		l.customTerrain = new ArrayList<>();
		l.customWalls = new ArrayList<>();
		l.setSize(32, 32);
		for (int i = 0; i < l.length(); i++) {
			int x = i % 32, y = i / 32;
			l.map[i] = (x == 0 || y == 0 || x == 31 || y == 31) ? Terrain.WALL : Terrain.EMPTY;
		}
		com.shatteredpixel.shatteredpixeldungeon.levels.painters.Painter.fill(l, TENGU_CELL, Terrain.WALL);
		com.shatteredpixel.shatteredpixeldungeon.levels.painters.Painter.fill(l, TENGU_CELL, 1, Terrain.EMPTY);
		l.buildFlagMaps();
		setField(l, "state", PrisonBossLevel.State.valueOf(state));
		Dungeon.level = l;
		return l;
	}

	static String trapCells() {
		TreeSet<Integer> cells = new TreeSet<>();
		for (int i = 0; i < Dungeon.level.length(); i++) {
			if (Dungeon.level.traps.get(i) != null) {
				cells.add(i);
				if (Dungeon.level.map[i] != Terrain.SECRET_TRAP) throw new IllegalStateException("trap on " + i);
			}
		}
		StringBuilder s = new StringBuilder();
		for (int c : cells) s.append(s.length() > 0 ? "/" : "").append(c);
		return s.length() == 0 ? "-" : s.toString();
	}

	// placeTrapsInTenguCell prints how many tries its last fill took (System.out.println(tries)):
	// that line goes to stderr here, away from the records
	static void quiet(boolean on) {
		System.setOut(on ? System.err : REAL_OUT);
	}

	static final java.io.PrintStream REAL_OUT = System.out;

	//   jump SEED case HP=H [pos traps|...] arenaJumps=J [log] next=N
	//   Tengu.jump twice: in his cell (FIGHT_START: the cell cleaned, a spot away from the hero, then
	//   traps laid with a fill from his HP), in the arena (FIGHT_ARENA), and on another level
	static void jumps() throws Exception {
		for (long seed : new long[] { 151, 152, 153 }) {
			for (String c : new String[] { "start", "arena", "other" }) {
				for (int hp : c.equals("start") ? new int[] { 200, 150, 101 } : new int[] { 200 }) {
					Actor.clear();
					Tengu t;
					Hero hero;
					if (c.equals("other")) {
						makeLevel();
						hero = sturdyHero(cell(5, 5));
						t = (Tengu) place(new Tengu(), cell(12, 12));
					} else {
						PrisonBossLevel l = bossLevel(c.equals("start") ? "FIGHT_START" : "FIGHT_ARENA");
						hero = sturdyHero(c.equals("start") ? 8 + 24 * 32 : 10 + 10 * 32);
						t = (Tengu) place(new Tengu(), c.equals("start") ? 10 + 27 * 32 : 16 + 16 * 32);
						setField(l, "tengu", t);
					}
					t.HP = hp;
					StringBuilder out = new StringBuilder();
					LOG.setLength(0);
					Random.pushGenerator(seed);
					for (int k = 0; k < 2; k++) {
						scene(c.equals("start"));
						quiet(true);
						try {
							call(t, "jump", new Class<?>[0]);
						} finally {
							quiet(false);
							scene(false);
						}
						out.append(k > 0 ? "|" : "").append(t.pos).append(' ').append(trapCells());
					}
					int next = Random.Int(1000);
					Random.popGenerator();
					emit("jump " + seed + " " + c + " HP=" + hp + " [" + out + "] arenaJumps=" + field(t, "arenaJumps")
							+ " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   traps SEED tengu=T hero=H fill=F challenged=B cells=.. next=N
	//   PrisonBossLevel.placeTrapsInTenguCell for Tengu and the hero at given spots of the cell: the
	//   patch is drawn again until the hero is far enough from Tengu through it, and not too far
	static void traps() throws Exception {
		int[][] spots = { { 7 + 24 * 32, 13 + 30 * 32 }, { 10 + 27 * 32, 12 + 27 * 32 }, { 13 + 24 * 32, 7 + 25 * 32 },
				{ 10 + 27 * 32, 11 + 27 * 32 } };
		float[] fills = { 0.4f, 0.65f, 0.9f };
		for (long seed : new long[] { 181, 182 }) {
			for (int[] spot : spots) {
				for (float fill : fills) {
					for (boolean challenged : new boolean[] { false, true }) {
						if (challenged && fill != 0.4f) continue;
						Actor.clear();
						PrisonBossLevel l = bossLevel("FIGHT_START");
						sturdyHero(spot[1]);
						Tengu t = (Tengu) place(new Tengu(), spot[0]);
						setField(l, "tengu", t);
						Dungeon.challenges = challenged ? com.shatteredpixel.shatteredpixeldungeon.Challenges.STRONGER_BOSSES : 0;
						Random.pushGenerator(seed);
						scene(true);
						quiet(true);
						try {
							l.placeTrapsInTenguCell(fill);
						} finally {
							quiet(false);
							scene(false);
						}
						int next = Random.Int(1000);
						Random.popGenerator();
						Dungeon.challenges = 0;
						emit("traps " + seed + " tengu=" + spot[0] + " hero=" + spot[1] + " fill=" + f(fill) + " challenged="
								+ challenged + " cells=" + trapCells() + " next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("prison-mobs-oracle-profile");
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
			Dungeon.depth = 8;
			com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
			com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
			com.shatteredpixel.shatteredpixeldungeon.Statistics.reset();
			newHero(0);

			constructors();
			rolls();
			allies();
			chances();
			loots();
			dropLoot();
			randoms();
			restores();
			explosions();
			zaps();
			charges();
			harms();
			melees();
			chains();
			necros();
			abilities();
			tenguHits();
			hearts();
			lashers();
			fires();
			shocks();
			jumps();
			traps();
			// last: the bomb's countdown posts FloatingText to the render thread, which must find no
			// scene (the stub's statuses are null)
			bombs();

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
