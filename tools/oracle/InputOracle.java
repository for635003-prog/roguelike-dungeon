import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Input;
import com.badlogic.gdx.InputAdapter;
import com.badlogic.gdx.InputProcessor;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.mock.input.MockInput;
import com.badlogic.gdx.graphics.g2d.freetype.FreeTypeFontGenerator;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.watabou.input.ControllerHandler;
import com.watabou.input.GameAction;
import com.watabou.input.InputHandler;
import com.watabou.input.KeyBindings;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.input.ScrollEvent;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.PointerArea;
import com.watabou.noosa.ScrollArea;
import com.watabou.noosa.Visual;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PlatformSupport;
import com.watabou.utils.PointF;
import com.watabou.utils.Signal;

import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

// Runs a script of platform input (presses, drags, moves, keys, wheel turns, frames) through the
// original's input package and noosa's PointerArea and ScrollArea, compiled from ../spd-reference
// unchanged on libGDX's headless backend, and prints what every listener and area is told, in
// order. tests/spec/input.spec.luau runs the same script through the port and compares:
//   bash tools/oracle/run-input.sh tests/fixtures/input_script.txt > tests/fixtures/input.txt
// The script's commands are listed in run() below and at the top of the script.
public class InputOracle {

	static void log(String s) {
		System.out.println(s);
	}

	// events are named by the order they are first printed, so a reused event shows as the same one
	static final IdentityHashMap<Object, Integer> ids = new IdentityHashMap<>();

	static int id(Object o) {
		Integer i = ids.get(o);
		if (i == null) {
			i = ids.size() + 1;
			ids.put(o, i);
		}
		return i;
	}

	// a float as Java prints an int when it is one; otherwise Float.toString
	static String n(float f) {
		if (f == (long) f) return Long.toString((long) f);
		return Float.toString(f);
	}

	static String p(PointF p) {
		return n(p.x) + "," + n(p.y);
	}

	static String ev(PointerEvent e) {
		if (e == null) return "null";
		return "#" + id(e) + " " + e.type + " p" + e.id + " b" + e.button + " " + p(e.current) + " s" + p(e.start)
				+ (e.handled ? " h" : "");
	}

	static String sc(ScrollEvent e) {
		return n(e.amount) + " at " + p(e.pos);
	}

	static String map(LinkedHashMap<Integer, GameAction> m) {
		StringBuilder b = new StringBuilder();
		for (Map.Entry<Integer, GameAction> e : m.entrySet()) {
			if (b.length() > 0) b.append(' ');
			b.append(e.getKey()).append('=').append(e.getValue().name());
		}
		return b.length() == 0 ? "-" : b.toString();
	}

	static String list(List<Integer> l) {
		StringBuilder b = new StringBuilder();
		for (int i : l) {
			if (b.length() > 0) b.append(',');
			b.append(i);
		}
		return b.length() == 0 ? "-" : b.toString();
	}

	static final Map<String, Object> named = new HashMap<>();
	static final Map<String, Camera> cams = new HashMap<>();
	static final Map<String, List<String[]>> hooks = new HashMap<>();
	static final List<InputProcessor> procs = new ArrayList<>();
	static InputProcessor proc;

	// runs, once, the commands hooked to this callback
	static void fire(String name, String hook) {
		List<String[]> l = hooks.remove(name + " " + hook);
		if (l != null) {
			for (String[] t : l) {
				run(t);
			}
		}
	}

	static class LogArea extends PointerArea {
		final String name;

		LogArea(String name, float x, float y, float w, float h) {
			super(x, y, w, h);
			this.name = name;
		}

		LogArea(String name, Visual target) {
			super(target);
			this.name = name;
		}

		void cb(String hook, PointerEvent e) {
			log(name + " " + hook + " " + ev(e));
			fire(name, hook);
		}

