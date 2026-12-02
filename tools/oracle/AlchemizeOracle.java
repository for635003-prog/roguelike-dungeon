import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Shopkeeper;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.items.spells.Alchemize;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.RatSkull;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.RedButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndBag;
import com.watabou.input.KeyBindings;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.ArrayList;

// Prints what the original's Alchemize window and item selector do, for
// tests/spec/alchemize.spec.luau:
//   bash tools/oracle/run-alchemize.sh > tests/fixtures/alchemize.txt
// The same headless run as WindowsBOracle (compiled beside it, with UiCoreOracle, WindowsAOracle and
// the cases files whose tree dump, scenes, new game and helpers it uses): libGDX headless with a GL
// that does nothing, the original's FreeType text, WindowsACases' warrior's new game (seed 1) and
// floor 1, a PixelScene as Game.scene() and a GameScene allocated without its constructor. The
// original is compiled unchanged; nothing replaces its classes.
public class AlchemizeOracle {

	static final int[][] SCREENS = {
			{360, 640, 1, 0},
			{640, 360, 1, 0},
	};

	public static void main(String[] args) {
		try {
			java.util.Locale.setDefault(java.util.Locale.ENGLISH);
			String base = System.getProperty("rd.profile");
			HeadlessApplicationConfiguration config = new HeadlessApplicationConfiguration();
			config.preferencesDirectory = base + "/prefs/";
			new HeadlessApplication(new ApplicationAdapter() {
			}, config);
			Gdx.app.setLogLevel(com.badlogic.gdx.Application.LOG_NONE);
			Gdx.gl = Gdx.gl20 = UiCoreOracle.nothing(GL20.class);
			final com.badlogic.gdx.Graphics headless = Gdx.graphics;
			Gdx.graphics = (com.badlogic.gdx.Graphics) Proxy.newProxyInstance(
					com.badlogic.gdx.Graphics.class.getClassLoader(), new Class<?>[]{com.badlogic.gdx.Graphics.class},
					(proxy, m, a) -> {
						if (m.getName().equals("getBackBufferWidth")) return Game.width;
						if (m.getName().equals("getBackBufferHeight")) return Game.height;
						return m.invoke(headless, a);
					});
			final com.badlogic.gdx.Input headlessInput = Gdx.input;
			Gdx.input = (com.badlogic.gdx.Input) Proxy.newProxyInstance(
					com.badlogic.gdx.Input.class.getClassLoader(), new Class<?>[]{com.badlogic.gdx.Input.class},
					(proxy, m, a) -> {
						if (m.getName().equals("isPeripheralAvailable")
								&& a[0] == com.badlogic.gdx.Input.Peripheral.HardwareKeyboard) return true;
						return m.invoke(headlessInput, a);
					});
			Game.version = "4.0.3";
			Game.versionCode = 932;
			Game.instance = (Game) UiCoreOracle.unsafe().allocateInstance(Game.class);
			Game.platform = new WindowsAOracle.WndPlatform();
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + "/" + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base + "/");
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			run();
			System.out.print(UiCoreOracle.out);
			System.out.flush();
		} catch (Throwable t) {
			System.out.print(UiCoreOracle.out);
			System.out.flush();
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static void run() throws Exception {
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			WindowsBCases.clear();
			Dungeon.challenges = 0;
			WindowsAOracle.noScenes();
			WindowsACases.newGame();
			PixelScene scene = new PixelScene();
			scene.create();
			WindowsAOracle.scenes(scene);
			p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + PixelScene.defaultZoom + " "
					+ PixelScene.landscape());
			cases();
			WindowsBCases.clear();
		}
	}

	static WndBag.ItemSelector selector() throws Exception {
		Field fl = Alchemize.class.getDeclaredField("itemSelector");
		fl.setAccessible(true);
		return (WndBag.ItemSelector) fl.get(null);
	}

	static void consume(Alchemize.WndAlchemizeItem w) throws Exception {
		Method m = Alchemize.WndAlchemizeItem.class.getDeclaredMethod("consumeAlchemize");
		m.setAccessible(true);
		m.invoke(w);
	}

	static int b(boolean v) {
		return v ? 1 : 0;
	}

	static void cases() throws Exception {
		Hero hero = Dungeon.hero;
		Group gs = WindowsAOracle.gameScene;
		Item dagger = hero.belongings.getItem(Dagger.class);
		Item potions = hero.belongings.getItem(PotionOfHealing.class);
		Item upgrades = hero.belongings.getItem(ScrollOfUpgrade.class);
		ThrowingKnife knives = hero.belongings.getItem(ThrowingKnife.class);
		Item seeds = hero.belongings.getItem(Sungrass.Seed.class);
		Item skull = new RatSkull();
		Item spell = new Alchemize().quantity(8);
		Item one = new Alchemize();

		// the spell's own numbers and its selector
		WndBag.ItemSelector sel = selector();
		WindowsBCases.selector("alchemize", sel);
		Item[] items = {dagger, potions, upgrades, knives, seeds, skull, spell, one};
		String[] names = {"dagger", "potions", "upgrades", "knives", "seeds", "skull", "spell", "one"};
		for (int i = 0; i < items.length; i++) {
			Item it = items[i];
			p("E alchemize item " + names[i] + " " + it.quantity() + " " + it.value() + " " + it.energyVal() + " "
					+ b(Shopkeeper.canSell(it)) + " " + b(sel.itemSelectable(it)));
		}

		// the window for each item
		for (int i = 0; i < items.length; i++) {
			UiCoreOracle.dump("alchemize wnd " + names[i], new Alchemize.WndAlchemizeItem(items[i], null));
			WindowsBCases.forgetInfo();
		}
		knives.extraThrownLeft = true;
		UiCoreOracle.dump("alchemize wnd knives left", new Alchemize.WndAlchemizeItem(knives, null));
		WindowsBCases.forgetInfo();
		knives.extraThrownLeft = false;
		WindowsBCases.clear();

		// a trinket asks first; its "no" closes both windows
		Alchemize.WndAlchemizeItem w = new Alchemize.WndAlchemizeItem(skull, null);
		gs.addToFront(w);
		ArrayList<RedButton> bs = WindowsBCases.ofClass(w, RedButton.class);
		WindowsBCases.click(bs.get(bs.size() - 1));
		Window o = WindowsBCases.last(gs);
		UiCoreOracle.dump("alchemize skull warn", o);
		ArrayList<RedButton> ob = WindowsBCases.ofClass(o, RedButton.class);
		WindowsBCases.click(ob.get(1));
		p("E alchemize skull no " + b(w.parent != null) + " " + b(o.parent != null)
				+ WindowsAOracle.added(gs, null));
		WindowsBCases.forgetInfo();
		WindowsBCases.clear();

		// consumeAlchemize, with a stack of three and then the last one; each draws its talent roll from
		// a generator seeded here
		Random.pushGenerator(120);
		Alchemize a = new Alchemize();
		a.quantity(3);
		a.collect();
		WindowsBCases.setStatic(Item.class, "curUser", hero);
		WindowsBCases.setStatic(Item.class, "curItem", a);
		WndBag owner = GameScene.selectItem(sel);
		w = new Alchemize.WndAlchemizeItem(potions, owner);
		consume(w);
		p("E alchemize consume " + a.quantity() + " " + b(owner.parent != null) + " "
				+ b(hero.belongings.backpack.items.contains(a)) + WindowsAOracle.added(gs, null));
		WindowsBCases.forgetInfo();
		owner = GameScene.selectItem(sel);
		a.quantity(1);
		w = new Alchemize.WndAlchemizeItem(potions, owner);
		consume(w);
		p("E alchemize consume last " + a.quantity() + " " + b(owner.parent != null) + " "
				+ b(hero.belongings.backpack.items.contains(a)) + WindowsAOracle.added(gs, null));
		WindowsBCases.forgetInfo();
		w = new Alchemize.WndAlchemizeItem(potions, null);
		WindowsBCases.setStatic(Item.class, "curItem", new Alchemize());
		consume(w);
		p("E alchemize consume none" + WindowsAOracle.added(gs, null) + " " + Random.Int(1000000));
		Random.popGenerator();
		WindowsBCases.forgetInfo();
		WindowsBCases.clear();
	}
}
