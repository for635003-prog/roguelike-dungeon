import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.HolyTome;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.IconButton;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndClericSpells;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.Trinity;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BodyForm;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.ClericSpell;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.MindForm;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.SpiritForm;
import com.shatteredpixel.shatteredpixeldungeon.ui.ItemButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.watabou.input.KeyBindings;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.utils.FileUtils;
import com.badlogic.gdx.Files;
import java.lang.reflect.Field;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.LinkedHashMap;

// Prints the original's WndClericSpells laid out and what its buttons do, for
// tests/spec/cleric_window.spec.luau:
//   bash tools/oracle/run-cleric-window.sh > tests/fixtures/cleric_window.txt
// Built on UiCoreOracle and WindowsAOracle (compiled beside them), as WindowsBOracle is: the same
// headless libGDX with a GL that does nothing, the original's FreeType text, the same tree dump ("T"
// lines) and inputs ("E" lines: the windows the scene and GameScene gained, whether the window is
// still shown). The world is WindowsACases.newGame() (a warrior's new game, seed 1) with the hero
// made a cleric holding a HolyTome; each case sets the hero's subclass, the cleric's spell talents
// (in the first tier's map) and the tome's charge. Under three screens: 360x640 and 640x360 at the
// mobile interface size (the window is moved down above the toolbar) and 1920x1080 at the desktop
// one. Then the three forms (BodyForm, MindForm, SpiritForm) cast with a dozen item types found: the
// window each shows (Trinity's WndItemtypeSelect) and, for BodyForm, a tap on its first option and
// the confirmation it opens (Trinity's WndItemConfirm).
public class ClericWindowOracle {

	static final int[][] SCREENS = { { 360, 640, 1, 0 }, { 640, 360, 1, 0 }, { 1920, 1080, 1, 2 } };

	static final String[] TALENTS = { "HOLY_INTUITION", "SHIELD_OF_LIGHT", "RECALL_INSCRIPTION", "SUNRAY",
			"DIVINE_SENSE", "BLESS", "CLEANSE", "HOLY_LANCE", "HALLOWED_GROUND", "MNEMONIC_PRAYER", "LAY_ON_HANDS",
			"AURA_OF_PROTECTION", "WALL_OF_LIGHT", "DIVINE_INTERVENTION", "JUDGEMENT", "FLASH", "BODY_FORM",
			"MIND_FORM", "SPIRIT_FORM", "BEAMING_RAY", "LIFE_LINK", "STASIS" };

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static void setField(Class<?> k, Object o, String name, Object v) throws Exception {
		Field fl = k.getDeclaredField(name);
		fl.setAccessible(true);
		fl.set(o, v);
	}

	// the hero as a cleric of a subclass, with every spell talent at `pts` (0: none), and its tome
	static HolyTome cleric(String sub, int pts, int charge) throws Exception {
		Hero h = Dungeon.hero;
		h.heroClass = HeroClass.CLERIC;
		h.subClass = HeroSubClass.valueOf(sub);
		LinkedHashMap<Talent, Integer> tier = h.talents.get(0);
		for (String t : TALENTS) tier.remove(Talent.valueOf(t));
		if (pts > 0) for (String t : TALENTS) tier.put(Talent.valueOf(t), pts);
		HolyTome tome = new HolyTome();
		setField(com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact.class, tome, "charge", charge);
		h.belongings.artifact = tome;
		return tome;
	}

	static ArrayList<IconButton> buttons(Gizmo w) {
		ArrayList<IconButton> out = new ArrayList<>();
		for (Gizmo m : UiCoreOracle.members((com.watabou.noosa.Group) w)) {
			if (m instanceof IconButton) out.add((IconButton) m);
		}
		return out;
	}

