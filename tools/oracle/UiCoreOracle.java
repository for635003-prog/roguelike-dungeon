import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.Input;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Chrome;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.*;
import com.shatteredpixel.shatteredpixeldungeon.windows.IconTitle;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndMessage;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions;
import com.watabou.input.KeyBindings;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.BitmapText;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.Image;
import com.watabou.noosa.RenderedText;
import com.watabou.noosa.Visual;
import com.watabou.noosa.ui.Component;
import com.watabou.utils.Point;
import com.watabou.utils.RectF;

import java.lang.reflect.Field;
import java.lang.reflect.Proxy;
import java.util.regex.Pattern;

// Prints what the original's interface core does, for tests/spec/ui_core.spec.luau:
//   bash tools/oracle/run-ui-core.sh > tests/fixtures/ui_core.txt
// The original is compiled unchanged (run-levelgen.sh's build, in ORACLE_CACHE); nothing here
// replaces any of its classes. libGDX runs headless with a GL that does nothing, so textures load
// from the original's PNGs and nothing is drawn; text is measured by the original's getFont on
// libGDX's own FreeType (tools/fonts/BakePlatform.java), with DesktopPlatformSupport's
// splitforTextBlock copied below; the back buffer is the window, so DeviceCompat's real pixel
// scale is 1, as the port's is. DeviceCompat.isDesktop() asks the OS, so it is true here (Windows), as
// it is in the port without a platform answer; every screen sets its interface size.
//
// Lines (the spec rebuilds every one from the port and compares them in order, numbers within
// 1e-3):
// - "Z": a screen (device width, height, density, interface size) and what PixelScene.create made
//   of it: defaultZoom, maxDefaultZoom, minZoom, maxZoom, uiCamera and Camera.main.
// - "T <case>" then one line per gizmo of the tree, depth first in member order: the nearest named
//   class, "C" (Component: x y width height), "V" (Visual: x y width() height() and the colour
//   terms rm gm bm am ra ga ba aa) or "G" (Group), visible and active, an Image's frame, a
//   Window's size and camera, and after " | " a RenderedText's or BitmapText's text.
// - "I": every Icons constant with its frame and size.
// - "E": what an input did: a button's click (the window's onSelect, a checkbox state, a slider
//   value, a toast's close, an action's doAction) and whether a window was hidden.
public class UiCoreOracle {

	static final StringBuilder out = new StringBuilder();

	static void p(String s) {
		out.append(s).append('\n');
	}

	static String f(float v) {
		return Float.toString(v);
	}

	@SuppressWarnings("unchecked")
	static <T> T nothing(Class<T> iface) {
		final int[] ids = {0};
		return (T) Proxy.newProxyInstance(iface.getClassLoader(), new Class<?>[]{iface}, (proxy, m, args) -> {
			Class<?> r = m.getReturnType();
			if (m.getName().startsWith("glGen")) return ++ids[0];
			if (r == boolean.class) return false;
			if (r == int.class) return 0;
			if (r == long.class) return 0L;
			if (r == float.class) return 0f;
			if (r == double.class) return 0d;
			if (r == String.class) return "";
			return null;
		});
	}

	static sun.misc.Unsafe unsafe() throws Exception {
		Field fl = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		fl.setAccessible(true);
		return (sun.misc.Unsafe) fl.get(null);
	}

