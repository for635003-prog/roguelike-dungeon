import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Healing;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Paralysis;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.AntiEntropy;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Obfuscation;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.*;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.*;
import com.shatteredpixel.shatteredpixeldungeon.items.stones.*;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Annoying;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.MissileWeapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerBossLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretGardenRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.ArmoryRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.CryptRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSpriteSheet;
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
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

// Prints what the original's potions, scrolls and runestones give, for tests/spec/consumables.spec.luau,
// which makes the same calls on the port. The original is the build of tools/oracle/levelgen
// (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-consumables.sh > tests/fixtures/consumables.txt
// Every line starts with a tag. Floats are printed as their bits; class names drop
// "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
//
// Headless there is no scene: GameScene's statics do nothing, and CellEmitter, Flare and a
// HeroSprite cannot be made (they need the scene's emitters or GL). The hero's sprite is RecSprite,
// which records what the items ask of it. Cases stay clear of the calls that would need the scene:
// secret cells are out of the hero's view, readAnimation (which casts to HeroSprite) is overridden
// to record that it ran, and an effect that ends with a Flare is caught after its last line of logic.
public class ConsumablesOracle {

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

	static Object field(Object o, String n) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				Field f = c.getDeclaredField(n);
				f.setAccessible(true);
				return f.get(o);
			} catch (NoSuchFieldException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchFieldException(n);
	}

	// a protected method, as the original's own subclasses call it
	static Object call(Object o, String n, Class<?>[] types, Object... args) throws Exception {
		Class<?> c = o.getClass();
		while (c != null) {
			try {
				java.lang.reflect.Method m = c.getDeclaredMethod(n, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				c = c.getSuperclass();
			}
		}
		throw new NoSuchMethodException(n);
	}

	static void setField(Object o, Class<?> owner, String n, Object v) throws Exception {
		Field f = owner.getDeclaredField(n);
		f.setAccessible(true);
		f.set(o, v);
	}

	// the log since the last call, one EL line each. Badges' announcements (a badge unlocked and the
	// new line after it) are left out: which badge a case unlocks depends on the cases run before it,
	// and the spec runs them in another order (tests/spec/badges.spec.luau checks the announcements).
	static void log(String tag) {
		boolean badge = false;
		for (String l : LOG) {
			if (l.startsWith("glog @@ Badge unlocked")) {
				badge = true;
				continue;
			}
			if (badge && l.equals("glog \n")) {
				badge = false;
				continue;
			}
			badge = false;
			line("EL", tag, esc(l));
		}
		LOG.clear();
	}

	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			parent = new Group();
			// SpellSprite.show returns at once for a sprite that is not visible (it needs the scene)
			visible = false;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add("status " + text);
		}

		@Override
		public void showStatus(int color, String text, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add("status " + text);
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
		public void operate(int cell) {
			LOG.add("operate " + cell);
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
		}

		@Override
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("consumables-profile");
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
					LOG.add("glog " + text);
					return false;
				}
			});

			// GLog's own listener prints every message to the console: keep them out of the fixture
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

	static final Class<?>[] POTIONS = { PotionOfExperience.class, PotionOfFrost.class, PotionOfHaste.class,
			PotionOfHealing.class, PotionOfInvisibility.class, PotionOfLevitation.class, PotionOfLiquidFlame.class,
			PotionOfMindVision.class, PotionOfParalyticGas.class, PotionOfPurity.class, PotionOfStrength.class,
			PotionOfToxicGas.class, Potion.PlaceHolder.class };
	static final Class<?>[] SCROLLS = { ScrollOfIdentify.class, ScrollOfLullaby.class, ScrollOfMagicMapping.class,
			ScrollOfMirrorImage.class, ScrollOfRage.class, ScrollOfRecharging.class, ScrollOfRemoveCurse.class,
			ScrollOfRetribution.class, ScrollOfTeleportation.class, ScrollOfTerror.class, ScrollOfTransmutation.class,
			ScrollOfUpgrade.class, Scroll.PlaceHolder.class };
	static final Class<?>[] STONES = { StoneOfAggression.class, StoneOfAugmentation.class, StoneOfBlast.class,
			StoneOfBlink.class, StoneOfClairvoyance.class, StoneOfDeepSleep.class, StoneOfDetectMagic.class,
			StoneOfEnchantment.class, StoneOfFear.class, StoneOfFlock.class, StoneOfIntuition.class,
			StoneOfShock.class, Runestone.PlaceHolder.class };

	static Hero hero;

	static Hero newHero(int pos) {
		Actor.clear();
		Hero h = new Hero();
		h.sprite = new RecSprite();
		h.pos = pos;
		Dungeon.hero = h;
		h.belongings.backpack.items.clear();
		Actor.add(h);
		return h;
	}

	static void run() throws Exception {
		Statistics.reset();
		Notes.reset();
		// a fresh profile: no badges, as a new player's
		com.shatteredpixel.shatteredpixeldungeon.Badges.loadGlobal();
		com.shatteredpixel.shatteredpixeldungeon.Badges.reset();
		Dungeon.challenges = 0;
		Dungeon.depth = 1;

		// the ItemSpriteSheet values the items read (the sprites package is not ported yet)
		for (Field f : ItemSpriteSheet.class.getFields()) {
			String n = f.getName();
			if (f.getType() == int.class && (n.startsWith("POTION_") || n.startsWith("SCROLL_") || n.startsWith("STONE_"))) {
				line("IS", n, f.getInt(null));
			}
		}
		for (Field f : ItemSpriteSheet.Icons.class.getFields()) {
			String n = f.getName();
			if (f.getType() == int.class && (n.startsWith("POTION_") || n.startsWith("SCROLL_") || n.startsWith("STONE_"))) {
				line("IC", n, f.getInt(null));
			}
		}

		labels();
		stats();
		healing();
		strength();
		experience();
		upgrade();
		removeCurse();
		transmutation();
		teleportation();
		mapping();
		stones();
		inventory();
	}

	// ---------- labels: Dungeon.init's pushGenerator(seed + 1), Scroll.initLabels, Potion.initColors ----------

	static void labels() throws Exception {
		hero = newHero(0);
		for (long seed : new long[] { 1, 2, 42, 5429503678975L }) {
			Random.pushGenerator(seed + 1);
			Scroll.initLabels();
			Potion.initColors();
			Random.popGenerator();
			for (Class<?> c : Generator.Category.POTION.classes) {
				Potion p = (Potion) c.newInstance();
				line("L", seed, name(c), field(p, "color"), p.image(), esc(p.name()));
			}
			for (Class<?> c : Generator.Category.SCROLL.classes) {
				Scroll s = (Scroll) c.newInstance();
				line("L", seed, name(c), field(s, "rune"), s.image(), esc(s.name()));
			}
		}
	}

	// ---------- every class: fields, value, text, save; unknown, then known ----------

	static void stat(Item it, String state) throws Exception {
		String c = name(it.getClass());
		String tf = "-", tc = "-";
		if (it instanceof Potion || it instanceof Scroll) {
			tf = Integer.toString(fb((Float) field(it, "talentFactor")));
			tc = Integer.toString(fb((Float) field(it, "talentChance")));
		}
		line("S", c, state, it.image(), it.icon, it.stackable, it.defaultAction(), it.unique, it.bones,
				it.isUpgradable(), it.isIdentified(), tf, tc, it.value(), it.energyVal());
		line("SN", c, state, esc(it.name()));
		line("ST", c, state, esc(it.title()));
		line("SD", c, state, esc(it.desc()));
		line("SI", c, state, esc(it.info()));
		Bundle b = new Bundle();
		b.put("item", it);
		line("SB", c, state, b.toString());
	}

	static void stats() throws Exception {
		hero = newHero(0);
		Random.pushGenerator(6);
		Scroll.initLabels();
		Potion.initColors();
		Random.popGenerator();
		List<Class<?>> all = new ArrayList<>();
		for (Class<?> c : POTIONS) all.add(c);
		for (Class<?> c : SCROLLS) all.add(c);
		for (Class<?> c : STONES) all.add(c);
		for (Class<?> c : all) {
			Item it = (Item) c.newInstance();
			it.quantity(3);
			if (it instanceof Potion || it instanceof Scroll) {
				stat(it, "u");
				it.identify();
			}
			stat(it, "k");
		}
		// anonymous items are always known
		for (Class<?> c : new Class<?>[] { PotionOfHaste.class, ScrollOfRage.class, StoneOfBlink.class }) {
			Random.pushGenerator(6);
			Scroll.initLabels();
			Potion.initColors();
			Random.popGenerator();
			Item it = (Item) c.newInstance();
			if (it instanceof Potion) ((Potion) it).anonymize();
			if (it instanceof Scroll) ((Scroll) it).anonymize();
			if (it instanceof Runestone) ((Runestone) it).anonymize();
			stat(it, "a");
		}
		// StoneOfIntuition tells whether the next use breaks it
		Buff.affect(hero, StoneOfIntuition.IntuitionUseTracker.class);
		line("SD", name(StoneOfIntuition.class), "tracked", esc(new StoneOfIntuition().desc()));
		Bundle b = new Bundle();
		b.put("buff", hero.buff(StoneOfIntuition.IntuitionUseTracker.class));
		line("SB", "IntuitionUseTracker", "-", b.toString());
		hero = newHero(0);
	}

	// ---------- potion effects on the hero ----------

	static void healing() throws Exception {
		for (int ht : new int[] { 1, 20, 22, 37, 100, 999 }) {
			hero = newHero(0);
			hero.HT = ht;
			hero.HP = 1;
			Dungeon.challenges = 0;
			LOG.clear();
			PotionOfHealing.heal(hero);
			Healing h = hero.buff(Healing.class);
			line("H", ht, field(h, "healingLeft"), fb((Float) field(h, "percentHealPerTick")), field(h, "flatHealPerTick"));
			log("H" + ht);
		}
		for (int lvl : new int[] { 1, 2, 7, 30 }) {
			hero = newHero(0);
			hero.lvl = lvl;
			// Poison.attachTo bursts a CellEmitter on a character with a sprite (it needs the scene)
			hero.sprite = null;
			Dungeon.challenges = Challenges.NO_HEALING;
			LOG.clear();
			PotionOfHealing.heal(hero);
			Poison p = hero.buff(Poison.class);
			line("HP", lvl, fb((Float) field(p, "left")), hero.buff(Healing.class) == null);
			log("HP" + lvl);
		}
		Dungeon.challenges = 0;
	}

	static void strength() throws Exception {
		for (int str : new int[] { 10, 12, 17 }) {
			hero = newHero(0);
			hero.STR = str;
			PotionOfStrength p = new PotionOfStrength();
			p.setCurrent(hero);
			LOG.clear();
			p.apply(hero);
			line("STR", str, hero.STR, p.isKnown());
			log("STR" + str);
		}
	}

	static void experience() throws Exception {
		for (int lvl : new int[] { 1, 4, 29 }) {
			hero = newHero(0);
			hero.lvl = lvl;
			int max = hero.maxExp();
			PotionOfExperience p = new PotionOfExperience();
			p.setCurrent(hero);
			LOG.clear();
			try {
				p.apply(hero);
			} catch (NullPointerException e) {
				// new Flare(...): no GL headless, after the potion's last line of logic
			}
			line("XP", lvl, max, hero.lvl, hero.exp, p.isKnown());
			List<String> status = new ArrayList<>();
			for (String l : LOG) if (l.startsWith("status ")) status.add(l);
			line("XPS", lvl, esc(status.isEmpty() ? "-" : status.get(0)));
			LOG.clear();
		}
	}

	// ---------- ScrollOfUpgrade.upgradeItem ----------

	static String desc(Item item) {
		if (item == null) return "null";
		String ench = "-";
		if (item instanceof Weapon && ((Weapon) item).enchantment != null) {
			ench = name(((Weapon) item).enchantment.getClass());
		} else if (item instanceof Armor && ((Armor) item).glyph != null) {
			ench = name(((Armor) item).glyph.getClass());
		}
		return name(item.getClass()) + " " + item.trueLevel() + " " + item.cursed + " " + item.cursedKnown + " "
				+ item.levelKnown + " " + item.quantity() + " " + ench;
	}

	static Item upgradeCase(String kind) {
		switch (kind) {
			case "sword": {
				WornShortsword w = new WornShortsword();
				w.identify();
				return w;
			}
			case "cursedsword": {
				WornShortsword w = new WornShortsword();
				w.enchant(new Annoying());
				w.cursed = true;
				w.cursedKnown = true;
				return w;
			}
			case "hiddencurse": {
				WornShortsword w = new WornShortsword();
				w.enchant(new Annoying());
				w.cursed = true;
				return w;
			}
			case "blazing5": {
				WornShortsword w = new WornShortsword();
				w.level(5);
				w.enchant(new Blazing());
				w.identify();
				return w;
			}
			case "cursedarmor": {
				ClothArmor a = new ClothArmor();
				a.inscribe(new AntiEntropy());
				a.cursed = true;
				a.cursedKnown = true;
				return a;
			}
			case "glyph6": {
				ClothArmor a = new ClothArmor();
				a.level(6);
				a.inscribe(new Obfuscation());
				a.identify();
				return a;
			}
			case "stones": {
				ThrowingStone s = new ThrowingStone();
				s.quantity(2);
				s.identify();
				return s;
			}
			default: {
				return new Food();
			}
		}
	}

	static void upgrade() throws Exception {
		String[] kinds = { "sword", "cursedsword", "hiddencurse", "blazing5", "cursedarmor", "glyph6", "stones", "food" };
		for (String kind : kinds) {
			for (long seed = 1; seed <= 6; seed++) {
				hero = newHero(0);
				Item item = upgradeCase(kind);
				line("UB", kind, seed, desc(item));
				ScrollOfUpgrade s = new ScrollOfUpgrade();
				s.setCurrent(hero);
				LOG.clear();
				Random.pushGenerator(seed);
				Item result = s.upgradeItem(item);
				line("U", kind, seed, desc(result), result == item, Random.Int());
				Random.popGenerator();
				log("U" + kind + seed);
			}
		}
		line("UC", Statistics.upgradesUsed);
	}

	// ---------- ScrollOfRemoveCurse.uncursable and uncurse ----------

	static void removeCurse() throws Exception {
		hero = newHero(0);
		String[] kinds = { "sword", "cursedsword", "hiddencurse", "blazing5", "cursedarmor", "glyph6", "stones", "food" };
		for (String kind : kinds) {
			Item item = upgradeCase(kind);
			line("RU", kind, ScrollOfRemoveCurse.uncursable(item));
			Item plain = upgradeCase(kind);
			if (kind.equals("stones") || kind.equals("sword")) {
				// unidentified
				plain = kind.equals("sword") ? new WornShortsword() : new ThrowingStone();
				line("RU", kind + "-unknown", ScrollOfRemoveCurse.uncursable(plain));
			}
		}
		// unidentified with its curse known and absent, as StoneOfDetectMagic leaves a clean item
		WornShortsword checked = new WornShortsword();
		checked.cursedKnown = true;
		line("RU", "sword-checked", checked.isIdentified(), ScrollOfRemoveCurse.uncursable(checked));
		line("RU", "potion", ScrollOfRemoveCurse.uncursable(new PotionOfHealing()));
		for (String kind : kinds) {
			hero = newHero(0);
			Item item = upgradeCase(kind);
			LOG.clear();
			boolean procced = ScrollOfRemoveCurse.uncurse(hero, item);
			line("R", kind, procced, desc(item));
			log("R" + kind);
		}
		// several at once, and none
		hero = newHero(0);
		Item a = upgradeCase("sword"), b = upgradeCase("cursedarmor"), c = upgradeCase("hiddencurse");
		LOG.clear();
		line("RM", ScrollOfRemoveCurse.uncurse(hero, a, b, null, c), desc(a), desc(b), desc(c));
		log("RM");
		line("RN", ScrollOfRemoveCurse.uncurse(null, upgradeCase("cursedsword")));
		log("RN");
	}

	// ---------- ScrollOfTransmutation ----------

	static void transmutation() throws Exception {
		hero = newHero(0);
		ScrollOfTransmutation t = new ScrollOfTransmutation();
		Item[] usable = { new WornShortsword(), new ThrowingStone(), new PotionOfHealing(), new ScrollOfRage(), t,
				new StoneOfBlink(), new Food(), new ClothArmor() };
		for (Item i : usable) line("TU", name(i.getClass()), call(t, "usableOnItem", new Class<?>[] { Item.class }, i));
		t.quantity(2);
		line("TU", "self2", call(t, "usableOnItem", new Class<?>[] { Item.class }, t));

		for (long seed : new long[] { 1, 2, 3, 42 }) {
			Random.pushGenerator(seed);
			Generator.fullReset();
			Random.popGenerator();
			for (int lvl = 0; lvl <= 2; lvl += 2) {
				for (long s = 1; s <= 4; s++) {
					hero = newHero(0);
					WornShortsword w = new WornShortsword();
					w.level(lvl);
					w.identify();
					if (lvl > 0) w.enchant(new Blazing());
					Random.pushGenerator(seed * 100 + s);
					Item r = ScrollOfTransmutation.changeItem(w);
					line("T", "sword" + lvl, seed, s, desc(r), ((Weapon) r).augment.name(), Random.Int());
					Random.popGenerator();
				}
			}
			for (long s = 1; s <= 4; s++) {
				hero = newHero(0);
				ThrowingStone w = new ThrowingStone();
				w.quantity(3);
				w.damage(30);
				Random.pushGenerator(seed * 100 + s);
				Item r = ScrollOfTransmutation.changeItem(w);
				line("T", "stone", seed, s, desc(r), fb(((MissileWeapon) r).durabilityLeft()), Random.Int());
				Random.popGenerator();
			}
			for (Class<?> c : STONES) {
				if (c == Runestone.PlaceHolder.class) continue;
				Random.pushGenerator(seed * 1000 + c.getSimpleName().length());
				Item r = ScrollOfTransmutation.changeItem((Item) c.newInstance());
				line("T", name(c), seed, 0, desc(r), "-", Random.Int());
				Random.popGenerator();
			}
		}
	}

	// ---------- levels for the scroll and stone cases ----------

	static final int W = 24, H = 14;

	static SewerLevel level() {
		return level(false);
	}

	static SewerLevel level(boolean boss) {
		SewerLevel lv = boss ? new SewerBossLevel() : new SewerLevel();
		lv.mobs = new java.util.HashSet<>();
		lv.heaps = new com.watabou.utils.SparseArray<>();
		lv.blobs = new java.util.HashMap<>();
		lv.plants = new com.watabou.utils.SparseArray<>();
		lv.traps = new com.watabou.utils.SparseArray<>();
		lv.transitions = new ArrayList<>();
		lv.setSize(W, H);
		for (int i = 0; i < lv.length(); i++) lv.map[i] = Terrain.WALL;
		return lv;
	}

	static void fill(Level lv, int l, int t, int r, int b, int terr) {
		for (int x = l; x <= r; x++) for (int y = t; y <= b; y++) lv.map[x + y * W] = terr;
	}

	static String map(Level l) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < l.length(); i++) {
			if (i > 0) b.append(',');
			b.append(l.map[i]);
		}
		return b.toString();
	}

	static String bits(boolean[] a) {
		StringBuilder b = new StringBuilder();
		for (boolean v : a) b.append(v ? '1' : '0');
		return b.toString();
	}

	// the rooms of the teleport level: five rooms sharing walls, with doors between them
	static SewerLevel roomsLevel(List<Room> rooms) throws Exception {
		return roomsLevel(rooms, false);
	}

	static SewerLevel roomsLevel(List<Room> rooms, boolean boss) throws Exception {
		SewerLevel lv = level(boss);
		Room r1 = new EmptyRoom(); r1.set(0, 0, 8, 7);
		Room r2 = new EmptyRoom(); r2.set(8, 0, 16, 7);
		Room r3 = new ArmoryRoom(); r3.set(16, 0, 23, 7);
		Room r4 = new SecretGardenRoom(); r4.set(0, 7, 10, 13);
		Room r5 = new CryptRoom(); r5.set(10, 7, 23, 13);
		for (Room r : new Room[] { r1, r2, r3, r4, r5 }) {
			fill(lv, r.left + 1, r.top + 1, r.right - 1, r.bottom - 1, Terrain.EMPTY);
			rooms.add(r);
		}
		lv.map[8 + 3 * W] = Terrain.DOOR;
		r1.connected.put(r2, new Room.Door(8, 3));
		r2.connected.put(r1, new Room.Door(8, 3));
		lv.map[16 + 4 * W] = Terrain.DOOR;
		r3.connected.put(r2, new Room.Door(16, 4));
		lv.map[4 + 7 * W] = Terrain.DOOR;
		r4.connected.put(r1, new Room.Door(4, 7));
		lv.map[12 + 7 * W] = Terrain.LOCKED_DOOR;
		r5.connected.put(r2, new Room.Door(12, 7));
		// as Level.create finishes a built level
		lv.buildFlagMaps();
		lv.cleanWalls();
		setField(lv, RegularLevel.class, "rooms", new ArrayList<>(rooms));
		return lv;
	}

	// what the hero has seen and sees: room 1 and the left half of room 2; variant 3 has seen and
	// sees everything, variant 4 nothing
	static void sight(Level lv, Hero h, int variant) {
		h.fieldOfView = new boolean[lv.length()];
		for (int i = 0; i < lv.length(); i++) {
			int x = i % W, y = i / W;
			boolean seen = y <= 7 && x <= 12;
			if (variant == 1) seen = seen || (y <= 7 && x >= 16);
			if (variant == 2 || variant == 3) seen = true;
			if (variant == 4) seen = false;
			lv.visited[i] = seen;
			lv.heroFOV[i] = seen && (x <= 9 || variant == 3);
			h.fieldOfView[i] = lv.heroFOV[i];
		}
	}

	// the respawn and teleport cases' levels: EXIT is the exit's cell, FREE the other cell the hero
	// does not see in "exit2"
	static final int EXIT = 12 + 3 * W, FREE = 14 + 5 * W, SECRET = 4 + 7 * W;

	static SewerLevel setup(String kind) throws Exception {
		List<Room> rooms = new ArrayList<>();
		SewerLevel lv = roomsLevel(rooms, kind.startsWith("boss"));
		Dungeon.level = lv;
		hero = newHero(3 + 3 * W);
		switch (kind) {
			case "full":
				sight(lv, hero, 3);
				break;
			case "secret":
				// room 4's door hidden: a secret room whose door the hero sees
				lv.map[SECRET] = Terrain.SECRET_DOOR;
				lv.buildFlagMaps();
				lv.cleanWalls();
				sight(lv, hero, 0);
				break;
			case "entrance":
			case "large":
				if (kind.equals("entrance")) setField(lv, RegularLevel.class, "roomEntrance", rooms.get(0));
				sight(lv, hero, 4);
				break;
			case "exit1":
			case "exit2":
				lv.transitions.add(new LevelTransition(lv, EXIT, LevelTransition.Type.REGULAR_EXIT));
				sight(lv, hero, 3);
				lv.heroFOV[EXIT] = hero.fieldOfView[EXIT] = false;
				if (kind.equals("exit2")) lv.heroFOV[FREE] = hero.fieldOfView[FREE] = false;
				break;
			default:
				// "boss", "bosslarge": floor 5's level with room 1 as its entrance room
				setField(lv, RegularLevel.class, "roomEntrance", rooms.get(0));
				sight(lv, hero, 2);
		}
		return lv;
	}

	// Hero.interrupt() is the last call before a teleport returns true; headless it fails in
	// GameScene.resetKeyHold (no cell selector), so it is recorded and the true is returned here.
	// teleportPreferringUnseen's ScrollOfMagicMapping.discover(doorPos) fails in CellEmitter.get (no
	// scene); what follows it is Dungeon.observe(), GameScene.updateFog() (nothing without a scene)
	// and return true, so those are run here.
	static boolean tele(java.util.concurrent.Callable<Boolean> f) throws Exception {
		try {
			return f.call();
		} catch (NullPointerException e) {
			StackTraceElement[] st = e.getStackTrace();
			if (st.length > 1 && st[1].getMethodName().equals("interrupt")) {
				LOG.add("interrupt");
				return true;
			}
			if (st.length > 2 && st[0].getClassName().endsWith(".CellEmitter")
					&& st[1].getClassName().endsWith(".ScrollOfMagicMapping") && st[1].getMethodName().equals("discover")
					&& st[2].getMethodName().equals("teleportPreferringUnseen")) {
				Dungeon.observe();
				return true;
			}
			throw e;
		}
	}

	public static class LargeChar extends TestChar {
		{
			properties.add(Property.LARGE);
		}
	}

	static void teleportation() throws Exception {
		List<Room> rooms = new ArrayList<>();
		SewerLevel lv = roomsLevel(rooms);
		line("M", "rooms", W, H, map(lv));

		for (int variant = 0; variant <= 2; variant++) {
			for (long seed = 1; seed <= 6; seed++) {
				lv = roomsLevel(new ArrayList<>());
				Dungeon.level = lv;
				hero = newHero(3 + 3 * W);
				sight(lv, hero, variant);
				LOG.clear();
				Random.pushGenerator(seed);
				final Hero h = hero;
				boolean r = tele(() -> ScrollOfTeleportation.teleportPreferringUnseen(h));
				line("TP", "unseen", variant, seed, r, hero.pos, Random.Int(), bits(lv.visited));
				Random.popGenerator();
				log("TPunseen" + variant + seed);
			}
		}
		// a locked level takes the non-regular path; an open one draws respawn cells
		for (int locked = 0; locked <= 1; locked++) {
			for (int pref = 0; pref <= 1; pref++) {
				for (long seed = 1; seed <= 4; seed++) {
					lv = roomsLevel(new ArrayList<>());
					lv.locked = locked == 1;
					Dungeon.level = lv;
					hero = newHero(3 + 3 * W);
					sight(lv, hero, 0);
					LOG.clear();
					Random.pushGenerator(seed);
					final Hero h = hero;
					boolean r = pref == 1 ? tele(() -> ScrollOfTeleportation.teleportPreferringUnseen(h))
							: tele(() -> ScrollOfTeleportation.teleportChar(h));
					line("TP", "char" + locked + pref, 0, seed, r, hero.pos, Random.Int(), bits(lv.visited));
					Random.popGenerator();
					log("TPchar" + locked + pref + seed);
				}
			}
		}
		for (int cell : new int[] { 5 + 5 * W, 12 + 2 * W, 0, 20 + 10 * W, 3 + 3 * W }) {
			lv = roomsLevel(new ArrayList<>());
			Dungeon.level = lv;
			hero = newHero(3 + 3 * W);
			sight(lv, hero, 0);
			LOG.clear();
			final Hero h = hero;
			final int to = cell;
			boolean r = tele(() -> ScrollOfTeleportation.teleportToLocation(h, to));
			line("TL", cell, r, hero.pos);
			log("TL" + cell);
		}

		// randomRespawnCell itself: RegularLevel's skips the entrance room and the exit, and keeps a
		// large character to open space; SewerBossLevel's draws from its entrance room
		for (String kind : new String[] { "entrance", "exit2", "large", "boss", "bosslarge" }) {
			for (long seed = 1; seed <= 6; seed++) {
				Level rl = setup(kind);
				Char ch = kind.endsWith("large") ? new LargeChar() : hero;
				Random.pushGenerator(seed);
				line("RS", kind, seed, rl.randomRespawnCell(ch), Random.Int());
				Random.popGenerator();
			}
		}
		// teleports on those levels: "full" leaves no respawn cell, so teleportChar gives up after its
		// 21 tries; "exit1" leaves only the exit; "secret" lets a room behind a hidden door in view be
		// a candidate, and finds the door when the hero lands by it (seeds 14, 17 and 18 draw a cell of
		// that room, the first six do not)
		String[][] tr = { { "full", "char" }, { "full", "unseen" }, { "secret", "unseen" }, { "exit1", "char" },
				{ "exit2", "char" }, { "entrance", "char" }, { "boss", "char" }, { "boss", "unseen" } };
		for (String[] c : tr) {
			int seeds = c[0].equals("secret") ? 18 : 6;
			for (long seed = 1; seed <= seeds; seed++) {
				Level tl = setup(c[0]);
				LOG.clear();
				Random.pushGenerator(seed);
				final Hero h = hero;
				boolean r = c[1].equals("unseen") ? tele(() -> ScrollOfTeleportation.teleportPreferringUnseen(h))
						: tele(() -> ScrollOfTeleportation.teleportChar(h));
				line("TR", c[0], c[1], seed, r, hero.pos, tl.map[SECRET], Random.Int(), bits(tl.visited));
				Random.popGenerator();
				log("TR" + c[0] + c[1] + seed);
			}
		}
	}

	// ---------- ScrollOfMagicMapping.doRead and StoneOfClairvoyance on a level with secrets ----------

	static SewerLevel secretsLevel() throws Exception {
		SewerLevel lv = roomsLevel(new ArrayList<>());
		lv.map[4 + 7 * W] = Terrain.SECRET_DOOR;
		lv.map[20 + 3 * W] = Terrain.SECRET_DOOR;
		lv.map[22 + 7 * W] = Terrain.SECRET_DOOR;
		lv.map[2 + 12 * W] = Terrain.SECRET_DOOR;
		lv.buildFlagMaps();
		lv.cleanWalls();
		for (int i = 0; i < lv.length(); i++) {
			lv.heroFOV[i] = i % W <= 2 && i / W <= 5;
		}
		return lv;
	}

	static void mapping() throws Exception {
		SewerLevel lv = secretsLevel();
		line("M", "secrets", W, H, map(lv));
		Dungeon.level = lv;
		hero = newHero(3 + 3 * W);
		ScrollOfMagicMapping s = new ScrollOfMagicMapping() {
			@Override
			public void readAnimation() {
				LOG.add("readAnimation");
			}
		};
		s.setCurrent(hero);
		LOG.clear();
		s.doRead();
		line("MM", map(lv), bits(lv.mapped), s.isKnown());
		log("MM");

		for (int cell : new int[] { 3 + 3 * W, 20 + 10 * W, 0, 23 + 13 * W }) {
			lv = secretsLevel();
			Dungeon.level = lv;
			hero = newHero(1 + W);
			LOG.clear();
			call(new StoneOfClairvoyance(), "activate", new Class<?>[] { int.class }, cell);
			line("CV", cell, map(lv), bits(lv.mapped));
			log("CV" + cell);
		}
	}

	// ---------- stones that reach characters: Shock's area charges the hero ----------

	public static class TestChar extends Char {
		{
			HP = HT = 10;
			alignment = Alignment.ENEMY;
		}

		@Override
		protected boolean act() {
			return true;
		}
	}

	static void stones() throws Exception {
		// the last case is open floor at distances 3, 3 and 2 from the stone: the reach ends at 2
		int[][] cases = { {}, { 4 + 4 * W }, { 4 + 4 * W, 5 + 5 * W, 7 + 3 * W, 10 + 3 * W }, { 9 + 3 * W, 2 + 2 * W },
				{ 3 + 3 * W, 6 + 6 * W, 4 + 5 * W } };
		for (int k = 0; k < cases.length; k++) {
			SewerLevel lv = roomsLevel(new ArrayList<>());
			Dungeon.level = lv;
			hero = newHero(1 + W);
			for (int pos : cases[k]) {
				TestChar c = new TestChar();
				c.pos = pos;
				c.sprite = new RecSprite();
				Actor.add(c);
			}
			StoneOfShock s = new StoneOfShock();
			s.setCurrent(hero);
			LOG.clear();
			try {
				call(s, "activate", new Class<?>[] { int.class }, 6 + 3 * W);
			} catch (java.lang.reflect.InvocationTargetException e) {
				// CellEmitter.center needs the scene; the characters were reached before it
				if (!(e.getCause() instanceof NullPointerException)) throw e;
			}
			// Paralysis marks every character the shock reached; their count charges the hero
			StringBuilder hit = new StringBuilder();
			for (Char ch : Actor.chars()) {
				if (ch.buff(Paralysis.class) != null) hit.append(hit.length() > 0 ? "," : "").append(ch.pos);
			}
			line("SH", k, hit.length() == 0 ? "-" : hit.toString());
			LOG.clear();
		}
	}

	// ---------- items used on items: Identify, DetectMagic, Enchantment; Aggression on characters ----------

	static void inventory() throws Exception {
		String[] kinds = { "sword", "cursedsword", "hiddencurse", "blazing5", "cursedarmor", "glyph6", "stones", "food" };
		for (String kind : kinds) {
			hero = newHero(0);
			Item item = upgradeCase(kind);
			LOG.clear();
			ScrollOfIdentify.IDItem(item);
			line("ID", kind, desc(item));
			log("ID" + kind);
		}
		for (String kind : kinds) {
			hero = newHero(0);
			Item item = upgradeCase(kind);
			StoneOfDetectMagic stone = new StoneOfDetectMagic();
			stone.setCurrent(hero);
			line("DU", kind, call(stone, "usableOnItem", new Class<?>[] { Item.class }, item));
			LOG.clear();
			call(stone, "onItemSelected", new Class<?>[] { Item.class }, item);
			line("DM", kind, desc(item), fb(hero.cooldown()));
			log("DM" + kind);
		}
		for (String kind : kinds) {
			for (long seed = 1; seed <= 3; seed++) {
				hero = newHero(0);
				Item item = upgradeCase(kind);
				StoneOfEnchantment stone = new StoneOfEnchantment();
				stone.setCurrent(hero);
				boolean usable = (Boolean) call(stone, "usableOnItem", new Class<?>[] { Item.class }, item);
				if (!usable) {
					line("EU", kind, seed, usable);
					continue;
				}
				LOG.clear();
				Random.pushGenerator(seed);
				call(stone, "onItemSelected", new Class<?>[] { Item.class }, item);
				line("EN", kind, seed, desc(item), Random.Int());
				Random.popGenerator();
				log("EN" + kind + seed);
			}
		}
		SewerLevel lv = roomsLevel(new ArrayList<>());
		Dungeon.level = lv;
		for (int cell : new int[] { 4 + 4 * W, 1 + W, 6 + 6 * W }) {
			hero = newHero(1 + W);
			TestChar c = new TestChar();
			c.pos = 4 + 4 * W;
			c.sprite = new RecSprite();
			Actor.add(c);
			StoneOfAggression stone = new StoneOfAggression();
			stone.setCurrent(hero);
			try {
				call(stone, "activate", new Class<?>[] { int.class }, cell);
			} catch (java.lang.reflect.InvocationTargetException e) {
				// CellEmitter.center needs the scene; the buff was given before it
				if (!(e.getCause() instanceof NullPointerException)) throw e;
			}
			Char ch = Actor.findChar(cell);
			StoneOfAggression.Aggression a = ch == null ? null : ch.buff(StoneOfAggression.Aggression.class);
			line("AG", cell, a == null ? "-" : Integer.toString(fb(a.cooldown())),
					a == null ? "-" : Integer.toString(fb(a.iconFadePercent())), a == null ? "-" : a.type.name(),
					a == null ? "-" : Boolean.toString(a.announced));
			LOG.clear();
		}
	}
}
