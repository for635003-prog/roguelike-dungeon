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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.TormentedSpirit;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Imp;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultLaser;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultMirror;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultSentry;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.VaultTokenDoor;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultBossElemental;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultDM100;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultDM200;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultElemental;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultGhoul;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultGolem;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultRat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultShaman;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultSkeleton;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.levels.MiningLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.VaultBossElementalSprite;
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

// Runs the original's vault mobs and devices (VaultRat, VaultSkeleton, VaultDM100, VaultDM200,
// VaultShaman, VaultGhoul, VaultGolem, VaultElemental, VaultBossElemental, VaultSentry, VaultLaser,
// VaultTokenDoor, VaultMirror) and TormentedSpirit, compiled unchanged from ../spd-reference by
// tools/oracle/levelgen, headless, and prints one record per line for tests/spec/vault_mobs.spec.luau:
//
//   bash tools/oracle/run-vault-mobs.sh > tests/fixtures/vault_mobs.txt
//
// The records are described where they are made. The test level is a MiningLevel of W x H with
// walls around and one EmptyRoom over all of it (the boss's abilities ask the level for its room),
// whose drop() logs what is dropped. Every character has a sprite that takes the calls and shows
// nothing (the boss's is a VaultBossElementalSprite made without its constructor, as it loads a
// texture); the hero sees nothing unless a record says so. tools/oracle/stubs-traps's CellEmitter
// is compiled ahead of the original, as headless the original's fails at once. The hero is a
// Warrior of level 30 at 17,17. Dungeon.depth is 18. Floats are printed as Double.toString.
public class VaultMobsOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();
	static final int W = 21, H = 21;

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

	static final String[] NAMES = { "VaultRat", "VaultSkeleton", "VaultDM100", "VaultDM200", "VaultShaman",
			"VaultGhoul", "VaultGolem", "VaultElemental$Fire", "VaultElemental$Frost", "VaultElemental$Shock",
			"VaultBossElemental", "VaultSentry", "VaultLaser", "VaultTokenDoor", "VaultMirror", "TormentedSpirit" };

	static Class<?> cls(String name) {
		switch (name) {
			case "VaultRat": return VaultRat.class;
			case "VaultSkeleton": return VaultSkeleton.class;
			case "VaultDM100": return VaultDM100.class;
			case "VaultDM200": return VaultDM200.class;
			case "VaultShaman": return VaultShaman.class;
			case "VaultGhoul": return VaultGhoul.class;
			case "VaultGolem": return VaultGolem.class;
			case "VaultElemental$Fire": return VaultElemental.Fire.class;
			case "VaultElemental$Frost": return VaultElemental.Frost.class;
			case "VaultElemental$Shock": return VaultElemental.Shock.class;
			case "VaultBossElemental": return VaultBossElemental.class;
			case "VaultSentry": return VaultSentry.class;
			case "VaultLaser": return VaultLaser.class;
			case "VaultTokenDoor": return VaultTokenDoor.class;
			case "VaultMirror": return VaultMirror.class;
			case "TormentedSpirit": return TormentedSpirit.class;
		}
		throw new IllegalArgumentException(name);
	}

	static Mob make(String name) throws Exception {
		return (Mob) cls(name).getDeclaredConstructor().newInstance();
	}

	// what a room gives a device before it can be saved: a sentry's scan directions, a laser's
	static Mob prep(Mob m) {
		if (m instanceof VaultSentry) ((VaultSentry) m).scanDirs = new int[][] { { 5 }, { 6, 7 } };
		if (m instanceof VaultLaser) ((VaultLaser) m).laserDirs = new int[] { 9 };
		return m;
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
		if (m.state == m.INVESTIGATING) return "INVESTIGATING";
		return "?";
	}

	static String buffsOf(Char ch) {
		TreeSet<String> out = new TreeSet<>();
		for (Buff b : ch.buffs()) out.add(b.getClass().getSimpleName());
		return out.isEmpty() ? "-" : String.join(",", out);
	}

	static String ints(int[] a) {
		if (a == null) return "null";
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < a.length; i++) s.append(i > 0 ? "," : "").append(a[i]);
		return s.length() == 0 ? "-" : s.toString();
	}

	static String sorted(java.util.Collection<Integer> c) {
		TreeSet<Integer> t = new TreeSet<>(c);
		StringBuilder s = new StringBuilder();
		for (int x : t) s.append(s.length() > 0 ? "," : "").append(x);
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
		@Override public void operate(int cell) { log("operate " + cell); }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
		@Override public void flash() { }
		@Override public void tint(float r, float g, float b, float a) { log("tint"); }
		@Override public void bloodBurstA(PointF from, int damage) { }
		@Override public PointF center() { return new PointF(); }
	}

	// the boss's sprite: made without its constructor (it loads a texture), taking the calls the
	// boss makes and showing nothing
	public static class RecBossSprite extends VaultBossElementalSprite {
		@Override public void updateForm() { log("updateForm"); }
		@Override public void setForm(VaultBossElemental.ElementalForm form) { log("setForm " + form.name()); }
		@Override public Emitter emitter() { return new Emitter(); }
		@Override public Emitter centerEmitter() { return new Emitter(); }
		@Override public void showStatus(int color, String text, Object... args) { log("status " + text); }
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			log("status " + text);
		}
		@Override public void showAlert() { }
		@Override public void hideAlert() { }
		@Override public void operate(int cell) { log("operate " + cell); }
		@Override public void zap(int cell) { log("zap " + cell); }
		@Override public void turnTo(int from, int to) { }
		@Override public void idle() { }
		@Override public void flash() { }
		@Override public void add(State state) { }
		@Override public void remove(State state) { }
		@Override public void die() { log("die"); }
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

	// an item as a drop logs it: class, quantity, level, cursed, and its enchantment or glyph
	static String itemOf(Item item) {
		String extra = "";
		if (item instanceof Weapon && ((Weapon) item).enchantment != null) {
			extra = " ench=" + ((Weapon) item).enchantment.getClass().getSimpleName();
		} else if (item instanceof Armor && ((Armor) item).glyph != null) {
			extra = " glyph=" + ((Armor) item).glyph.getClass().getSimpleName();
		}
		return item.getClass().getSimpleName() + "x" + item.quantity() + " lvl=" + item.level() + " cursed="
				+ item.cursed + " known=" + item.cursedKnown + extra;
	}

	public static class TestLevel extends MiningLevel {
		void setRooms(Room r) {
			rooms = new ArrayList<>();
			rooms.add(r);
		}

		@Override
		public Heap drop(Item item, int cell) {
			log("drop " + itemOf(item) + " " + cell);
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
		hero.HT = hero.HP = 200;
		hero.pos = pos;
		hero.sprite = new RecSprite();
		hero.fieldOfView = new boolean[W * H];
		Dungeon.hero = hero;
		Actor.add(hero);
		return hero;
	}

	static Mob place(Mob m, int pos) {
		m.pos = pos;
		m.sprite = m instanceof VaultBossElemental ? (RecBossSprite) unsafeMake(RecBossSprite.class) : new RecSprite();
		m.sprite.parent = new Group();
		m.fieldOfView = new boolean[W * H];
		Dungeon.level.mobs.add(m);
		Actor.add(m);
		return m;
	}

	// a fresh level and hero, nothing acting
	static TestLevel world(int... walls) {
		Actor.clear();
		TestLevel l = makeLevel(walls);
		newHero(cell(17, 17));
		Statistics.questScores = new int[5];
		Imp.Quest.reset();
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

	// ---------------- fields, rolls, bundles ----------------

	//   mob SEED Name HP= HT= def= EXP= maxLvl= lootChance= loot= props= state= sprite= prio= next= bundle=
	//   the constructor under the seed, and storeInBundle (a device given its directions by prep)
	@SuppressWarnings("unchecked")
	static void constructors() throws Exception {
		for (long seed : new long[] { 1, 2, 3 }) {
			for (String name : NAMES) {
				Random.pushGenerator(seed);
				Mob m = prep(make(name));
				int next = probe();
				TreeSet<String> props = new TreeSet<>();
				for (Object p : (HashSet<Object>) field(m, "properties")) props.add(p.toString());
				Bundle b = new Bundle();
				m.storeInBundle(b);
				String sprite = ((Class<?>) field(m, "spriteClass")).getName();
				emit("mob " + seed + " " + name + " HP=" + m.HP + " HT=" + m.HT + " def=" + m.defenseSkill + " EXP="
						+ m.EXP + " maxLvl=" + m.maxLvl + " lootChance=" + f((Float) field(m, "lootChance")) + " loot="
						+ lootOf(field(m, "loot")) + " props=" + String.join(",", props) + " state=" + stateTag(m)
						+ " sprite=" + sprite.substring(sprite.lastIndexOf('.') + 1) + " prio=" + field(m, "actPriority")
						+ " next=" + next + " bundle=" + b.toString());
			}
		}
	}

	//   roll SEED Name dmg=.. acc=.. dr=.. loot=F item=Class next=N   damageRoll x5, attackSkill(null),
	//   drRoll x5, lootChance(), createLoot() (the spirit at level 18; each made under SEED+100)
	static void rolls() throws Exception {
		world();
		for (long seed : new long[] { 7, 8 }) {
			for (String name : NAMES) {
				// made on a generator of its own: the boss draws its first form
				Random.pushGenerator(seed + 100);
				Mob m = make(name);
				Random.popGenerator();
				if (m instanceof TormentedSpirit) ((TormentedSpirit) m).adjustStats(18);
				Random.pushGenerator(seed);
				StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
				for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
				int acc = m.attackSkill(null);
				for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
				float lc = m.lootChance();
				String item = "-";
				if (field(m, "loot") != null) item = m.createLoot().getClass().getSimpleName();
				int next = probe();
				emit("roll " + seed + " " + name + " dmg=" + dmg + " acc=" + acc + " dr=" + dr + " loot=" + f(lc)
						+ " item=" + item + " next=" + next);
			}
		}
	}

	//   restore Name bundle=JSON   storeInBundle after restoreFromBundle of a changed bundle (made under
	//   seed 5)
	static void restores() throws Exception {
		for (String name : NAMES) {
			Random.pushGenerator(5);
			Mob m = prep(make(name));
			Bundle b = new Bundle();
			m.storeInBundle(b);
			b.put("HP", 3);
			b.put("level", 9);
			b.put("type", 4);
			b.put("elemental_form", "FROST");
			b.put("env_atk_cooldown", 3);
			b.put("sp_atk_cooldown", 2);
			b.put("sp_target_cell", 40);
			b.put("last_enemy_pos", 41);
			b.put("lightning_ofs", 1);
			b.put("scan_width", 45f);
			b.put("scan_length", 4.49f);
			b.put("scan_dir_idx", 1);
			b.put("scan_dirs_len", 2);
			b.put("scan_dirs_0", new int[] { 1, 2 });
			b.put("scan_dirs_1", new int[] { 3 });
			b.put("after_shot_cooldown", 3);
			b.put("cur_cooldown", 2);
			b.put("shots", 2);
			b.put("shots_fired", 1);
			b.put("warning", true);
			b.put("recent_zaps", new int[] { 5, 6 });
			b.put("laser_dirs", new int[] { 7 });
			b.put("laser_dir_idx", 0);
			Mob back = make(name);
			back.restoreFromBundle(b);
			Bundle again = new Bundle();
			back.storeInBundle(again);
			Random.popGenerator();
			emit("restore " + name + " bundle=" + again.toString());
		}
	}

	// ---------------- behaviour ----------------

	//   elemrandom SEED classes   VaultElemental.random() x20
	static void elementalRandoms() {
		for (long seed : new long[] { 31, 32, 33 }) {
			Random.pushGenerator(seed);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 20; i++) s.append(i > 0 ? "," : "").append(VaultElemental.random().getSimpleName());
			int next = probe();
			emit("elemrandom " + seed + " " + s + " next=" + next);
		}
	}

	//   mirror SEED Class reward=.. next=N   VaultMirror.createReward(class) under the seed
	static void mirrors() throws Exception {
		for (long seed : new long[] { 41, 42 }) {
			for (HeroClass hc : HeroClass.values()) {
				VaultMirror mirror = new VaultMirror();
				Random.pushGenerator(seed);
				mirror.createReward(hc);
				int next = probe();
				Item r = mirror.reward;
				String extra = "";
				if (r instanceof com.shatteredpixel.shatteredpixeldungeon.items.BrokenSeal) {
					Object g = field(r, "glyph");
					extra = " glyph=" + (g == null ? "null" : g.getClass().getSimpleName());
				} else if (r instanceof com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact) {
					extra = " charge=" + field(r, "charge");
				}
				emit("mirror " + seed + " " + hc.name() + " reward=" + itemOf(r) + " ided=" + r.isIdentified() + extra
						+ " next=" + next);
			}
		}
	}

	//   spirit SEED [log] next=N   TormentedSpirit.cleanse() at 5,5 (Generator reset first)
	static void spirits() throws Exception {
		for (long seed : new long[] { 51, 52, 53, 54, 55, 56 }) {
			world();
			TormentedSpirit s = (TormentedSpirit) place(new TormentedSpirit(), cell(5, 5));
			Random.pushGenerator(seed);
			Generator.fullReset();
			s.cleanse();
			int next = probe();
			emit("spirit " + seed + " alive=" + Dungeon.level.mobs.contains(s) + " [" + LOG + "] next=" + next);
		}
		Actor.clear();
	}

	//   shaman T buffs=..   VaultShaman.debuff on a rat with the shaman's type T
	static void shamans() throws Exception {
		for (int t = 0; t < 5; t++) {
			world();
			VaultShaman s = (VaultShaman) place(new VaultShaman(), cell(5, 5));
			Rat r = target(cell(6, 5));
			setField(s, "type", t);
			call(s, "debuff", new Class<?>[] { Char.class }, r);
			StringBuilder b = new StringBuilder();
			for (Buff x : r.buffs()) b.append(b.length() > 0 ? "," : "").append(x.getClass().getSimpleName()).append(':')
					.append(Math.round(x.cooldown() * 100));
			emit("shaman " + t + " buffs=" + b);
		}
		Actor.clear();
	}

	//   throw Name [log]   a VaultTokenDoor or VaultMirror with a heap under it throws the heap a row down
	static void throwsItems() throws Exception {
		for (String name : new String[] { "VaultTokenDoor", "VaultMirror" }) {
			world();
			Mob m = place(make(name), cell(5, 5));
			Heap h = new Heap();
			h.pos = cell(5, 5);
			h.drop(new com.shatteredpixel.shatteredpixeldungeon.items.quest.DwarfToken());
			Dungeon.level.heaps.put(h.pos, h);
			call(m, "throwItems", new Class<?>[] {});
			emit("throw " + name + " [" + LOG + "] defense=" + m.defenseSkill(null) + " reset=" + m.reset());
		}
		Actor.clear();
	}

	// ---------------- the boss ----------------

	// the boss at 10,10, made on a generator of its own (it draws its first form and cooldowns), then
	// given the form and HP
	static VaultBossElemental boss(VaultBossElemental.ElementalForm form, int hp) throws Exception {
		Random.pushGenerator(777);
		VaultBossElemental made = new VaultBossElemental();
		Random.popGenerator();
		VaultBossElemental b = (VaultBossElemental) place(made, cell(10, 10));
		setField(b, "form", form);
		b.HP = hp;
		return b;
	}

	static String bossState(VaultBossElemental b) throws Exception {
		float[] fc = (float[]) field(b, "formChances");
		return "HP=" + b.HP + " form=" + b.curForm().name() + " chances=" + f(fc[0]) + "," + f(fc[1]) + "," + f(fc[2])
				+ " env=" + field(b, "envAttackCooldown") + " sp=" + field(b, "spAttackCooldown") + " target="
				+ field(b, "spTargetCell") + " weak=" + field(b, "weakAnnounced");
	}

	//   bossdmg SEED FORM hp=H dmg=D src=S state.. [log] next=N   VaultBossElemental.damage from a rat, the
	//   hero (no weapon) or a wand, at HP that stays in its bracket (a form change asks AttackIndicator and
	//   TargetHealthIndicator, which need the scene)
	static void bossDamage() throws Exception {
		long seed = 61;
		for (VaultBossElemental.ElementalForm form : new VaultBossElemental.ElementalForm[] {
				VaultBossElemental.ElementalForm.FIRE, VaultBossElemental.ElementalForm.FROST,
				VaultBossElemental.ElementalForm.SHOCK }) {
			for (int hp : new int[] { 600, 300 }) {
				for (int dmg : new int[] { 10, 40 }) {
					for (String src : new String[] { "rat", "hero", "wand" }) {
						world();
						VaultBossElemental b = boss(form, hp);
						Object source = src.equals("rat") ? target(cell(9, 10))
								: src.equals("hero") ? Dungeon.hero
								: new com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile();
						Random.pushGenerator(seed++);
						b.damage(dmg, source);
						int next = probe();
						emit("bossdmg " + (seed - 1) + " " + form.name() + " hp=" + hp + " dmg=" + dmg + " src=" + src + " "
								+ bossState(b) + " [" + LOG + "] next=" + next);
					}
				}
			}
		}
		Actor.clear();
	}

	// the hero's weapon for a record: none, a thrown knife in flight (belongings.thrownWeapon, as
	// Hero.shoot sets it before the hit) or a shortsword in hand
	static void arm(String wep) {
		Dungeon.hero.belongings.thrownWeapon = null;
		Dungeon.hero.belongings.weapon = null;
		if (wep.equals("thrown")) {
			Dungeon.hero.belongings.thrownWeapon =
					new com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife();
		} else if (wep.equals("melee")) {
			Dungeon.hero.belongings.weapon = new com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Shortsword();
		}
	}

	//   bosswep SEED FORM hp=H dmg=D wep=W state.. [log] next=N   VaultBossElemental.damage from the hero
	//   with a thrown weapon or a melee weapon (the form-versus-weapon branches), HP kept in its bracket
	static void bossWeaponDamage() throws Exception {
		long seed = 901;
		for (VaultBossElemental.ElementalForm form : new VaultBossElemental.ElementalForm[] {
				VaultBossElemental.ElementalForm.FIRE, VaultBossElemental.ElementalForm.FROST,
				VaultBossElemental.ElementalForm.SHOCK }) {
			for (int dmg : new int[] { 10, 40 }) {
				for (String wep : new String[] { "thrown", "melee" }) {
					world();
					VaultBossElemental b = boss(form, 600);
					arm(wep);
					Random.pushGenerator(seed++);
					b.damage(dmg, Dungeon.hero);
					int next = probe();
					emit("bosswep " + (seed - 1) + " " + form.name() + " hp=600 dmg=" + dmg + " wep=" + wep + " "
							+ bossState(b) + " [" + LOG + "] next=" + next);
				}
			}
		}
		Actor.clear();
	}

	//   bossdef FORM wep=W hero=x,y def=N   VaultBossElemental.defenseSkill(hero), the boss having seen the
	//   hero (not surprised), the hero next to it (11,10) or away (14,10)
	static void bossDefense() throws Exception {
		for (VaultBossElemental.ElementalForm form : new VaultBossElemental.ElementalForm[] {
				VaultBossElemental.ElementalForm.FIRE, VaultBossElemental.ElementalForm.FROST,
				VaultBossElemental.ElementalForm.SHOCK }) {
			for (String wep : new String[] { "none", "thrown", "melee" }) {
				for (int hx : new int[] { 11, 14 }) {
					world();
					VaultBossElemental b = boss(form, 600);
					java.util.Arrays.fill(b.fieldOfView, true);
					setField(b, "enemySeen", true);
					Dungeon.hero.pos = cell(hx, 10);
					arm(wep);
					emit("bossdef " + form.name() + " wep=" + wep + " hero=" + hx + ",10 def=" + b.defenseSkill(Dungeon.hero));
				}
			}
		}
		Actor.clear();
	}

	//   firewall SEED hero=x,y hp=H dir=D cells=.. steps=..|.. heroHP=.. buffs=.. next=N
	//   setupFireWall, then three turns of the wall
	static void fireWalls() throws Exception {
		long seed = 101;
		int[][] heroes = { { 10, 14 }, { 6, 10 }, { 14, 7 }, { 12, 12 }, { 5, 5 }, { 15, 15 } };
		for (int[] hpos : heroes) {
			for (int hp : new int[] { 600, 200 }) {
				world();
				Dungeon.hero.pos = cell(hpos[0], hpos[1]);
				VaultBossElemental b = boss(VaultBossElemental.ElementalForm.FIRE, hp);
				Random.pushGenerator(seed++);
				b.setupFireWall();
				VaultBossElemental.FireWall wall = b.buff(VaultBossElemental.FireWall.class);
				String first = ints((int[]) field(wall, "cells"));
				StringBuilder steps = new StringBuilder();
				for (int i = 0; i < 3; i++) {
					wall.act();
					steps.append(i > 0 ? "|" : "").append(ints((int[]) field(wall, "cells")));
				}
				int next = probe();
				emit("firewall " + (seed - 1) + " hero=" + hpos[0] + "," + hpos[1] + " hp=" + hp + " dir="
						+ field(wall, "direction") + " cells=" + first + " steps=" + steps + " heroHP=" + Dungeon.hero.HP
						+ " buffs=" + buffsOf(Dungeon.hero) + " q=" + Statistics.questScores[3] + " next=" + next);
			}
		}
		Actor.clear();
	}

	//   fireball SEED last=L target=T fire=cells rat=HP buffs next=N   setupFireBall and doFireBall on a rat
	//   at 12,10
	static void fireBalls() throws Exception {
		long seed = 121;
		for (int last : new int[] { cell(11, 10), cell(12, 9), cell(3, 3), -1 }) {
			world();
			VaultBossElemental b = boss(VaultBossElemental.ElementalForm.FIRE, 600);
			Rat r = target(cell(12, 10));
			setField(b, "lastEnemyPos", last);
			Random.pushGenerator(seed++);
			b.setupFireBall(r);
			int t = (int) field(b, "spTargetCell");
			b.doFireBall(t);
			com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob fire = Dungeon.level.blobs
					.get(com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Fire.class);
			ArrayList<Integer> fc = new ArrayList<>();
			for (int i = 0; i < Dungeon.level.length(); i++) if (fire != null && fire.cur[i] > 0) fc.add(i);
			int next = probe();
			emit("fireball " + (seed - 1) + " last=" + last + " target=" + t + " fire=" + sorted(fc) + " rat=" + r.HP
					+ " buffs=" + buffsOf(r) + " next=" + next);
		}
		Actor.clear();
	}

	//   vcells start dist dx dy furthest=F cells=..   FrostVortex's getFurthestValid and getCells
	@SuppressWarnings("unchecked")
	static void vortexCells() throws Exception {
		int[] walls = { cell(12, 12), cell(8, 6), cell(7, 7) };
		world(walls);
		VaultBossElemental.FrostVortex v = new VaultBossElemental.FrostVortex();
		for (int start : new int[] { cell(10, 10), cell(3, 4), cell(17, 15), cell(11, 11) }) {
			for (int dist : new int[] { 0, 2, 3, 4, -5 }) {
				for (int[] d : new int[][] { { -1, -1 }, { -1, 1 }, { 1, 1 }, { 1, -1 } }) {
					Object far = call(v, "getFurthestValid", new Class<?>[] { int.class, int.class, int.class }, start, d[0],
							d[1]);
					HashSet<Integer> cells = (HashSet<Integer>) call(v, "getCells",
							new Class<?>[] { int.class, int.class, int.class, int.class }, start, dist, d[0], d[1]);
					emit("vcells " + start + " " + dist + " " + d[0] + " " + d[1] + " furthest=" + far + " cells="
							+ sorted(cells));
				}
			}
		}
		Actor.clear();
	}

	//   vortex SEED hero=x,y hp=H steps=distance:full:alt/.. heroHP buffs next=N   setupFrostVortex at the hero
	//   and its turns until it ends (at most 8)
	static void vortexes() throws Exception {
		long seed = 141;
		for (int[] hpos : new int[][] { { 10, 13 }, { 4, 15 } }) {
			for (int hp : new int[] { 600, 200 }) {
				world();
				Dungeon.hero.pos = cell(hpos[0], hpos[1]);
				VaultBossElemental b = boss(VaultBossElemental.ElementalForm.FROST, hp);
				Random.pushGenerator(seed++);
				b.setupFrostVortex();
				VaultBossElemental.FrostVortex v = b.buff(VaultBossElemental.FrostVortex.class);
				StringBuilder steps = new StringBuilder();
				for (int i = 0; i < 8 && v.target != null; i++) {
					v.act();
					steps.append(i > 0 ? "/" : "").append(field(v, "distance")).append(':').append(field(v, "fullVortex"))
							.append(':').append(field(v, "altDirection"));
				}
				int next = probe();
				emit("vortex " + (seed - 1) + " hero=" + hpos[0] + "," + hpos[1] + " hp=" + hp + " steps=" + steps
						+ " heroHP=" + Dungeon.hero.HP + " buffs=" + buffsOf(Dungeon.hero) + " q=" + Statistics.questScores[3]
						+ " next=" + next);
			}
		}
		Actor.clear();
	}

	//   chase SEED hp=H hero=x,y chases=cur:mid:end:dir/..;.. heroHP buffs next=N   setupLightningChase and
	//   six turns of each bolt
	static void chases() throws Exception {
		long seed = 161;
		for (int[] hpos : new int[][] { { 3, 16 }, { 16, 4 }, { 10, 17 } }) {
			for (int hp : new int[] { 600, 200 }) {
				world();
				Dungeon.hero.pos = cell(hpos[0], hpos[1]);
				VaultBossElemental b = boss(VaultBossElemental.ElementalForm.SHOCK, hp);
				Random.pushGenerator(seed++);
				b.setupLightningChase();
				StringBuilder s = new StringBuilder();
				// in the order they were added (buffs(Class) is a HashSet, in identity-hash order)
				ArrayList<VaultBossElemental.LightningChase> chases = new ArrayList<>();
				for (Buff x : b.buffs()) if (x instanceof VaultBossElemental.LightningChase) chases.add((VaultBossElemental.LightningChase) x);
				for (VaultBossElemental.LightningChase c : chases) {
					if (s.length() > 0) s.append(';');
					for (int i = 0; i < 6 && c.target != null; i++) {
						c.act();
						s.append(i > 0 ? "/" : "").append(field(c, "curCell")).append(':').append(field(c, "midCell"))
								.append(':').append(field(c, "endCell")).append(':').append(f((Float) field(c, "direction")));
					}
				}
				int next = probe();
				emit("chase " + (seed - 1) + " hp=" + hp + " hero=" + hpos[0] + "," + hpos[1] + " chases=" + s
						+ " heroHP=" + Dungeon.hero.HP + " buffs=" + buffsOf(Dungeon.hero) + " q=" + Statistics.questScores[3]
						+ " next=" + next);
			}
		}
		Actor.clear();
	}

	//   cone SEED enemy=x,y target=T start=S cells=.. steps=dist:cells/.. rat=HP buffs next=N
	//   setupFrostCone and doFrostCone on a rat, then the cone's turns (at most 6)
	@SuppressWarnings("unchecked")
	static void cones() throws Exception {
		long seed = 181;
		for (int[] epos : new int[][] { { 13, 12 }, { 10, 4 }, { 4, 9 } }) {
			world();
			VaultBossElemental b = boss(VaultBossElemental.ElementalForm.FROST, 600);
			Rat r = target(cell(epos[0], epos[1]));
			Random.pushGenerator(seed++);
			b.setupFrostCone(r);
			int t = (int) field(b, "spTargetCell");
			b.doFrostCone(t);
			VaultBossElemental.FrostCone c = b.buff(VaultBossElemental.FrostCone.class);
			String first = sorted((HashSet<Integer>) field(c, "cells"));
			StringBuilder steps = new StringBuilder();
			for (int i = 0; i < 6 && c.target != null; i++) {
				c.act();
				String cells = sorted((HashSet<Integer>) field(c, "cells"));
				steps.append(i > 0 ? "/" : "").append(field(c, "distance")).append(':').append(cells);
			}
			int next = probe();
			emit("cone " + (seed - 1) + " enemy=" + epos[0] + "," + epos[1] + " target=" + t + " start="
					+ field(c, "startPos") + " cells=" + first + " steps=" + steps + " rat=" + r.HP + " buffs=" + buffsOf(r)
					+ " next=" + next);
		}
		Actor.clear();
	}

	//   bolt SEED enemy=x,y ofs=O target=T next=N   setupLightningBolt on a rat
	static void bolts() throws Exception {
		long seed = 201;
		for (int[] epos : new int[][] { { 13, 12 }, { 10, 4 }, { 4, 9 }, { 15, 15 } }) {
			world();
			VaultBossElemental b = boss(VaultBossElemental.ElementalForm.SHOCK, 600);
			Rat r = target(cell(epos[0], epos[1]));
			Random.pushGenerator(seed++);
			b.setupLightningBolt(r);
			int next = probe();
			emit("bolt " + (seed - 1) + " enemy=" + epos[0] + "," + epos[1] + " ofs=" + field(b, "lightningOfs")
					+ " target=" + field(b, "spTargetCell") + " next=" + next);
		}
		Actor.clear();
	}

	// ---------------- the devices ----------------

	//   sentry SEED cfg=C hero=x,y steps=HP:q:free:cur:idx:recent/.. next=N   eight turns of a VaultSentry
	//   at 10,10 (the cross room's sentry, or the circle room's with a warning), the hero in sight with one
	//   hazard freebie
	static void sentries() throws Exception {
		long seed = 221;
		for (int c = 0; c < 2; c++) {
			for (int[] hpos : new int[][] { { 12, 10 }, { 10, 7 }, { 12, 12 } }) {
				world();
				java.util.Arrays.fill(Dungeon.level.heroFOV, true);
				Dungeon.hero.pos = cell(hpos[0], hpos[1]);
				Dungeon.hero.alignment = Char.Alignment.ALLY;
				Imp.Quest.hazardFreebies = 1;
				VaultSentry s = (VaultSentry) place(new VaultSentry(), cell(10, 10));
				int w = W;
				if (c == 0) {
					s.scanLength = 4;
					s.scanWidth = 90;
					s.afterScanCooldown = 3;
					s.scanDirs = new int[][] { { s.pos - 1 }, { s.pos - w }, { s.pos + 1 }, { s.pos + w } };
				} else {
					s.scanLength = 4.49f;
					s.scanWidth = 45f;
					s.afterScanCooldown = 2;
					s.giveWarning = true;
					s.scanDirs = new int[][] { { s.pos - 2, s.pos + 2 }, { s.pos - 2 - w, s.pos + 2 + w },
							{ s.pos - 2 - 2 * w, s.pos + 2 + 2 * w }, { s.pos - 1 - 2 * w, s.pos + 1 + 2 * w } };
				}
				Random.pushGenerator(seed++);
				StringBuilder steps = new StringBuilder();
				for (int i = 0; i < 8; i++) {
					call(s, "act", new Class<?>[] {});
					@SuppressWarnings("unchecked")
					ArrayList<Integer> recent = (ArrayList<Integer>) field(s, "recentZaps");
					steps.append(i > 0 ? "/" : "").append(Dungeon.hero.HP).append(':').append(Statistics.questScores[3])
							.append(':').append(Imp.Quest.hazardFreebies).append(':').append(s.curCooldown).append(':')
							.append(s.scanDirIdx).append(':').append(recent.size());
				}
				int next = probe();
				emit("sentry " + (seed - 1) + " cfg=" + c + " hero=" + hpos[0] + "," + hpos[1] + " steps=" + steps
						+ " next=" + next);
			}
		}
		Actor.clear();
	}

	//   sentryrepeat SEED hero=x,y steps=HP:q:free:cur:idx:recent/.. bundle=JSON after=HP:..:recent/.. next=N
	//   a VaultSentry at 10,10 scanning east every turn (the default cooldown of 1), the hero in the cone
	//   each turn, so every zap after the first is a repeat zap; after four turns the sentry is saved,
	//   read back from the bundle's text into a new sentry that takes its place, and four more turns run
	static void sentryRepeats() throws Exception {
		long seed = 261;
		for (int[] hpos : new int[][] { { 12, 10 }, { 11, 10 } }) {
			world();
			java.util.Arrays.fill(Dungeon.level.heroFOV, true);
			Dungeon.hero.pos = cell(hpos[0], hpos[1]);
			Dungeon.hero.alignment = Char.Alignment.ALLY;
			VaultSentry s = (VaultSentry) place(new VaultSentry(), cell(10, 10));
			s.scanLength = 4;
			s.scanWidth = 90;
			s.scanDirs = new int[][] { { s.pos + 1 } };
			Random.pushGenerator(seed++);
			StringBuilder steps = new StringBuilder();
			for (int i = 0; i < 4; i++) {
				call(s, "act", new Class<?>[] {});
				steps.append(i > 0 ? "/" : "").append(sentryStep(s));
			}
			Bundle saved = new Bundle();
			s.storeInBundle(saved);
			String text = saved.toString();
			Bundle read = Bundle.read(new java.io.ByteArrayInputStream(text.getBytes(StandardCharsets.UTF_8)));
			VaultSentry back = new VaultSentry();
			back.restoreFromBundle(read);
			Actor.remove(s);
			Dungeon.level.mobs.remove(s);
			place(back, s.pos);
			StringBuilder after = new StringBuilder();
			for (int i = 0; i < 4; i++) {
				call(back, "act", new Class<?>[] {});
				after.append(i > 0 ? "/" : "").append(sentryStep(back));
			}
			int next = probe();
			emit("sentryrepeat " + (seed - 1) + " hero=" + hpos[0] + "," + hpos[1] + " steps=" + steps + " after=" + after
					+ " next=" + next + " bundle=" + text);
		}
		Actor.clear();
	}

	static String sentryStep(VaultSentry s) throws Exception {
		@SuppressWarnings("unchecked")
		ArrayList<Integer> recent = (ArrayList<Integer>) field(s, "recentZaps");
		StringBuilder ids = new StringBuilder();
		for (int id : recent) ids.append(ids.length() > 0 ? "," : "").append(id == Dungeon.hero.id() ? "hero" : "other");
		return Dungeon.hero.HP + ":" + Statistics.questScores[3] + ":" + Imp.Quest.hazardFreebies + ":" + s.curCooldown
				+ ":" + s.scanDirIdx + ":" + (ids.length() == 0 ? "-" : ids);
	}

	//   laser SEED shots=S hero=x,y steps=HP:q:cur:idx:fired/.. next=N   six turns of a VaultLaser at 10,3
	//   firing down (cooldown 3, first shot in 2), the hero out of sight with no freebie
	static void lasers() throws Exception {
		long seed = 241;
		for (int shots : new int[] { 1, 2 }) {
			for (int[] hpos : new int[][] { { 10, 8 }, { 11, 8 } }) {
				world();
				Dungeon.hero.pos = cell(hpos[0], hpos[1]);
				Dungeon.hero.alignment = Char.Alignment.ALLY;
				VaultLaser l = (VaultLaser) place(new VaultLaser(), cell(10, 3));
				l.laserDirs = new int[] { cell(10, 4), cell(11, 4) };
				l.afterShotCooldown = 3;
				l.curCooldown = 2;
				l.shotsAfterCooldown = shots;
				Random.pushGenerator(seed++);
				StringBuilder steps = new StringBuilder();
				for (int i = 0; i < 6; i++) {
					call(l, "act", new Class<?>[] {});
					steps.append(i > 0 ? "/" : "").append(Dungeon.hero.HP).append(':').append(Statistics.questScores[3])
							.append(':').append(l.curCooldown).append(':').append(l.laserDirIdx).append(':')
							.append(field(l, "shotsFired"));
				}
				int next = probe();
				emit("laser " + (seed - 1) + " shots=" + shots + " hero=" + hpos[0] + "," + hpos[1] + " steps=" + steps
						+ " next=" + next);
			}
		}
		Actor.clear();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("vault-mobs-oracle-profile");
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
			Dungeon.depth = 18;
			world();

			constructors();
			rolls();
			restores();
			elementalRandoms();
			mirrors();
			spirits();
			shamans();
			throwsItems();
			bossDamage();
			fireWalls();
			fireBalls();
			vortexCells();
			vortexes();
			chases();
			cones();
			bolts();
			sentries();
			lasers();
			bossWeaponDamage();
			bossDefense();
			sentryRepeats();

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