		@Override protected void onPointerDown(PointerEvent e) { cb("down", e); }
		@Override protected void onPointerUp(PointerEvent e) { cb("up", e); }
		@Override protected void onClick(PointerEvent e) { cb("click", e); }
		@Override protected void onDrag(PointerEvent e) { cb("drag", e); }
		@Override protected void onHoverStart(PointerEvent e) { cb("hoverstart", e); }
		@Override protected void onHoverEnd(PointerEvent e) { cb("hoverend", e); }
	}

	static class LogScroll extends ScrollArea {
		final String name;

		LogScroll(String name, float x, float y, float w, float h) {
			super(x, y, w, h);
			this.name = name;
		}

		void cb(String hook, PointerEvent e) {
			log(name + " " + hook + " " + ev(e));
			fire(name, hook);
		}

		@Override protected void onPointerDown(PointerEvent e) { cb("down", e); }
		@Override protected void onPointerUp(PointerEvent e) { cb("up", e); }
		@Override protected void onClick(PointerEvent e) { cb("click", e); }
		@Override protected void onDrag(PointerEvent e) { cb("drag", e); }
		@Override protected void onHoverStart(PointerEvent e) { cb("hoverstart", e); }
		@Override protected void onHoverEnd(PointerEvent e) { cb("hoverend", e); }

		@Override
		protected void onScroll(ScrollEvent e) {
			log(name + " scroll " + sc(e));
			fire(name, "scroll");
		}
	}

	static class LogProc extends InputAdapter {
		final String name;
		final boolean ret;

		LogProc(String name, boolean ret) {
			this.name = name;
			this.ret = ret;
		}

		boolean say(String s) {
			log(name + " " + s);
			return ret;
		}

		@Override public boolean keyDown(int k) { return say("keyDown " + k); }
		@Override public boolean keyUp(int k) { return say("keyUp " + k); }
		@Override public boolean touchDown(int x, int y, int p, int b) { return say("touchDown " + x + " " + y + " " + p + " " + b); }
		@Override public boolean touchUp(int x, int y, int p, int b) { return say("touchUp " + x + " " + y + " " + p + " " + b); }
		@Override public boolean touchCancelled(int x, int y, int p, int b) { return say("touchCancelled " + x + " " + y + " " + p + " " + b); }
		@Override public boolean touchDragged(int x, int y, int p) { return say("touchDragged " + x + " " + y + " " + p); }
		@Override public boolean mouseMoved(int x, int y) { return say("mouseMoved " + x + " " + y); }
		@Override public boolean scrolled(float ax, float ay) { return say("scrolled " + n(ax) + " " + n(ay)); }
	}

	static int i(String s) {
		return Integer.parseInt(s);
	}

	static float f(String s) {
		return Float.parseFloat(s);
	}

	static boolean b(String s) {
		return Boolean.parseBoolean(s);
	}

	static Camera cam(String name) {
		return name.equals("main") ? Camera.main : cams.get(name);
	}

	static PointerArea area(String name) {
		return (PointerArea) named.get(name);
	}

	static String join(String[] t, int from) {
		return String.join(" ", Arrays.copyOfRange(t, from, t.length));
	}

	static final String[] SUBS = {
		"first_keys", "second_keys", "third_keys",
		"first_keys_controller", "second_keys_controller", "third_keys_controller"
	};

	static void printBindings() {
		log("bindings " + map(KeyBindings.getAllBindings()));
		log("controller " + map(KeyBindings.getAllControllerBindings()));
	}

