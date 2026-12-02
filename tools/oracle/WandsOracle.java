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
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.effects.Pushing;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.*;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MagesStaff;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.mechanics.Ballistica;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundlable;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import com.watabou.utils.SparseArray;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.*;

// Prints what the original gives for the wands, for tests/spec/wands.spec.luau. The original is the
// build of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-wands.sh > tests/fixtures/wands.txt
// Lines are tab-separated; text has its backslashes, tabs and newlines escaped; floats are
// Float.toString. A Warrior with nothing on it is Dungeon.hero (Regrowth's and Transfusion's texts read
// him), except in the T group, where a Mage or Cleric with a subclass and talents is.
//   W   per wand and level 0-3, unidentified then identified: charges, value, status, name, info,
//       min/max (DamageWand), the upgradeStat texts; cursed and known: value and info
//   WB  the wand's save; WR the save restored into a new wand under a seed and saved again
//   U   upgrade()/degrade() sequences of cursed wands under seeds (the curse lifts on Int(3) == 0)
//   R   Wand.random() under seeds: level, cursed, charges, the generator's next int
//   D   DamageWand.damageRoll(lvl) under seeds, with and without WandEmpower
//   F   Fireblast's and Regrowth's charges per cast, min and max by current charges
//   C   Wand.Charger turn by turn on the hero: charges, partial charge, cooldown
//   Z   a zap on a test level: Ballistica, tryToZap, fx then onZap, the pushes, the state after
//   K   CursedWand's effect draws and effects on the same level
//   P   the nested classes: Ward, EarthGuardian, Lotus, RockArmor, MagicCharge, Dewcatcher, Seedpod;
//       PWU a ward right after each upgrade, PWH a tier-3 ward's heal rolls
//   H   onHit through a MagesStaff
//   T   the hero's subclass and talents: TP wandProc (Warlock, Sunray), TB buffedLvl (Desperate Power,
//       ScrollEmpower, Degrade), TC the Charger with Light Reading, TU wandUsed (Scholar's Intuition,
//       Excess Charge, Empowered Strike, Lingering Magic, Cleanse, ScrollEmpower, MagicCharge)
// Headless there is no scene. View calls that need one (CellEmitter asks GameScene for an emitter)
// would stop the logic, and some view code draws from the game's generator (Emitter.start's first
// delay, Lightning.Arc's bolt), which the port's view stand-in does not. So every sprite here has a
// parent group that makes no MagicMissile (fx throws before the missile, the bolt never arrives and
// the oracle calls onZap itself), the sprites' emitters start nothing, and stubs-wands holds view
// stubs for CellEmitter and Lightning that draw nothing; the game logic is the original's, unchanged.
// GameScene's cell selector is set (Hero.interrupt resets its keys). Pushing actors are run after a
// zap in the order of their chars' ids, as their animations would end.
public class WandsOracle {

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
		return c.getName().replaceAll(".*\\.", "");
	}

	// an exception's class and where the original threw it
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

	static final Class<?>[] WANDS = { WandOfMagicMissile.class, WandOfLightning.class, WandOfDisintegration.class,
			WandOfFireblast.class, WandOfCorrosion.class, WandOfBlastWave.class, WandOfLivingEarth.class,
			WandOfFrost.class, WandOfPrismaticLight.class, WandOfWarding.class, WandOfTransfusion.class,
			WandOfCorruption.class, WandOfRegrowth.class };

	static Wand make(Class<?> c) throws Exception {
		return (Wand) c.getDeclaredConstructor().newInstance();
	}

	static Hero newHero() {
		Hero h = new Hero();
		h.heroClass = HeroClass.WARRIOR;
		Dungeon.hero = h;
		return h;
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("wands-oracle-profile");
		// GLog also prints each line to standard output: only the fixture goes there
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
			Dungeon.challenges = 0;
			Dungeon.depth = 3;
			// GameScene.cellSelector: a game with no scene up, a selector with no keys held (Hero.interrupt)
			Field sel = com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			Field uf = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			uf.setAccessible(true);
			sel.set(null, ((sun.misc.Unsafe) uf.get(null))
					.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector.class));

			wands();
			draws();
			chargers();
			zaps();
			cursed();
			nested();
			hits();
			talents();

			OutputStream o = real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	// ---------- W, WB, WR: stats, texts and saves ----------

	static void wands() throws Exception {
		newHero();
		for (Class<?> c : WANDS) {
			for (int lvl = 0; lvl <= 3; lvl++) {
				for (int known = 0; known <= 1; known++) {
					Wand w = make(c);
					w.level(lvl);
					if (known == 1) w.identify();
					String mn = "-", mx = "-";
					if (w instanceof DamageWand) {
						mn = Integer.toString(((DamageWand) w).min());
						mx = Integer.toString(((DamageWand) w).max());
					}
					line("W", simple(c), lvl, known, w.maxCharges, w.curCharges, w.initialCharges(), w.value(),
							w.status(), w.name(), w.info(), mn, mx, w.upgradeStat1(lvl), w.upgradeStat2(lvl),
							w.upgradeStat3(lvl), w.isIdentified(), w.actions(Dungeon.hero).size());
					if (known == 1) {
						w.cursed = true;
						line("WC", simple(c), lvl, w.value(), w.info());
						w.cursed = false;
						w.curCharges = Math.max(0, w.curCharges - 1);
						w.partialCharge = 0.375f;
						w.curseInfusionBonus = lvl == 2;
						w.cursed = lvl == 2;
						w.resinBonus = lvl == 3 ? 2 : 0;
						Bundle b = new Bundle();
						b.put("item", w);
						line("WB", simple(c), lvl, w.level(), w.maxCharges, w.curCharges, w.value(), w.name(),
								b.toString());
						Random.pushGenerator(lvl * 101L + 7);
						Wand r = (Wand) b.get("item");
						Bundle b2 = new Bundle();
						b2.put("item", r);
						line("WR", simple(c), lvl, r.level(), r.maxCharges, r.curCharges, Float.toString(r.partialCharge),
								r.cursed, b2.toString(), Random.Int());
						Random.popGenerator();
					}
				}
			}
		}
		Dungeon.hero = null;
	}

	// ---------- U, R, D, F: the draws ----------

	static void draws() throws Exception {
		newHero();
		for (int seed = 1; seed <= 40; seed++) {
			Class<?> c = WANDS[seed % WANDS.length];
			Random.pushGenerator(seed * 17L);
			Wand w = make(c);
			w.level(seed % 3);
			w.cursed = true;
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 4; i++) {
				if (i < 3) w.upgrade();
				else w.degrade();
				s.append(i > 0 ? ";" : "").append(w.level()).append(',').append(w.cursed).append(',')
						.append(w.curCharges).append(',').append(w.maxCharges);
			}
			line("U", seed, simple(c), s, Random.Int());
			Random.popGenerator();
		}

		for (int seed = 1; seed <= 260; seed++) {
			Class<?> c = WANDS[seed % WANDS.length];
			Random.pushGenerator(seed);
			Wand w = make(c);
			w.random();
			line("R", seed, simple(c), w.level(), w.cursed, w.curCharges, w.maxCharges, Random.Int());
			Random.popGenerator();
		}

		for (Class<?> c : WANDS) {
			if (!DamageWand.class.isAssignableFrom(c)) continue;
			for (int lvl = 0; lvl <= 5; lvl++) {
				for (int seed = 1; seed <= 4; seed++) {
					Hero h = newHero();
					DamageWand w = (DamageWand) make(c);
					Random.pushGenerator(seed * 1000L + lvl);
					StringBuilder s = new StringBuilder();
					for (int i = 0; i < 4; i++) s.append(i > 0 ? "," : "").append(w.damageRoll(lvl));
					WandEmpower emp = Buff.affect(h, WandEmpower.class);
					emp.set(3, 2);
					for (int i = 0; i < 3; i++) {
						s.append(";").append(w.damageRoll(lvl)).append(':').append(emp.left).append(':')
								.append(h.buff(WandEmpower.class) != null);
					}
					line("D", simple(c), lvl, seed, s, Random.Int());
					Random.popGenerator();
				}
			}
		}

		for (Class<?> c : new Class<?>[] { WandOfFireblast.class, WandOfRegrowth.class }) {
			for (int charges = 0; charges <= 10; charges++) {
				Wand w = make(c);
				w.level(8);
				w.identify();
				w.curCharges = charges;
				String mn = "-", mx = "-";
				if (w instanceof DamageWand) {
					mn = Integer.toString(((DamageWand) w).min());
					mx = Integer.toString(((DamageWand) w).max());
				}
				java.lang.reflect.Method cpc = Wand.class.getDeclaredMethod("chargesPerCast");
				cpc.setAccessible(true);
				int per = (int) cpc.invoke(w);
				line("F", simple(c), charges, per, mn, mx, w.statsDesc());
			}
		}
		Dungeon.hero = null;
	}

	// ---------- C: the Charger ----------

	static void chargers() throws Exception {
		for (Class<?> c : new Class<?>[] { WandOfMagicMissile.class, WandOfFrost.class }) {
			for (int lvl : new int[] { 0, 2, 5 }) {
				for (int variant = 0; variant <= 3; variant++) {
					Actor.clear();
					Hero h = newHero();
					Wand w = make(c);
					w.level(lvl);
					w.curCharges = 0;
					if (variant == 2) w.charge(h, 0.85f);
					else w.charge(h);
					if (variant == 1) Buff.affect(h, Recharging.class, 6f);
					if (variant == 3) Buff.affect(h, MagicImmune.class, 5f);
					Wand.Charger ch = (Wand.Charger) field(w, "charger");
					for (int step = 0; step < 70; step++) {
						ch.act();
						line("C", simple(c), lvl, variant, step, w.curCharges, Float.toString(w.partialCharge),
								Float.toString(ch.cooldown()));
					}
					// gainCharge through the charger and through the wand
					w.curCharges = 0;
					w.partialCharge = 0;
					StringBuilder s = new StringBuilder();
					for (int i = 0; i < 8; i++) {
						if (i % 2 == 0) ch.gainCharge(0.7f);
						else w.gainCharge(0.45f, i == 7);
						s.append(i > 0 ? ";" : "").append(w.curCharges).append(',').append(Float.toString(w.partialCharge));
					}
					line("CG", simple(c), lvl, variant, s);
				}
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- the test level, the sprites and the log ----------

	static final int W = 12, H = 10;
	static final StringBuilder LOG = new StringBuilder();

	static void log(String s) {
		if (LOG.length() > 0) LOG.append('|');
		LOG.append(s);
	}

	// a CharSprite that draws nothing: the zaps' effects ask it for emitters and its centre
	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			// effects add themselves to the sprite's parent
			parent = new NoMissileGroup();
		}

		@Override
		public void showAlert() {
		}

		@Override
		public void hideAlert() {
		}

		@Override
		public void showLost() {
		}

		@Override
		public void showInvestigate() {
		}

		@Override
		public void interruptMotion() {
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
		}

		@Override
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public void flash() {
		}

		@Override
		public Emitter emitter() {
			return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet();
		}

		@Override
		public Emitter centerEmitter() {
			return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet();
		}

		@Override
		public Emitter bottomEmitter() {
			return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet();
		}

		@Override
		public PointF center() {
			return new PointF();
		}

		@Override
		public void burst(int color, int n) {
		}

		@Override
		public void die() {
		}

		@Override
		public void place(int cell) {
		}

		@Override
		public void bloodBurstA(PointF from, int damage) {
		}
	}

	// a sprite's parent that makes no MagicMissile: the original's missile starts an emitter, whose
	// first delay is drawn from the game's generator, and the port's missile is the view stand-in
	// until the effects are ported. A bolt is never seen to arrive either way: fx throws here before
	// the missile is made, and the callback is not called (the oracle then calls onZap itself).
	public static class NoMissileGroup extends com.watabou.noosa.Group {
		@Override
		public synchronized com.watabou.noosa.Gizmo recycle(Class<? extends com.watabou.noosa.Gizmo> c) {
			if (com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile.class.isAssignableFrom(c)) {
				throw new IllegalStateException("no missiles headless");
			}
			return super.recycle(c);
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

	// a SewerLevel whose drop() logs what is dropped and gives a heap, off the level, whose sprite logs
	// (Level.drop asks Game.scene(), which there is none of headless)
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

	static int[] MAP;

	// walls around; a wall at x=8 with a door at y=4 and a secret door at y=6; water, grass and a
	// barricade; every cell seen by the hero
	static TestLevel makeLevel() {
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
		l.map[cell(7, 7)] = Terrain.GRASS;
		l.map[cell(3, 8)] = Terrain.EMBERS;
		l.buildFlagMaps();
		l.cleanWalls();
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		l.setRooms(room);
		for (int i = 0; i < l.length(); i++) l.heroFOV[i] = true;
		Dungeon.level = l;
		MAP = l.map.clone();
		return l;
	}

	static final int HERO_POS = 2 + 4 * W;

	static Hero heroOnLevel() {
		Hero h = newHero();
		h.pos = HERO_POS;
		h.sprite = new RecSprite();
		h.fieldOfView = new boolean[Dungeon.level.length()];
		Arrays.fill(h.fieldOfView, true);
		Actor.add(h);
		return h;
	}

	// mob specs "pos:HP:HT:flags": E an enemy rat, A an allied rat, C chilled for 5 turns,
	// K weakened for 5 turns, W a tier-1 ward instead of a rat
	static List<Char> placeMobs(String specs) throws Exception {
		List<Char> out = new ArrayList<>();
		if (specs.equals("-")) return out;
		for (String spec : specs.split(",")) {
			String[] p = spec.split(":");
			Mob m = p[3].contains("W") ? new WandOfWarding.Ward() : new Rat();
			// a ward's sprite is a WardSprite, which the original casts it to: it has none here
			m.pos = Integer.parseInt(p[0]);
			m.HT = Integer.parseInt(p[2]);
			m.HP = Integer.parseInt(p[1]);
			if (p[3].contains("A")) m.alignment = Char.Alignment.ALLY;
			if (!p[3].contains("W")) m.sprite = new RecSprite();
			Dungeon.level.mobs.add(m);
			Actor.add(m);
			if (p[3].contains("C")) Buff.affect(m, Chill.class, 5f);
			if (p[3].contains("K")) Buff.affect(m, Weakness.class, 5f);
			out.add(m);
		}
		return out;
	}

	static String buffs(Char ch, boolean corruption) throws Exception {
		StringBuilder s = new StringBuilder();
		for (Buff b : ch.buffs()) {
			if (s.length() > 0) s.append(';');
			String name = simple(b);
			if (corruption && !(b instanceof Corruption)) {
				Map<?, ?> minor = (Map<?, ?>) field(new WandOfCorruption(), "MINOR_DEBUFFS");
				Map<?, ?> major = (Map<?, ?>) field(new WandOfCorruption(), "MAJOR_DEBUFFS");
				if (minor.containsKey(b.getClass())) {
					name = "MINOR";
				} else if (major.containsKey(b.getClass())) {
					name = "MAJOR";
				}
			}
			s.append(name).append(':').append(Float.toString(b.cooldown()));
			if (b instanceof ShieldBuff) s.append(":s").append(((ShieldBuff) b).shielding());
			if (b instanceof WandOfLivingEarth.RockArmor) s.append(":a").append(field(b, "armor"));
			if (b instanceof Charm) s.append(":o").append(((Charm) b).object == Dungeon.hero.id() ? "hero" : "other");
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static String charLine(Char ch, boolean corruption) throws Exception {
		return simple(ch) + "@" + ch.pos + ":" + ch.HP + "/" + ch.HT + ":" + ch.isAlive() + ":" + ch.alignment.name()
				+ ":" + buffs(ch, corruption);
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
		s.append(" heaps");
		for (int i = 0; i < Dungeon.level.length(); i++) {
			Heap h = Dungeon.level.heaps.get(i);
			if (h != null) {
				s.append(' ').append(i).append('=');
				for (Item it : h.items) s.append(simple(it)).append('x').append(it.quantity()).append('/');
			}
		}
		return s.toString();
	}

	// the Pushing actors a zap left, run in the order of their chars' ids as their animations would end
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
			com.watabou.utils.Callback cb = (com.watabou.utils.Callback) field(p, "callback");
			if (cb != null) cb.call();
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	// ---------- Z: zaps ----------

	// wand, level, current charges, target x,y, mobs (x,y:HP:HT:flags joined by /), zaps in a row
	static final String[] ZAPS = { "MagicMissile 0 3 6,4 6,4:8:8:E 1", "MagicMissile 3 5 6,4 6,4:30:30:E 1",
			"MagicMissile 1 3 6,2 - 1", "Corrosion 0 2 5,4 5,4:20:20:E/6,5:20:20:E 1", "Corrosion 2 4 6,3 - 1",
			"BlastWave 0 2 4,4 4,4:20:20:E/5,5:20:20:E 1", "BlastWave 3 5 5,4 5,4:30:30:E/5,3:30:30:E/6,4:30:30:A 1",
			"Disintegration 0 2 10,4 4,4:20:20:E/6,4:20:20:E 1", "Disintegration 2 4 10,2 4,3:30:30:E/9,2:30:30:E 1",
			"Fireblast 2 1 5,4 5,4:30:30:E 1", "Fireblast 2 4 7,4 5,4:30:30:E/6,3:30:30:E 1",
			"Fireblast 2 10 9,4 5,4:40:40:E/6,5:40:40:E 1", "Fireblast 0 2 2,3 - 1", "Frost 0 2 3,6 3,6:30:30:E 1",
			"Frost 2 4 6,4 6,4:30:30:EC 1", "Lightning 0 2 5,4 5,4:30:30:E/6,4:30:30:E/6,5:30:30:E 1",
			"Lightning 2 4 4,6 4,6:30:30:E/3,6:30:30:E/5,5:30:30:A 1", "PrismaticLight 1 3 10,6 7,6:30:30:E 1",
			"PrismaticLight 0 2 7,2 - 1", "Transfusion 1 3 5,4 5,4:8:8:E 1", "Transfusion 2 4 5,4 5,4:3:8:A 1",
			"Corruption 0 2 5,4 5,4:8:8:E 1", "Corruption 3 5 5,4 5,4:1:8:E 1", "Corruption 0 2 5,4 5,4:4:8:EK 1",
			"LivingEarth 0 2 5,4 5,4:60:60:E 3", "LivingEarth 2 4 6,3 - 2", "Regrowth 0 2 6,4 - 1",
			"Regrowth 3 10 7,6 5,5:30:30:E 1", "Regrowth 1 6 6,7 - 1", "Warding 0 2 5,4 - 1",
			"Warding 2 4 5,4 5,4:8:8:W 1", "Warding 0 2 6,4 6,4:8:8:E 1",
			// Corruption on wounded rats, where the resistance's HP-ratio square decides: at 2/8 a +0 wand
			// corrupts (resist 2.5 < 3), and at 6/8, 7/8, 5/8 and 3/5 the debuff chance is drawn against it
			"Corruption 0 2 5,4 5,4:2:8:E 1", "Corruption 0 2 5,4 5,4:6:8:E 1", "Corruption 0 2 5,4 5,4:7:8:E 1",
			"Corruption 1 3 5,4 5,4:5:8:E 1", "Corruption 0 2 5,4 5,4:3:5:E 1", "Corruption 2 4 5,4 5,4:6:8:E 1" };

	static int xy(String s) {
		String[] p = s.split(",");
		return cell(Integer.parseInt(p[0]), Integer.parseInt(p[1]));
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

	static void zaps() throws Exception {
		makeLevel();
		StringBuilder map = new StringBuilder();
		for (int t : MAP) map.append(map.length() > 0 ? "," : "").append(t);
		line("M", W, H, HERO_POS, map);
		java.lang.reflect.Method tryToZap = Wand.class.getDeclaredMethod("tryToZap", Hero.class, int.class);
		for (int id = 0; id < ZAPS.length; id++) {
			String[] c = ZAPS[id].split(" ");
			for (int seed = 1; seed <= 3; seed++) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = heroOnLevel();
				String mobs = mobSpecs(c[4]);
				List<Char> chars = placeMobs(mobs);
				Wand w = make(Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOf" + c[0]));
				w.level(Integer.parseInt(c[1]));
				w.identify();
				w.curCharges = Integer.parseInt(c[2]);
				w.charge(h);
				int target = xy(c[3]);
				int repeat = Integer.parseInt(c[5]);
				line("Z", id, seed, c[0], c[1], c[2], target, mobs, repeat);
				Random.pushGenerator(seed * 7777L + id);
				Generator.fullReset();
				for (int r = 0; r < repeat; r++) {
					w.setCurrent(h);
					final Ballistica shot = new Ballistica(h.pos, target, w.collisionProperties(target));
					boolean ok = (boolean) tryToZap.invoke(w, h, target);
					String fxExc = "-", zapExc = "-";
					final boolean[] called = { false };
					if (ok) {
						try {
							w.fx(shot, () -> {
								called[0] = true;
								w.onZap(shot);
							});
						} catch (Exception e) {
							fxExc = where(e);
						}
						if (!called[0]) {
							try {
								w.onZap(shot);
							} catch (Exception e) {
								zapExc = where(e);
							}
						}
					}
					StringBuilder path = new StringBuilder();
					for (int p : shot.path) path.append(path.length() > 0 ? "," : "").append(p);
					line("ZB", id, seed, r, shot.collisionPos, shot.dist, path, ok, called[0], fxExc, zapExc);
					line("ZP", id, seed, r, runPushes());
				}
				boolean corruption = c[0].equals("Corruption");
				line("ZC", id, seed, charLine(h, corruption));
				for (Char ch : chars) line("ZC", id, seed, charLine(ch, corruption));
				List<String> extra = new ArrayList<>();
				for (Mob m : Dungeon.level.mobs) {
					if (!chars.contains(m)) extra.add(simple(m) + "@" + m.pos + ":" + m.HP + "/" + m.HT);
				}
				Collections.sort(extra);
				line("ZL", id, seed, levelState(), String.join(",", extra), LOG, Random.Int());
				Random.popGenerator();
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- K: CursedWand ----------

	static final String[] EFFECTS = { "BurnAndFreeze", "SpawnRegrowth", "RandomTeleport", "RandomGas", "Bubbles",
			"RandomWand", "SelfOoze", "RandomPlant", "HealthTransfer", "SummonSheep", "Levitate", "Alarm",
			"CurseEquipment", "SummonMonsters", "FireBall", "ConeOfColors", "MassInvuln", "Petrify", "ForestFire",
			"SpawnGoldenMimic", "HeroShapeShift", "SuperNova", "GravityChaos" };

	static void cursed() throws Exception {
		int target = cell(5, 4);
		for (int seed = 1; seed <= 200; seed++) {
			Actor.clear();
			makeLevel();
			Hero h = heroOnLevel();
			if (seed % 2 == 0) placeMobs(target + ":30:30:E");
			Wand w = make(WANDS[seed % WANDS.length]);
			Ballistica bolt = new Ballistica(h.pos, target, Ballistica.MAGIC_BOLT);
			boolean positive = seed % 4 == 0;
			Random.pushGenerator(seed * 31L);
			String a = simple(CursedWand.randomEffect());
			String b = simple(CursedWand.randomValidEffect(w, h, bolt, positive));
			String c = simple(CursedWand.randomValidEffect(null, h, bolt, positive));
			line("KD", seed, seed % 2 == 0, positive, simple(w), a, b, c, Random.Int());
			Random.popGenerator();
		}

		for (String name : EFFECTS) {
			Class<?> ec = Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.wands.CursedWand$" + name);
			for (int positive = 0; positive <= 1; positive++) {
				for (int seed = 1; seed <= 3; seed++) {
					Actor.clear();
					LOG.setLength(0);
					makeLevel();
					Hero h = heroOnLevel();
					h.HP = 15;
					List<Char> chars = placeMobs(target + ":20:30:E," + cell(6, 5) + ":10:10:A");
					Random.pushGenerator(seed * 4099L + positive);
					Generator.fullReset();
					WandOfMagicMissile origin = new WandOfMagicMissile();
					origin.level(1);
					// the zapper sets the user and the wand before a cursed zap
					origin.setCurrent(h);
					Ballistica bolt = new Ballistica(h.pos, target, Ballistica.MAGIC_BOLT);
					CursedWand.CursedEffect e = (CursedWand.CursedEffect) ec.getDeclaredConstructor().newInstance();
					String ret, exc = "-";
					try {
						ret = Boolean.toString(e.effect(origin, h, bolt, positive == 1));
					} catch (Exception ex) {
						ret = "EXC";
						exc = where(ex);
					}
					line("K", name, positive, seed, ret, exc);
					line("KC", name, positive, seed, charLine(h, false));
					for (Char ch : chars) line("KC", name, positive, seed, charLine(ch, false));
					List<String> extra = new ArrayList<>();
					for (Mob m : Dungeon.level.mobs) {
						if (!chars.contains(m)) extra.add(simple(m) + "@" + m.pos + ":" + m.HP + "/" + m.HT);
					}
					Collections.sort(extra);
					line("KL", name, positive, seed, levelState(), String.join(",", extra), LOG, Random.Int());
					Random.popGenerator();
				}
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- P: the nested classes ----------

	static String bundleOf(Bundlable o) {
		Bundle b = new Bundle();
		b.put("o", o);
		return b.toString();
	}

	static void nested() throws Exception {
		Actor.clear();
		makeLevel();
		Hero h = heroOnLevel();
		for (int lvl : new int[] { 0, 2 }) {
			WandOfWarding.Ward ward = new WandOfWarding.Ward();
			for (int i = 0; i < 6; i++) {
				Random.pushGenerator(lvl * 100L + i);
				StringBuilder s = new StringBuilder();
				int dr = 0;
				for (int k = 0; k < 4; k++) s.append(k > 0 ? "," : "").append(ward.drRoll());
				ward.wandHeal(lvl + 1);
				ward.wandHeal(lvl, 1.7f);
				line("PW", lvl, i, ward.tier, ward.HP, ward.HT, ward.viewDistance, ward.totalZaps, ward.defenseSkill(null),
						ward.name(), ward.description(), s, bundleOf(ward), Random.Int());
				Random.popGenerator();
				ward.totalZaps = i % 3;
				ward.upgrade(lvl + i % 2);
				// the state upgrade() leaves, before the next step's heals refill it (the sentry's HP at
				// tier 3 is read from totalZaps)
				line("PWU", lvl, i, ward.tier, ward.HP, ward.HT, ward.viewDistance, ward.totalZaps);
			}
		}

		// a ward at tier 3 with many zaps taken, healed by IntRange(1, 2) rolls scaled and rounded
		for (int seed = 1; seed <= 8; seed++) {
			WandOfWarding.Ward ward = new WandOfWarding.Ward();
			ward.upgrade(0);
			ward.upgrade(0);
			ward.totalZaps = 9;
			Random.pushGenerator(seed * 41L);
			StringBuilder s = new StringBuilder();
			for (float f : new float[] { 1f, 1.7f, 0.4f, 2.5f }) {
				ward.wandHeal(1, f);
				s.append(s.length() > 0 ? "," : "").append(ward.totalZaps);
			}
			line("PWH", seed, ward.tier, ward.HP, ward.HT, s, Random.Int());
			Random.popGenerator();
		}

		java.lang.reflect.Method setLevel = WandOfRegrowth.Lotus.class.getDeclaredMethod("setLevel", int.class);
		setLevel.setAccessible(true);
		for (int lvl : new int[] { 0, 3, 7 }) {
			WandOfRegrowth.Lotus lotus = new WandOfRegrowth.Lotus();
			lotus.pos = cell(5, 5);
			setLevel.invoke(lotus, lvl);
			line("PL", lvl, lotus.HP, lotus.HT, Float.toString(lotus.seedPreservation()), lotus.inRange(cell(7, 5)),
					lotus.inRange(cell(9, 8)), lotus.description(), bundleOf(lotus));
		}

		for (int lvl : new int[] { 0, 3 }) {
			WandOfLivingEarth.EarthGuardian g = new WandOfLivingEarth.EarthGuardian();
			StringBuilder s = new StringBuilder();
			for (int add : new int[] { 5, 30, 7 }) {
				g.setInfo(h, lvl, add);
				s.append(g.HP).append('/').append(g.HT).append(':').append(g.attackSkill(null)).append(';');
			}
			g.setInfo(h, lvl + 2, 4);
			s.append(g.HP).append('/').append(g.HT);
			Random.pushGenerator(lvl + 55L);
			StringBuilder r = new StringBuilder();
			for (int k = 0; k < 5; k++) r.append(g.damageRoll()).append(':').append(g.drRoll()).append(',');
			line("PG", lvl, s, r, g.description(), bundleOf(g), Random.Int());
			Random.popGenerator();
		}

		java.lang.reflect.Method addArmor = WandOfLivingEarth.RockArmor.class.getDeclaredMethod("addArmor", int.class,
				int.class);
		addArmor.setAccessible(true);
		for (int lvl : new int[] { 0, 2 }) {
			Actor.clear();
			Hero h2 = heroOnLevel();
			WandOfLivingEarth.RockArmor ra = Buff.affect(h2, WandOfLivingEarth.RockArmor.class);
			StringBuilder s = new StringBuilder();
			addArmor.invoke(ra, lvl, 6);
			s.append(field(ra, "armor")).append(':').append(ra.desc()).append(':').append(ra.iconTextDisplay())
					.append(':').append(Float.toString(ra.iconFadePercent())).append(';');
			addArmor.invoke(ra, lvl, 40);
			s.append(field(ra, "armor")).append(';');
			for (int dmg : new int[] { 7, 4, 9, 20, 3 }) {
				s.append(ra.absorb(dmg)).append(':').append(field(ra, "armor")).append(':')
						.append(h2.buff(WandOfLivingEarth.RockArmor.class) != null).append(';');
			}
			line("PR", lvl, s, bundleOf(ra));
		}

		Actor.clear();
		h = heroOnLevel();
		for (int lvl : new int[] { 1, 3, 2 }) {
			Wand w = make(WandOfFrost.class);
			w.level(lvl);
			WandOfMagicMissile.MagicCharge mc = Buff.prolong(h, WandOfMagicMissile.MagicCharge.class,
					WandOfMagicMissile.MagicCharge.DURATION);
			mc.setup(w);
			line("PM", lvl, mc.level(), mc.desc(), Float.toString(mc.iconFadePercent()), mc.wandJustApplied() == w,
					mc.wandJustApplied() == null);
		}

		for (Class<?> pc : new Class<?>[] { WandOfRegrowth.Dewcatcher.class, WandOfRegrowth.Seedpod.class }) {
			for (int seed = 1; seed <= 4; seed++) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				heroOnLevel();
				Random.pushGenerator(seed * 313L);
				Generator.fullReset();
				Plant p = (Plant) pc.getDeclaredConstructor().newInstance();
				p.pos = seed == 4 ? cell(7, 4) : cell(5, 5);
				if (seed == 3) {
					Heap gold = new Heap();
					gold.pos = cell(6, 5);
					gold.items.add(new com.shatteredpixel.shatteredpixeldungeon.items.Gold(5));
					Dungeon.level.heaps.put(gold.pos, gold);
				}
				LOG.setLength(0);
				p.activate(null);
				line("PP", simple(pc), seed, p.name(), p.desc(), LOG, levelState(), Random.Int());
				Random.popGenerator();
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- T: the hero's class, subclass and talents ----------

	// the hero made the class and subclass named, with the talents "NAME=points,..." put into one tier
	static Hero withTalents(Hero h, String cls, String sub, String talents) {
		h.heroClass = HeroClass.valueOf(cls);
		h.subClass = HeroSubClass.valueOf(sub);
		h.talents.clear();
		LinkedHashMap<Talent, Integer> tier = new LinkedHashMap<>();
		if (!talents.equals("-")) {
			for (String t : talents.split(",")) {
				String[] p = t.split("=");
				tier.put(Talent.valueOf(p[0]), Integer.parseInt(p[1]));
			}
		}
		h.talents.add(tier);
		return h;
	}

	// wandProc(target, wandLevel, chargesUsed): class, subclass, talents, wand level, charges used,
	// target (E an enemy rat, A an allied rat, H the hero)
	static final String[] PROCS = { "MAGE WARLOCK - 0 1 E", "MAGE WARLOCK - 3 1 E", "MAGE WARLOCK - 10 2 E",
			"MAGE WARLOCK - 2 1 H", "MAGE WARLOCK - 1 3 A", "MAGE NONE SUNRAY=1 0 1 E", "MAGE NONE SUNRAY=2 2 1 E",
			"MAGE NONE SUNRAY=2 2 1 A", "CLERIC NONE SUNRAY=2 2 1 E", "MAGE WARLOCK SUNRAY=1 4 1 E",
			"MAGE NONE - 2 1 E" };

	// wandUsed(): class, talents, wand level, flags, uses. U unidentified, S inside a staff (not in the
	// belongings), B in the backpack, N weakened and poisoned before each use, E ScrollEmpower with 2
	// uses left, M a MagicCharge from another wand two levels up. Each use prints the wand's charges,
	// whether it is identified, its uses to ID, the exception if any and the hero's buff count.
	static final String[] USES = { "MAGE - 1 UB 3", "MAGE SCHOLARS_INTUITION=1 1 UB 3",
			"MAGE SCHOLARS_INTUITION=2 1 UB 1", "MAGE EXCESS_CHARGE=2 2 S 2", "MAGE EXCESS_CHARGE=1 3 B 1",
			"MAGE EMPOWERED_STRIKE=1,LINGERING_MAGIC=2 1 S 1", "MAGE EMPOWERED_STRIKE=1,LINGERING_MAGIC=2 1 B 1",
			"MAGE CLEANSE=3 1 BN 8", "MAGE CLEANSE=1 1 BN 8", "CLERIC CLEANSE=3 1 BN 2",
			"MAGE CLEANSE=2 1 BN 8", "MAGE - 1 BE 3",
			"MAGE - 1 BM 1", "MAGE - 1 BEM 2" };

	static void talents() throws Exception {
		java.lang.reflect.Method proc = Wand.class.getDeclaredMethod("wandProc", Char.class, int.class, int.class);
		proc.setAccessible(true);
		for (int id = 0; id < PROCS.length; id++) {
			String[] c = PROCS[id].split(" ");
			for (int seed = 1; seed <= 6; seed++) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = withTalents(heroOnLevel(), c[0], c[1], c[2]);
				Char t = c[5].equals("H") ? h : placeMobs(cell(5, 4) + ":20:20:" + c[5]).get(0);
				Random.pushGenerator(seed * 31L + id);
				proc.invoke(null, t, Integer.parseInt(c[3]), Integer.parseInt(c[4]));
				line("TP", id, seed, PROCS[id], charLine(t, false), charLine(h, false), LOG, Random.Int());
				Random.popGenerator();
			}
		}

		// buffedLvl() by level, Desperate Power and current charges; per flag set (1 ScrollEmpower,
		// 2 Degrade, 4 in the backpack)
		for (int lvl : new int[] { 0, 3, 6 }) {
			for (int desp = 0; desp <= 2; desp++) {
				for (int cur = 1; cur <= 2; cur++) {
					StringBuilder s = new StringBuilder();
					for (int flags = 0; flags < 8; flags++) {
						Actor.clear();
						Hero h = withTalents(newHero(), "MAGE", "NONE", desp > 0 ? "DESPERATE_POWER=" + desp : "-");
						Wand w = make(WandOfFrost.class);
						w.level(lvl);
						w.charge(h);
						w.curCharges = cur;
						if ((flags & 1) != 0) Buff.affect(h, ScrollEmpower.class).reset(2);
						if ((flags & 2) != 0) Buff.affect(h, Degrade.class, 10f);
						if ((flags & 4) != 0) h.belongings.backpack.items.add(w);
						s.append(flags > 0 ? "," : "").append(w.buffedLvl());
					}
					line("TB", lvl, desp, cur, s);
				}
			}
		}

		// the Charger with Light Reading, which a Cleric does not get
		for (String cls : new String[] { "MAGE", "CLERIC" }) {
			for (int pts = 0; pts <= 3; pts++) {
				Actor.clear();
				Hero h = withTalents(newHero(), cls, "NONE", pts > 0 ? "LIGHT_READING=" + pts : "-");
				Wand w = make(WandOfFrost.class);
				w.level(2);
				w.curCharges = 0;
				w.charge(h);
				Wand.Charger ch = (Wand.Charger) field(w, "charger");
				StringBuilder s = new StringBuilder();
				for (int step = 1; step <= 40; step++) {
					ch.act();
					if (step % 5 == 0) {
						s.append(s.length() > 0 ? ";" : "").append(w.curCharges).append(',')
								.append(Float.toString(w.partialCharge));
					}
				}
				line("TC", cls, pts, s);
			}
		}

		Field curUser = Item.class.getDeclaredField("curUser");
		curUser.setAccessible(true);
		for (int id = 0; id < USES.length; id++) {
			String[] c = USES[id].split(" ");
			String flags = c[3];
			for (int seed = 1; seed <= 3; seed++) {
				Actor.clear();
				LOG.setLength(0);
				makeLevel();
				Hero h = withTalents(heroOnLevel(), c[0], "NONE", c[1]);
				curUser.set(null, h);
				Wand w = make(WandOfFrost.class);
				w.level(Integer.parseInt(c[2]));
				if (!flags.contains("U")) w.identify();
				w.charge(h);
				w.curCharges = w.maxCharges;
				if (flags.contains("B")) h.belongings.backpack.items.add(w);
				if (flags.contains("E")) Buff.affect(h, ScrollEmpower.class).reset(2);
				if (flags.contains("M")) {
					Wand mm = make(WandOfMagicMissile.class);
					mm.level(Integer.parseInt(c[2]) + 2);
					Buff.prolong(h, WandOfMagicMissile.MagicCharge.class, WandOfMagicMissile.MagicCharge.DURATION)
							.setup(mm);
				}
				Random.pushGenerator(seed * 97L + id);
				StringBuilder s = new StringBuilder();
				for (int u = 0; u < Integer.parseInt(c[4]); u++) {
					String exc = "-";
					if (flags.contains("N")) {
						Buff.affect(h, Weakness.class, 5f);
						Buff.affect(h, Poison.class).set(5f);
					}
					try {
						w.wandUsed();
					} catch (Exception e) {
						exc = where(e);
					}
					s.append(u > 0 ? ";" : "").append(w.curCharges).append(',').append(w.isIdentified()).append(',')
							.append(Float.toString((Float) field(w, "usesLeftToID"))).append(',')
							.append(Float.toString((Float) field(w, "availableUsesToID"))).append(',').append(exc).append(',')
							.append(h.buffs().size());
				}
				line("TU", id, seed, USES[id], s, charLine(h, false), Float.toString(h.cooldown()), LOG, Random.Int());
				Random.popGenerator();
			}
		}
		curUser.set(null, null);
		Actor.clear();
		Dungeon.hero = null;
	}

	// ---------- H: onHit through a staff ----------

	static final String[] HITS = { "MagicMissile", "Corrosion", "Corruption", "Lightning", "Frost", "BlastWave",
			"PrismaticLight", "Transfusion", "LivingEarth", "Regrowth", "Fireblast", "Warding" };

	static void hits() throws Exception {
		for (String name : HITS) {
			for (int lvl : new int[] { 0, 3 }) {
				for (int seed = 1; seed <= 3; seed++) {
					Actor.clear();
					LOG.setLength(0);
					TestLevel l = makeLevel();
					Hero h = heroOnLevel();
					if (name.equals("Regrowth")) l.map[h.pos] = Terrain.GRASS;
					Char d = placeMobs(cell(3, 4) + ":40:40:E").get(0);
					Wand w = make(Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOf" + name));
					w.level(lvl);
					MagesStaff staff = new MagesStaff(w);
					Wand other = make(WandOfFrost.class);
					other.curCharges = 0;
					other.charge(h);
					if (name.equals("Frost")) Buff.affect(d, Chill.class, 6f);
					if (name.equals("BlastWave")) Buff.affect(d, Paralysis.class, 3f);
					if (name.equals("Transfusion")) Buff.affect(d, Charm.class, 5f).object = h.id();
					if (name.equals("Fireblast")) Buff.affect(h, Burning.class).reignite(h);
					Random.pushGenerator(seed * 59L + lvl);
					String exc = "-";
					try {
						w.onHit(staff, h, d, 12);
					} catch (Exception e) {
						exc = where(e);
					}
					line("H", name, lvl, seed, exc, charLine(h, false), charLine(d, false), other.curCharges,
							Float.toString(other.partialCharge), LOG, Random.Int());
					Random.popGenerator();
				}
			}
		}
		Actor.clear();
		Dungeon.hero = null;
	}
}
