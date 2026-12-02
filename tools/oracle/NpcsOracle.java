import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AscensionChallenge;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.*;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.MailArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact;
import com.shatteredpixel.shatteredpixeldungeon.items.BrokenSeal;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.DarkGold;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.Pickaxe;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfEvasion;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Stone;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Swiftness;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Wayward;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Chilling;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Vampiric;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Cudgel;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Flail;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.HandAxe;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Mace;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sickle;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WarHammer;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Greataxe;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Spear;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.MirrorSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.PrismaticSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;
import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.TreeSet;

// Prints what the original's NPCs do (Shopkeeper, ImpShopkeeper, Imp, Wandmaker, Blacksmith,
// MirrorImage, PrismaticImage and the quests of the last three's neighbours), for
// tests/spec/npcs.spec.luau, which makes the same calls on the port. The original is the build of
// tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-npcs.sh > tests/fixtures/npcs.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines; a bundle is the
// rest of its line.
//
// The world is a 16x16 SewerLevel of empty floor walled round with a new Hero (a Warrior) in a
// corner, as ArmorOracle's; sprites are RecSprite, which logs what the NPCs show. Game.instance is
// an uninitialised ShatteredPixelDungeon (no scene), so ShatteredPixelDungeon.scene() is null as
// it is before the first scene, and nothing is drawn.
//
// Not reached headless: interact() (it posts its windows to the render thread, which has no
// scene: the windows themselves are compared by tests/spec/windows_b.spec.luau), CellEmitter
// (GameScene's emitter is null with no scene, so the cases keep the cells where the original
// would burst one out of the hero's view, or the shopkeeper's sprite null when it flees), and the
// quest rooms of later chapters (MassGraveRoom, RitualSiteRoom, RotGardenRoom, BlacksmithRoom,
// AmbitiousImpRoom): the lines name the rooms the original adds, and the spec compares them once
// the port has them.
public class NpcsOracle {

