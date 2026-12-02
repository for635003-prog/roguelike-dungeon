import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Bones;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Belongings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MeleeWeapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.watabou.noosa.Game;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.IdentityHashMap;

// Prints which item the original's Bones.leave keeps for a dying hero, for tests/spec/bones.spec.luau,
// which makes the same calls on the port. The original is the build of tools/oracle/levelgen
// (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-bones.sh > tests/fixtures/bones.txt
//
// Each case equips a fresh hero by setting Belongings' fields directly (no doEquip), fills the
// quick slots and the backpack, pushes a generator of the seed and calls Bones.leave() in an
// unseeded, non-daily run. Bones keeps the picked item in its private static `item`, read here by
// reflection; bones.dat goes to a temporary profile.
//
// Lines: "B <case> <seed> <item> <quantity> <next>", where <item> is the label the case gave the
// object Bones kept ("null" for none), <quantity> its quantity after leave ("-" for none) and
// <next> the next Random.Int() of the pushed generator, which shows how many draws leave made.
public class BonesOracle {

	static final StringBuilder out = new StringBuilder();

	static final IdentityHashMap<Item, String> labels = new IdentityHashMap<>();

	static <T extends Item> T label(String name, T item) {
		labels.put(item, name);
		return item;
	}

	static MeleeWeapon weapon(String name, int level) {
		MeleeWeapon w = new MeleeWeapon();
		w.level(level);
		return label(name, w);
	}

	static Food food(String name, int quantity) {
		Food f = new Food();
		f.quantity(quantity);
		return label(name, f);
	}

	// a fresh hero for the case, set as Dungeon.hero, with the quick slots filled
	static Hero equip(String c) {
		labels.clear();
		Hero hero = new Hero();
		Belongings b = hero.belongings;
		Dungeon.quickslot.reset();
		switch (c) {
			case "full":
			case "lost": {
				b.weapon = weapon("weapon", 1);
				b.armor = label("armor", new Armor(2));
				b.artifact = label("artifact", new Artifact());
				b.misc = label("misc", new Ring());
				b.ring = label("ring", new Ring());
				Food food = food("food", 3);
				WornShortsword sword = label("sword", new WornShortsword());
				b.backpack.items.add(food);
				b.backpack.items.add(weapon("packWeapon", 3));
				b.backpack.items.add(label("cloth", new ClothArmor()));
				b.backpack.items.add(sword);
				Dungeon.quickslot.setSlot(0, food);
				Dungeon.quickslot.setSlot(2, sword);
				Dungeon.quickslot.setSlot(4, food("emptyFood", 0));
				if (c.equals("lost")) {
					b.lostInventory(true);
				}
				break;
			}
			case "champion":
				b.weapon = weapon("weapon", 1);
				b.secondWep = weapon("secondWep", 2);
				b.backpack.items.add(food("food", 5));
				break;
			case "championWeaker":
				b.weapon = weapon("weapon", 3);
				b.secondWep = weapon("secondWep", 1);
				b.backpack.items.add(food("food", 5));
				break;
			case "secondOnly":
				b.secondWep = weapon("secondWep", 0);
				break;
			case "kit":
				b.weapon = label("weapon", new WornShortsword());
				b.armor = label("armor", new ClothArmor());
				b.backpack.items.add(food("food", 2));
				b.backpack.items.add(weapon("packWeapon", 0));
				break;
			default:
				throw new IllegalArgumentException(c);
		}
		Dungeon.hero = hero;
		return hero;
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("bones-profile");
		int code = 0;
		try {
			// the platform, as tools/oracle/ItemsOracle sets it up
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = "4.0.3";
			Game.versionCode = 932;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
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
		Field kept = Bones.class.getDeclaredField("item");
		kept.setAccessible(true);

		// an unseeded, non-daily run on the main path
		Dungeon.daily = false;
		Dungeon.customSeedText = "";
		Dungeon.depth = 1;
		Dungeon.branch = 0;
		Statistics.deepestFloor = 1;

		String[] cases = { "full", "lost", "champion", "championWeaker", "secondOnly", "kit" };
		for (String c : cases) {
			for (long seed = 1; seed <= 60; seed++) {
				equip(c);
				Random.pushGenerator(seed);
				Bones.leave();
				int next = Random.Int();
				Random.popGenerator();
				Item item = (Item) kept.get(null);
				String name = item == null ? "null" : labels.getOrDefault(item, "?");
				String quantity = item == null ? "-" : Integer.toString(item.quantity());
				out.append("B ").append(c).append(' ').append(seed).append(' ').append(name).append(' ')
						.append(quantity).append(' ').append(next).append('\n');
			}
		}
	}
}