	static Object get(Object o, String name) {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field fl = k.getDeclaredField(name);
				fl.setAccessible(true);
				return fl.get(o);
			} catch (NoSuchFieldException e) {
				// up
			} catch (IllegalAccessException e) {
				throw new RuntimeException(e);
			}
		}
		throw new RuntimeException("no field " + name);
	}

	// the platform: BakePlatform's fonts, DesktopPlatformSupport's splitter
	static class UiPlatform extends BakePlatform {
		private final Pattern regularsplitter = Pattern.compile(
				"(?<=\n)|(?=\n)|(?<=_)|(?=_)|(?<=\\*\\*)|(?=\\*\\*)|" +
						"(?<=\\))|(?=\\))|(?<=\\()|(?=\\()|" +
						"(?<=\\p{InHiragana})|(?=\\p{InHiragana})|" +
						"(?<=\\p{InKatakana})|(?=\\p{InKatakana})|" +
						"(?<=\\p{InCJK_Unified_Ideographs})|(?=\\p{InCJK_Unified_Ideographs})|" +
						"(?<=\\p{InCJK_Symbols_and_Punctuation})|(?=\\p{InCJK_Symbols_and_Punctuation})");
		private final Pattern regularsplitterMultiline = Pattern.compile(
				"(?<= )|(?= )|(?<=\n)|(?=\n)|(?<=_)|(?=_)|(?<=\\*\\*)|(?=\\*\\*)|" +
						"(?<=\\))|(?=\\))|(?<=\\()|(?=\\()|" +
						"(?<=\\p{InHiragana})|(?=\\p{InHiragana})|" +
						"(?<=\\p{InKatakana})|(?=\\p{InKatakana})|" +
						"(?<=\\p{InCJK_Unified_Ideographs})|(?=\\p{InCJK_Unified_Ideographs})|" +
						"(?<=\\p{InCJK_Symbols_and_Punctuation})|(?=\\p{InCJK_Symbols_and_Punctuation})");

		@Override
		public String[] splitforTextBlock(String text, boolean multiline) {
			if (multiline) {
				return regularsplitterMultiline.split(text);
			} else {
				return regularsplitter.split(text);
			}
		}
	}

	// ---------------- the tree dump ----------------

	@SuppressWarnings("unchecked")
	static java.util.ArrayList<Gizmo> members(Group g) {
		try {
			Field fl = Group.class.getDeclaredField("members");
			fl.setAccessible(true);
			return (java.util.ArrayList<Gizmo>) fl.get(g);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static String named(Class<?> c) {
		while (c.isAnonymousClass()) c = c.getSuperclass();
		return c.getSimpleName();
	}

	static void dump(String label, Gizmo g) {
		p("T " + label);
		dump(g, 0);
	}

	static void dump(Gizmo g, int depth) {
		StringBuilder sb = new StringBuilder();
		for (int i = 0; i < depth; i++) sb.append('.');
		sb.append(named(g.getClass()));
		if (g instanceof Component) {
			Component c = (Component) g;
			sb.append(" C ").append(f(c.left())).append(' ').append(f(c.top())).append(' ')
					.append(f(c.width())).append(' ').append(f(c.height()));
		} else if (g instanceof Visual) {
			Visual v = (Visual) g;
			sb.append(" V ").append(f(v.x)).append(' ').append(f(v.y)).append(' ')
					.append(f(v.width())).append(' ').append(f(v.height()));
			sb.append(' ').append(f(v.rm)).append(' ').append(f(v.gm)).append(' ').append(f(v.bm))
					.append(' ').append(f(v.am)).append(' ').append(f(v.ra)).append(' ').append(f(v.ga))
					.append(' ').append(f(v.ba)).append(' ').append(f(v.aa));
		} else {
			sb.append(" G");
		}
		sb.append(' ').append(g.visible ? 1 : 0).append(g.active ? 1 : 0);
		if (g instanceof Image && !(g instanceof RenderedText) && !(g instanceof com.watabou.noosa.ColorBlock)) {
			// the field: frame() copies it and throws on an Image that has none yet
			RectF fr = (RectF) get(g, "frame");
			if (fr != null) {
				sb.append(" F ").append(f(fr.left)).append(' ').append(f(fr.top)).append(' ')
						.append(f(fr.right)).append(' ').append(f(fr.bottom));
			}
		}
		if (g instanceof Window) {
			Window w = (Window) g;
			Camera cam = w.camera();
			sb.append(" W ").append(get(w, "width")).append(' ').append(get(w, "height")).append(' ')
					.append(f(cam.x)).append(' ').append(f(cam.y)).append(' ').append(cam.width).append(' ')
					.append(cam.height).append(' ').append(f(cam.zoom)).append(' ')
					.append(f(cam.scroll.x)).append(' ').append(f(cam.scroll.y));
		}
		if (g instanceof RenderedText) {
			sb.append(" | ").append(((RenderedText) g).text());
		} else if (g instanceof BitmapText) {
			sb.append(" | ").append(((BitmapText) g).text());
		}
		p(sb.toString());
		if (g instanceof Group) {
			Group grp = (Group) g;
			java.util.ArrayList<Gizmo> members = members(grp);
			if (members != null) {
				for (Gizmo m : members) {
					if (m != null) dump(m, depth + 1);
				}
			}
		}
	}

	// ---------------- input ----------------

	// a tap (down then up) at a point of a camera's space
	static void tap(Camera cam, float x, float y) {
		Point s = cam.cameraToScreen(x, y);
		PointerEvent.addPointerEvent(new PointerEvent(s.x, s.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT));
		PointerEvent.processPointerEvents();
		PointerEvent.addPointerEvent(new PointerEvent(s.x, s.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT));
		PointerEvent.processPointerEvents();
	}

	static void tapCenter(Component c) {
		tap(c.camera(), c.centerX(), c.centerY());
	}

	static void key(int code) {
		KeyEvent.addKeyEvent(new KeyEvent(code, true));
		KeyEvent.processKeyEvents();
		KeyEvent.addKeyEvent(new KeyEvent(code, false));
		KeyEvent.processKeyEvents();
	}

	public static void main(String[] args) {
		try {
			HeadlessApplicationConfiguration config = new HeadlessApplicationConfiguration();
			config.preferencesDirectory = "AppData/Local/Temp/rd-97/prefs/";
			new HeadlessApplication(new ApplicationAdapter() {
			}, config);
			Gdx.gl = Gdx.gl20 = nothing(GL20.class);
			// the back buffer is the window (DeviceCompat.getRealPixelScaleX is 1, as on Roblox)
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
			Game.instance = (Game) unsafe().allocateInstance(Game.class);
			Game.platform = new UiPlatform();
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			UiCoreCases.run();
			System.out.print(out);
			System.out.flush();
		} catch (Throwable t) {
			System.out.print(out);
			System.out.flush();
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}
}
