import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.watabou.input.KeyBindings;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.Scene;
import com.watabou.utils.FileUtils;

import java.lang.reflect.Field;
import java.lang.reflect.Proxy;
import java.util.ArrayList;

// Prints what the original's item and information windows do, for tests/spec/windows_a.spec.luau:
//   bash tools/oracle/run-windows-a.sh > tests/fixtures/windows_a.txt
// Built on UiCoreOracle (compiled beside it): the same headless libGDX with a GL that does nothing,
// the original's FreeType text through tools/fonts/BakePlatform.java, DesktopPlatformSupport's
// splitter and a back buffer that is the window, and the same tree dump ("T" lines: the nearest
// named class, a Component's or Visual's geometry and colours, visibility, frames, a Window's size
// and camera, texts). The original is compiled unchanged; nothing replaces its classes.
//
// Two scenes stand in for the screen a window opens on. Game.scene() is a plain PixelScene made for
// each screen (WndBag and WndQuickBag add the windows they open to it). GameScene.show() needs a
// GameScene: one is allocated without its constructor, with an empty member list and a CellSelector
// allocated the same way (show() and cancel() read nothing else of them), so GameScene.show adds
// the window it is handed to that scene. After an input, "E" lines say what it did: the windows the
// two scenes gained (by class), whether the window that took the input is still shown, the scene
// Game.switchScene was asked for, and what the case's own hooks printed (a selector's onSelect, a
// test item's execute). The windows added are then taken away again.
public class WindowsAOracle {

	static PixelScene scene;
	static GameScene gameScene;

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static void set(Class<?> k, Object o, String name, Object v) {
		try {
			Field fl = k.getDeclaredField(name);
			fl.setAccessible(true);
			fl.set(o, v);
		} catch (ReflectiveOperationException e) {
			throw new RuntimeException(e);
		}
	}

	@SuppressWarnings("unchecked")
	static ArrayList<Gizmo> members(Group g) {
		return UiCoreOracle.members(g);
	}

	// the scenes windows open on, made again for each screen
	static void scenes(PixelScene s) throws Exception {
		scene = s;
		set(Game.class, Game.instance, "scene", s);
		gameScene = (GameScene) UiCoreOracle.unsafe().allocateInstance(GameScene.class);
		set(Group.class, gameScene, "members", new ArrayList<Gizmo>());
		set(GameScene.class, null, "scene", gameScene);
		set(GameScene.class, null, "cellSelector", UiCoreOracle.unsafe().allocateInstance(CellSelector.class));
	}

	// no GameScene while a new game and its floor are made, as when the oracles generate levels
	static void noScenes() {
		set(GameScene.class, null, "scene", null);
	}

	// the windows a scene holds besides the one under test, taken away again
	static String added(Group g, Window w) {
		StringBuilder sb = new StringBuilder();
		ArrayList<Gizmo> ms = members(g);
		for (Gizmo m : new ArrayList<>(ms)) {
			if (m instanceof Window && m != w) {
				sb.append(' ').append(UiCoreOracle.named(m.getClass()));
				g.remove(m);
				((Window) m).destroy();
			}
		}
		return sb.length() == 0 ? " -" : sb.toString();
	}

	// what an input did (see the header)
	static void after(String label, Window w) {
		Class<?> sc = sceneClass();
		p("E " + label + " shown" + (w == null ? "" : (w.parent != null ? " 1" : " 0")) + " |" + added(scene, w)
				+ " |" + added(gameScene, w) + " | " + (sc == null ? "-" : sc.getSimpleName()));
		set(Game.class, null, "sceneClass", null);
	}

	static Class<?> sceneClass() {
		try {
			Field fl = Game.class.getDeclaredField("sceneClass");
			fl.setAccessible(true);
			return (Class<?>) fl.get(null);
		} catch (ReflectiveOperationException e) {
			throw new RuntimeException(e);
		}
	}

	// The platform: UiCoreOracle's, except that text the desktop gives to droid_sans (CJK, Hangul,
	// kana, Arabic) gets no font, as the port's baked fonts give none (src/shared/Gfx/Fonts.luau):
	// RenderedText measures such text as nothing, in the original as in the port. Only the
	// languages tab of WndSettings shows any (the languages' own names).
	static class WndPlatform extends UiCoreOracle.UiPlatform {
		private static final java.util.regex.Pattern SMOOTH = java.util.regex.Pattern.compile(
				"\\p{InHangul_Syllables}|\\p{InCJK_Unified_Ideographs}|\\p{InCJK_Symbols_and_Punctuation}|"
						+ "\\p{InHalfwidth_and_Fullwidth_Forms}|\\p{InHiragana}|\\p{InKatakana}|\\p{InArabic}|"
						+ "\\p{InARABIC_PRESENTATION_FORMS_B}");

		@Override
		public com.badlogic.gdx.graphics.g2d.BitmapFont getFont(int size, String text, boolean flipped, boolean border) {
			if (SMOOTH.matcher(text).find()) return null;
			return super.getFont(size, text, flipped, border);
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
			// no libGDX log lines (the controllers extension logs when WndSettings asks for one)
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
			// a hardware keyboard, as on the desktop (DeviceCompat.hasHardKeyboard; headless has none), and
			// as the port's platform answers by default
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
			Game.platform = new WndPlatform();
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + "/" + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base + "/");
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			WindowsACases.run();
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