	static void run(String[] t) {
		switch (t[0]) {
			// ---- the scene ----
			case "scenario":
				log("== " + join(t, 1));
				PointerEvent.clearListeners();
				KeyEvent.clearListeners();
				ScrollEvent.clearListeners();
				for (InputProcessor p : procs) Game.inputHandler.removeInputProcessor(p);
				procs.clear();
				named.clear();
				hooks.clear();
				break;
			case "screen":
				Game.width = i(t[1]);
				Game.height = i(t[2]);
				Camera.reset();
				cams.clear();
				break;
			case "camera": {
				Camera c = new Camera(i(t[2]), i(t[3]), i(t[4]), i(t[5]), f(t[6]));
				Camera.add(c);
				cams.put(t[1], c);
				break;
			}
			case "scrollcam":
				cam(t[1]).scroll.set(f(t[2]), f(t[3]));
				break;
			case "area": {
				LogArea a = new LogArea(t[1], f(t[3]), f(t[4]), f(t[5]), f(t[6]));
				a.camera = cam(t[2]);
				named.put(t[1], a);
				break;
			}
			case "scrollarea": {
				LogScroll a = new LogScroll(t[1], f(t[3]), f(t[4]), f(t[5]), f(t[6]));
				a.camera = cam(t[2]);
				named.put(t[1], a);
				break;
			}
			case "target": {
				Visual v = new Visual(f(t[3]), f(t[4]), f(t[5]), f(t[6]));
				v.camera = cam(t[2]);
				named.put(t[1], new LogArea(t[1], v));
				break;
			}
			case "scale":
				area(t[1]).target.scale.set(f(t[2]), f(t[3]));
				break;
			case "block":
				area(t[1]).blockLevel = i(t[2]);
				break;
			case "active":
				area(t[1]).active = b(t[2]);
				break;
			case "priority":
				area(t[1]).givePointerPriority();
				break;
			case "destroy":
				area(t[1]).destroy();
				break;
			case "resetarea":
				area(t[1]).reset();
				break;
			case "plistener": {
				final String name = t[1];
				final boolean ret = b(t[2]);
				Signal.Listener<PointerEvent> l = new Signal.Listener<PointerEvent>() {
					@Override
					public boolean onSignal(PointerEvent e) {
						log(name + " got " + ev(e));
						fire(name, "got");
						return ret;
					}
				};
				PointerEvent.addPointerListener(l);
				named.put(name, l);
				break;
			}
			case "klistener": {
				final String name = t[1];
				final boolean ret = b(t[2]);
				Signal.Listener<KeyEvent> l = new Signal.Listener<KeyEvent>() {
					@Override
					public boolean onSignal(KeyEvent e) {
						log(name + " key " + e.code + " " + e.pressed);
						fire(name, "key");
						return ret;
					}
				};
				KeyEvent.addKeyListener(l);
				named.put(name, l);
				break;
			}
			case "slistener": {
				final String name = t[1];
				final boolean ret = b(t[2]);
				Signal.Listener<ScrollEvent> l = new Signal.Listener<ScrollEvent>() {
					@Override
					public boolean onSignal(ScrollEvent e) {
						log(name + " scroll " + sc(e));
						fire(name, "scroll");
						return ret;
					}
				};
				ScrollEvent.addScrollListener(l);
				named.put(name, l);
				break;
			}
			case "processor": {
				LogProc p = new LogProc(t[1], b(t[2]));
				Game.inputHandler.addInputProcessor(p);
				procs.add(p);
				named.put(t[1], p);
				break;
			}
			case "unprocessor":
				Game.inputHandler.removeInputProcessor((InputProcessor) named.get(t[1]));
				break;
			case "on":
				hooks.computeIfAbsent(t[1] + " " + t[2], k -> new ArrayList<>()).add(Arrays.copyOfRange(t, 3, t.length));
				break;

			// ---- the platform: libGDX's input processor chain ----
			case "down":
				log("in " + join(t, 0) + " -> " + proc.touchDown(i(t[1]), i(t[2]), i(t[3]), i(t[4])));
				break;
			case "up":
				log("in " + join(t, 0) + " -> " + proc.touchUp(i(t[1]), i(t[2]), i(t[3]), i(t[4])));
				break;
			case "cancel":
				log("in " + join(t, 0) + " -> " + proc.touchCancelled(i(t[1]), i(t[2]), i(t[3]), i(t[4])));
				break;
			case "drag":
				log("in " + join(t, 0) + " -> " + proc.touchDragged(i(t[1]), i(t[2]), i(t[3])));
				break;
			case "move":
				log("in " + join(t, 0) + " -> " + proc.mouseMoved(i(t[1]), i(t[2])));
				break;
			case "keydown":
				log("in " + join(t, 0) + " -> " + proc.keyDown(i(t[1])));
				break;
			case "keyup":
				log("in " + join(t, 0) + " -> " + proc.keyUp(i(t[1])));
				break;
			case "scroll":
				log("in " + join(t, 0) + " -> " + proc.scrolled(f(t[1]), f(t[2])));
				break;
			case "frame":
				log("frame");
				Game.inputHandler.processAllEvents();
				break;

			// ---- bindings and the controller pointer ----
			case "bindings":
				if (t[1].equals("defaults")) {
					KeyBindings.setAllBindings(SPDAction.getDefaults());
					KeyBindings.setAllControllerBindings(SPDAction.getControllerDefaults());
				} else {
					KeyBindings.setAllBindings(new LinkedHashMap<>());
					KeyBindings.setAllControllerBindings(new LinkedHashMap<>());
				}
				break;
			case "bindingkey":
				KeyBindings.bindingKey = b(t[1]);
				break;
			case "controllertype":
				ControllerHandler.lastUsedType = ControllerHandler.ControllerType.valueOf(t[1]);
				break;
			case "ctrlpointer":
				ControllerHandler.setControllerPointer(b(t[1]));
				log("ctrlpointer " + ControllerHandler.controllerPointerActive() + " " + ControllerHandler.controllerActive);
				break;
			case "ctrlupdate":
				ControllerHandler.updateControllerPointer(new PointF(f(t[1]), f(t[2])), b(t[3]));
				break;
			case "ctrlpos":
				log("ctrlpos " + p(ControllerHandler.getControllerPointerPos()));
				break;
			case "hover":
				log("hover " + p(PointerEvent.currentHoverPos()));
				break;

			// ---- queries ----
			case "keystr":
				for (int k = -1; k <= 256; k++) {
					try {
						String s = Input.Keys.toString(k);
						log("keystr " + k + " " + s + (s == null ? "" : " " + Input.Keys.valueOf(s)));
					} catch (IllegalArgumentException e) {
						log("keystr " + k + " IllegalArgumentException " + e.getMessage());
					}
				}
				log("keyvalue " + Input.Keys.valueOf("nothing"));
				break;
			case "keyname":
				for (int k = 1; k < t.length; k++) {
					try {
						log("keyname " + t[k] + " " + KeyBindings.getKeyName(i(t[k])));
					} catch (IllegalArgumentException e) {
						log("keyname " + t[k] + " IllegalArgumentException " + e.getMessage());
					}
				}
				break;
			case "isbound":
				for (int k = 1; k < t.length; k++) log("isbound " + t[k] + " " + KeyBindings.isKeyBound(i(t[k])));
				break;
			case "action":
				for (int k = 1; k < t.length; k++) {
					log("action " + t[k] + " " + KeyBindings.getActionForKey(new KeyEvent(i(t[k]), true)).name());
				}
				break;
			case "iskbd":
				for (int k = 1; k < t.length; k++) {
					log("iskbd " + t[k] + " " + KeyEvent.isKeyboardKey(i(t[k])) + " " + ControllerHandler.icControllerKey(i(t[k])));
				}
				break;
			case "actions":
				for (GameAction a : GameAction.allActions()) log("gameaction " + a.code() + " " + a.name());
				log("total " + GameAction.totalActions());
				break;
			case "defaults":
				log("defaults " + map(SPDAction.getDefaults()));
				log("controllerdefaults " + map(SPDAction.getControllerDefaults()));
				break;
			case "getbindings":
				printBindings();
				break;
			case "keysfor":
				for (GameAction a : GameAction.allActions()) {
					log("keysfor " + a.name() + " " + list(KeyBindings.getKeyboardKeysForAction(a)) + " "
							+ list(KeyBindings.getControllerKeysForAction(a)) + " "
							+ KeyBindings.getFirstKeyForAction(a, false) + " " + KeyBindings.getFirstKeyForAction(a, true));
				}
				break;

			// ---- keybinds.dat ----
			case "keyfile":
			case "keyfile-partial":
				if (t.length > 1 && t[1].equals("none")) {
					FileUtils.deleteFile("keybinds.dat");
					break;
				}
				try {
					Map<String, Bundle> subs = new LinkedHashMap<>();
					if (t[0].equals("keyfile")) {
						for (String s : SUBS) subs.put(s, new Bundle());
					}
					for (int k = 1; k < t.length; k++) {
						String[] kv = t[k].split("=");
						String[] sa = kv[0].split("\\.");
						subs.computeIfAbsent(sa[0], x -> new Bundle()).put(sa[1], i(kv[1]));
					}
					Bundle b = new Bundle();
					for (Map.Entry<String, Bundle> e : subs.entrySet()) b.put(e.getKey(), e.getValue());
					FileUtils.bundleToFile("keybinds.dat", b);
				} catch (Exception e) {
					throw new RuntimeException(e);
				}
				break;
			case "load":
				KeyBindings.setAllBindings(new LinkedHashMap<>());
				KeyBindings.setAllControllerBindings(new LinkedHashMap<>());
				SPDAction.loadBindings();
				printBindings();
				break;
			case "loadkeep":
				SPDAction.loadBindings();
				printBindings();
				break;
			case "save":
				SPDAction.saveBindings();
				try {
					Bundle b = FileUtils.bundleFromFile("keybinds.dat");
					for (String s : SUBS) {
						Bundle sub = b.getBundle(s);
						ArrayList<String> keys = new ArrayList<>(sub.getKeys());
						Collections.sort(keys);
						StringBuilder line = new StringBuilder("saved " + s);
						for (String k : keys) line.append(' ').append(k).append('=').append(sub.getInt(k));
						if (keys.isEmpty()) line.append(" -");
						log(line.toString());
					}
				} catch (Exception e) {
					throw new RuntimeException(e);
				}
				break;

			default:
				throw new IllegalArgumentException("unknown command " + t[0]);
		}
	}

