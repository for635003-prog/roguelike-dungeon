import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.watabou.input.KeyBindings;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.ArrayList;

// Prints what the original's HUD does, for tests/spec/hud.spec.luau:
//   bash tools/oracle/run-hud.sh > tests/fixtures/hud.txt
// The original is compiled unchanged (run-levelgen.sh's build, in ORACLE_CACHE); nothing here
// replaces any of its classes. libGDX runs headless as in UiCoreOracle (a GL that does nothing,
// text measured by the original's FreeType, the back buffer the window), whose tree dump, taps and
// keys the cases use. The cases are in HudCases.java.
//
// What a button does is read from a GameScene that is "up": GameScene.scene and its static
// cellSelector are objects made without their constructors (Unsafe), holding only an empty member
// list, so GameScene.show adds the window to it, selectCell sets the listener and cancel() works on
// the hero, as with a scene up; HudCases prints the windows added ("E ... show WndX") and the
// listener's prompt. A window whose constructor cannot run headless is printed by its class, taken
// from the exception's stack ("E ... show WndX" all the same: the port is asked for that window).
//
// Lines, besides UiCoreOracle's "T" trees:
// - "Z": a screen (device width, height, density, interface size), its default zoom and the
//   uiCamera's size;
// - "K": a KeyDisplay's key count and its quads (left top right bottom per key, and the texture's
//   u/v corners);
// - "E": what an input did; "S": a value read after an input (a static, a hero field).
public class HudOracle {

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

	// ---------------- a scene that is up ----------------

	static GameScene scene;

	static void sceneUp() throws Exception {
		scene = (GameScene) UiCoreOracle.unsafe().allocateInstance(GameScene.class);
		Field members = Group.class.getDeclaredField("members");
		members.setAccessible(true);
		members.set(scene, new ArrayList<Gizmo>());
		setStatic(GameScene.class, "scene", scene);
		setStatic(GameScene.class, "cellSelector", UiCoreOracle.unsafe().allocateInstance(CellSelector.class));
	}

	static void sceneDown() {
		setStatic(GameScene.class, "scene", null);
		setStatic(GameScene.class, "cellSelector", null);
		scene = null;
	}

	// what an input did: the windows it added to the scene, the cell listener it set (cleared after)
	static void shown(String label) {
		StringBuilder sb = new StringBuilder("E " + label);
		for (Gizmo g : UiCoreOracle.members(scene)) {
			if (g instanceof Window) sb.append(" show ").append(UiCoreOracle.named(g.getClass()));
		}
		Object sel = getStatic(GameScene.class, "cellSelector");
		CellSelector.Listener l = (CellSelector.Listener) get(sel, "listener");
		if (l != null) sb.append(" select ").append(l.prompt().replace("\n", "\\n"));
		p(sb.toString());
		clearScene();
		set(sel, "listener", null);
	}

	// takes the windows (and the prompt toast) out of the scene and destroys them, so their blockers
	// and key listeners take no later input
	static void clearScene() {
		for (Gizmo g : new ArrayList<>(UiCoreOracle.members(scene))) {
			try {
				g.destroy();
			} catch (Throwable t) {
				// a window that cannot be made headless may not be destroyed either
			}
			// whatever destroy() left listening takes no input
			g.active = g.visible = false;
			if (g instanceof Window) com.watabou.input.KeyEvent.removeKeyListener((Window) g);
		}
		UiCoreOracle.members(scene).clear();
		set(scene, "length", 0);
	}

	// the listeners of PointerEvent's or KeyEvent's signal
	@SuppressWarnings("unchecked")
	static java.util.List<Object> listeners(Class<?> event, String signal) {
		return (java.util.List<Object>) get(getStatic(event, signal), "listeners");
	}

	// runs an input; a window constructor that throws headless is printed by its class. Every pointer
	// and key listener the input added (the windows' blockers, buttons and scroll areas) is dropped
	// after it, so nothing it opened takes a later input.
	static void input(String label, Runnable r) {
		java.util.List<Object> pointers = listeners(com.watabou.input.PointerEvent.class, "pointerSignal");
		java.util.List<Object> keys = listeners(com.watabou.input.KeyEvent.class, "keySignal");
		ArrayList<Object> pointersBefore = new ArrayList<>(pointers);
		ArrayList<Object> keysBefore = new ArrayList<>(keys);
		try {
			inputUnchecked(label, r);
		} finally {
			pointers.retainAll(pointersBefore);
			keys.retainAll(keysBefore);
		}
	}

	static void inputUnchecked(String label, Runnable r) {
		try {
			r.run();
			shown(label);
		} catch (Throwable t) {
			String wnd = null;
			for (StackTraceElement e : t.getStackTrace()) {
				if (e.getClassName().contains(".windows.Wnd") && e.getMethodName().equals("<init>")) {
					wnd = e.getClassName().substring(e.getClassName().lastIndexOf('.') + 1);
				}
			}
			if (wnd == null) {
				throw new RuntimeException(label, t);
			}
			if (wnd.contains("$")) wnd = wnd.substring(0, wnd.indexOf('$'));
			clearScene();
			p("E " + label + " show " + wnd);
		}
	}

	public static void main(String[] args) {
		try {
			HeadlessApplicationConfiguration config = new HeadlessApplicationConfiguration();
			config.preferencesDirectory = "AppData/Local/Temp/rd-101/prefs/";
			new HeadlessApplication(new ApplicationAdapter() {
			}, config);
			// GLog's lines go to the game log, not to the fixture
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
			Game.instance = (Game) UiCoreOracle.unsafe().allocateInstance(Game.class);
			Game.platform = new UiCoreOracle.UiPlatform();
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			HudCases.run();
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
