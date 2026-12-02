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
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndAndroidLocalBackupRestore;
import com.watabou.input.KeyBindings;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Game;
import com.watabou.utils.FileUtils;

import java.lang.reflect.Proxy;

// Prints the original's WndAndroidLocalBackupRestore after layout, for
// tests/spec/backup_window.spec.luau:
//   bash tools/oracle/run-backup-window.sh > tests/fixtures/backup_window.txt
// The same headless run as UiRestOracle (WindowsAOracle's platform, scenes and dump, compiled
// beside it), under four screens: the window with no backup folder (what every platform but
// Android's gives, Roblox's too: the intro and the folder button) and with an Android folder URI
// (the folder's name, the backup and restore buttons). The original is compiled unchanged.
public class BackupWindowOracle {

	static final String FOLDER = "content://com.android.externalstorage.documents/tree/primary%3AShattered%20Backups";

	static class FolderPlatform extends WindowsAOracle.WndPlatform {
		String folder;

		@Override
		public String getExternalDataFolder(String folderName) {
			return folder;
		}
	}

	static final int[][] SCREENS = {
			{360, 640, 1, 0},
			{640, 360, 1, 0},
			{1280, 720, 1, 0},
			{1920, 1080, 1, 0},
	};

	static void cases() throws Exception {
		FolderPlatform platform = new FolderPlatform();
		Game.platform = platform;
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			PointerEvent.clearListeners();
			KeyEvent.clearListeners();
			Dungeon.challenges = 0;
			WindowsAOracle.noScenes();
			PixelScene scene = new PixelScene();
			scene.create();
			WindowsAOracle.scenes(scene);
			UiCoreOracle.p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + PixelScene.defaultZoom + " "
					+ PixelScene.landscape());
			platform.folder = null;
			WndAndroidLocalBackupRestore w = new WndAndroidLocalBackupRestore();
			UiCoreOracle.dump("backup none", w);
			w.destroy();
			platform.folder = FOLDER;
			w = new WndAndroidLocalBackupRestore();
			UiCoreOracle.dump("backup folder", w);
			w.destroy();
			PointerEvent.clearListeners();
			KeyEvent.clearListeners();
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
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + "/" + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base + "/");
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			cases();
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