	public static void main(String[] args) throws Exception {
		// the platform, as DesktopLauncher sets it up, on libGDX's headless backend
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());
		Path profile = java.nio.file.Files.createTempDirectory("rd-input-oracle");
		FileUtils.setDefaultFileProperties(Files.FileType.Absolute, profile.toAbsolutePath().toString().replace('\\', '/') + "/");

		Game.platform = new PlatformSupport() {
			@Override public void updateDisplaySize() { }
			@Override public void updateSystemUI() { }
			@Override public boolean connectedToUnmeteredNetwork() { return false; }
			@Override public boolean supportsVibration() { return false; }
			@Override public void setupFontGenerators(int pageSize, boolean systemFont) { }
			@Override protected FreeTypeFontGenerator getGeneratorForString(String input) { return null; }
			@Override public String[] splitforTextBlock(String text, boolean multiline) { return new String[0]; }

			@Override
			public void setOnscreenKeyboardVisible(boolean value, boolean multiline) {
				log("kbd " + value + " " + multiline);
			}
		};

		// Gdx.input, keeping the processor the handler sets, which the script then calls as a backend does
		Input input = new MockInput() {
			@Override
			public void setInputProcessor(InputProcessor processor) {
				proc = processor;
			}

			@Override
			public void setCatchKey(int keycode, boolean catchKey) {
				log("catch " + keycode + " " + catchKey);
			}
		};
		Game.inputHandler = new InputHandler(input);

		// the game's actions exist from here on, as they do once ShatteredPixelDungeon loads its bindings
		SPDAction.getDefaults();

		List<String> lines = java.nio.file.Files.readAllLines(Paths.get(args[0]), StandardCharsets.UTF_8);
		for (String line : lines) {
			line = line.trim();
			if (line.isEmpty() || line.startsWith("#")) continue;
			run(line.split("\\s+"));
		}
		java.nio.file.Files.deleteIfExists(profile.resolve("keybinds.dat"));
		java.nio.file.Files.deleteIfExists(profile);
		// the headless application's loop thread is not a daemon
		System.exit(0);
	}
}