	static void cases() throws Exception {
		HolyTome tome = cleric("NONE", 0, 3);
		UiCoreOracle.dump("cast none", new WndClericSpells(tome, Dungeon.hero, false));
		tome = cleric("NONE", 0, 3);
		UiCoreOracle.dump("info none", new WndClericSpells(tome, Dungeon.hero, true));
		tome = cleric("PRIEST", 1, 10);
		UiCoreOracle.dump("cast priest", new WndClericSpells(tome, Dungeon.hero, false));
		tome = cleric("PALADIN", 2, 1);
		UiCoreOracle.dump("cast paladin", new WndClericSpells(tome, Dungeon.hero, false));
		tome = cleric("PALADIN", 2, 1);
		UiCoreOracle.dump("info paladin", new WndClericSpells(tome, Dungeon.hero, true));

		// the info button: the window shows the other mode and closes
		tome = cleric("PRIEST", 1, 10);
		WndClericSpells w = new WndClericSpells(tome, Dungeon.hero, false);
		WindowsAOracle.scene.addToFront(w);
		UiCoreOracle.tapCenter(buttons(w).get(0));
		WindowsAOracle.after("info tap", w);
		clear();

		// a spell in info mode: its description opens
		tome = cleric("PRIEST", 1, 10);
		w = new WndClericSpells(tome, Dungeon.hero, true);
		WindowsAOracle.scene.addToFront(w);
		UiCoreOracle.tapCenter(buttons(w).get(2));
		WindowsAOracle.after("spell info tap", w);
		if (w.parent != null) w.hide();
		clear();

		forms();
	}

	// item types marked found before the forms are cast: some of each kind the three windows list,
	// and the tome SpiritForm leaves out. The windows go through the catalogs as the original lists
	// them.
	static final String[] FOUND = { "weapon.enchantments.Blazing", "weapon.enchantments.Lucky",
			"weapon.enchantments.Grim", "armor.glyphs.Obfuscation", "armor.glyphs.Viscosity",
			"wands.WandOfMagicMissile", "wands.WandOfFireblast", "weapon.missiles.ThrowingKnife",
			"weapon.missiles.darts.PoisonDart", "rings.RingOfMight", "artifacts.AlchemistsToolkit",
			"artifacts.HolyTome" };

	static void markFound() throws Exception {
		for (int i = 0; i < FOUND.length; i++) {
			Class<?> cls = Class.forName("com.shatteredpixel.shatteredpixeldungeon.items." + FOUND[i]);
			Statistics.itemTypesDiscovered.add(cls);
		}
	}

	// the window GameScene.show gave the GameScene last
	static Window shown() {
		Window out = null;
		for (Gizmo m : UiCoreOracle.members(WindowsAOracle.gameScene)) {
			if (m instanceof Window) out = (Window) m;
		}
		return out;
	}

	// BodyForm, MindForm and SpiritForm cast: each shows Trinity's WndItemtypeSelect with the item
	// types found so far; a tap on BodyForm's first option opens Trinity's WndItemConfirm
	static void forms() throws Exception {
		markFound();
		ClericSpell[] forms = { BodyForm.INSTANCE, MindForm.INSTANCE, SpiritForm.INSTANCE };
		for (ClericSpell s : forms) {
			HolyTome tome = cleric("NONE", 1, 10);
			// the forms are Trinity's: the hero has it, as only a cleric with Trinity has the forms
			Dungeon.hero.armorAbility = new Trinity();
			s.onCast(tome, Dungeon.hero);
			Window w = shown();
			UiCoreOracle.dump("form " + s.getClass().getSimpleName(), w);
			if (s == BodyForm.INSTANCE) {
				ItemButton first = null;
				for (Gizmo m : UiCoreOracle.members(w)) {
					if (m instanceof ItemButton && first == null) first = (ItemButton) m;
				}
				// taken to the active scene, as the windows tapped above are
				WindowsAOracle.gameScene.remove(w);
				WindowsAOracle.scene.addToFront(w);
				UiCoreOracle.tapCenter(first);
				UiCoreOracle.dump("form option", shown());
				WindowsAOracle.after("form option tap", w);
			}
			if (w.parent != null) w.hide();
			clear();
		}
	}

	static void clear() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	static void run() throws Exception {
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			clear();
			Dungeon.challenges = 0;
			WindowsAOracle.noScenes();
			WindowsACases.newGame();
			PixelScene scene = new PixelScene();
			scene.create();
			WindowsAOracle.scenes(scene);
			p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + PixelScene.defaultZoom + " "
					+ PixelScene.landscape());
			cases();
			clear();
		}
	}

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
}
