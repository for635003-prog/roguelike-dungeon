import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.AttackIndicator;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.input.KeyBindings;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.RenderedText;
import com.watabou.noosa.Scene;
import com.watabou.noosa.Visual;
import com.watabou.noosa.ui.Component;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PathFinder;
import com.watabou.utils.Random;

import java.lang.reflect.Field;
import java.lang.reflect.Proxy;
import java.nio.file.Path;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

// Prints what the original's GameScene, CellSelector and InterlevelScene do, for
// tests/spec/game_scene.spec.luau:
//   bash tools/oracle/run-game-scene.sh > tests/fixtures/game_scene.txt
// The original is compiled unchanged (run-levelgen.sh's build, in ORACLE_CACHE). libGDX runs
// headless with a GL that does nothing, the fonts and splitter of UiCoreOracle, an empty profile in
// a temporary folder, and frames of exactly 1/60 s driven here: scene.update(), then the actor
// thread is let run until it waits again, then Camera.updateAll(). The port's actor thread is a
// coroutine resumed inside update(), so waiting for the original's thread after each frame gives
// both the same order of events. A scene switch is made here as Game.switchScene() makes it.
// The unseeded generators (the base of Random's stack and Collections' own) are new
// java.util.Random(4242) and (31 * 4242), set before each game and again once each GameScene is
// made: the loader leaves the base in a state that differs between runs of the original.
//
// The HUD (status pane, toolbar, tags, log...) is ported in parallel. AttackIndicator is the one
// HUD part that draws from the game's generator (Random.element of the enemies it can show, also
// when Hero.ready() calls its updateState), so it is kept inactive here (its update does not run)
// and its candidate list empty (it never picks); the spec does the same, and leaves out the tree
// lines of every HUD class the port does not have yet. Emitters also draw from the game's generator on
// the render thread, while the original's actor thread can be drawing too (it wakes in the middle
// of a frame when a sprite stops moving): in GameScene they are frozen (Emitter.freezeEmitters,
// with a scene time past the one second it waits for), so the draws come in one order.
//
// Lines:
// - "Z": a screen and the zooms PixelScene picked.
// - "S <tag>" then the scene's tree to two levels: the nearest named class, "C" (Component: x y w
//   h) or "V" (Visual: x y width() height(), then its colour rm gm bm am ra ga ba aa) or "G"
//   (Group: its member count), visible and active, and a RenderedText's or StyledButton's text
//   after " | ".
// - "K <tag>": Camera.main (x y width height zoom scroll.x scroll.y).
// - "I <frame>": InterlevelScene's phase, timeLeft, loading text, whether it asked to switch, then
//   after "A" the alpha (am aa) each member of the scene shows, the fades of every phase.
// - "E examine": after the pickup, a heap dropped under the hero and the cell examined: the
//   WndOptions it shows (one button per object) and its tree, then hidden without a choice.
// - "H <tag>": the hero (pos HP HT ready, Actor.now, sprite x y, the generator's state), then "M" per mob (class pos HP),
//   "P" per heap (pos type items), "B" the backpack's items, "L" the log lines since the last H.
// - "D <tag>": game.dat as saved, as Bundle.toString().
// On seed 2 CellSelector's input follows the arrival: a tap on a cell (pointer events at the
// cell's screen point), a drag, the mouse wheel out and in (K lines) and the W key held.
public class GameSceneOracle {

	static final StringBuilder out = UiCoreOracle.out;

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static String f(float v) {
		return Float.toString(v);
	}

	static Object get(Object o, Class<?> k, String name) throws Exception {
		Field fl = k.getDeclaredField(name);
		fl.setAccessible(true);
		return fl.get(o);
	}

	static void set(Object o, Class<?> k, String name, Object v) throws Exception {
		Field fl = k.getDeclaredField(name);
		fl.setAccessible(true);
		fl.set(o, v);
	}

	static final List<String> LOG = new ArrayList<>();
	static final com.watabou.utils.Signal.Listener<String> RECORD = text -> {
		LOG.add(text);
		return false;
	};

	// ---------------- the tree ----------------

	static String named(Class<?> c) {
		while (c.isAnonymousClass()) c = c.getSuperclass();
		return c.getSimpleName();
	}

	@SuppressWarnings("unchecked")
	static ArrayList<Gizmo> members(Group g) throws Exception {
		return (ArrayList<Gizmo>) get(g, Group.class, "members");
	}

	static void tree(String tag, Group root) throws Exception {
		p("S " + tag);
		for (Gizmo g : members(root)) {
			if (g != null) node(g, 1);
		}
	}

