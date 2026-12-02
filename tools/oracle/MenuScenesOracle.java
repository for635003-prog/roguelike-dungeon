import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.watabou.input.KeyBindings;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Scene;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.ArrayList;

// Prints what the original's menu scenes do, for tests/spec/scenes_menu.spec.luau:
//   bash tools/oracle/run-scenes-menu.sh > tests/fixtures/scenes_menu.txt
// The original is compiled unchanged (run-levelgen.sh's build, in ORACLE_CACHE); nothing here
// replaces any of its classes. libGDX runs headless as in UiCoreOracle (a GL that does nothing,
// text measured by the original's FreeType, the back buffer the window), whose tree dump and taps
// the cases use. The cases are in MenuScenesCases.java.
//
// A scene is made as Game.switchScene makes it: Camera.reset(), then create() with the scene set
// as Game's current scene (Game.instance is made without its constructor, so only the field is
// set), so ShatteredPixelDungeon.scene() is the scene its buttons add windows to.
//
// Lines, besides UiCoreOracle's "T" trees:
// - "Z": a screen (device width, height, density, interface size), its default zoom and the
//   main camera's size;
// - "E": what an input did: the scene class switched to (Game.sceneClass) and whether it was
//   without a fade (PixelScene.noFade), and the windows the scene holds after it;
// - "S": a value read after an input or an update.
//
// Music: see musicPlaying.
public class MenuScenesOracle {

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static Object get(Object o, String name) {
		return UiCoreOracle.get(o, name);
	}

	static void set(Object o, String name, Object v) {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field fl = k.getDeclaredField(name);
				fl.setAccessible(true);
				fl.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				// up
			} catch (IllegalAccessException e) {
				throw new RuntimeException(e);
			}
		}
		throw new RuntimeException("no field " + name);
	}

	static Object getStatic(Class<?> c, String name) {
		try {
			Field fl = c.getDeclaredField(name);
			fl.setAccessible(true);
			return fl.get(null);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static void setStatic(Class<?> c, String name, Object v) {
		try {
			Field fl = c.getDeclaredField(name);
			fl.setAccessible(true);
			fl.set(null, v);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static Object call(Object o, String name) {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Method m = k.getDeclaredMethod(name);
				m.setAccessible(true);
				return m.invoke(o);
			} catch (NoSuchMethodException e) {
				// up
			} catch (Exception e) {
				throw new RuntimeException(e);
			}
		}
		throw new RuntimeException("no method " + name);
	}

	// calls a one-int method (protected ones included), searching up the class tree
	static Object call1(Object o, String name, int arg) {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Method m = k.getDeclaredMethod(name, int.class);
				m.setAccessible(true);
				return m.invoke(o, arg);
			} catch (NoSuchMethodException e) {
				// up
			} catch (Exception e) {
				throw new RuntimeException(e);
			}
		}
		throw new RuntimeException("no method " + name);
	}

	// ---------------- scenes ----------------

	static Scene current;

	// Game.switchScene's work for a scene: the cameras reset, the old scene destroyed, the new one
	// current and created
	static Scene show(Scene s) {
		if (current != null) current.destroy();
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		com.watabou.noosa.Camera.reset();
		set(Game.instance, "scene", s);
		current = s;
		s.create();
		Game.elapsed = 0;
		return s;
	}

	// Music.playTracks draws Random.Float() for each track when it starts a new track list, and
	// nothing when that list is already playing. The audio package is not ported (the port's Music is
	// the view's stand-in, which draws nothing), so before a scene starts its music the list is made
	// the one playing: Music's own "same list" path, with libGDX's headless MockMusic as the player.
	static void musicPlaying(String[] tracks, float[] chances) {
		com.watabou.noosa.audio.Music m = com.watabou.noosa.audio.Music.INSTANCE;
		set(m, "player", Gdx.audio.newMusic(Gdx.files.internal(tracks[0])));
		set(m, "trackList", tracks.clone());
		set(m, "trackChances", chances.clone());
	}

	static void clearSwitch() {
		setStatic(Game.class, "sceneClass", null);
		set(Game.instance, "requestedReset", false);
		PixelScene.noFade = false;
	}

	// what an input did: the scene switched to, and the windows the scene holds (taken out after)
	static void did(String label) {
		StringBuilder sb = new StringBuilder("E " + label);
		Object c = getStatic(Game.class, "sceneClass");
		if (c != null) {
			sb.append(" switch ").append(((Class<?>) c).getSimpleName()).append(PixelScene.noFade ? " nofade" : "");
		}
		for (Gizmo g : new ArrayList<>(UiCoreOracle.members(current))) {
			if (g instanceof Window) {
				sb.append(" show ").append(UiCoreOracle.named(g.getClass()));
				g.destroy();
				current.erase(g);
				if (g instanceof Window) KeyEvent.removeKeyListener((Window) g);
			}
		}
		p(sb.toString());
		clearSwitch();
	}

	@SuppressWarnings("unchecked")
	static java.util.List<Object> listeners(Class<?> event, String signal) {
		return (java.util.List<Object>) get(getStatic(event, signal), "listeners");
	}

	// runs an input and prints what it did; the pointer and key listeners it added (a window's) are
	// dropped after it. A window whose constructor cannot run headless is printed by its class, taken
	// from the exception's stack.
	static void input(String label, Runnable r) {
		java.util.List<Object> pointers = listeners(PointerEvent.class, "pointerSignal");
		java.util.List<Object> keys = listeners(KeyEvent.class, "keySignal");
		ArrayList<Object> pointersBefore = new ArrayList<>(pointers);
		ArrayList<Object> keysBefore = new ArrayList<>(keys);
		try {
			r.run();
			did(label);
		} catch (Throwable t) {
			String wnd = null;
			for (StackTraceElement e : t.getStackTrace()) {
				if (e.getClassName().contains(".windows.Wnd") && e.getMethodName().equals("<init>")) {
					wnd = e.getClassName().substring(e.getClassName().lastIndexOf('.') + 1);
				}
			}
			if (wnd == null) throw new RuntimeException(label, t);
			if (wnd.contains("$")) wnd = wnd.substring(0, wnd.indexOf('$'));
			p("E " + label + " show " + wnd);
			clearSwitch();
		} finally {
			pointers.retainAll(pointersBefore);
			keys.retainAll(keysBefore);
		}
	}

	public static void main(String[] args) {
		try {
			HeadlessApplicationConfiguration config = new HeadlessApplicationConfiguration();
			config.preferencesDirectory = "AppData/Local/Temp/rd-105/prefs/";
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
			Game.version = "4.0.3";
			Game.versionCode = 932;
			Game.instance = (Game) UiCoreOracle.unsafe().allocateInstance(
					com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
			Game.platform = new UiCoreOracle.UiPlatform();
			// the saves and badges files: an empty folder of the run's own (run-scenes-menu.sh clears it)
			com.watabou.utils.FileUtils.setDefaultFileProperties(com.badlogic.gdx.Files.FileType.External,
					"AppData/Local/Temp/rd-105/files/");
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			MenuScenesCases.run();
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
