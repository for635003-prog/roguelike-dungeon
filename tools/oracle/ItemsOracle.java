import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Dewdrop;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.Waterskin;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.SkeletonKey;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.Bag;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.VelvetPouch;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MeleeWeapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.MissileWeapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSpriteSheet;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

// Prints what the original's item base gives, for tests/spec/items.spec.luau, which makes the same
// calls on the port: the potion and scroll labels for seeds, ItemStatusHandler's restore, the
// Generator's decks, draws and saves, item stats and text, and Item, Bag and Heap saves. The
// original is the build of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless
// on JDK 17):
//   bash tools/oracle/run-items.sh > tests/fixtures/items.txt
// Every line starts with a tag. Floats are printed as Float.toString or, where marked, as their
// bits; class names drop "com.shatteredpixel.shatteredpixeldungeon."; strings escape \ and newlines.
public class ItemsOracle {

	static final StringBuilder out = new StringBuilder();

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

	static String floats(float[] a) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < a.length; i++) {
			if (i > 0) b.append(',');
			b.append(a[i]);
		}
		return b.length() == 0 ? "[]" : b.toString();
	}

	// what an item is after Generator made it: class, true level, cursed, quantity, enchantment/glyph
	static String desc(Item item) {
		if (item == null) return "null";
		String ench = "-";
		if (item instanceof Weapon && ((Weapon) item).enchantment != null) {
			ench = name(((Weapon) item).enchantment.getClass());
		} else if (item instanceof Armor && ((Armor) item).glyph != null) {
			ench = name(((Armor) item).glyph.getClass());
		}
		return name(item.getClass()) + " " + item.trueLevel() + " " + item.cursed + " " + item.quantity() + " " + ench;
	}

	// the Generator's state, read back through the bundle it stores
	static void state(String tag) {
		Bundle b = new Bundle();
		Generator.storeInBundle(b);
		line("GS", tag, "GEN", b.getBoolean("first_deck"), floats(b.getFloatArray("general_probs")));
		for (Generator.Category cat : Generator.Category.values()) {
			String n = cat.name().toLowerCase();
			if (!b.contains(n + "_probs")) {
				line("GS", tag, cat.name(), "-");
				continue;
			}
			line("GS", tag, cat.name(), floats(b.getFloatArray(n + "_probs")),
					b.contains(n + "_using_probs2") ? Boolean.toString(b.getBoolean(n + "_using_probs2")) : "-",
					b.contains(n + "_seed") ? Long.toString(b.getLong(n + "_seed")) : "-",
					b.contains(n + "_dropped") ? Integer.toString(b.getInt(n + "_dropped")) : "-");
		}
	}

	static void labels(String tag, long seed) {
		Bundle b = new Bundle();
		Scroll.save(b);
		Potion.save(b);
		StringBuilder s = new StringBuilder();
		for (Class<?> c : Generator.Category.SCROLL.classes) {
			s.append(' ').append(b.getString(c.getSimpleName() + "_label"));
			if (b.getBoolean(c.getSimpleName() + "_known")) s.append('*');
		}
		line("L", tag, seed, "S" + s);
		s = new StringBuilder();
		for (Class<?> c : Generator.Category.POTION.classes) {
			s.append(' ').append(b.getString(c.getSimpleName() + "_label"));
			if (b.getBoolean(c.getSimpleName() + "_known")) s.append('*');
		}
		line("L", tag, seed, "P" + s);
	}

	static String known(Iterable<? extends Class<?>> set) {
		StringBuilder s = new StringBuilder();
		for (Class<?> c : set) s.append(s.length() > 0 ? "," : "").append(c.getSimpleName());
		return s.length() == 0 ? "-" : s.toString();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("items-profile");
		int code = 0;
		try {
			// the platform, as tools/oracle/levelgen/LevelGenOracle sets it up
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = "4.0.3";
			Game.versionCode = 932;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			// the port's text is the original's English; a fresh profile would take the system's language
			SPDSettings.language(Languages.ENGLISH);
			Messages.setup(Languages.ENGLISH);

			run();
			OutputStream o = System.out;
			o.write(out.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	static void run() throws Exception {
		Dungeon.hero = null;

		// the ItemSpriteSheet images the item base reads (the sprites package is not ported yet)
		for (Field f : ItemSpriteSheet.class.getFields()) {
			String n = f.getName();
			if (f.getType() == int.class && (n.startsWith("POTION_") || n.startsWith("SCROLL_") || n.endsWith("_HOLDER")
					|| List.of("SOMETHING", "GOLD", "DEWDROP", "WATERSKIN", "POUCH", "RATION", "WORN_SHORTSWORD",
							"ARMOR_CLOTH", "THROWING_STONE").contains(n))) {
				line("IS", n, f.getInt(null));
			}
		}

		// ---- labels: Dungeon.init's pushGenerator(seed + 1), Scroll.initLabels, Potion.initColors ----
		long[] seeds = { 0, 1, 2, 3, 7, 42, 1000, 99999, 123456789L, 5429503678975L, -5, -1234567890123L };
		for (long seed : seeds) {
			Random.pushGenerator(seed + 1);
			Scroll.initLabels();
			Potion.initColors();
			labels("init", seed);
			line("L", "init", seed, "next", Random.Long());
			Random.popGenerator();
		}

		// ---- ItemStatusHandler's restore: labels kept, the rest drawn in class order ----
		for (long seed : new long[] { 11, 12 }) {
			Bundle b = new Bundle();
			b.put("ScrollOfUpgrade_label", "TIWAZ");
			b.put("ScrollOfUpgrade_known", false);
			b.put("ScrollOfIdentify_label", "KAUNAN");
			b.put("ScrollOfIdentify_known", true);
			b.put("ScrollOfRage_label", "ODAL");
			b.put("ScrollOfMagicMapping_known", true);
			b.put("ScrollOfTerror_known", false);
			b.put("PotionOfHealing_label", "crimson");
			b.put("PotionOfHealing_known", true);
			b.put("PotionOfExperience_label", "jade");
			b.put("PotionOfStrength_known", true);
			Random.pushGenerator(seed);
			Scroll.restore(b);
			Potion.restore(b);
			labels("restore", seed);
			line("L", "restore", seed, "known", known(Scroll.getKnown()), known(Potion.getKnown()));
			line("L", "restore", seed, "unknown", known(Scroll.getUnknown()), known(Potion.getUnknown()));
			line("L", "restore", seed, "next", Random.Long());
			Random.popGenerator();
		}

		generator();

		Dungeon.hero = null;
		stats();
		saves();
	}

	// ---------- Generator ----------

	static void reset(long seed) {
		Random.pushGenerator(seed);
		Generator.fullReset();
		Random.popGenerator();
	}

	static Item draw(long outer) {
		Random.pushGenerator(outer);
		Item item = Generator.random();
		Random.popGenerator();
		return item;
	}

	static void generator() throws Exception {
		// MissileWeapon.enchant attaches a buff to the hero, as in a real run
		Dungeon.hero = new Hero();

		long[] seeds = { 1, 2, 3, 42, 5429503678975L };
		for (long seed : seeds) {
			reset(seed);
			state("reset" + seed);
		}

		// a run of category draws, each on an outer generator of its own
		for (long seed : new long[] { 1, 42 }) {
			reset(seed);
			for (int n = 1; n <= 120; n++) {
				Dungeon.depth = 1 + (n * 7) % 26;
				line("GR", seed, n, Dungeon.depth, desc(draw(seed * 7 + n)));
			}
			state("run" + seed);
		}

		// each category, its defaults, and the tier tables
		reset(42);
		Dungeon.depth = 7;
		Generator.Category[] cats = Generator.Category.values();
		for (int c = 0; c < cats.length; c++) {
			for (int k = 0; k < 3; k++) {
				Random.pushGenerator(1000 + c * 10 + k);
				line("GC", cats[c].name(), k, desc(Generator.random(cats[c])));
				Random.popGenerator();
			}
			for (int k = 0; k < 2; k++) {
				Random.pushGenerator(5000 + c * 10 + k);
				line("GD", cats[c].name(), k, desc(Generator.randomUsingDefaults(cats[c])));
				Random.popGenerator();
			}
		}
		for (int k = 0; k < 10; k++) {
			Random.pushGenerator(7000 + k);
			line("GU", k, desc(Generator.randomUsingDefaults()));
			Random.popGenerator();
		}
		for (int fs = -1; fs <= 6; fs++) {
			Random.pushGenerator(8000 + fs);
			line("GT", "armor", fs, desc(Generator.randomArmor(fs)));
			line("GT", "weapon", fs, desc(Generator.randomWeapon(fs)), desc(Generator.randomWeapon(fs, true)));
			line("GT", "missile", fs, desc(Generator.randomMissile(fs)), desc(Generator.randomMissile(fs, true)));
			Random.popGenerator();
		}
		Random.pushGenerator(8100);
		line("GT", "depth", desc(Generator.randomArmor()), desc(Generator.randomWeapon()),
				desc(Generator.randomWeapon(true)), desc(Generator.randomMissile()), desc(Generator.randomMissile(true)));
		Random.popGenerator();
		state("categories");

		for (int k = 0; k < 14; k++) {
			Random.pushGenerator(9000 + k);
			line("GA", k, desc(Generator.randomArtifact()));
			Random.popGenerator();
		}
		reset(43);
		line("GA", "remove", Generator.removeArtifact(SkeletonKey.class), Generator.removeArtifact(SkeletonKey.class));
		Random.pushGenerator(9100);
		Item gold = Generator.random(Generator.Category.GOLD);
		Item food = Generator.random(Generator.Category.FOOD);
		Item potion = Generator.random(Generator.Category.POTION);
		Random.popGenerator();
		line("GA", "drawn", desc(gold), desc(food), desc(potion));
		Generator.undoDrop(food);
		Generator.undoDrop(potion);
		Generator.undoDrop(PotionOfHealing.class);
		Generator.undoDrop(Item.class);
		state("undo");

		// save, draw on, restore, draw the same: the decks replay
		Dungeon.depth = 1;
		reset(7);
		for (int n = 1; n <= 15; n++) line("GP", "a", n, desc(draw(700 + n)));
		Bundle saved = new Bundle();
		Generator.storeInBundle(saved);
		line("GB", saved.toString());
		for (int n = 16; n <= 30; n++) line("GP", "b", n, desc(draw(700 + n)));
		state("before");
		Random.pushGenerator(999);
		Generator.restoreFromBundle(saved);
		Random.popGenerator();
		state("restored");
		for (int n = 16; n <= 30; n++) line("GP", "c", n, desc(draw(700 + n)));
		state("after");

		// a save from before v3.3.0: 11 artifact probs
		Bundle old = new Bundle();
		old.put("first_deck", true);
		old.put("artifact_probs", new float[] { 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 1 });
		old.put("artifact_seed", 1234567L);
		old.put("artifact_dropped", 4);
		Random.pushGenerator(998);
		Generator.restoreFromBundle(old);
		Random.popGenerator();
		state("old");
	}

	// ---------- stats and text ----------

	static void stats() throws Exception {
		for (int t = 1; t <= 5; t++) {
			final int tier = t;
			// set after construction: inside an anonymous subclass, `tier` would name the field
			MeleeWeapon w = new MeleeWeapon();
			w.tier = tier;
			MissileWeapon m = new MissileWeapon() {
			};
			m.tier = tier;
			Armor a = new Armor(tier);
			for (int lvl = -3; lvl <= 16; lvl++) {
				w.masteryPotionBonus = false;
				m.masteryPotionBonus = false;
				a.masteryPotionBonus = false;
				String plain = w.STRReq(lvl) + " " + m.STRReq(lvl) + " " + a.STRReq(lvl);
				w.masteryPotionBonus = true;
				m.masteryPotionBonus = true;
				a.masteryPotionBonus = true;
				String mastery = w.STRReq(lvl) + " " + m.STRReq(lvl) + " " + a.STRReq(lvl);
				line("SS", tier, lvl, plain, mastery);
				line("SD", tier, lvl, w.min(lvl), w.max(lvl), m.min(lvl), m.max(lvl), a.DRMin(lvl), a.DRMax(lvl),
						fb(m.durabilityPerUse(lvl)));
				for (Armor.Augment aug : Armor.Augment.values()) {
					a.augment = aug;
					line("SA", tier, lvl, aug.name(), a.DRMin(lvl), a.DRMax(lvl), aug.evasionFactor(lvl),
							aug.defenseFactor(lvl));
				}
				a.augment = Armor.Augment.NONE;
				for (Weapon.Augment aug : Weapon.Augment.values()) {
					m.augment = aug;
					line("SM", tier, lvl, aug.name(), fb(m.durabilityPerUse(lvl)));
				}
				m.augment = Weapon.Augment.NONE;
			}
			Dungeon.challenges = Challenges.NO_ARMOR;
			line("SN", tier, a.DRMin(0), a.DRMax(0), a.DRMin(3), a.DRMax(3));
			Dungeon.challenges = 0;
		}
		for (Weapon.Augment aug : Weapon.Augment.values()) {
			StringBuilder s = new StringBuilder();
			for (int dmg = 0; dmg <= 40; dmg++) s.append(dmg > 0 ? "," : "").append(aug.damageFactor(dmg));
			line("SF", aug.name(), s, fb(aug.delayFactor(1f)), fb(aug.delayFactor(1.5f)), fb(aug.damageFactor(3.5f)));
		}

		// the kit, and the base classes' values
		WornShortsword ws = new WornShortsword();
		ClothArmor ca = new ClothArmor();
		ThrowingStone st = new ThrowingStone();
		for (int lvl = -1; lvl <= 4; lvl++) {
			ws.level(lvl);
			ca.level(lvl);
			st.level(lvl);
			line("SK", lvl, ws.STRReq(), ws.min(), ws.max(), ca.STRReq(), ca.DRMin(), ca.DRMax(), st.STRReq(), st.min(),
					st.max(), fb(st.durabilityPerUse()), ws.buffedLvl(), ca.buffedLvl(), st.buffedLvl());
		}
		ws.level(0);
		ca.level(0);
		st.level(0);
		for (int t = 1; t <= 5; t++) {
			final int tier = t;
			MeleeWeapon w = new MeleeWeapon();
			w.tier = tier;
			Armor a = new Armor(tier);
			StringBuilder s = new StringBuilder();
			for (int lvl = 0; lvl <= 3; lvl++) {
				for (int flags = 0; flags < 8; flags++) {
					w.level(lvl);
					a.level(lvl);
					w.levelKnown = a.levelKnown = (flags & 1) != 0;
					w.cursed = a.cursed = (flags & 2) != 0;
					w.cursedKnown = a.cursedKnown = (flags & 4) != 0;
					s.append(s.length() > 0 ? "," : "").append(w.value()).append('/').append(a.value());
				}
			}
			line("SV", tier, s);
		}
		StringBuilder sv = new StringBuilder();
		for (int q = 1; q <= 4; q++) {
			st.quantity(q);
			Food f = new Food();
			f.quantity(q);
			sv.append(st.value()).append('/').append(f.value()).append(' ');
		}
		st.quantity(3);
		line("SV", "kit", sv.toString().trim());

		// text: titles, names, info and status as the item window shows them, with no hero
		List<Item> items = new ArrayList<>();
		items.add(ws);
		WornShortsword ws2 = new WornShortsword();
		ws2.upgrade(2);
		ws2.identify();
		items.add(ws2);
		WornShortsword ws3 = new WornShortsword();
		ws3.cursed = true;
		ws3.cursedKnown = true;
		items.add(ws3);
		WornShortsword ws4 = new WornShortsword();
		ws4.cursedKnown = true;
		ws4.augment = Weapon.Augment.SPEED;
		items.add(ws4);
		items.add(ca);
		ClothArmor ca2 = new ClothArmor();
		ca2.upgrade(1);
		ca2.levelKnown = true;
		ca2.augment = Armor.Augment.DEFENSE;
		items.add(ca2);
		ClothArmor ca3 = new ClothArmor();
		ca3.cursedKnown = true;
		items.add(ca3);
		items.add(st);
		ThrowingStone st2 = new ThrowingStone();
		st2.identify();
		st2.quantity(1);
		items.add(st2);
		ThrowingStone st3 = new ThrowingStone();
		st3.level(1);
		st3.levelKnown = true;
		st3.augment = Weapon.Augment.DAMAGE;
		items.add(st3);
		Food food = new Food();
		food.quantity(2);
		items.add(food);
		Waterskin ws0 = new Waterskin();
		items.add(ws0);
		Waterskin wsFull = new Waterskin();
		wsFull.fill();
		items.add(wsFull);
		items.add(new Gold(42));
		items.add(new Gold());
		items.add(new Dewdrop());
		items.add(new VelvetPouch());
		for (int i = 0; i < items.size(); i++) {
			Item it = items.get(i);
			line("ST", i, name(it.getClass()), it.image(), esc(it.title()), esc(it.name()), esc(it.status()),
					it.isIdentified(), it.isUpgradable(), it.visiblyUpgraded(), it.visiblyCursed(),
					esc(it.defaultAction()), String.join(",", it.actions(null)));
			line("SI", i, esc(it.info()));
			line("SO", i, Generator.Category.order(it) >= Short.MAX_VALUE ? "image" : Integer.toString(Generator.Category.order(it)));
		}
	}

	// ---------- saves ----------

	static void put(String tag, Object o) {
		Bundle b = new Bundle();
		if (o instanceof Item) b.put("item", (Item) o);
		else b.put("heap", (Heap) o);
		line(tag, b.toString());
	}

	static String heap(Heap h) {
		StringBuilder s = new StringBuilder();
		for (Item i : h.items) s.append(s.length() > 0 ? "," : "").append(name(i.getClass()).replaceAll(".*\\.", ""))
				.append('x').append(i.quantity());
		return h.type.name() + " " + h.haunted + " " + (s.length() == 0 ? "-" : s.toString());
	}

	static void saves() throws Exception {
		WornShortsword ws = new WornShortsword();
		ws.upgrade(2);
		ws.identify();
		ws.augment = Weapon.Augment.DAMAGE;
		put("BI", ws);
		ClothArmor ca = new ClothArmor();
		ca.upgrade(1);
		ca.cursedKnown = true;
		ca.augment = Armor.Augment.EVASION;
		put("BI", ca);
		ThrowingStone st = new ThrowingStone();
		st.setID = 1234567890123456789L;
		st.damage(30);
		st.identify();
		put("BI", st);
		Waterskin w = new Waterskin();
		w.fill();
		put("BI", w);
		Food f = new Food();
		f.quantity(3);
		put("BI", f);
		put("BI", new Gold(77));
		put("BI", new Dewdrop());

		// a bag: what collect sorts, and what a bag saves
		Bag bag = new Bag();
		Gold g = new Gold(5);
		Item[] order = { g, st, new Food(), new Waterskin(), ws, new VelvetPouch(), ca, new Food(), new Dewdrop() };
		for (Item i : order) line("BC", name(i.getClass()), i.collect(bag));
		StringBuilder s = new StringBuilder();
		for (Item i : bag.items) s.append(s.length() > 0 ? "," : "").append(name(i.getClass())).append('x').append(i.quantity());
		line("BO", s);
		put("BB", bag);

		// detach and split a stack of thrown weapons
		Item one = st.detach(bag);
		line("BD", desc(one), st.quantity(), ((MissileWeapon) one).parent == st, fb(((MissileWeapon) one).durabilityLeft()),
				fb(st.durabilityLeft()), one.isSimilar(st));
		Item dupe = ws.duplicate();
		Item virt = ws.virtual();
		line("BD", desc(dupe), dupe.levelKnown, desc(virt), virt.levelKnown);

		// a heap: drops, merges, the bottom for dew, replace, remove, pick up
		Heap h = new Heap();
		h.pos = 5;
		h.type = Heap.Type.CHEST;
		h.drop(new Gold(10));
		line("BH", "drop", heap(h));
		h.drop(new Dewdrop());
		line("BH", "drop", heap(h));
		h.drop(new Gold(5));
		line("BH", "drop", heap(h));
		ThrowingStone a1 = new ThrowingStone();
		a1.setID = 42;
		a1.damage(60);
		ThrowingStone a2 = new ThrowingStone();
		a2.setID = 42;
		a2.damage(70);
		h.drop(a1);
		h.drop(a2);
		line("BH", "stones", heap(h), fb(a1.durabilityLeft()), fb(a2.durabilityLeft()));
		Food food = new Food();
		h.drop(food);
		h.drop(new Food());
		h.drop(new Dewdrop());
		h.drop(new ClothArmor());
		line("BH", "drop", heap(h));
		h.replace(food, new Gold(3));
		line("BH", "replace", heap(h));
		ClothArmor cursed = new ClothArmor();
		cursed.cursed = true;
		h.drop(cursed);
		h.setHauntedIfCursed();
		line("BH", "haunted", heap(h), cursed.cursedKnown);
		line("BH", "pickup", desc(h.pickUp()), heap(h));
		h.remove(h.items.getLast());
		line("BH", "remove", heap(h));
		put("BJ", h);

		Heap sale = new Heap();
		sale.type = Heap.Type.FOR_SALE;
		sale.drop(new Gold(4));
		sale.drop(new Gold(6));
		sale.drop(new Dewdrop());
		line("BH", "sale", heap(sale));
	}
}