	static void node(Gizmo g, int depth) throws Exception {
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
					.append(f(v.width())).append(' ').append(f(v.height())).append(' ').append(colour(v));
		} else if (g instanceof Group) {
			int n = 0;
			for (Gizmo m : members((Group) g)) if (m != null) n++;
			sb.append(" G ").append(n);
		} else {
			sb.append(" Z");
		}
		sb.append(' ').append(g.visible ? 1 : 0).append(g.active ? 1 : 0);
		if (g instanceof RenderedText) sb.append(" | ").append(((RenderedText) g).text());
		else if (g instanceof com.shatteredpixel.shatteredpixeldungeon.ui.StyledButton)
			sb.append(" | ").append(((com.shatteredpixel.shatteredpixeldungeon.ui.StyledButton) g).text());
		p(sb.toString());
		if (depth < 2 && g instanceof Group && !(g instanceof Component)) {
			for (Gizmo m : members((Group) g)) {
				if (m != null) node(m, depth + 1);
			}
		}
	}

	// a visual's colour: its multipliers and offsets (rm gm bm am ra ga ba aa)
	static String colour(Visual v) {
		return f(v.rm) + " " + f(v.gm) + " " + f(v.bm) + " " + f(v.am) + " " + f(v.ra) + " " + f(v.ga) + " "
				+ f(v.ba) + " " + f(v.aa);
	}

	// the alpha a member shows: a visual's am and aa, or those of the first visual inside a group
	// (depth first: a text block's first word, a button's background); "-" when there is none
	static String alphaOf(Gizmo g) throws Exception {
		if (g instanceof Visual) return f(((Visual) g).am) + " " + f(((Visual) g).aa);
		if (g instanceof Group) {
			for (Gizmo m : members((Group) g)) {
				if (m == null) continue;
				String a = alphaOf(m);
				if (!a.equals("-")) return a;
			}
		}
		return "-";
	}

	static void camera(String tag) {
		Camera c = Camera.main;
		p("K " + tag + " " + c.x + " " + c.y + " " + c.width + " " + c.height + " " + f(c.zoom) + " "
				+ f(c.scroll.x) + " " + f(c.scroll.y));
	}

	// ---------------- frames and scenes ----------------

	static Scene scene;

	static void waitActor() throws Exception {
		Thread t = (Thread) get(null, GameScene.class, "actorThread");
		if (t == null) return;
		while (t.isAlive()) {
			Thread.State s = t.getState();
			if (s == Thread.State.WAITING || s == Thread.State.TIMED_WAITING) break;
			Thread.onSpinWait();
		}
	}

	static void frame() throws Exception {
		Game.elapsed = 1 / 60f;
		Game.timeTotal += Game.elapsed;
		scene.update();
		waitActor();
		Camera.updateAll();
	}

	static boolean switching() throws Exception {
		return (boolean) get(Game.instance, Game.class, "requestedReset");
	}

	@SuppressWarnings("unchecked")
	static void switchScene() throws Exception {
		Class<? extends Scene> c = (Class<? extends Scene>) get(null, Game.class, "sceneClass");
		set(Game.instance, Game.class, "requestedReset", false);
		Scene next = c.getDeclaredConstructor().newInstance();
		Camera.reset();
		if (scene != null) scene.destroy();
		scene = next;
		set(Game.instance, Game.class, "scene", next);
		next.create();
		// GameLog takes the log signal for itself (replace): the record listens again after it
		GLog.update.add(RECORD);
		Game.elapsed = 0;
		Game.timeScale = 1;
		Game.timeTotal = 0;
		freezeAttack();
		if (next instanceof GameScene) {
			// emitters draw from the game's generator on the render thread, where the original's
			// actor thread may be drawing at the same time: they are frozen (Emitter.freezeEmitters,
			// which holds once a second of the scene has passed)
			com.watabou.noosa.particles.Emitter.freezeEmitters = true;
			Game.timeTotal = 2;
			// the loader leaves the base generator in a state no two runs of the original agree on
			// (levelgen ran on another thread, with identity-hash ordered work): it starts again here
			unseeded();
		}
	}

	static void freezeAttack() throws Exception {
		if (scene instanceof GameScene) {
			AttackIndicator a = (AttackIndicator) get(scene, GameScene.class, "attack");
			if (a != null) {
				a.active = false;
				// Hero.ready() asks it to check the enemies (AttackIndicator.updateState), which picks
				// one with Random.element: its candidates are kept empty, so it never picks
				set(a, AttackIndicator.class, "candidates", new ArrayList<Mob>() {
					@Override
					public boolean add(Mob m) {
						return false;
					}
				});
			}
		}
	}

	static void interlevelFrame(int i) throws Exception {
		Object phase = get(scene, InterlevelScene.class, "phase");
		float timeLeft = (float) get(scene, InterlevelScene.class, "timeLeft");
		com.shatteredpixel.shatteredpixeldungeon.ui.RenderedTextBlock t =
				(com.shatteredpixel.shatteredpixeldungeon.ui.RenderedTextBlock)
						get(scene, InterlevelScene.class, "loadingText");
		StringBuilder sb = new StringBuilder("I " + i + " " + phase + " " + f(timeLeft) + " "
				+ t.text().replace(' ', '_') + " " + switching() + " A");
		// the fades: what each member of the scene shows (the gradient's aa, the loading text, the
		// story, its background, Continue and the hide button)
		for (Gizmo m : members(scene)) {
			if (m != null) sb.append(' ').append(alphaOf(m));
		}
		p(sb.toString());
	}

	// an InterlevelScene up to its switch to GameScene; the story's Continue is tapped once it shows
	static void interlevel(String tag) throws Exception {
		Thread th = (Thread) get(null, InterlevelScene.class, "thread");
		if (th != null) th.join();
		tree("interlevel " + tag, scene);
		int i = 0;
		while (!switching() && i < 600) {
			frame();
			interlevelFrame(i);
			com.shatteredpixel.shatteredpixeldungeon.ui.StyledButton b =
					(com.shatteredpixel.shatteredpixeldungeon.ui.StyledButton)
							get(scene, InterlevelScene.class, "btnContinue");
			if (b != null && b.active && b.alpha() == 1f && !switching()) {
				tree("story " + tag, scene);
				UiCoreOracle.tapCenter(b);
				p("E continue");
			}
			i++;
		}
	}

	// ---------------- the hero ----------------

	static Thread actorThread() throws Exception {
		return (Thread) get(null, GameScene.class, "actorThread");
	}

	// frames until the hero waits for input with nothing moving
	static int settle() throws Exception {
		int n = 0;
		while (n < 900) {
			frame();
			n++;
			if (switching()) break;
			Thread t = actorThread();
			if (Dungeon.hero.ready && !Dungeon.hero.sprite.isMoving && t != null
					&& t.getState() == Thread.State.WAITING && Actor.processing()) {
				break;
			}
		}
		return n;
	}

	// the 48-bit state of the generator on top of Random's stack
	@SuppressWarnings("unchecked")
	static long genState() {
		try {
			ArrayDeque<java.util.Random> g = (ArrayDeque<java.util.Random>) get(null, Random.class, "generators");
			return ((java.util.concurrent.atomic.AtomicLong) get(g.peekFirst(), java.util.Random.class, "seed")).get();
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static void hero(String tag, int frames) {
		Char h = Dungeon.hero;
		p("H " + tag + " " + frames + " " + h.pos + " " + h.HP + " " + h.HT + " " + Dungeon.hero.ready + " "
				+ f(Actor.now()) + " " + f(h.sprite.x) + " " + f(h.sprite.y) + " " + genState());
		List<Mob> mobs = new ArrayList<>(Dungeon.level.mobs);
		mobs.sort(Comparator.comparingInt(m -> m.pos));
		for (Mob m : mobs) {
			p("M " + named(m.getClass()) + " " + m.pos + " " + m.HP + " " + (m.sprite != null ? m.sprite.visible : "-"));
		}
		for (Heap hp : Dungeon.level.heaps.valueList()) {
			StringBuilder hl = new StringBuilder("P " + hp.pos + " " + hp.type);
			for (Item i : hp.items) hl.append(' ').append(named(i.getClass())).append('x').append(i.quantity());
			p(hl.toString());
		}
		StringBuilder b = new StringBuilder("B");
		for (Item i : Dungeon.hero.belongings.backpack.items) b.append(' ').append(named(i.getClass())).append('x').append(i.quantity());
		p(b.toString());
		for (String l : LOG) p("L " + l.replace('\n', ' '));
		LOG.clear();
	}

	// the first passable, seen, empty cell at the given distance from the hero
	static int cellAt(int dist) {
		Level l = Dungeon.level;
		for (int c = 0; c < l.length(); c++) {
			if (l.distance(Dungeon.hero.pos, c) == dist && l.passable[c] && l.heroFOV[c]
					&& Actor.findChar(c) == null && l.heaps.get(c) == null && l.traps.get(c) == null
					&& l.plants.get(c) == null) {
				return c;
			}
		}
		return -1;
	}

	static void script() throws Exception {
		GameScene.handleCell(cellAt(3));
		hero("walk", settle());

		int c = cellAt(1);
		Rat rat = new Rat();
		rat.pos = c;
		rat.state = rat.HUNTING;
		GameScene.add(rat);
		Dungeon.level.occupyCell(rat);
		hero("rat", settle());
		for (int i = 0; i < 20 && rat.isAlive(); i++) {
			GameScene.handleCell(rat.pos);
			hero("attack" + i, settle());
		}

		c = cellAt(1);
		Dungeon.level.drop(new Food(), c).sprite.drop();
		hero("dropped", settle());
		GameScene.handleCell(c);
		hero("pickup", settle());

		// examine mode on a cell with two objects (the hero and a heap): WndOptions with one button
		// per name, which is hidden again without a choice
		Dungeon.level.drop(new Food(), Dungeon.hero.pos);
		GameScene.examineCell(Dungeon.hero.pos);
		com.watabou.noosa.Group front = null;
		for (Gizmo m : members(scene)) {
			if (m instanceof com.shatteredpixel.shatteredpixeldungeon.ui.Window) front = (Group) m;
		}
		com.shatteredpixel.shatteredpixeldungeon.ui.Window wnd = (com.shatteredpixel.shatteredpixeldungeon.ui.Window) front;
		p("E examine " + named(wnd.getClass()) + " " + get(wnd, com.shatteredpixel.shatteredpixeldungeon.ui.Window.class, "width")
				+ " " + get(wnd, com.shatteredpixel.shatteredpixeldungeon.ui.Window.class, "height") + " "
				+ GameScene.showingWindow());
		tree("examine", wnd);
		wnd.hide();
		p("E examined " + GameScene.showingWindow());

		int exit = Dungeon.level.exit();
		int next = -1;
		for (int n : PathFinder.NEIGHBOURS8) {
			int d = exit + n;
			if (Dungeon.level.passable[d] && Actor.findChar(d) == null) {
				next = d;
				break;
			}
		}
		Dungeon.hero.pos = next;
		Dungeon.hero.sprite.place(next);
		Dungeon.observe();
		GameScene.updateFog();
		hero("at exit", settle());
		// a tap on the exit walks onto it; a tap on the exit the hero stands on takes it
		for (int i = 0; i < 3 && !switching(); i++) {
			GameScene.handleCell(exit);
			int n = settle();
			p("E exit " + i + " " + switching() + " " + n + " " + Dungeon.hero.pos + " " + InterlevelScene.mode);
		}
		if (!switching()) throw new RuntimeException("the hero did not descend");
	}

	static void pointer(int x, int y, PointerEvent.Type type, boolean existing) {
		PointerEvent e = new PointerEvent(x, y, 0, type, PointerEvent.LEFT);
		if (existing) PointerEvent.addIfExisting(e);
		else PointerEvent.addPointerEvent(e);
		PointerEvent.processPointerEvents();
	}

	static void key(int code, boolean pressed) {
		KeyEvent.addKeyEvent(new KeyEvent(code, pressed));
		KeyEvent.processKeyEvents();
	}

	// CellSelector's input: a tap on a cell two steps away, a drag across the screen, the mouse
	// wheel in and out, and a movement key held for 20 frames
	static void input(String tag) throws Exception {
		com.watabou.utils.PointF w = com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTilemap.tileCenterToWorld(cellAt(2));
		com.watabou.utils.Point s = Camera.main.cameraToScreen(w.x, w.y);
		pointer(s.x, s.y, PointerEvent.Type.DOWN, false);
		pointer(s.x, s.y, PointerEvent.Type.UP, false);
		hero("tap " + tag, settle());

		int x = Game.width / 2, y = Game.height / 2;
		pointer(x, y, PointerEvent.Type.DOWN, false);
		for (int i = 1; i <= 5; i++) {
			pointer(x + 20 * i, y + 12 * i, PointerEvent.Type.DOWN, true);
			frame();
		}
		pointer(x + 100, y + 60, PointerEvent.Type.UP, false);
		frame();
		camera("drag " + tag);

		com.watabou.input.ScrollEvent.addScrollEvent(new com.watabou.input.ScrollEvent(new com.watabou.utils.PointF(x, y), 3f));
		com.watabou.input.ScrollEvent.processScrollEvents();
		frame();
		camera("wheel out " + tag);
		com.watabou.input.ScrollEvent.addScrollEvent(new com.watabou.input.ScrollEvent(new com.watabou.utils.PointF(x, y), -3f));
		com.watabou.input.ScrollEvent.processScrollEvents();
		frame();
		camera("wheel in " + tag);

		key(com.badlogic.gdx.Input.Keys.W, true);
		for (int i = 0; i < 20; i++) frame();
		key(com.badlogic.gdx.Input.Keys.W, false);
		hero("key " + tag, settle());
	}

	static void gameDat(String tag) throws Exception {
		Bundle b = FileUtils.bundleFromFile(GamesInProgress.gameFile(1));
		p("D " + tag + " " + b.toString());
	}

	// ---------------- the runs ----------------

	// the unseeded generators: Random's stack with only its base, new java.util.Random(4242), and
	// Collections' own, new java.util.Random(31 * 4242)
	static void unseeded() throws Exception {
		ArrayDeque<java.util.Random> gens = new ArrayDeque<>();
		gens.push(new java.util.Random(4242));
		set(null, Random.class, "generators", gens);
		set(null, Collections.class, "r", new java.util.Random(31 * 4242));
	}

	static void newGame(long seed, int w, int h, boolean play) throws Exception {
		Game.width = w;
		Game.height = h;
		Game.density = 1;
		SPDSettings.interfaceSize(0);
		SPDSettings.scale(0);
		SPDSettings.zoom(0);
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		LOG.clear();
		FileUtils.deleteDir(GamesInProgress.gameFolder(1));
		unseeded();

		// EntranceRoom places the first guide pages from Random.pushGenerator() with no seed, which
		// no run of the original repeats: the pages are read and found already, and the tutorial
		// is over, so no page is placed
		SPDSettings.intro(false);
		// Pasty's look follows the holiday of the day: none, as the port has no Holiday yet
		set(null, com.shatteredpixel.shatteredpixeldungeon.utils.Holiday.class, "cached",
				com.shatteredpixel.shatteredpixeldungeon.utils.Holiday.NONE);
		Document.ADVENTURERS_GUIDE.findPage(Document.GUIDE_INTRO);
		Document.ADVENTURERS_GUIDE.readPage(Document.GUIDE_INTRO);
		Document.ADVENTURERS_GUIDE.findPage(Document.GUIDE_SEARCHING);
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		GamesInProgress.randomizedClass = false;
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Dungeon.customSeedText = "";
		Dungeon.seed = seed;
		InterlevelScene.mode = InterlevelScene.Mode.DESCEND;
		set(null, Game.class, "sceneClass", InterlevelScene.class);
		scene = null;
		switchScene();
		String tag = seed + " " + w + "x" + h;
		p("Z " + tag + " " + PixelScene.defaultZoom + " " + f(PixelScene.minZoom) + " " + f(PixelScene.maxZoom));
		interlevel(tag);
		switchScene();
		tree("game " + tag, scene);
		camera("created " + tag);
		for (int i = 0; i < 30; i++) frame();
		camera("after 30 " + tag);
		hero("arrived " + tag, 30);
		if (seed == 2) input(tag);
		if (play) {
			script();
			switchScene();
			// the loader thread has saved the game before it made floor 2
			Thread th = (Thread) get(null, InterlevelScene.class, "thread");
			if (th != null) th.join();
			gameDat("floor1 " + tag);
			interlevel("descend " + tag);
			switchScene();
			tree("floor2 " + tag, scene);
			camera("floor2 " + tag);
			hero("floor2 " + tag, 0);
		}
		GameScene.endActorThread();
		Thread t = actorThread();
		if (t != null) t.join(2000);
		scene.destroy();
		scene = null;
	}

	public static void main(String[] args) {
		Path profile = null;
		int code = 0;
		try {
			profile = java.nio.file.Files.createTempDirectory("game-scene-profile");
			java.util.Locale.setDefault(java.util.Locale.ENGLISH);
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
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
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			Game.instance = (Game) UiCoreOracle.unsafe().allocateInstance(ShatteredPixelDungeon.class);
			Game.platform = new UiCoreOracle.UiPlatform();
			Messages.setup(Languages.ENGLISH);
			KeyBindings.setAllBindings(SPDAction.getDefaults());
			Badges.loadGlobal();
			Journal.loadGlobal();
			GLog.update.add(RECORD);

			newGame(1, 360, 640, true);
			newGame(2, 360, 640, false);
			newGame(3, 640, 360, false);
			newGame(4, 1280, 720, false);
			newGame(5, 1920, 1080, false);
		} catch (Throwable t) {
			System.out.print(out);
			System.out.flush();
			t.printStackTrace();
			code = 1;
		}
		if (code == 0) {
			System.out.print(out);
			System.out.flush();
		}
		System.exit(code);
	}
}