	static final StringBuilder out = new StringBuilder();
	static final List<String> LOG = new ArrayList<>();

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) out.append(' ');
			out.append(parts[i]);
		}
		out.append('\n');
	}

	static String name(Class<?> c) {
		return c == null ? "-" : c.getName().replace("com.shatteredpixel.shatteredpixeldungeon.", "");
	}

	static String esc(String s) {
		if (s == null) return "null";
		return s.replace("\\", "\\\\").replace("\n", "\\n");
	}

	static int fb(float f) {
		return Float.floatToIntBits(f);
	}

	static Field findField(Class<?> c, String n) throws Exception {
		while (c != null) {
			try {
				Field f = c.getDeclaredField(n);
				f.setAccessible(true);
				return f;
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(n);
	}

	static Object field(Object o, String n) throws Exception {
		return findField(o.getClass(), n).get(o);
	}

	static Object staticField(Class<?> c, String n) throws Exception {
		return findField(c, n).get(null);
	}

	static void setStatic(Class<?> c, String n, Object v) throws Exception {
		findField(c, n).set(null, v);
	}

	static void log(String tag) {
		for (String l : LOG) line("EL", tag, esc(l));
		LOG.clear();
	}

	static String bundle(Object o) {
		Bundle b = new Bundle();
		if (o instanceof Item) b.put("item", (Item) o);
		else b.put("b", (com.watabou.utils.Bundlable) o);
		return b.toString();
	}

	static Bundle reread(Bundle b) throws Exception {
		return Bundle.read(new java.io.ByteArrayInputStream(b.toString().getBytes(StandardCharsets.UTF_8)));
	}

	// an item as the lines show it: class, quantity, level, cursed, identified, enchantment or glyph
	static String item(Item i) {
		if (i == null) return "null";
		String extra = "-";
		if (i instanceof Weapon) extra = ((Weapon) i).enchantment == null ? "-" : name(((Weapon) i).enchantment.getClass());
		if (i instanceof Armor) extra = ((Armor) i).glyph == null ? "-" : name(((Armor) i).glyph.getClass());
		if (i instanceof Wand) extra = "c" + ((Wand) i).curCharges + "/" + ((Wand) i).maxCharges;
		return name(i.getClass()) + ":" + i.quantity() + ":" + i.level() + ":" + i.cursed + ":" + i.isIdentified() + ":" + extra;
	}

	static String items(Iterable<Item> list) {
		if (list == null) return "null";
		StringBuilder s = new StringBuilder();
		for (Item i : list) {
			if (s.length() > 0) s.append(',');
			s.append(item(i));
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			parent = null;
			visible = false;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add("status " + Integer.toHexString(color) + " " + text);
		}

		@Override
		public void showStatus(int color, String text, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add("status " + Integer.toHexString(color) + " " + text);
		}

		@Override
		public Emitter emitter() {
			return new Emitter();
		}

		@Override
		public Emitter centerEmitter() {
			return new Emitter();
		}

		@Override
		public void place(int cell) {
			LOG.add("place " + cell);
		}

		@Override
		public void move(int from, int to) {
			LOG.add("move " + from + " " + to);
		}

		@Override
		public void turnTo(int from, int to) {
			LOG.add("turn " + from + " " + to);
		}

		@Override
		public void add(State state) {
			LOG.add("add " + state);
		}

		@Override
		public void remove(State state) {
			LOG.add("remove " + state);
		}

		@Override
		public void die() {
			LOG.add("die");
		}

		@Override
		public void killAndErase() {
			LOG.add("killAndErase");
		}

		@Override
		public void alpha(float a) {
			LOG.add("alpha " + fb(a));
		}

		@Override
		public void resetColor() {
			LOG.add("resetColor");
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("npcs-profile");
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
			// a Game with no scene: ShatteredPixelDungeon.scene() is null, as before the first scene
			Field u = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			u.setAccessible(true);
			Game.instance = (Game) ((sun.misc.Unsafe) u.get(null)).allocateInstance(ShatteredPixelDungeon.class);
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					LOG.add("glog " + text);
					return false;
				}
			});
			java.io.PrintStream console = System.out;
			System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
			run();
			System.setOut(console);
			OutputStream o = System.out;
			o.write(out.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	static final int W = 16, H = 16;
	static final int HERO_POS = 13 + 13 * W;

	static Hero hero;
	static SewerLevel level;

	public static class RecItemSprite extends com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite {
		@Override
		public void drop() {
			LOG.add("sprite drop");
		}

		@Override
		public void drop(int from) {
			LOG.add("sprite drop " + from);
		}
	}

	// the level's heaps get a sprite that logs its drops (with no scene they would have none); an
	// ItemSprite's constructor loads the items texture, which nothing here needs
	public static class TestLevel extends SewerLevel {
		@Override
		public Heap drop(Item item, int cell) {
			Heap h = super.drop(item, cell);
			if (h.sprite == null) {
				try {
					Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
					f.setAccessible(true);
					h.sprite = (RecItemSprite) ((sun.misc.Unsafe) f.get(null)).allocateInstance(RecItemSprite.class);
				} catch (Exception e) {
					throw new RuntimeException(e);
				}
			}
			LOG.add("drop " + name(item.getClass()) + " " + cell + " -> " + h.pos);
			return h;
		}
	}

	// a fresh world: the level, the hero (a Warrior), nothing else acting
	static void world() throws Exception {
		Actor.clear();
		Actor.resetNextID();
		Dungeon.depth = 6;
		Dungeon.branch = 0;
		Dungeon.challenges = 0;
		Dungeon.gold = 0;
		Dungeon.quickslot.reset();
		Statistics.reset();
		Notes.reset();
		Document.unload();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		SewerLevel lv = new TestLevel();
		lv.mobs = new java.util.HashSet<>();
		lv.heaps = new com.watabou.utils.SparseArray<>();
		lv.blobs = new java.util.HashMap<>();
		lv.plants = new com.watabou.utils.SparseArray<>();
		lv.traps = new com.watabou.utils.SparseArray<>();
		lv.transitions = new ArrayList<>();
		lv.setSize(W, H);
		for (int i = 0; i < lv.length(); i++) {
			int x = i % W, y = i / W;
			boolean wall = x == 0 || y == 0 || x == W - 1 || y == H - 1;
			lv.map[i] = wall ? Terrain.WALL : Terrain.EMPTY;
		}
		lv.buildFlagMaps();
		lv.cleanWalls();
		level = lv;
		Dungeon.level = lv;
		hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.pos = HERO_POS;
		hero.sprite = new RecSprite();
		Dungeon.hero = hero;
		Actor.add(hero);
		setStatic(Item.class, "curUser", null);
		setStatic(Item.class, "curItem", null);
		LOG.clear();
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

	static boolean canAttack(Mob m, Char enemy) throws Exception {
		Method cm = Mob.class.getDeclaredMethod("canAttack", Char.class);
		cm.setAccessible(true);
		return (Boolean) cm.invoke(m, enemy);
	}

	static boolean act(Actor a) throws Exception {
		return (Boolean) ACT.invoke(a);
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

	static void run() throws Exception {
		world();
		constructors();
		prices();
		chats();
		shop();
		impShop();
		imp();
		wandmaker();
		blacksmith();
		images();
		imageFactors();
		imageProcs();
	}

	static final Class<?>[] NPCS = { Shopkeeper.class, ImpShopkeeper.class, Imp.class, Wandmaker.class,
			Blacksmith.class, MirrorImage.class, PrismaticImage.class };

	@SuppressWarnings("unchecked")
	static void constructors() throws Exception {
		for (Class<?> c : NPCS) {
			world();
			Mob m = (Mob) c.getDeclaredConstructor().newInstance();
			TreeSet<String> props = new TreeSet<>(), imm = new TreeSet<>();
			for (Object p : (java.util.HashSet<Object>) field(m, "properties")) props.add(p.toString());
			for (Object i : (java.util.HashSet<Class<?>>) field(m, "immunities")) imm.add(name((Class<?>) i));
			line("C", name(c), m.HP, m.HT, m.defenseSkill, m.EXP, m.alignment, field(m, "actPriority"),
					props.isEmpty() ? "-" : String.join(",", props), imm.isEmpty() ? "-" : String.join(",", imm),
					stateTag(m), field(m, "intelligentAlly"), name((Class<?>) m.spriteClass), m.defenseSkill(null),
					m.landmark() == null ? "-" : m.landmark().name(), bundle(m));
		}
	}

	// the items priced and checked for sale: name, item (made fresh for each line)
	static List<Item> priced() {
		List<Item> l = new ArrayList<>();
		l.add(new Dagger());
		l.add(new Dagger().identify().upgrade(2));
		l.add(new Sword().upgrade(1));
		l.add(new PotionOfHealing().quantity(3));
		l.add(new ScrollOfUpgrade());
		l.add(new WandOfMagicMissile().identify());
		l.add(new RingOfAccuracy().upgrade(1));
		l.add(new ThrowingKnife().quantity(4));
		l.add(new LeatherArmor());
		Item cursed = new MailArmor();
		cursed.cursed = true;
		l.add(cursed);
		l.add(new Pickaxe());
		l.add(new DarkGold().quantity(7));
		l.add(new Gold(30));
		return l;
	}

	static void prices() throws Exception {
		int[] depths = { 1, 4, 5, 6, 9, 10, 11, 15, 16, 20, 21, 26 };
		for (int d : depths) {
			world();
			Dungeon.depth = d;
			for (Item i : priced()) {
				line("PRICE", d, name(i.getClass()), Shopkeeper.sellPrice(i), Shopkeeper.canSell(i));
			}
		}
		// what canSell refuses beyond the price: a sealed armour, a cursed equipped item
		world();
		ClothArmor sealed = new ClothArmor();
		sealed.affixSeal(new BrokenSeal());
		line("SELL sealed", Shopkeeper.canSell(sealed));
		Sword held = new Sword();
		held.cursed = true;
		hero.belongings.weapon = held;
		line("SELL cursedEquipped", Shopkeeper.canSell(held));
		held.cursed = false;
		line("SELL equipped", Shopkeeper.canSell(held));
		hero.belongings.weapon = null;
	}

	static void chats() throws Exception {
		int[] depths = { 6, 7, 11, 16, 20, 21 };
		for (HeroClass hc : HeroClass.values()) {
			for (int d : depths) {
				world();
				hero.heroClass = hc;
				Dungeon.depth = d;
				line("CHAT", hc, d, esc(new Shopkeeper().chatText()));
			}
		}
		world();
		Buff.affect(hero, AscensionChallenge.class);
		line("CHAT", "ascent", 6, esc(new Shopkeeper().chatText()));
	}

	// a for-sale heap of the given items at cell
	static Heap sale(int cell, Item... items) {
		Heap h = new Heap();
		h.pos = cell;
		h.type = Heap.Type.FOR_SALE;
		for (Item i : items) h.items.add(i);
		level.heaps.put(cell, h);
		return h;
	}

	static String heaps() {
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < level.length(); i++) {
			Heap h = level.heaps.get(i);
			if (h == null) continue;
			if (s.length() > 0) s.append(';');
			s.append(i).append(':').append(h.type).append(':').append(items(h.items));
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static String gas(Blob b) {
		if (b == null) return "null";
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < level.length(); i++) {
			if (b.cur[i] > 0) {
				if (s.length() > 0) s.append(',');
				s.append(i).append(':').append(b.cur[i]);
			}
		}
		return b.volume + "[" + s + "]";
	}

	static String notes() throws Exception {
		StringBuilder s = new StringBuilder();
		for (Notes.LandmarkRecord r : Notes.getRecords(Notes.LandmarkRecord.class)) {
			if (s.length() > 0) s.append(',');
			s.append(field(r, "landmark")).append(':').append(r.depth());
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static String actors() {
		int n = 0;
		for (Actor a : Actor.all()) n++;
		return String.valueOf(n);
	}

	// a shopkeeper harmed, its gas cleanser, a turn, harmed again: it flees and the shop closes
	static void shop() throws Exception {
		for (int variant = 0; variant < 4; variant++) {
			world();
			Dungeon.depth = 6 + variant * 5;
			int pos = 5 + 5 * W;
			Shopkeeper s = new Shopkeeper();
			s.pos = pos;
			s.sprite = new RecSprite();
			level.mobs.add(s);
			Actor.add(s);
			Notes.add(s.landmark());
			sale(pos + 1, new Dagger());
			sale(pos + 2, new PotionOfHealing(), new ScrollOfUpgrade());
			sale(pos + W, new Sword().upgrade(1), new Gold(10), new LeatherArmor());
			// a toxic gas around the shop, in and out of the cleanser's reach; the hero sees only the
			// shopkeeper's cell, so no emitter bursts
			Blob.seed(pos - 1, 30, ToxicGas.class, level);
			Blob.seed(pos + 2 * W, 20, ToxicGas.class, level);
			Blob.seed(pos + 4 * W + 1, 10, ToxicGas.class, level);
			Blob.seed(pos + 5 * W + 3, 7, ToxicGas.class, level);
			Blob.seed(1 + W, 5, ToxicGas.class, level);
			level.heroFOV[pos] = variant != 3;
			line("SHOP", variant, "start", gas(level.blobs.get(ToxicGas.class)), heaps(), notes(), actors());
			s.damage(5, hero);
			line("SHOP", variant, "harm", field(s, "turnsSinceHarmed"), actors());
			log("SHOP " + variant + " harm");
			for (Actor a : new ArrayList<>(Actor.all())) {
				if (a != hero && a != s) {
					line("SHOP", variant, "cleanser", field(a, "actPriority"), act(a));
				}
			}
			line("SHOP", variant, "cleansed", gas(level.blobs.get(ToxicGas.class)), actors());
			if (variant == 1) {
				Buff.affect(s, Poison.class).set(3);
				line("SHOP", variant, "poison", field(s, "turnsSinceHarmed"), s.buffs().size());
			} else {
				s.damage(5, hero);
			}
			line("SHOP", variant, "again", field(s, "turnsSinceHarmed"), s.isAlive());
			act(s);
			line("SHOP", variant, "act", field(s, "turnsSinceHarmed"), fb(s.cooldown()));
			log("SHOP " + variant + " act");
			s.sprite = variant == 2 ? new RecSprite() : null;
			if (variant == 2) {
				// fleeing with a sprite bursts an emitter, which has no scene here: destroy() alone
				s.destroy();
			} else {
				s.damage(5, hero);
			}
			line("SHOP", variant, "end", field(s, "turnsSinceHarmed"), level.mobs.contains(s), heaps(), notes(), actors());
			log("SHOP " + variant + " end");
			Bundle b = new Bundle();
			s.buybackItems.add(new Dagger().upgrade(1));
			s.buybackItems.add(new PotionOfHealing().quantity(2));
			s.storeInBundle(b);
			Shopkeeper r = new Shopkeeper();
			r.restoreFromBundle(reread(b));
			line("SHOP", variant, "bundle", items(r.buybackItems), field(r, "turnsSinceHarmed"), b.toString());
		}
	}

	static void impShop() throws Exception {
		for (int asc = 0; asc < 2; asc++) {
			world();
			Dungeon.depth = 20;
			if (asc == 1) Buff.affect(hero, AscensionChallenge.class);
			ImpShopkeeper s = new ImpShopkeeper();
			s.pos = 5 + 5 * W;
			s.sprite = new RecSprite();
			level.mobs.add(s);
			Actor.add(s);
			for (int turn = 0; turn < 3; turn++) {
				level.heroFOV[s.pos] = turn > 0;
				act(s);
				line("IMPSHOP", asc, turn, field(s, "seenBefore"), fb(s.cooldown()));
				log("IMPSHOP " + asc + " " + turn);
			}
		}
	}

	static String quest(Class<?> q) throws Exception {
		Bundle b = new Bundle();
		q.getMethod("storeInBundle", Bundle.class).invoke(null, b);
		return b.toString();
	}

	static String rooms(List<Room> rooms) {
		StringBuilder s = new StringBuilder();
		for (Room r : rooms) {
			if (s.length() > 0) s.append(',');
			s.append(name(r.getClass()));
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static Bundle impNode(boolean old, boolean given, boolean completed, boolean alternative, int score) {
		Bundle node = new Bundle();
		node.put("spawned", true);
		node.put("old_quest", old);
		node.put("alternative", alternative);
		node.put("given", given);
		node.put("completed", completed);
		node.put("hazard_freebies", 1);
		node.put("score", score);
		node.put("reward_options", new ArrayList<Item>());
		node.put("mirror_used", false);
		Bundle b = new Bundle();
		b.put("demon", node);
		return b;
	}

	static void imp() throws Exception {
		// the quest's spawn: the gate, the reward options, the draws
		for (int seed = 1; seed <= 6; seed++) {
			for (int d = 17; d <= 22; d++) {
				world();
				Dungeon.depth = d;
				Imp.Quest.reset();
				Random.pushGenerator(seed);
				Generator.fullReset();
				ArrayList<Room> rooms = Imp.Quest.spawn(new ArrayList<>());
				int next = Random.Int(1000);
				Random.popGenerator();
				line("IMPQ", seed, d, rooms(rooms), items(Imp.Quest.rewardOptions), next, quest(Imp.Quest.class));
			}
		}
		// complete(score) and oldComplete() on restored quests
		int[] scores = { 0, 999, 1000, 3999, 4000, 6000 };
		for (int score : scores) {
			world();
			Imp.Quest.reset();
			Imp.Quest.restoreFromBundle(reread(impNode(false, true, false, false, 0)));
			Statistics.questScores[3] = 50;
			Notes.add(Notes.Landmark.IMP);
			Imp.Quest.complete(score);
			line("IMPC", score, Imp.Quest.isCompleted(), Imp.Quest.earnedShop(), Imp.Quest.given(), Imp.Quest.isOld(),
					Statistics.questScores[3], new Imp().landmark(), notes(), quest(Imp.Quest.class));
		}
		for (int alt = 0; alt < 2; alt++) {
			world();
			Imp.Quest.reset();
			Imp.Quest.restoreFromBundle(reread(impNode(true, true, false, alt == 1, 0)));
			Imp.Quest.oldComplete();
			line("IMPO", alt, Imp.Quest.isCompleted(), Imp.Quest.earnedShop(), Imp.Quest.isOld(), Statistics.questScores[3],
					quest(Imp.Quest.class));
		}
		// the imp's turns: the greeting, the reward it holds, fleeing out of sight, the ascent
		for (int variant = 0; variant < 4; variant++) {
			world();
			Dungeon.depth = 18;
			Imp.Quest.reset();
			if (variant >= 1) Imp.Quest.restoreFromBundle(reread(impNode(false, variant >= 2, variant >= 2, false, variant == 3 ? 2000 : 500)));
			if (variant == 2) Imp.Quest.reward = new Dagger().upgrade(3);
			Imp imp = new Imp();
			imp.pos = 5 + 5 * W;
			imp.sprite = new RecSprite();
			level.mobs.add(imp);
			Actor.add(imp);
			imp.fieldOfView = new boolean[level.length()];
			for (int turn = 0; turn < 4; turn++) {
				level.visited[imp.pos] = turn != 2;
				level.heroFOV[imp.pos] = turn > 0;
				if (turn == 3 && variant == 0) Buff.affect(hero, AscensionChallenge.class);
				Random.pushGenerator(70 + variant * 4 + turn);
				act(imp);
				int next = Random.Int(1000);
				Random.popGenerator();
				line("IMPA", variant, turn, field(imp, "seenBefore"), imp.isAlive(), level.mobs.contains(imp), heaps(),
						item(Imp.Quest.reward), next);
				log("IMPA " + variant + " " + turn);
				if (!imp.isAlive() || !level.mobs.contains(imp)) break;
			}
		}
	}

	// the test level as a RegularLevel with one room over all of it, an entrance, a door, a trap
	// and special floor, for the wandmaker's cell
	static Room questLevel() throws Exception {
		Room room = new EmptyRoom();
		room.set(0, 0, W - 1, H - 1);
		ArrayList<Room> rooms = new ArrayList<>();
		rooms.add(room);
		findField(com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel.class, "rooms").set(level, rooms);
		level.transitions.add(new com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition(level, 4 + 4 * W,
				com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition.Type.REGULAR_ENTRANCE));
		level.map[3 * W] = Terrain.DOOR;
		level.map[6 + 2 * W] = Terrain.EMPTY_SP;
		level.map[7 + 7 * W] = Terrain.WALL;
		level.setTrap(new com.shatteredpixel.shatteredpixeldungeon.levels.traps.WornDartTrap().reveal(), 8 + 8 * W);
		level.map[8 + 8 * W] = Terrain.TRAP;
		level.buildFlagMaps();
		return room;
	}

	static void wandmaker() throws Exception {
		for (int seed = 1; seed <= 6; seed++) {
			for (int d = 6; d <= 10; d++) {
				world();
				Dungeon.depth = d;
				Wandmaker.Quest.reset();
				Random.pushGenerator(seed);
				Generator.fullReset();
				ArrayList<Room> rooms = Wandmaker.Quest.spawnRoom(new ArrayList<>());
				boolean spawned = (Boolean) staticField(Wandmaker.Quest.class, "questRoomSpawned");
				Room room = questLevel();
				Wandmaker.Quest.spawnWandmaker(level, room);
				String npc = "-";
				for (Mob m : level.mobs) npc = name(m.getClass()) + "@" + m.pos;
				int next = Random.Int(1000);
				Random.popGenerator();
				line("WANDQ", seed, d, rooms(rooms), spawned, staticField(Wandmaker.Quest.class, "type"), npc,
						item(Wandmaker.Quest.wand1), item(Wandmaker.Quest.wand2), next, quest(Wandmaker.Quest.class));
				if (Wandmaker.Quest.wand1 == null) continue;
				// active(): the corpse dust's spawner, then complete()
				boolean before = Wandmaker.Quest.active();
				Buff.affect(hero, com.shatteredpixel.shatteredpixeldungeon.items.quest.CorpseDust.DustGhostSpawner.class);
				boolean after = Wandmaker.Quest.active();
				Statistics.questScores[1] = 0;
				Notes.add(Notes.Landmark.WANDMAKER);
				// the bundle read back
				Bundle saved = new Bundle();
				Wandmaker.Quest.storeInBundle(saved);
				Wandmaker.Quest.reset();
				Wandmaker.Quest.restoreFromBundle(reread(saved));
				String again = quest(Wandmaker.Quest.class);
				Wandmaker.Quest.complete();
				line("WANDC", seed, d, before, after, Statistics.questScores[1], notes(), Wandmaker.Quest.active(), again);
			}
		}
	}

	static Bundle smithNode(boolean given, boolean bossBeaten, boolean completed, int favor, boolean pickaxe, boolean free) {
		Bundle node = new Bundle();
		node.put("spawned", true);
		node.put("type", 2);
		node.put("given", given);
		node.put("started", true);
		node.put("boss_beaten", bossBeaten);
		node.put("completed", completed);
		node.put("favor", favor);
		if (pickaxe) node.put("pickaxe", new Pickaxe());
		node.put("free_pickaxe", free);
		node.put("reforges", 1);
		node.put("hardens", 0);
		node.put("upgrades", 2);
		node.put("smiths", 0);
		Bundle b = new Bundle();
		b.put("blacksmith", node);
		return b;
	}

	static String smith() throws Exception {
		return Blacksmith.Quest.Type() + " " + Blacksmith.Quest.given() + " " + Blacksmith.Quest.started() + " "
				+ Blacksmith.Quest.bossBeaten() + " " + Blacksmith.Quest.completed() + " " + Blacksmith.Quest.favor + " "
				+ item(Blacksmith.Quest.pickaxe) + " " + Blacksmith.Quest.freePickaxe + " " + Blacksmith.Quest.rewardsAvailable()
				+ " " + items(Blacksmith.Quest.smithRewards) + " "
				+ (Blacksmith.Quest.smithEnchant == null ? "-" : name(Blacksmith.Quest.smithEnchant.getClass())) + " "
				+ (Blacksmith.Quest.smithGlyph == null ? "-" : name(Blacksmith.Quest.smithGlyph.getClass()));
	}

	static void blacksmith() throws Exception {
		for (int seed = 1; seed <= 6; seed++) {
			for (int d = 11; d <= 15; d++) {
				world();
				Dungeon.depth = d;
				Blacksmith.Quest.reset();
				Random.pushGenerator(seed);
				Generator.fullReset();
				ArrayList<Room> rooms = Blacksmith.Quest.spawn(new ArrayList<>());
				int next = Random.Int(1000);
				Random.popGenerator();
				line("SMITHQ", seed, d, rooms(rooms), smith(), next, quest(Blacksmith.Quest.class));
			}
		}
		for (int seed = 7; seed <= 12; seed++) {
			world();
			Dungeon.depth = 13;
			Random.pushGenerator(seed);
			Generator.fullReset();
			Blacksmith.Quest.generateRewards(seed % 2 == 0);
			int next = Random.Int(1000);
			Random.popGenerator();
			line("SMITHR", seed, smith(), next);
		}
		// complete(): the dark gold, the pickaxe, the boss
		int[] golds = { 0, 10, 45 };
		for (int gold : golds) {
			for (int boss = 0; boss < 2; boss++) {
				for (int equipped = 0; equipped < 2; equipped++) {
					world();
					Blacksmith.Quest.reset();
					Blacksmith.Quest.restoreFromBundle(reread(smithNode(true, boss == 1, false, 0, false, false)));
					Statistics.questScores[2] = 100;
					if (gold > 0) new DarkGold().quantity(gold).collect(hero.belongings.backpack);
					Pickaxe pick = new Pickaxe();
					if (equipped == 1) {
						pick.cursed = true;
						hero.belongings.weapon = pick;
					} else {
						pick.collect(hero.belongings.backpack);
					}
					Notes.add(Notes.Landmark.TROLL);
					Blacksmith.Quest.complete();
					DarkGold left = hero.belongings.getItem(DarkGold.class);
					line("SMITHC", gold, boss, equipped, smith(), Statistics.questScores[2], left == null ? 0 : left.quantity(),
							hero.belongings.weapon == null ? "-" : name(hero.belongings.weapon.getClass()), pick.cursed,
							hero.belongings.getItem(Pickaxe.class) == null, new Blacksmith().landmark());
					log("SMITHC " + gold + " " + boss + " " + equipped);
				}
			}
		}
		// the troll's turns with rewards left, and with none
		for (int variant = 0; variant < 3; variant++) {
			world();
			Blacksmith.Quest.reset();
			Blacksmith.Quest.restoreFromBundle(reread(smithNode(true, false, variant > 0, variant == 1 ? 500 : 0, false, false)));
			Notes.add(Notes.Landmark.TROLL);
			Blacksmith b = new Blacksmith();
			b.pos = 5 + 5 * W;
			b.sprite = new RecSprite();
			level.mobs.add(b);
			Actor.add(b);
			act(b);
			line("SMITHA", variant, smith(), notes(), b.landmark(), quest(Blacksmith.Quest.class));
			log("SMITHA " + variant);
		}
	}

	static Weapon imageWeapon(int w) {
		switch (w) {
			case 1: return new Dagger();
			case 2: return (Weapon) new Sword().upgrade(2);
			case 3: return new Spear();
			case 4: return new Greataxe();
			default: return null;
		}
	}

	static void images() throws Exception {
		int[] levels = { 1, 6, 12 };
		for (int lvl : levels) {
			for (int w = 0; w <= 4; w++) {
				for (int rings = 0; rings < 2; rings++) {
					world();
					hero.lvl = lvl;
					hero.belongings.weapon = imageWeapon(w);
					if (rings == 1) {
						((com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring) new RingOfAccuracy().upgrade(2)).activate(hero);
						((com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring) new RingOfEvasion().upgrade(1)).activate(hero);
						hero.belongings.armor = (Armor) new LeatherArmor().upgrade(1);
					}
					MirrorImage m = new MirrorImage();
					m.pos = 5 + 5 * W;
					m.duplicate(hero);
					Mob target = new MirrorImage();
					target.pos = 5 + 7 * W;
					Random.pushGenerator(100 + lvl * 10 + w * 2 + rings);
					StringBuilder dmg = new StringBuilder(), dr = new StringBuilder();
					for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(m.damageRoll());
					for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(m.drRoll());
					int next = Random.Int(1000);
					Random.popGenerator();
					line("MIRROR", lvl, w, rings, dmg, m.attackSkill(target), m.defenseSkill(null), dr, fb(m.attackDelay()),
							canAttack(m, target), m.buff(MirrorImage.MirrorInvis.class) != null, next, bundle(m));

					PrismaticImage p = new PrismaticImage();
					p.pos = 6 + 5 * W;
					p.duplicate(hero, 7);
					Random.pushGenerator(200 + lvl * 10 + w * 2 + rings);
					dmg.setLength(0);
					dr.setLength(0);
					for (int i = 0; i < 5; i++) dmg.append(i > 0 ? "," : "").append(p.damageRoll());
					for (int i = 0; i < 5; i++) dr.append(i > 0 ? "," : "").append(p.drRoll());
					next = Random.Int(1000);
					Random.popGenerator();
					line("PRISM", lvl, w, rings, p.HP, p.HT, dmg, p.attackSkill(target), p.defenseSkill(null), dr, next, bundle(p));
				}
			}
		}
		// a mirror image whose hero is gone; a prismatic image dying slowly, and into a chasm
		world();
		Bundle gone = new Bundle();
		MirrorImage lost = new MirrorImage();
		lost.storeInBundle(gone);
		gone.put("hero_id", 9999);
		lost = new MirrorImage();
		lost.restoreFromBundle(reread(gone));
		lost.pos = 5 + 5 * W;
		lost.sprite = new RecSprite();
		level.mobs.add(lost);
		Actor.add(lost);
		act(lost);
		line("MIRRORLOST", lost.isAlive(), level.mobs.contains(lost));
		log("MIRRORLOST");
		for (int chasm = 0; chasm < 2; chasm++) {
			world();
			PrismaticImage p = new PrismaticImage();
			p.pos = 5 + 5 * W;
			p.duplicate(hero, 6);
			p.armTier = hero.tier();
			p.sprite = new RecSprite();
			level.mobs.add(p);
			Actor.add(p);
			p.HP = 0;
			p.die(chasm == 1 ? com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm.class : null);
			p.die(null);
			line("PRISMDIE", chasm, field(p, "deathTimer"), p.isActive(), level.mobs.contains(p), bundle(p));
			log("PRISMDIE " + chasm);
			for (int turn = 0; turn < 6 && chasm == 0; turn++) {
				act(p);
				line("PRISMDIE", chasm, "turn", turn, field(p, "deathTimer"), p.isActive(), level.mobs.contains(p), fb(p.cooldown()));
				log("PRISMDIE " + chasm + " " + turn);
			}
		}
	}

	// weapons whose accuracy factor is not 1 (the last one Wayward, held by an image under its buff)
	static Weapon accWeapon(int w) {
		switch (w) {
			case 0: return new Mace();
			case 1: return (Weapon) new HandAxe().upgrade(1);
			case 2: return new Sickle();
			case 3: return new Flail();
			case 4: return new Cudgel();
			case 5: return (Weapon) new WarHammer().upgrade(3);
			default: return new Mace().enchant(new Wayward());
		}
	}

	// armors whose evasion factor for an image is not the evasion it is given: augments and Stone
	static Armor evaArmor(int a) {
		Armor armor;
		switch (a) {
			case 0: armor = new LeatherArmor(); armor.augment = Armor.Augment.EVASION; break;
			case 1: armor = (Armor) new LeatherArmor().upgrade(2); armor.augment = Armor.Augment.EVASION; break;
			case 2: armor = (Armor) new LeatherArmor().upgrade(1); armor.augment = Armor.Augment.DEFENSE; break;
			case 3: armor = (Armor) new MailArmor().upgrade(3); armor.augment = Armor.Augment.DEFENSE; break;
			case 4: armor = new LeatherArmor().inscribe(new Stone()); break;
			case 5: armor = ((Armor) new MailArmor().upgrade(2)).inscribe(new Swiftness()); armor.augment = Armor.Augment.EVASION; break;
			default: armor = new ClothArmor(); break;
		}
		return armor;
	}

	// a mirror image's attack skill with the weapon's accuracy factor; a prismatic image's defense
	// skill with the armor's evasion factor
	static void imageFactors() throws Exception {
		int[] levels = { 1, 7, 13 };
		for (int lvl : levels) {
			for (int rings = 0; rings < 2; rings++) {
				for (int w = 0; w <= 6; w++) {
					world();
					hero.lvl = lvl;
					hero.belongings.weapon = accWeapon(w);
					if (rings == 1) ((Ring) new RingOfAccuracy().upgrade(2)).activate(hero);
					MirrorImage m = new MirrorImage();
					m.pos = 5 + 5 * W;
					m.duplicate(hero);
					if (w == 6) Buff.prolong(m, Wayward.WaywardBuff.class, Wayward.WaywardBuff.DURATION);
					Rat target = new Rat();
					target.pos = 5 + 7 * W;
					line("MIRRORACC", lvl, rings, w, item(hero.belongings.weapon), m.attackSkill(target));
				}
				for (int a = 0; a <= 6; a++) {
					world();
					hero.lvl = lvl;
					if (rings == 1) ((Ring) new RingOfEvasion().upgrade(1)).activate(hero);
					hero.belongings.armor = evaArmor(a);
					PrismaticImage p = new PrismaticImage();
					p.pos = 6 + 5 * W;
					p.duplicate(hero, 7);
					line("PRISMEVA", lvl, rings, a, item(hero.belongings.armor), hero.belongings.armor.augment.name(),
							p.defenseSkill(null));
				}
			}
		}
	}

	static String buffs(Char ch) {
		TreeSet<String> s = new TreeSet<>();
		for (Buff b : ch.buffs()) s.add(name(b.getClass()) + ":" + fb(b.cooldown()));
		return s.isEmpty() ? "-" : String.join(",", s);
	}

	static Weapon procWeapon(int w) {
		switch (w) {
			case 1: return new Dagger();
			case 2: return ((Weapon) new Sword().upgrade(2)).enchant(new Chilling());
			case 3: return new Sword().enchant(new Vampiric());
			case 4: return new Mace().enchant(new Wayward());
			default: return null;
		}
	}

	// a mirror image hitting a rat four times, unarmed and with the hero's (enchanted) weapons; the
	// branch where the hit kills the hero (Dungeon.fail) needs a dead hero and is not reached here
	static void imageProcs() throws Exception {
		for (int w = 0; w <= 4; w++) {
			for (int passive = 0; passive < 2; passive++) {
				world();
				hero.belongings.weapon = procWeapon(w);
				Rat rat = new Rat();
				rat.pos = 5 + 6 * W;
				rat.sprite = new RecSprite();
				if (passive == 1) rat.state = rat.PASSIVE;
				level.mobs.add(rat);
				Actor.add(rat);
				MirrorImage m = new MirrorImage();
				m.pos = 5 + 5 * W;
				m.sprite = new RecSprite();
				m.duplicate(hero);
				m.HT = 20;
				m.HP = 5;
				for (int i = 0; i < 4; i++) {
					Random.pushGenerator(300 + w * 10 + passive * 4 + i);
					int dmg = m.attackProc(rat, 6 + i);
					int next = Random.Int(1000);
					Random.popGenerator();
					line("MIRRORPROC", w, passive, i, dmg, m.buff(MirrorImage.MirrorInvis.class) != null, stateTag(rat),
							field(rat, "enemy") == m, rat.HP, buffs(rat), m.HP, buffs(m), next);
					log("MIRRORPROC " + w + " " + passive + " " + i);
				}
			}
		}
	}
}
