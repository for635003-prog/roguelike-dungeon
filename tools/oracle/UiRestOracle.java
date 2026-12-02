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
import com.watabou.input.KeyBindings;
import com.watabou.noosa.Game;
import com.watabou.utils.FileUtils;

import java.lang.reflect.Proxy;

// Prints what the original's alchemy, journal, change, badge, note, energy and daily interface does,
// and its alchemy and surface scenes, for tests/spec/ui_rest.spec.luau:
//   bash tools/oracle/run-ui-rest.sh > tests/fixtures/ui_rest.txt
// The same headless run as WindowsAOracle (compiled beside it, with UiCoreOracle and WindowsACases):
// libGDX headless with a GL that does nothing, the original's FreeType text through
// tools/fonts/BakePlatform.java, a hardware keyboard, and WindowsAOracle's two scenes (a PixelScene
// as Game.scene(), a GameScene allocated without its constructor for GameScene.show) and its "E"
// lines after an input. The original is compiled unchanged; nothing replaces its classes. The
// cases are in UiRestCases.java.
public class UiRestOracle {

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
			UiRestCases.run();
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
