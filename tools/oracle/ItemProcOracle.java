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
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Dewdrop;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfIdentify;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.watabou.noosa.Game;
import com.watabou.utils.FileUtils;
import com.watabou.utils.SparseArray;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;

// Prints what the original gives for the item calls the review of the items base found crashing in
// the port, for tests/spec/item_proc.spec.luau: Weapon.proc and Armor.proc with no hero involved
// (the damage returned and the identification counters), the armor curse table (Corrosion is the
// armor curse, not the buff), and Heap.burn's effect on a heap's contents. The original is the build
// of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-item-proc.sh > tests/fixtures/item_proc.txt
// Heap.burn runs with the cell out of the hero's view: in view it calls Heap.burnFX, whose
// CellEmitter.get needs GameScene.emitter(), null with no scene, so headless it throws. The
// effects change nothing in the heap, so its contents are the same either way.
public class ItemProcOracle {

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

	static Field field(Class<?> c, String n) throws Exception {
		for (Class<?> k = c; k != null; k = k.getSuperclass()) {
			try {
				Field f = k.getDeclaredField(n);
				f.setAccessible(true);
				return f;
			} catch (NoSuchFieldException e) {
				// look in the superclass
			}
		}
		throw new NoSuchFieldException(n);
	}

	static String flt(Object o, Class<?> c, String n) throws Exception {
		return Float.toString(field(c, n).getFloat(o));
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("item-proc-profile");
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
		Dungeon.hero = new Hero();

		// Weapon.proc: a rat hits a rat with a weapon (no MagicImmune, no BodyForm, not the hero)
		for (int dmg : new int[] { 5, 0, -2, 17 }) {
			WornShortsword w = new WornShortsword();
			int r = w.proc(new Rat(), new Rat(), dmg);
			line("W", dmg, r, flt(w, Weapon.class, "usesLeftToID"), flt(w, Weapon.class, "availableUsesToID"));
		}

		// Armor.proc: a rat wearing armor is hit, as an enemy of the hero and as an ally
		for (String side : new String[] { "ENEMY", "ALLY" }) {
			for (int dmg : new int[] { 5, 0, -3, 12 }) {
				ClothArmor a = new ClothArmor();
				Rat defender = new Rat();
				defender.alignment = Char.Alignment.valueOf(side);
				int r = a.proc(new Rat(), defender, dmg);
				line("A", side, dmg, r, flt(a, Armor.class, "usesLeftToID"), flt(a, Armor.class, "availableUsesToID"));
			}
		}

		// Armor.Glyph's curse table: Corrosion there is items.armor.curses.Corrosion
		Field cf = field(Armor.Glyph.class, "curses");
		Class<?>[] curses = (Class<?>[]) cf.get(null);
		for (int i = 0; i < curses.length; i++) {
			line("C", i, name(curses[i]));
		}

		// Heap.burn on heaps of a scroll, a dewdrop and food
		String[][] cases = { { "scroll", "food" }, { "dewdrop" }, { "scroll" }, { "food" }, { "dewdrop", "food" } };
		for (String[] c : cases) {
			Level level = new SewerLevel();
			level.setSize(8, 8);
			level.heaps = new SparseArray<>();
			Dungeon.level = level;
			Heap h = new Heap();
			h.pos = 20;
			level.heaps.put(h.pos, h);
			for (String it : c) {
				Item item = it.equals("scroll") ? new ScrollOfIdentify() : it.equals("dewdrop") ? new Dewdrop() : new Food();
				h.drop(item);
			}
			h.burn();
			StringBuilder items = new StringBuilder();
			for (Item i : h.items) {
				if (items.length() > 0) items.append(',');
				items.append(name(i.getClass()));
			}
			line("H", String.join("+", c), h.items.size(), items.length() == 0 ? "-" : items.toString(),
					level.heaps.get(h.pos) != null);
		}
		Dungeon.level = null;
		Dungeon.hero = null;
	}
}
