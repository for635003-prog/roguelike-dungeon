import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ArtifactRecharge;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.PinCushion;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.PrismaticGuard;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.PrismaticImage;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.Overgrowth;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Obfuscation;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.*;
import com.shatteredpixel.shatteredpixeldungeon.items.spells.*;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Annoying;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.Dart;
import com.shatteredpixel.shatteredpixeldungeon.journal.Catalog;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.ToxicTrap;
import com.shatteredpixel.shatteredpixeldungeon.mechanics.Ballistica;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.HeroSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndBag;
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
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;

// Prints what the original's exotic scrolls and spells do on a level, for
// tests/spec/scrolls_spells_effects.spec.luau, which makes the same calls on the port:
//   bash tools/oracle/run-scrolls-spells-effects.sh > tests/fixtures/scrolls_spells_effects.txt
// The original is the build of tools/oracle/levelgen (../spd-reference compiled unchanged, run
// headless on JDK 17). Every line starts with a tag; fields are separated by tabs; floats are
// Float.toString; class names are simple names.
//
// Headless there is no scene, so this is set up as WandsOracle sets it up: the view stub CellEmitter
// of tools/oracle/stubs-wands (an emitter that starts nothing: the original's Emitter.start draws its
// first delay from the game's generator) is compiled ahead of the original's, GameScene's cell
// selector is made without its constructor (Hero.interrupt resets its keys), and the sprites draw
// nothing and log what the logic asks of them. The hero's sprite is a HeroSprite made without its
// constructor (readAnimation casts to HeroSprite, whose constructor loads textures), with every
// method the logic calls overridden; its read() is logged. Game.instance is a game made without its
// constructor, so Game.switchScene records the scene asked for. GL is a proxy that does nothing,
// so Flare's texture can be made. Heaps dropped on the test level are logged, off the level.
//
// Not run: ScrollOfDivination's window (its constructor needs fonts and textures; it throws after
// the identifications, which are compared), UnstableSpell's cast (it draws its scroll from a
// HashMap keyed by Class, iterated in identity-hash order, which no run repeats), SummonElemental
// (the elementals are another package's). ScrollOfMetamorphosis.WndMetamorphReplace is made: its
// setup() throws headless (fonts) after the options are drawn, which are compared. ScrollOfEnchantment's
// WndEnchantSelect and WndGlyphSelect are stubs in tools/oracle/stubs-enchant, compiled ahead of the
// original's: each records the item and the three choices it is given, then throws as the original's
// constructor throws headless (WndOptions needs fonts).
public class ScrollsSpellsEffectsOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();

	static String esc(Object o) {
		if (o == null) return "null";
		return o.toString().replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t");
	}

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) OUT.append('\t');
			OUT.append(esc(parts[i]));
		}
		OUT.append('\n');
	}

	static boolean badge = false;

	// Badges' announcements (a badge unlocked and the new line after it) are left out, as
	// ConsumablesOracle leaves them out: which badge a case unlocks depends on every case before it
	static void log(String s) {
		if (s.startsWith("glog @@ Badge unlocked")) {
			badge = true;
			return;
		}
		if (badge && s.equals("glog \n")) {
			badge = false;
			return;
		}
		badge = false;
		if (LOG.length() > 0) LOG.append('|');
		LOG.append(s);
	}

	static String takeLog() {
		String s = LOG.length() == 0 ? "-" : LOG.toString();
		LOG.setLength(0);
		return s;
	}

	static String simple(Object o) {
		if (o == null) return "null";
		Class<?> c = o instanceof Class ? (Class<?>) o : o.getClass();
		return c.getName().replaceAll(".*\\.", "");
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

	// a protected or private method, as the original's own code calls it
	static Object call(Object o, String n, Class<?>[] types, Object... args) throws Exception {
		for (Class<?> c = o.getClass(); c != null; c = c.getSuperclass()) {
			try {
				java.lang.reflect.Method m = c.getDeclaredMethod(n, types);
				m.setAccessible(true);
				try {
					return m.invoke(o, args);
				} catch (java.lang.reflect.InvocationTargetException e) {
					if (e.getCause() instanceof Exception) throw (Exception) e.getCause();
					throw e;
				}
			} catch (NoSuchMethodException e) {
				// up to the superclass
			}
		}
		throw new NoSuchMethodException(n);
	}

	static sun.misc.Unsafe unsafe() throws Exception {
		Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		f.setAccessible(true);
		return (sun.misc.Unsafe) f.get(null);
	}

	@SuppressWarnings("unchecked")
	static <T> T nothing(Class<T> c) {
		return (T) java.lang.reflect.Proxy.newProxyInstance(c.getClassLoader(), new Class<?>[] { c }, (p, m, a) -> {
			Class<?> r = m.getReturnType();
			if (r == boolean.class) return false;
			if (r == int.class) return 0;
			if (r == long.class) return 0L;
			if (r == float.class) return 0f;
			if (r == double.class) return 0d;
			if (r == String.class) return "";
			return null;
		});
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("scrolls-spells-effects-profile");
		// GLog also prints each line to standard output: only the fixture goes there
		java.io.PrintStream real = System.out;
		System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Gdx.gl = Gdx.gl20 = nothing(GL20.class);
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
			Notes.reset();
			Statistics.reset();
			// a fresh profile: no badges, as a new player's
			com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
			com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
			Dungeon.challenges = 0;
			Dungeon.depth = 3;
			Dungeon.branch = 0;
			Field sel = GameScene.class.getDeclaredField("cellSelector");
			sel.setAccessible(true);
			sel.set(null, unsafe().allocateInstance(CellSelector.class));
			Game.instance = (Game) unsafe().allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
			// ScrollOfTeleportation.appear asks the main camera what it follows, for a char out of view
			com.watabou.noosa.Camera.main = new com.watabou.noosa.Camera(0, 0, 100, 100, 1);
			Random.pushGenerator(5);
			Scroll.initLabels();
			Potion.initColors();
			Ring.initGems();
			Random.popGenerator();

			reads();
			challenge();
			divination();
			sirens();
			passage();
			spells();
			beacon();
			curseInfusion();
			metamorph();
			enchantment();
			selector();

			OutputStream o = real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			real.print(OUT);
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	// ---------- sprites that draw nothing ----------

	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			parent = new Group();
		}

		@Override public void showAlert() {}
		@Override public void hideAlert() {}
		@Override public void showLost() {}
		@Override public void showInvestigate() {}
		@Override public void interruptMotion() {}
		@Override public void showStatus(int color, String text, Object... args) {}
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {}
		@Override public void add(State state) {}
		@Override public void remove(State state) {}
		@Override public void flash() {}
		@Override public void idle() {}
		@Override public void move(int from, int to) {}
		@Override public void turnTo(int from, int to) {}
		@Override public void zap(int cell) {}
		@Override public void operate(int cell) {}
		@Override public Emitter emitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public Emitter centerEmitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public Emitter bottomEmitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public PointF center() { return new PointF(); }
		@Override public void burst(int color, int n) {}
		@Override public void die() {}
		@Override public void place(int cell) {}
		@Override public void bloodBurstA(PointF from, int damage) {}
	}

	// the hero's: a HeroSprite made without its constructor; read() is logged
	public static class RecHeroSprite extends HeroSprite {
		@Override public void read() { log("read"); }
		@Override public void showAlert() {}
		@Override public void hideAlert() {}
		@Override public void showLost() {}
		@Override public void showInvestigate() {}
		@Override public void interruptMotion() {}
		@Override public void showStatus(int color, String text, Object... args) {}
		@Override public void showStatusWithIcon(int color, String text, int icon, Object... args) {}
		@Override public void add(State state) {}
		@Override public void remove(State state) {}
		@Override public void flash() {}
		@Override public void idle() {}
		@Override public void move(int from, int to) {}
		@Override public void turnTo(int from, int to) {}
		@Override public void zap(int cell) {}
		@Override public void operate(int cell) {}
		@Override public Emitter emitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public Emitter centerEmitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public Emitter bottomEmitter() { return new com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter.Quiet(); }
		@Override public PointF center() { return new PointF(); }
		@Override public void burst(int color, int n) {}
		@Override public void die() {}
		@Override public void place(int cell) {}
		@Override public void bloodBurstA(PointF from, int damage) {}
		@Override public void alpha(float value) {}
		@Override public void update() {}
	}

	public static class RecItemSprite extends ItemSprite {
		@Override public void drop() { log("sprite drop"); }
		@Override public void drop(int from) { log("sprite drop " + from); }
		// the heap's look: the view's, it needs the items texture
		@Override public ItemSprite view(Item item) { return this; }
		@Override public ItemSprite view(Heap heap) { return this; }
		@Override public void place(int p) {}
	}

	static ItemSprite itemSprite() throws Exception {
		return (ItemSprite) unsafe().allocateInstance(RecItemSprite.class);
	}

	// ---------- the test level ----------

	static final int W = 12, H = 9;

	static int cell(int x, int y) {
		return x + y * W;
	}

	static final int HERO_POS = cell(2, 4);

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
			try {
				h.sprite = itemSprite();
			} catch (Exception e) {
				throw new RuntimeException(e);
			}
			return h;
		}
	}

	// walls around, a wall at x=8 with a door at y=4; the hero sees x < 8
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
			l.map[i] = (x == 0 || y == 0 || x == W - 1 || y == H - 1 || x == 8) ? Terrain.WALL : Terrain.EMPTY;
		}
		l.map[cell(8, 4)] = Terrain.DOOR;
		l.buildFlagMaps();
		l.cleanWalls();
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		l.setRooms(room);
		for (int i = 0; i < l.length(); i++) l.heroFOV[i] = i % W < 8;
		Dungeon.level = l;
		return l;
	}

	static Hero hero;

	static Hero heroOnLevel() throws Exception {
		Actor.clear();
		makeLevel();
		Hero h = new Hero();
		h.heroClass = HeroClass.WARRIOR;
		Dungeon.hero = h;
		h.pos = HERO_POS;
		RecHeroSprite s = (RecHeroSprite) unsafe().allocateInstance(RecHeroSprite.class);
		s.parent = new Group();
		h.sprite = s;
		h.fieldOfView = Arrays.copyOf(Dungeon.level.heroFOV, Dungeon.level.length());
		h.belongings.backpack.items.clear();
		Actor.add(h);
		hero = h;
		LOG.setLength(0);
		return h;
	}

	// mob specs "pos:HP:HT:flags": A allied, M a miniboss, B a boss, H hunting, P a PrismaticImage
	// instead of a rat
	static List<Mob> placeMobs(String specs) throws Exception {
		List<Mob> out = new ArrayList<>();
		if (specs.equals("-")) return out;
		for (String spec : specs.split(",")) {
			String[] p = spec.split(":", -1);
			Mob m = p[3].contains("P") ? new PrismaticImage() : new Rat();
			m.pos = Integer.parseInt(p[0]);
			m.HT = Integer.parseInt(p[2]);
			m.HP = Integer.parseInt(p[1]);
			if (p[3].contains("A")) m.alignment = Char.Alignment.ALLY;
			if (p[3].contains("M")) {
				@SuppressWarnings("unchecked")
				HashSet<Char.Property> props = (HashSet<Char.Property>) field(m, "properties");
				props.add(Char.Property.MINIBOSS);
			}
			if (p[3].contains("B")) {
				@SuppressWarnings("unchecked")
				HashSet<Char.Property> props = (HashSet<Char.Property>) field(m, "properties");
				props.add(Char.Property.BOSS);
			}
			if (p[3].contains("H")) m.state = m.HUNTING;
			m.sprite = new RecSprite();
			Dungeon.level.mobs.add(m);
			Actor.add(m);
			out.add(m);
		}
		return out;
	}

	static String buffsOf(Char ch) throws Exception {
		StringBuilder s = new StringBuilder();
		for (Buff b : ch.buffs()) {
			if (s.length() > 0) s.append(';');
			s.append(simple(b)).append(':').append(Float.toString(b.cooldown()));
			for (String f : new String[] { "object", "left", "HP", "trap" }) {
				try {
					Object v = field(b, f);
					if (f.equals("object")) v = ((Integer) v) == hero.id() ? "hero" : "other";
					if (v instanceof Class) v = simple(v);
					s.append(':').append(f).append(v);
				} catch (NoSuchFieldException e) {
					// not this buff's
				}
			}
			if (b instanceof PrismaticGuard) s.append(":hp").append(((PrismaticGuard) b).maxHP());
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static String charLine(Char ch) throws Exception {
		String s = simple(ch) + "@" + ch.pos + ":" + ch.HP + "/" + ch.HT + ":" + ch.isAlive() + ":" + ch.alignment.name()
				+ ":" + buffsOf(ch);
		if (ch instanceof Mob) {
			Mob m = (Mob) ch;
			s += ":" + simple(m.state) + ":" + field(m, "target");
		}
		return s;
	}

	static String chars(List<Mob> mobs) throws Exception {
		StringBuilder s = new StringBuilder(charLine(hero) + ":" + Float.toString(hero.cooldown()));
		for (Mob m : mobs) s.append(' ').append(charLine(m));
		return s.toString();
	}

	static void give(Item it) {
		hero.belongings.backpack.items.add(it);
	}

	static String where(Throwable e) {
		if (e == null) return "-";
		StackTraceElement[] st = e.getStackTrace();
		return simple(e) + "@" + (st.length > 0 ? st[0].getClassName().replaceAll(".*[.]", "") : "?");
	}

	static void labels(long seed) {
		Random.pushGenerator(seed);
		Scroll.initLabels();
		Potion.initColors();
		Ring.initGems();
		Random.popGenerator();
	}

	static String hold(Item it) {
		it.setCurrent(hero);
		give(it);
		return "";
	}

	// ---------- R: the exotic scrolls that read on the spot ----------

	static final Class<?>[] READS = { ScrollOfForesight.class, ScrollOfAntiMagic.class, ScrollOfMysticalEnergy.class,
			ScrollOfDread.class, ScrollOfPsionicBlast.class, ScrollOfPrismaticImage.class };

	static final String[] SCENES = { "-",
			cell(4, 4) + ":8:8:," + cell(5, 2) + ":8:8:A," + cell(10, 4) + ":8:8:," + cell(3, 6) + ":20:20:M",
			cell(4, 5) + ":10:30:P," + cell(6, 6) + ":5:8:",
			cell(4, 4) + ":21:10:," + cell(5, 4) + ":13:12:," + cell(3, 6) + ":53:100:B" };

	static void reads() throws Exception {
		for (Class<?> c : READS) {
			for (int k = 0; k < SCENES.length; k++) {
				for (long seed = 1; seed <= 2; seed++) {
					heroOnLevel();
					List<Mob> mobs = placeMobs(SCENES[k]);
					Scroll s = (Scroll) c.getDeclaredConstructor().newInstance();
					hold(s);
					Random.pushGenerator(seed);
					Throwable ex = null;
					try {
						s.doRead();
					} catch (Exception e) {
						ex = e;
					}
					line("R", simple(c), k, seed, where(ex), chars(mobs), pack(), s.isKnown(), Random.Int(), takeLog());
					Random.popGenerator();
				}
			}
		}
	}

	// ---------- C: ScrollOfChallenge and its arena ----------

	static String arena(ScrollOfChallenge.ChallengeArena a) throws Exception {
		@SuppressWarnings("unchecked")
		ArrayList<Integer> ps = (ArrayList<Integer>) field(a, "arenaPositions");
		StringBuilder s = new StringBuilder();
		for (int p : ps) s.append(s.length() > 0 ? "," : "").append(p);
		return (s.length() == 0 ? "-" : s.toString()) + ":" + field(a, "left");
	}

	static void challenge() throws Exception {
		for (int depth : new int[] { 3, 5, 12 }) {
			Dungeon.depth = depth;
			heroOnLevel();
			List<Mob> mobs = placeMobs(SCENES[1]);
			ScrollOfChallenge s = new ScrollOfChallenge();
			hold(s);
			Random.pushGenerator(depth);
			s.doRead();
			ScrollOfChallenge.ChallengeArena a = hero.buff(ScrollOfChallenge.ChallengeArena.class);
			line("CR", depth, chars(mobs), arena(a), pack(), Random.Int(), takeLog());
			Random.popGenerator();
			line("CT", depth, a.iconFadePercent(), a.iconTextDisplay(), a.desc());
			// the arena's turns: inside it, then outside
			for (int t = 0; t < 3; t++) {
				a.act();
				line("CA", depth, t, arena(a), hero.buff(ScrollOfChallenge.ChallengeArena.class) != null,
						Float.toString(a.cooldown()));
			}
			a.extend(4.6f);
			line("CE", depth, arena(a));
			Bundle b = new Bundle();
			a.storeInBundle(b);
			ScrollOfChallenge.ChallengeArena r = new ScrollOfChallenge.ChallengeArena();
			r.restoreFromBundle(b);
			line("CB", depth, arena(r));
			hero.pos = cell(10, 4);
			a.act();
			line("CO", depth, arena(a), hero.buff(ScrollOfChallenge.ChallengeArena.class) != null);
			takeLog();
		}
		Dungeon.depth = 3;
		// setup on an arena that has no target: no fx, only the cells
		heroOnLevel();
		for (int pos : new int[] { HERO_POS, cell(1, 1), cell(10, 4), cell(8, 4) }) {
			ScrollOfChallenge.ChallengeArena a = new ScrollOfChallenge.ChallengeArena();
			a.setup(pos);
			line("CS", pos, arena(a));
		}
	}

	// ---------- D: ScrollOfDivination; its window throws headless after the identifications ----------

	static int[] unknown() {
		return new int[] { Potion.getUnknown().size(), Scroll.getUnknown().size(), Ring.getUnknown().size() };
	}

	static void divination() throws Exception {
		for (int known = 0; known <= 3; known++) {
			for (long seed = 1; seed <= 4; seed++) {
				labels(seed + 20);
				heroOnLevel();
				if (known >= 1) for (Class<?> p : new ArrayList<>(Potion.getUnknown())) ((Potion) p.getDeclaredConstructor().newInstance()).setKnown();
				if (known >= 2) {
					for (Class<?> p : new ArrayList<>(Scroll.getUnknown())) {
						if (p != com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade.class) {
							((Scroll) p.getDeclaredConstructor().newInstance()).setKnown();
						}
					}
				}
				if (known >= 3) {
					new com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade().setKnown();
					for (Class<?> p : new ArrayList<>(Ring.getUnknown())) ((Ring) p.getDeclaredConstructor().newInstance()).setKnown();
				}
				int[] before = unknown();
				ScrollOfDivination s = new ScrollOfDivination();
				hold(s);
				Random.pushGenerator(seed);
				Throwable ex = null;
				try {
					s.doRead();
				} catch (Exception e) {
					boolean wnd = false;
					for (StackTraceElement el : e.getStackTrace()) wnd |= el.getClassName().endsWith("WndDivination");
					if (!wnd) throw e;
					ex = e;
				}
				int[] after = unknown();
				line("D", known, seed, ex == null ? "-" : "wnd", Arrays.toString(before), Arrays.toString(after), pack(),
						s.isKnown(), Float.toString(hero.cooldown()), Random.Int(), takeLog());
				Random.popGenerator();
			}
		}
		labels(5);
	}

	// ---------- S: ScrollOfSirensSong's read and its targeter ----------

	static final String SIREN_MOBS = cell(4, 4) + ":8:8:," + cell(5, 2) + ":8:8:," + cell(3, 3) + ":8:8:A," + cell(6, 6)
			+ ":20:20:M," + cell(10, 4) + ":8:8:";

	static void sirens() throws Exception {
		Integer[] cells = { cell(4, 4), null, cell(6, 2), cell(3, 3), cell(6, 6) };
		for (int known = 0; known <= 1; known++) {
			for (int k = 0; k < cells.length; k++) {
				for (long seed = 1; seed <= 2; seed++) {
					labels(5);
					heroOnLevel();
					List<Mob> mobs = placeMobs(SIREN_MOBS);
					ScrollOfSirensSong s = new ScrollOfSirensSong();
					if (known == 1) s.identify();
					hold(s);
					Random.pushGenerator(seed);
					s.doRead();
					String afterRead = pack() + ":" + s.isKnown();
					((CellSelector.Listener) field(s, "targeter")).onSelect(cells[k]);
					line("S", known, k, seed, afterRead, chars(mobs), pack(), Random.Int(), takeLog());
					Random.popGenerator();
				}
			}
		}
		labels(5);
	}

	// ---------- P: ScrollOfPassage ----------

	static String interlevel() throws Exception {
		return InterlevelScene.mode.name() + ":" + InterlevelScene.returnDepth + ":" + InterlevelScene.returnBranch + ":"
				+ InterlevelScene.returnPos + ":" + field(Game.instance, "requestedReset") + ":"
				+ simple(field(Game.instance, "sceneClass"));
	}

	static void resetInterlevel() throws Exception {
		InterlevelScene.mode = InterlevelScene.Mode.NONE;
		InterlevelScene.returnDepth = -9;
		InterlevelScene.returnBranch = -9;
		InterlevelScene.returnPos = -9;
		setField(Game.instance, "requestedReset", false);
		setField(Game.instance, "sceneClass", null);
	}

	static void passage() throws Exception {
		for (int depth : new int[] { 2, 3, 5, 6, 7, 11, 14, 21, 26, -1 }) {
			Dungeon.depth = depth < 0 ? 4 : depth;
			heroOnLevel();
			if (depth < 0) Dungeon.level.locked = true;
			resetInterlevel();
			ScrollOfPassage s = new ScrollOfPassage();
			hold(s);
			Random.pushGenerator(1);
			s.doRead();
			line("P", depth, interlevel(), pack(), Float.toString(hero.cooldown()), Random.Int(), takeLog());
			Random.popGenerator();
		}
		Dungeon.depth = 3;
		resetInterlevel();
	}

	// ---------- T: the targeted spells on the level ----------

	static void affect(TargetedSpell sp, int target) throws Exception {
		Ballistica bolt = new Ballistica(hero.pos, target, (Integer) field(sp, "collisionProperties"));
		call(sp, "affectTarget", new Class<?>[] { Ballistica.class, Hero.class }, bolt, hero);
	}

	static String heapAt(int cell) {
		Heap h = Dungeon.level.heaps.get(cell);
		if (h == null) return "-";
		StringBuilder s = new StringBuilder(h.type.name());
		for (Item i : h.items) s.append(',').append(simple(i)).append('x').append(i.quantity());
		return s.toString();
	}

	static void spells() throws Exception {
		// PhaseShift on a rat, a miniboss, nothing, a hunting rat
		String[] phase = { cell(4, 4) + ":8:8:", cell(4, 4) + ":20:20:M", "-", cell(4, 4) + ":8:8:H" };
		for (int k = 0; k < phase.length; k++) {
			for (long seed = 1; seed <= 4; seed++) {
				heroOnLevel();
				List<Mob> mobs = placeMobs(phase[k]);
				PhaseShift sp = new PhaseShift();
				hold(sp);
				Random.pushGenerator(seed);
				affect(sp, cell(4, 4));
				line("TP", k, seed, chars(mobs), pack(), Random.Int(), takeLog());
				Random.popGenerator();
			}
		}
		// TelekineticGrab on a heap, a chest, a rat stuck with darts, nothing
		for (int k = 0; k < 4; k++) {
			heroOnLevel();
			List<Mob> mobs = new ArrayList<>();
			int at = cell(5, 4);
			if (k == 0 || k == 1) {
				Heap h = new Heap();
				h.pos = at;
				if (k == 1) h.type = Heap.Type.CHEST;
				if (k == 0) h.drop(new Dart().quantity(3));
				h.drop(new PotionOfHealing());
				// after the drops: Heap.drop asks a sprite to show the item
				h.sprite = itemSprite();
				Dungeon.level.heaps.put(at, h);
			} else if (k == 2) {
				mobs = placeMobs(at + ":8:8:");
				Buff.affect(mobs.get(0), PinCushion.class).stick((Dart) new Dart().quantity(2));
			}
			TelekineticGrab sp = new TelekineticGrab();
			hold(sp);
			Random.pushGenerator(1);
			affect(sp, at);
			line("TG", k, chars(mobs), heapAt(at), pack(), Random.Int(), takeLog());
			Random.popGenerator();
		}
		// ReclaimTrap: a toxic trap reclaimed, then set off elsewhere; and no trap
		heroOnLevel();
		ToxicTrap trap = new ToxicTrap();
		trap.visible = true;
		Dungeon.level.setTrap(trap, cell(5, 4));
		Dungeon.level.map[cell(5, 4)] = Terrain.TRAP;
		ReclaimTrap rt = new ReclaimTrap();
		rt.quantity(2);
		hold(rt);
		Random.pushGenerator(1);
		affect(rt, cell(5, 4));
		line("TR", 0, chars(new ArrayList<>()), Dungeon.level.map[cell(5, 4)], trap.active, pack(), rt.glowing() != null,
				rt.desc(), Random.Int(), takeLog());
		affect(rt, cell(4, 6));
		Blob gas = Dungeon.level.blobs.get(ToxicGas.class);
		line("TR", 1, chars(new ArrayList<>()), gas == null ? "-" : gas.volume + ":" + gas.cur[cell(4, 6)], pack(),
				Random.Int(), takeLog());
		affect(rt, cell(6, 6));
		line("TR", 2, chars(new ArrayList<>()), pack(), Random.Int(), takeLog());
		Random.popGenerator();
	}

	// ---------- B: BeaconOfReturning's return ----------

	static void beacon() throws Exception {
		// 0: the return cell free; 1-3: a rat on it (seeds); 4: another floor; 5: two beacons; from floor
		// 16 back to 6: floor 14, 7: floor 14 of branch 1 (refused), 8: floor 20 of branch 1, 9: floor 19
		// of branch 1 (refused); 10: another floor from a locked level (refused)
		for (int k = 0; k <= 10; k++) {
			Dungeon.depth = 3;
			heroOnLevel();
			resetInterlevel();
			BeaconOfReturning b = new BeaconOfReturning();
			if (k == 5) b.quantity(2);
			hold(b);
			call(b, "setBeacon", new Class<?>[] { Hero.class }, hero);
			takeLog();
			hero.pos = cell(6, 6);
			List<Mob> mobs = k >= 1 && k <= 3 ? placeMobs(HERO_POS + ":8:8:") : new ArrayList<>();
			if (k == 4 || k == 10) Dungeon.depth = 4;
			if (k >= 6 && k <= 9) {
				BeaconOfReturning.BeaconTracker t = hero.buff(BeaconOfReturning.BeaconTracker.class);
				t.returnDepth = k == 8 ? 20 : k == 9 ? 19 : 14;
				t.returnBranch = k == 6 ? 0 : 1;
				Dungeon.depth = 16;
			}
			if (k == 10) Dungeon.level.locked = true;
			Random.pushGenerator(k);
			call(b, "returnBeacon", new Class<?>[] { Hero.class }, hero);
			StringBuilder actors = new StringBuilder();
			for (Actor a : Actor.all()) if (!(a instanceof Char)) actors.append(simple(a)).append(';');
			line("B", k, chars(mobs), interlevel(), pack(), actors.length() == 0 ? "-" : actors.toString(), Random.Int(),
					takeLog());
			Random.popGenerator();
		}
		Dungeon.depth = 3;
		resetInterlevel();
	}

	// ---------- I: CurseInfusion on items ----------

	static Item infusionCase(String kind) {
		switch (kind) {
			case "sword": return new WornShortsword();
			case "blazing": { Weapon w = new WornShortsword(); w.enchant(new Blazing()); return w; }
			case "annoying": { Weapon w = new WornShortsword(); w.enchant(new Annoying()); w.cursed = true; return w; }
			case "armor": return new ClothArmor();
			case "obfuscation": { Armor a = new ClothArmor(); a.inscribe(new Obfuscation()); return a; }
			// cursed by an earlier infusion: the curse is rerolled
			case "infused": { Weapon w = new WornShortsword(); w.enchant(new Annoying()); w.cursed = true; w.curseInfusionBonus = true; return w; }
			case "infusedarmor": { Armor a = new ClothArmor(); a.inscribe(new Overgrowth()); a.cursed = true; a.curseInfusionBonus = true; return a; }
			default: return new WandOfMagicMissile();
		}
	}

	static String itemState(Item it) {
		String s = simple(it) + ":" + it.cursed + ":" + it.level();
		if (it instanceof Weapon) s += ":" + simple(((Weapon) it).enchantment) + ":" + ((Weapon) it).curseInfusionBonus;
		if (it instanceof Armor) s += ":" + simple(((Armor) it).glyph) + ":" + ((Armor) it).curseInfusionBonus;
		if (it instanceof Wand) s += ":" + ((Wand) it).curseInfusionBonus + ":" + ((Wand) it).maxCharges + ":" + ((Wand) it).curCharges;
		return s;
	}

	static void curseInfusion() throws Exception {
		for (String kind : new String[] { "sword", "blazing", "annoying", "armor", "obfuscation", "wand", "infused",
				"infusedarmor" }) {
			for (long seed = 1; seed <= 3; seed++) {
				heroOnLevel();
				Item it = infusionCase(kind);
				CurseInfusion c = new CurseInfusion();
				hold(c);
				Random.pushGenerator(seed);
				call(c, "onItemSelected", new Class<?>[] { Item.class }, it);
				line("I", kind, seed, itemState(it), Random.Int(), takeLog());
				Random.popGenerator();
			}
		}
	}

	static void setStatic(Class<?> c, String name, Object v) throws Exception {
		Field f = c.getDeclaredField(name);
		f.setAccessible(true);
		f.set(null, v);
	}

	static Object getStatic(Class<?> c, String name) throws Exception {
		Field f = c.getDeclaredField(name);
		f.setAccessible(true);
		return f.get(null);
	}

	// whether e was thrown by a method of the class whose name ends with cls
	static boolean thrownIn(Throwable e, String cls) {
		for (StackTraceElement el : e.getStackTrace()) if (el.getClassName().endsWith(cls)) return true;
		return false;
	}

	// ---------- M: ScrollOfMetamorphosis' replace window; its setup() throws headless after the draws ----------

	static String options(Object map) {
		StringBuilder s = new StringBuilder();
		for (Map.Entry<?, ?> e : ((Map<?, ?>) map).entrySet()) {
			if (s.length() > 0) s.append(',');
			s.append(e.getKey()).append('=').append(e.getValue());
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	// a platform with no fonts: Window's constructor asks it for the screen's safe insets (none); the
	// first text a window renders asks it for a font generator and throws
	public static class HeadlessPlatform extends com.watabou.utils.PlatformSupport {
		@Override public void updateDisplaySize() {}
		@Override public void updateSystemUI() {}
		@Override public boolean connectedToUnmeteredNetwork() { return false; }
		@Override public boolean supportsVibration() { return false; }
		@Override public void setupFontGenerators(int pageSize, boolean systemFont) {}
		@Override protected com.badlogic.gdx.graphics.g2d.freetype.FreeTypeFontGenerator getGeneratorForString(String input) {
			throw new IllegalStateException("no fonts headless");
		}
		@Override public String[] splitforTextBlock(String text, boolean multiline) { return new String[] { text }; }
	}

	static void metamorph() throws Exception {
		// Window's constructor needs a ui camera and a platform; set for this section only
		com.watabou.utils.PlatformSupport platform = Game.platform;
		com.watabou.noosa.Camera ui = com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene.uiCamera;
		Game.platform = new HeadlessPlatform();
		com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene.uiCamera = new com.watabou.noosa.Camera(0, 0, 100, 100, 1);
		try {
			metamorphCases();
		} finally {
			Game.platform = platform;
			com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene.uiCamera = ui;
		}
	}

	static void metamorphCases() throws Exception {
		// 0: a warrior's tier-1 talent; 1: the same once a mage's talent took HEARTY_MEAL's place; 2: that
		// mage's talent itself, with two points; 3: a tier-2 talent with a point; 4: a tier-3 talent;
		// 5: case 1 when the scroll was identified by this read (it is not detached)
		for (int k = 0; k <= 5; k++) {
			for (long seed = 1; seed <= 3; seed++) {
				heroOnLevel();
				Talent.initClassTalents(hero);
				Talent replacing = Talent.VETERANS_INTUITION;
				int tier = 1;
				if (k == 1 || k == 2 || k == 5) {
					hero.talents.get(0).remove(Talent.HEARTY_MEAL);
					hero.talents.get(0).put(Talent.EMPOWERING_MEAL, 0);
				}
				if (k == 2) {
					replacing = Talent.EMPOWERING_MEAL;
					hero.talents.get(0).put(replacing, 2);
				}
				if (k == 3) {
					replacing = Talent.LIQUID_WILLPOWER;
					tier = 2;
					hero.talents.get(1).put(replacing, 1);
				}
				if (k == 4) {
					replacing = Talent.STRONGMAN;
					tier = 3;
				}
				ScrollOfMetamorphosis s = new ScrollOfMetamorphosis();
				hold(s);
				setStatic(Item.class, "curItem", s);
				setStatic(Item.class, "curUser", hero);
				setStatic(ScrollOfMetamorphosis.class, "identifiedByUse", k == 5);
				ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE = null;
				Random.pushGenerator(seed);
				String wnd = "-";
				try {
					new ScrollOfMetamorphosis.WndMetamorphReplace(replacing, tier);
				} catch (Exception e) {
					if (!thrownIn(e, "WndMetamorphReplace")) throw e;
					wnd = "wnd";
				}
				ScrollOfMetamorphosis.WndMetamorphReplace w = ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE;
				String got = w == null ? "-" : w.replacing + ":" + w.tier + ":" + options(field(w, "replaceOptions"));
				line("M", k, seed, wnd, got, pack(), getStatic(ScrollOfMetamorphosis.class, "identifiedByUse"), Random.Int(),
						takeLog());
				Random.popGenerator();
			}
		}
		ScrollOfMetamorphosis.WndMetamorphReplace.INSTANCE = null;
	}

	// ---------- E: ScrollOfEnchantment's selector; its windows are stubs that record what they are given ----------

	static String recorded(String wnd) throws Exception {
		Class<?> c = Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfEnchantment$" + wnd);
		Field f = c.getField("LAST");
		Object v = f.get(null);
		f.set(null, null);
		return v == null ? "-" : v.toString();
	}

	static void enchantment() throws Exception {
		// a plain sword, a blazing one, plain armour, armour of obfuscation, a wand; each from a scroll read
		// before (detached now) and from one identified by this read
		for (String kind : new String[] { "sword", "blazing", "armor", "obfuscation", "wand" }) {
			for (int byUse = 0; byUse <= 1; byUse++) {
				for (long seed = 1; seed <= 3; seed++) {
					heroOnLevel();
					Item it = infusionCase(kind);
					ScrollOfEnchantment s = new ScrollOfEnchantment();
					hold(s);
					setStatic(Item.class, "curItem", s);
					setStatic(Item.class, "curUser", hero);
					setStatic(ScrollOfEnchantment.class, "identifiedByUse", byUse == 1);
					Random.pushGenerator(seed);
					String wnd = "-";
					try {
						((WndBag.ItemSelector) field(s, "itemSelector")).onSelect(it);
					} catch (Exception e) {
						if (thrownIn(e, "WndEnchantSelect")) wnd = "enchant";
						else if (thrownIn(e, "WndGlyphSelect")) wnd = "glyph";
						else if (thrownIn(e, "ScrollOfEnchantment")) wnd = "cancel";
						else throw e;
					}
					line("E", kind, byUse, seed, wnd, recorded("WndEnchantSelect"), recorded("WndGlyphSelect"), pack(),
							getStatic(ScrollOfEnchantment.class, "identifiedByUse"), Random.Int(), takeLog());
					Random.popGenerator();
				}
			}
		}
	}

	// ---------- V: an inventory spell cast through its item selector ----------

	static void selector() throws Exception {
		// 0: Recycle on a potion; 1: CurseInfusion on a sword; 2: MagicalInfusion on a sword (its window
		// throws headless); 3: a spell that is not curItem's; 4: no item chosen
		for (int k = 0; k <= 4; k++) {
			for (long seed = 1; seed <= 3; seed++) {
				heroOnLevel();
				InventorySpell sp = k == 0 ? new Recycle() : k == 2 ? new MagicalInfusion() : new CurseInfusion();
				if (k != 2) sp.quantity(3);
				hold(sp);
				Item target = k == 0 ? new PotionOfHealing() : new WornShortsword();
				hold(target);
				setStatic(Item.class, "curItem", k == 3 ? target : sp);
				setStatic(Item.class, "curUser", hero);
				int uses = Catalog.useCount(sp.getClass());
				Random.pushGenerator(seed);
				String wnd = "-";
				try {
					((WndBag.ItemSelector) field(sp, "itemSelector")).onSelect(k == 4 ? null : target);
				} catch (Exception e) {
					if (!thrownIn(e, "WndUpgrade")) throw e;
					wnd = "wnd";
				}
				line("V", k, seed, wnd, chars(new ArrayList<>()), hero.ready, pack(), itemState(target),
						Catalog.useCount(sp.getClass()) - uses, simple(getStatic(Item.class, "curItem")), Random.Int(),
						takeLog());
				Random.popGenerator();
			}
		}
	}

	static String pack() {
		StringBuilder s = new StringBuilder();
		for (Item i : hero.belongings.backpack.items) {
			if (s.length() > 0) s.append(',');
			s.append(simple(i)).append('x').append(i.quantity());
		}
		return s.length() == 0 ? "-" : s.toString();
	}
}
