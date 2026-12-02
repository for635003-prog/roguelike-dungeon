import com.badlogic.gdx.files.FileHandle;
import com.badlogic.gdx.graphics.Color;
import com.badlogic.gdx.graphics.Pixmap;
import com.badlogic.gdx.graphics.Texture;
import com.badlogic.gdx.graphics.g2d.Batch;
import com.badlogic.gdx.graphics.g2d.BitmapFont;
import com.badlogic.gdx.graphics.g2d.TextureRegion;
import com.badlogic.gdx.graphics.glutils.ShaderProgram;
import com.badlogic.gdx.math.Affine2;
import com.badlogic.gdx.math.Matrix4;
import com.watabou.gltextures.SmartTexture;
import com.watabou.gltextures.TextureCache;
import com.watabou.noosa.BitmapText;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Image;
import com.watabou.noosa.MovieClip;
import com.watabou.noosa.NinePatch;
import com.watabou.noosa.RenderedText;
import com.watabou.noosa.SkinnedBlock;
import com.watabou.noosa.TextureFilm;
import com.watabou.noosa.Tilemap;
import com.watabou.noosa.Visual;
import com.watabou.noosa.particles.Emitter;
import com.watabou.noosa.particles.PixelParticle;
import com.watabou.noosa.tweeners.AlphaTweener;
import com.watabou.noosa.tweeners.CameraScrollTweener;
import com.watabou.noosa.tweeners.Delayer;
import com.watabou.noosa.tweeners.PosTweener;
import com.watabou.noosa.tweeners.ScaleTweener;
import com.watabou.noosa.tweeners.Tweener;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Rect;
import com.watabou.utils.RectF;

import java.io.File;
import java.io.PrintStream;
import java.lang.reflect.Field;
import java.nio.FloatBuffer;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.List;

// Prints what the original's noosa leaves compute, for tests/spec/noosa_leaves.spec.luau (floats as
// Java's Float.toString, which names each float exactly; inputs such as frame times are printed with
// the results, so the spec replays the same calls):
//   bash tools/oracle/run-noosa-leaves.sh > tests/fixtures/noosa_leaves.txt
// The classes are the original's, compiled from ../spd-reference unchanged. Nothing is drawn (there
// is no GL): Tilemap, NinePatch, BitmapText and SkinnedBlock are read where they keep their
// vertices, RenderedText where its font hands quads to the batch, and the animated classes after
// every update with a fixed Game.elapsed.
// - TextureFilm: every frame of grid, atlas and known-size films, and frames added by hand;
// - MovieClip: frame, timer, finished and onComplete after every update, with plays, pauses and
//   listeners that switch or drop the animation; Animation.clone;
// - Tilemap: every cell's quad after map, updateMapCell, updateMap and needsRender, the rect each
//   update rebuilds, and image(x, y);
// - NinePatch: the nine quads and the margins of Chrome's patches after size and flips;
// - SkinnedBlock: the quad's texture coordinates after offsets (with autoAdjust, as GameScene scrolls
//   the water), scale, size and frame;
// - BitmapText: the pixel font PixelScene makes, fixed-width fonts, measure and every char's quad;
// - RenderedText: width, height, renderedHeight and the matrix offset of words at zooms 2 and 3, and
//   where each glyph quad goes;
// - the tweeners: position, alpha, scale and camera scroll after every update, snapping, stop;
// - Emitter and PixelParticle.Shrinking on a seeded generator: every emit and every particle.
public class NoosaLeavesOracle {

	static PrintStream out;

	// with \n line ends on every platform
	static void println(Object o) {
		out.print(o + "\n");
	}

	static String f(float x) {
		return Float.toString(x);
	}

	static Object get(Object o, Class<?> c, String name) {
		try {
			Field fl = c.getDeclaredField(name);
			fl.setAccessible(true);
			return fl.get(o);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static void set(Object o, Class<?> c, String name, Object v) {
		try {
			Field fl = c.getDeclaredField(name);
			fl.setAccessible(true);
			fl.set(o, v);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	static final HashMap<String, SmartTexture> textures = new HashMap<>();

	// TextureCache.get(path) without Gdx.files: the asset's Pixmap, from the original's assets
	static SmartTexture tex(String path) {
		SmartTexture t = textures.get(path);
		if (t == null) {
			t = TextureCache.get(new Pixmap(new FileHandle(new File(BakePlatform.ref, "core/src/main/assets/" + path))));
			textures.put(path, t);
		}
		return t;
	}

	// frame times: java.util.Random(seed).nextFloat() * max
	static float[] steps(long seed, int n, float max) {
		java.util.Random r = new java.util.Random(seed);
		float[] a = new float[n];
		for (int i = 0; i < n; i++) a[i] = r.nextFloat() * max;
		return a;
	}

	static float[] constant(int n, float v) {
		float[] a = new float[n];
		for (int i = 0; i < n; i++) a[i] = v;
		return a;
	}

	static String quad(float[] v, int o) {
		StringBuilder b = new StringBuilder();
		for (int k = 0; k < 16; k++) b.append(' ').append(f(v[o + k]));
		return b.toString();
	}

	static String quad(FloatBuffer q, int o) {
		StringBuilder b = new StringBuilder();
		for (int k = 0; k < 16; k++) b.append(' ').append(f(q.get(o + k)));
		return b.toString();
	}

	public static void main(String[] args) throws Exception {
		out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
		BakePlatform.headless();
		films();
		clips();
		tiles();
		nines();
		skins();
		bitmapTexts();
		renderedTexts();
		tweens();
		emitters();
	}

	// ---------- TextureFilm ----------

	static String key(Object k) {
		if (k == null) return "null";
		if (k instanceof Character) return "c" + (int) (Character) k;
		return "i" + k;
	}

	@SuppressWarnings("unchecked")
	static void dumpFilm(String name, TextureFilm film) {
		HashMap<Object, RectF> frames = (HashMap<Object, RectF>) get(film, TextureFilm.class, "frames");
		List<Object> keys = new ArrayList<>(frames.keySet());
		keys.sort((a, b) -> {
			int ra = a == null ? 0 : a instanceof Integer ? 1 : 2;
			int rb = b == null ? 0 : b instanceof Integer ? 1 : 2;
			if (ra != rb) return ra - rb;
			if (ra == 1) return Integer.compare((Integer) a, (Integer) b);
			if (ra == 2) return Character.compare((Character) a, (Character) b);
			return 0;
		});
		println("filmn " + name + " " + frames.size());
		for (Object k : keys) {
			RectF r = frames.get(k);
			println("film " + name + " " + key(k) + " " + f(r.left) + " " + f(r.top) + " " + f(r.right) + " " + f(r.bottom)
					+ " " + f(film.width(r)) + " " + f(film.height(r)));
		}
	}

	static void films() {
		dumpFilm("rat", new TextureFilm(tex("sprites/rat.png"), 16, 15));
		dumpFilm("sewers", new TextureFilm(tex("environment/tiles_sewers.png"), 16, 16));
		SmartTexture warrior = tex("sprites/warrior.png");
		TextureFilm tiers = new TextureFilm(warrior, warrior.width, 15);
		dumpFilm("tiers", tiers);
		dumpFilm("tier0", new TextureFilm(tiers, 0, 12, 15));
		dumpFilm("tier3", new TextureFilm(tiers, 3, 12, 15));
		dumpFilm("known", new TextureFilm(256, 64, 12, 13));
		dumpFilm("whole", new TextureFilm(tex("interfaces/chrome.png")));
		dumpFilm("smart", new TextureFilm(tex("interfaces/chrome.png"), 10));
		TextureFilm added = new TextureFilm(tex("interfaces/chrome.png"));
		added.add(7, 3, 4, 10, 12);
		added.add(8, new RectF(0.25f, 0.5f, 0.75f, 1f));
		dumpFilm("added", added);
		println("filmwh added 7 " + f(added.width((Object) 7)) + " " + f(added.height((Object) 7)));
	}

	// ---------- MovieClip ----------

	static class Clip extends MovieClip {
		Clip(Object tx) {
			super(tx);
		}

		String state(IdentityHashMap<Animation, String> names) {
			RectF fr = frame();
			return curFrame + " " + f(frameTimer) + " " + finished + " " + looping() + " " + f(fr.left) + " " + f(fr.top)
					+ " " + (curAnim == null ? "null" : names.get(curAnim));
		}
	}

	interface Event {
		void run();
	}

	static void clipRun(String name, Clip clip, IdentityHashMap<MovieClip.Animation, String> names, float[] steps,
			int[] completes, HashMap<Integer, String> evNames, HashMap<Integer, Event> events) {
		println("clipstart " + name + " " + clip.state(names));
		for (int i = 0; i < steps.length; i++) {
			if (events.containsKey(i)) {
				println("clipev " + name + " " + i + " " + evNames.get(i));
				events.get(i).run();
			}
			Game.elapsed = steps[i];
			clip.update();
			println("clip " + name + " " + i + " " + f(steps[i]) + " " + clip.state(names) + " " + completes[0]);
		}
	}

	static void clips() {
		SmartTexture t = new SmartTexture(new Pixmap(64, 32, Pixmap.Format.RGBA8888));
		TextureFilm film = new TextureFilm(t, 16, 16);

		// a looping walk, as CharSprite's
		{
			Clip clip = new Clip(t);
			IdentityHashMap<MovieClip.Animation, String> names = new IdentityHashMap<>();
			MovieClip.Animation a = new MovieClip.Animation(15, true).frames(film, 0, 1, 2, 3);
			names.put(a, "a");
			int[] completes = { 0 };
			clip.listener = anim -> completes[0]++;
			clip.play(a);
			clipRun("loop", clip, names, constant(90, 1f / 60), completes, new HashMap<>(), new HashMap<>());
		}
		// an attack that ends and goes back to idle from the listener, as CharSprite.onComplete does
		{
			Clip clip = new Clip(t);
			IdentityHashMap<MovieClip.Animation, String> names = new IdentityHashMap<>();
			MovieClip.Animation a = new MovieClip.Animation(12, false).frames(film, 4, 5, 6);
			MovieClip.Animation b = new MovieClip.Animation(7, true).frames(film, 7, 0);
			names.put(a, "a");
			names.put(b, "b");
			int[] completes = { 0 };
			clip.listener = anim -> {
				completes[0]++;
				if (anim == a && completes[0] == 1) clip.play(b);
			};
			clip.play(a);
			float[] s = steps(42, 100, 0.06f);
			s[10] = 0f;
			s[20] = 0.2f;
			clipRun("once", clip, names, s, completes, new HashMap<>(), new HashMap<>());
		}
		// play again, forced and not, pause and resume
		{
			Clip clip = new Clip(t);
			IdentityHashMap<MovieClip.Animation, String> names = new IdentityHashMap<>();
			MovieClip.Animation a = new MovieClip.Animation(10, false).frames(film, 1, 2);
			MovieClip.Animation b = new MovieClip.Animation(30, true).frames(film, 3, 4, 5);
			names.put(a, "a");
			names.put(b, "b");
			int[] completes = { 0 };
			clip.listener = anim -> completes[0]++;
			clip.play(a);
			HashMap<Integer, String> ev = new HashMap<>();
			HashMap<Integer, Event> run = new HashMap<>();
			ev.put(5, "play a");
			run.put(5, () -> clip.play(a));
			ev.put(30, "play a");
			run.put(30, () -> clip.play(a));
			ev.put(40, "playforce a");
			run.put(40, () -> clip.play(a, true));
			ev.put(50, "pause");
			run.put(50, () -> clip.paused = true);
			ev.put(60, "resume");
			run.put(60, () -> clip.paused = false);
			ev.put(70, "play b");
			run.put(70, () -> clip.play(b));
			ev.put(80, "play b");
			run.put(80, () -> clip.play(b));
			ev.put(85, "playforce b");
			run.put(85, () -> clip.play(b, true));
			clipRun("replay", clip, names, steps(43, 100, 0.04f), completes, ev, run);
		}
		// a listener that drops the animation
		{
			Clip clip = new Clip(t);
			IdentityHashMap<MovieClip.Animation, String> names = new IdentityHashMap<>();
			MovieClip.Animation a = new MovieClip.Animation(20, false).frames(film, 0, 1, 2);
			names.put(a, "a");
			int[] completes = { 0 };
			clip.listener = anim -> {
				completes[0]++;
				clip.play(null);
			};
			clip.play(a);
			clipRun("null", clip, names, constant(30, 1f / 60), completes, new HashMap<>(), new HashMap<>());
		}
		// frames given as rects
		{
			Clip clip = new Clip(t);
			IdentityHashMap<MovieClip.Animation, String> names = new IdentityHashMap<>();
			MovieClip.Animation a = new MovieClip.Animation(8, true).frames(new RectF(0, 0, 0.25f, 0.5f),
					new RectF(0.5f, 0.5f, 0.75f, 1f));
			names.put(a, "a");
			int[] completes = { 0 };
			clip.listener = anim -> completes[0]++;
			clip.play(a);
			clipRun("rects", clip, names, steps(44, 40, 0.05f), completes, new HashMap<>(), new HashMap<>());
		}
		// several frames in one update, no listener
		{
			Clip clip = new Clip(t);
			IdentityHashMap<MovieClip.Animation, String> names = new IdentityHashMap<>();
			MovieClip.Animation a = new MovieClip.Animation(60, true).frames(film, 0, 1, 2, 3, 4, 5, 6, 7);
			names.put(a, "a");
			int[] completes = { 0 };
			clip.play(a);
			clipRun("fast", clip, names, constant(10, 0.2f), completes, new HashMap<>(), new HashMap<>());
		}
		// Animation.clone
		for (int fps : new int[] { 1, 2, 3, 5, 7, 9, 10, 11, 12, 13, 15, 20, 24, 25, 30, 60 }) {
			MovieClip.Animation a = new MovieClip.Animation(fps, fps % 2 == 0);
			if (fps % 3 == 0) a.frames(film, 0, 1);
			MovieClip.Animation c = a.clone();
			println("clone " + fps + " " + f(a.delay) + " " + f(c.delay) + " " + c.looped + " " + (c.frames == a.frames));
		}
	}

	// ---------- Tilemap ----------

	static class TM extends Tilemap {
		final String name;
		int skip = Integer.MIN_VALUE;

		TM(String name, Object tx, TextureFilm tileset) {
			super(tx, tileset);
			this.name = name;
		}

		@Override
		protected boolean needsRender(int pos) {
			return super.needsRender(pos) && data[pos] != skip;
		}

		@Override
		protected void updateVertices() {
			super.updateVertices();
			Rect u = (Rect) get(this, Tilemap.class, "updating");
			println("tileup " + name + " " + u.left + " " + u.top + " " + u.right + " " + u.bottom + " "
					+ get(this, Tilemap.class, "topLeftUpdating") + " " + get(this, Tilemap.class, "bottomRightUpdating"));
		}

		// draw() without its GL calls
		void step() {
			Rect updated = (Rect) get(this, Tilemap.class, "updated");
			if (!updated.isEmpty()) {
				updateVertices();
				set(this, Tilemap.class, "topLeftUpdating", -1);
				((Rect) get(this, Tilemap.class, "updating")).setEmpty();
			}
		}

		void dump(String ev) {
			println("tilemap " + name + " " + ev + " " + f(width) + " " + f(height) + " " + mapWidth + " " + mapHeight + " "
					+ size);
			for (int pos = 0; pos < size; pos++) println("tileq " + name + " " + ev + " " + pos + quad(quads, pos * 16));
		}

		void data(String ev) {
			StringBuilder b = new StringBuilder("tiledata " + name + " " + ev + " " + mapWidth);
			for (int v : data) b.append(' ').append(v);
			println(b);
		}

		void cell(String ev, int c, int value) {
			data[c] = value;
			println("tilecell " + name + " " + ev + " " + c + " " + value);
			updateMapCell(c);
		}

		void printImage(int x, int y) {
			Image img;
			try {
				img = image(x, y);
			} catch (NullPointerException e) {
				// a cell whose tile the tileset lacks: image() frames a null rect
				println("tileimg " + name + " " + x + " " + y + " error");
				return;
			}
			if (img == null) {
				println("tileimg " + name + " " + x + " " + y + " null");
			} else {
				RectF r = img.frame();
				println("tileimg " + name + " " + x + " " + y + " " + f(r.left) + " " + f(r.top) + " " + f(r.right) + " "
						+ f(r.bottom) + " " + f(img.width) + " " + f(img.height));
			}
		}
	}

	static void tiles() {
		SmartTexture sewers = tex("environment/tiles_sewers.png");
		{
			TM tm = new TM("sewers", sewers, new TextureFilm(sewers, 16, 16));
			java.util.Random r = new java.util.Random(5);
			int[] data = new int[35];
			for (int i = 0; i < data.length; i++) data[i] = r.nextInt(260) - 2;
			data[3] = -1;
			data[4] = 256;
			tm.map(data, 7);
			tm.data("map");
			tm.step();
			tm.dump("map");
			println("tilestep sewers cells");
			tm.cell("cells", 8, 17);
			tm.cell("cells", 20, -1);
			tm.step();
			tm.dump("cells");
			println("tilestep sewers corners");
			tm.cell("corners", 0, 3);
			tm.cell("corners", 34, 4);
			tm.step();
			tm.dump("corners");
			println("tilestep sewers idle");
			tm.step();
			println("tilestep sewers full");
			tm.updateMap();
			tm.step();
			tm.dump("full");
			tm.printImage(0, 0);
			tm.printImage(3, 1);
			tm.printImage(6, 4);
			tm.printImage(3, 0);
			tm.printImage(4, 0);
		}
		{
			TM tm = new TM("skip", sewers, new TextureFilm(sewers, 16, 16));
			tm.skip = 5;
			int[] data = { 5, 1, 5, 6, 2, 5, 6, 3, 6, 6, 5, 0 };
			tm.map(data, 4);
			tm.data("map");
			tm.step();
			tm.dump("map");
			println("tilestep skip six");
			tm.skip = 6;
			tm.updateMap();
			tm.step();
			tm.dump("six");
		}
		{
			SmartTexture wb = tex("environment/wall_blocking.png");
			TM tm = new TM("blocking", wb, new TextureFilm(wb, 16, 16));
			int[] data = { 0, 1, 2, 3, -1, -2, 4, 1, 0, 2 };
			tm.map(data, 5);
			tm.data("map");
			tm.step();
			tm.dump("map");
		}
		{
			TM tm = new TM("odd", sewers, new TextureFilm(sewers, 12, 10));
			int[] data = { 0, 1, 2, 30, 31, 32, 400, 21, 22 };
			tm.map(data, 3);
			tm.data("map");
			tm.step();
			tm.dump("map");
		}
	}

	// ---------- NinePatch ----------

	static class NP extends NinePatch {
		final String name;

		NP(String name, Object tx, int x, int y, int w, int h, int l, int t, int r, int b) {
			super(tx, x, y, w, h, l, t, r, b);
			this.name = name;
		}

		NP(String name, Object tx, int x, int y, int w, int h, int margin) {
			super(tx, x, y, w, h, margin);
			this.name = name;
		}

		NP(String name, Object tx, int l, int t, int r, int b) {
			super(tx, l, t, r, b);
			this.name = name;
		}

		NP(String name, Object tx, int margin) {
			super(tx, margin);
			this.name = name;
		}

		void dump(String ev) {
			println("nine " + name + " " + ev + " " + f(width) + " " + f(height) + " " + f(nWidth) + " " + f(nHeight) + " "
					+ marginLeft() + " " + marginRight() + " " + marginTop() + " " + marginBottom() + " " + marginHor() + " "
					+ marginVer() + " " + f(innerWidth()) + " " + f(innerHeight()) + " " + f(innerRight()) + " "
					+ f(innerBottom()) + " " + f(outterF.left) + " " + f(outterF.top) + " " + f(outterF.right) + " "
					+ f(outterF.bottom) + " " + f(innerF.left) + " " + f(innerF.top) + " " + f(innerF.right) + " "
					+ f(innerF.bottom) + " " + dirty);
			for (int i = 0; i < 9; i++) println("nineq " + name + " " + ev + " " + i + quad(quads, i * 16));
		}
	}

	static void nines() {
		SmartTexture chrome = tex("interfaces/chrome.png");
		NP window = new NP("window", chrome, 0, 0, 20, 20, 6);
		window.dump("new");
		window.size(60, 40);
		window.dump("size1");
		window.size(10, 5);
		window.dump("size2");
		window.flipHorizontal(true);
		window.dump("fliph");
		window.flipVertical(true);
		window.dump("flipv");
		window.flipHorizontal(true);
		window.dump("fliph2");
		window.size(33.5f, 21.25f);
		window.dump("size3");

		NP tall = new NP("tall", chrome, 32, 32, 32, 32, 5, 11, 5, 11);
		tall.dump("new");
		tall.size(100, 50);
		tall.dump("size1");

		NP tab = new NP("tab", chrome, 65, 22, 8, 13, 3, 7, 3, 5);
		tab.dump("new");
		tab.size(20, 30);
		tab.dump("size1");

		NP pixel = new NP("pixel", chrome, 45, 0, 1, 1, 0, 0, 0, 0);
		pixel.dump("new");
		pixel.size(40, 7);
		pixel.dump("size1");

		// ShadowBox: shadow.png with margin 1, scaled 16, sized in sixteenths
		NP shadow = new NP("shadow", tex("interfaces/shadow.png"), 1);
		shadow.dump("new");
		shadow.scale.set(16, 16);
		shadow.size(152 / 16f, 112 / 16f);
		shadow.dump("size1");

		NP margins = new NP("margins", tex("interfaces/menu_pane.png"), 2, 3, 4, 5);
		margins.dump("new");
		margins.size(50, 40);
		margins.dump("size1");

		NP status = new NP("status", tex("interfaces/status_pane.png"), 0, 0, 82, 38, 32, 0, 5, 0);
		status.dump("new");
		status.size(140, 38);
		status.dump("size1");
	}

	// ---------- SkinnedBlock ----------

	static void skin(String name, SkinnedBlock b, String ev) {
		float[] v = (float[]) get(b, Image.class, "vertices");
		println("skin " + name + " " + ev + " " + f(b.width) + " " + f(b.height) + " " + f(b.offsetX()) + " "
				+ f(b.offsetY()) + " " + f((Float) get(b, SkinnedBlock.class, "scaleX")) + " "
				+ f((Float) get(b, SkinnedBlock.class, "scaleY")) + " " + b.texture.wModeH + " " + b.texture.wModeV
				+ quad(v, 0));
	}

	static void skins() {
		SkinnedBlock water = new SkinnedBlock(512, 320, tex("environment/water0.png"));
		skin("water", water, "new");
		water.offsetTo(5.5f, -3.25f);
		skin("water", water, "to");
		water.autoAdjust = true;
		for (int i = 0; i < 3; i++) {
			water.offset(100, -70);
			skin("water", water, "by" + i);
		}
		// GameScene.update's scrolling, at 60 frames a second
		float waterOfs = 0;
		for (int i = 0; i < 200; i++) {
			Game.elapsed = 1f / 60;
			waterOfs -= 5 * Game.elapsed;
			water.offsetTo(0, waterOfs);
			waterOfs = water.offsetY();
			if (i % 20 == 19) skin("water", water, "scroll" + i);
		}
		water.scale(2, 0.5f);
		skin("water", water, "scale");
		water.size(50, 30);
		skin("water", water, "size");
		water.frame(new RectF(0.1f, 0.1f, 0.5f, 0.5f));
		skin("water", water, "frame");
		// autoAdjust keeps an offset of exactly one texture
		water.offsetTo(32, -32);
		skin("water", water, "edge");
		water.offset(32, 0);
		skin("water", water, "edge2");

		SkinnedBlock bar = new SkinnedBlock(240, 20, TextureCache.createSolid(0x88000000));
		skin("bar", bar, "new");
	}

	// ---------- BitmapText ----------

	static class BT extends BitmapText {
		BT(String text, Font font) {
			super(text, font);
		}

		void vertices() {
			updateVertices();
		}

		String quads(int i) {
			return quad(quads, i * 16);
		}
	}

	static String escape(String s) {
		StringBuilder b = new StringBuilder("\"");
		for (char c : s.toCharArray()) {
			if (c == '"' || c == '\\') b.append('\\').append(c);
			else if (c < 0x20 || c > 0x7E) b.append(String.format("\\u{%X}", (int) c));
			else b.append(c);
		}
		return b.append('"').toString();
	}

	static void bitmapTexts() {
		// PixelScene.create
		BitmapText.Font font = BitmapText.Font.colorMarked(tex("fonts/pixel_font.png"), 0x00000000,
				BitmapText.Font.LATIN_FULL);
		font.baseLine = 6;
		font.tracking = -1;
		println("font pixelfont " + f(font.lineHeight) + " " + f(font.baseLine) + " " + f(font.tracking));
		dumpFilm("pixelfont", font);
		String[] texts = { "0", "12", "999", "v4.0.3", "+5", "1/20", "", "?", "\u00E9", "x y", "W!", "Hello World", "~\u007F" };
		for (String t : texts) {
			BT bt = new BT(t, font);
			bt.measure();
			println("btm " + escape(t) + " | " + f(bt.width) + " " + f(bt.height));
			bt.vertices();
			println("btv " + escape(t) + " | " + bt.realLength + " " + f(bt.width) + " " + f(bt.height));
			for (int i = 0; i < bt.realLength; i++) println("btq " + escape(t) + " | " + i + bt.quads(i));
			bt.scale.set(2);
			println("btb " + escape(t) + " | " + f(bt.baseLine()));
		}
		BT gone = new BT("abc", font);
		gone.text(null);
		gone.vertices();
		println("btnull | " + gone.realLength + " " + f(gone.width) + " " + f(gone.height) + " " + escape(gone.text()));

		BitmapText.Font fixed = new BitmapText.Font(tex("interfaces/chrome.png"), 30, 16, "ABCDEFGHIJKLMNOP");
		println("font fixed " + f(fixed.lineHeight) + " " + f(fixed.baseLine) + " " + f(fixed.tracking));
		dumpFilm("fixed", fixed);
		BitmapText.Font fixed2 = new BitmapText.Font(tex("interfaces/chrome.png"), 25, "abcdef");
		println("font fixed2 " + f(fixed2.lineHeight) + " " + f(fixed2.baseLine) + " " + f(fixed2.tracking));
		dumpFilm("fixed2", fixed2);
	}

	// ---------- RenderedText ----------

	static class RT extends RenderedText {
		RT(String text, int size) {
			super(text, size);
		}

		RT(int size) {
			super(size);
		}

		void matrix() {
			updateMatrix();
		}
	}

	// RenderedText's TextRenderBatch, recording each quad's corners where it would hand them to
	// NoosaScript, with the glyph whose region it is
	static class Capture implements Batch {
		final BitmapFont font;
		final List<String> quads = new ArrayList<>();

		Capture(BitmapFont font) {
			this.font = font;
		}

		@Override
		public void draw(Texture texture, float[] spriteVertices, int offset, int count) {
			for (int i = 0; i < count; i += 20) {
				float x0 = spriteVertices[i + 0], y0 = spriteVertices[i + 1];
				float u0 = spriteVertices[i + 3], v0 = spriteVertices[i + 4];
				float x2 = spriteVertices[i + 10], y2 = spriteVertices[i + 11];
				float u2 = spriteVertices[i + 13], v2 = spriteVertices[i + 14];
				int id = -1;
				for (BitmapFont.Glyph[] gp : font.getData().glyphs) {
					if (gp == null) continue;
					for (BitmapFont.Glyph g : gp)
						if (g != null && g.u == u0 && g.v == v0 && g.u2 == u2 && g.v2 == v2
								&& font.getRegion(g.page).getTexture() == texture)
							id = g.id;
				}
				BitmapFont.Glyph m = font.getData().missingGlyph;
				if (id < 0 && m != null && m.u == u0 && m.v == v0) id = m.id;
				quads.add(id + " " + f(x0) + " " + f(y0) + " " + f(x2) + " " + f(y2));
			}
		}

		public void begin() { }
		public void end() { }
		public void setColor(Color tint) { }
		public void setColor(float r, float g, float b, float a) { }
		public Color getColor() { return null; }
		public void setPackedColor(float packedColor) { }
		public float getPackedColor() { return 0; }
		public void draw(Texture texture, float x, float y, float originX, float originY, float width, float height, float scaleX, float scaleY, float rotation, int srcX, int srcY, int srcWidth, int srcHeight, boolean flipX, boolean flipY) { }
		public void draw(Texture texture, float x, float y, float width, float height, int srcX, int srcY, int srcWidth, int srcHeight, boolean flipX, boolean flipY) { }
		public void draw(Texture texture, float x, float y, int srcX, int srcY, int srcWidth, int srcHeight) { }
		public void draw(Texture texture, float x, float y, float width, float height, float u, float v, float u2, float v2) { }
		public void draw(Texture texture, float x, float y) { }
		public void draw(Texture texture, float x, float y, float width, float height) { }
		public void draw(TextureRegion region, float x, float y) { }
		public void draw(TextureRegion region, float x, float y, float width, float height) { }
		public void draw(TextureRegion region, float x, float y, float originX, float originY, float width, float height, float scaleX, float scaleY, float rotation) { }
		public void draw(TextureRegion region, float x, float y, float originX, float originY, float width, float height, float scaleX, float scaleY, float rotation, boolean clockwise) { }
		public void draw(TextureRegion region, float width, float height, Affine2 transform) { }
		public void flush() { }
		public void disableBlending() { }
		public void enableBlending() { }
		public void setBlendFunction(int srcFunc, int dstFunc) { }
		public void setBlendFunctionSeparate(int srcFuncColor, int dstFuncColor, int srcFuncAlpha, int dstFuncAlpha) { }
		public int getBlendSrcFunc() { return 0; }
		public int getBlendDstFunc() { return 0; }
		public int getBlendSrcFuncAlpha() { return 0; }
		public int getBlendDstFuncAlpha() { return 0; }
		public Matrix4 getProjectionMatrix() { return null; }
		public Matrix4 getTransformMatrix() { return null; }
		public void setProjectionMatrix(Matrix4 projection) { }
		public void setTransformMatrix(Matrix4 transform) { }
		public void setShader(ShaderProgram shader) { }
		public ShaderProgram getShader() { return null; }
		public boolean isBlendingEnabled() { return false; }
		public boolean isDrawing() { return false; }
		public void dispose() { }
	}

	static void rendered(String tag, int zoom, RT rt) {
		String text = rt.text();
		println(tag + " " + zoom + " " + get(rt, RenderedText.class, "size") + " " + escape(text) + " | " + f(rt.width) + " "
				+ f(rt.height) + " " + f((Float) get(rt, RenderedText.class, "renderedHeight")) + " " + rt.visible);
		rt.x = 10.25f;
		rt.y = -3.5f;
		rt.scale.set(1f / zoom);
		rt.matrix();
		float[] m = (float[]) get(rt, Visual.class, "matrix");
		println("rtm " + f(m[0]) + " " + f(m[5]) + " " + f(m[12]) + " " + f(m[13]));
		BitmapFont font = (BitmapFont) get(rt, RenderedText.class, "font");
		if (font == null) return;
		Capture cap = new Capture(font);
		font.draw(cap, text, 0, 0);
		for (String q : cap.quads) println("rtq " + q);
	}

	static void renderedTexts() {
		BakePlatform p = new BakePlatform();
		Game.platform = p;
		String[] texts = { "Hello", "World!", "", "Ab", "1234", "j", "_", "\u0401\u0436\u00E7", "WWW", "(1/2)", "\u2014",
				"a\u2603" };
		for (int zoom : new int[] { 2, 3 }) {
			p.setupFontGenerators(BakePlatform.pageSize(zoom), false);
			for (int textSize : new int[] { 6, 9 }) {
				for (String t : texts) rendered("rtext", zoom, new RT(t, textSize * zoom));
			}
			RT late = new RT(7 * zoom);
			println("rtnull " + zoom + " " + escape(String.valueOf(late.text())) + " " + f(late.width) + " " + f(late.height)
					+ " " + late.visible);
			late.text("Late");
			rendered("rtext", zoom, late);
			late.size(5 * zoom);
			rendered("rtext", zoom, late);
		}
	}

	// ---------- tweeners ----------

	interface Values {
		String get();
	}

	static void tween(String name, Tweener t, float[] steps, Values values, HashMap<Integer, String> evNames,
			HashMap<Integer, Event> events) {
		int[] completes = { 0 };
		t.listener = tw -> completes[0]++;
		println("tweenstart " + name + " " + f(t.interval) + " " + values.get());
		for (int i = 0; i < steps.length && t.alive; i++) {
			if (events.containsKey(i)) {
				println("tweenev " + name + " " + i + " " + evNames.get(i));
				events.get(i).run();
			}
			Game.elapsed = steps[i];
			t.update();
			println("tween " + name + " " + i + " " + f(steps[i]) + " " + f(t.elapsed) + " " + values.get() + " " + t.alive
					+ " " + t.exists + " " + completes[0]);
		}
	}

	static void tweens() {
		HashMap<Integer, String> none = new HashMap<>();
		HashMap<Integer, Event> nothing = new HashMap<>();

		Visual v = new Visual(5, 7, 10, 10);
		tween("pos", new PosTweener(v, new PointF(100, -50), 0.5f), steps(7, 100, 0.05f),
				() -> f(v.x) + " " + f(v.y), none, nothing);

		Visual va = new Visual(0, 0, 4, 4);
		va.aa = 0.1f;
		tween("alpha", new AlphaTweener(va, 0.25f, 0.6f), steps(8, 100, 0.05f),
				() -> f(va.alpha()) + " " + f(va.am) + " " + f(va.aa), none, nothing);

		Visual vs = new Visual(0, 0, 4, 4);
		tween("scale", new ScaleTweener(vs, new PointF(2, 3), 0.25f), steps(9, 100, 0.05f),
				() -> f(vs.scale.x) + " " + f(vs.scale.y), none, nothing);

		Camera cam = new Camera(0, 0, 100, 100, 2);
		cam.scroll.set(3, 4);
		tween("camera", new CameraScrollTweener(cam, new PointF(40, 30), 1f), steps(10, 100, 0.05f),
				() -> f(cam.scroll.x) + " " + f(cam.scroll.y), none, nothing);

		tween("delay", new Delayer(0.3f), steps(11, 100, 0.05f), () -> "-", none, nothing);
		tween("delay0", new Delayer(), steps(12, 100, 0.05f), () -> "-", none, nothing);
		tween("frames", new Delayer(0.1f), constant(20, 1f / 60), () -> "-", none, nothing);
		// the time left equals half a frame: no snap yet
		tween("equal", new Delayer(0.625f), constant(5, 0.25f), () -> "-", none, nothing);

		Visual vt = new Visual(0, 0, 4, 4);
		PosTweener stopTrue = new PosTweener(vt, new PointF(10, 10), 1f);
		HashMap<Integer, String> ev = new HashMap<>();
		HashMap<Integer, Event> run = new HashMap<>();
		ev.put(5, "stop true");
		run.put(5, () -> stopTrue.stop(true));
		tween("stoptrue", stopTrue, steps(13, 100, 0.05f), () -> f(vt.x) + " " + f(vt.y), ev, run);

		Visual vf = new Visual(0, 0, 4, 4);
		PosTweener stopFalse = new PosTweener(vf, new PointF(10, 10), 1f);
		HashMap<Integer, String> ev2 = new HashMap<>();
		HashMap<Integer, Event> run2 = new HashMap<>();
		ev2.put(5, "stop false");
		run2.put(5, () -> stopFalse.stop(false));
		tween("stopfalse", stopFalse, steps(14, 100, 0.05f), () -> f(vf.x) + " " + f(vf.y), ev2, run2);
	}

	// ---------- Emitter and PixelParticle ----------

	static class Em extends Emitter {
		Gizmo member(int i) {
			return members.get(i);
		}

		String state() {
			return count + " " + f(time) + " " + on + " " + exists + " " + alive + " " + lightMode + " " + quantity + " "
					+ f(interval) + " " + countLiving() + " " + length + " " + get(this, Emitter.class, "started") + " "
					+ visible + " " + fillTarget + " " + autoKill;
		}
	}

	static class Factory extends Emitter.Factory {
		final String name;
		final boolean light;
		int step = -1;

		Factory(String name, boolean light) {
			this.name = name;
			this.light = light;
		}

		@Override
		public void emit(Emitter emitter, int index, float x, float y) {
			println("emitx " + name + " " + step + " " + index + " " + f(x) + " " + f(y));
			PixelParticle p = (PixelParticle) emitter.recycle(PixelParticle.Shrinking.class);
			p.reset(x, y, 0xFF8800 + index, 3, 0.2f + index * 0.01f);
		}

		@Override
		public boolean lightMode() {
			return light;
		}
	}

	static void particles(String name, int step, Em e) {
		for (int i = 0; i < e.length; i++) {
			Gizmo g = e.member(i);
			if (g == null) {
				println("emitp " + name + " " + step + " " + i + " null");
				continue;
			}
			PixelParticle p = (PixelParticle) g;
			println("emitp " + name + " " + step + " " + i + " " + p.exists + " " + p.alive + " "
					+ f((Float) get(p, PixelParticle.class, "left")) + " " + f((Float) get(p, PixelParticle.class, "lifespan"))
					+ " " + f((Float) get(p, PixelParticle.class, "size")) + " " + f(p.scale.x) + " " + f(p.scale.y) + " "
					+ f(p.x) + " " + f(p.y) + " " + f(p.ra) + " " + f(p.ga) + " " + f(p.ba));
		}
	}

	static void emit(String name, long seed, Em e, Factory fac, float[] steps, HashMap<Integer, String> evNames,
			HashMap<Integer, Event> events) {
		for (int i = 0; i < steps.length; i++) {
			if (events.containsKey(i)) {
				println("emitev " + name + " " + i + " " + evNames.get(i));
				events.get(i).run();
			}
			fac.step = i;
			Game.elapsed = steps[i];
			if (e.exists && e.active) e.update();
			println("emit " + name + " " + i + " " + f(steps[i]) + " " + e.state());
			particles(name, i, e);
		}
	}

	static void emitters() {
		HashMap<Integer, String> none = new HashMap<>();
		HashMap<Integer, Event> nothing = new HashMap<>();

		{
			Random.pushGenerator(101L);
			Em e = new Em();
			Factory fac = new Factory("pour", false);
			e.pos(10, 20, 30, 40);
			e.pour(fac, 0.05f);
			println("emitstart pour " + e.state());
			HashMap<Integer, String> ev = new HashMap<>();
			HashMap<Integer, Event> run = new HashMap<>();
			ev.put(30, "off");
			run.put(30, () -> e.on = false);
			emit("pour", 101L, e, fac, steps(21, 60, 0.04f), ev, run);
			Random.popGenerator();
		}
		{
			Random.pushGenerator(102L);
			Em e = new Em();
			Factory fac = new Factory("burst", true);
			e.pos(5.5f, 6.25f);
			e.burst(fac, 6);
			println("emitstart burst " + e.state());
			emit("burst", 102L, e, fac, steps(22, 25, 0.04f), none, nothing);
			Random.popGenerator();
		}
		{
			Random.pushGenerator(103L);
			Em e = new Em();
			Factory fac = new Factory("start", false);
			Visual target = new Visual(3, 4, 16, 12);
			target.scale.set(1.5f, 2f);
			e.pos(target, 1, 2, 3, 4);
			e.fillTarget = false;
			e.start(fac, 0.02f, 9);
			println("emitstart start " + e.state());
			emit("start", 103L, e, fac, steps(23, 40, 0.04f), none, nothing);
			Random.popGenerator();
		}
		{
			Random.pushGenerator(104L);
			Em e = new Em();
			Factory fac = new Factory("target", false);
			Visual target = new Visual(-3, 4.5f, 16, 12);
			target.scale.set(1.5f, 2f);
			e.pos(target);
			e.pour(fac, 0.03f);
			println("emitstart target " + e.state());
			emit("target", 104L, e, fac, steps(24, 20, 0.04f), none, nothing);
			Random.popGenerator();
		}
		{
			Random.pushGenerator(105L);
			Em e = new Em();
			Factory fac = new Factory("point", false);
			e.pos(new PointF(7, 8));
			e.startDelayed(fac, 0.1f, 3, 0.05f);
			println("emitstart point " + e.state());
			emit("point", 105L, e, fac, steps(25, 30, 0.04f), none, nothing);
			Random.popGenerator();
		}
		{
			Random.pushGenerator(106L);
			Em e = new Em();
			Factory fac = new Factory("frozen", false);
			e.pos(0, 0, 10, 10);
			e.pour(fac, 0.01f);
			println("emitstart frozen " + e.state());
			HashMap<Integer, String> ev = new HashMap<>();
			HashMap<Integer, Event> run = new HashMap<>();
			ev.put(2, "freeze 2");
			run.put(2, () -> {
				Game.timeTotal = 2;
				Emitter.freezeEmitters = true;
			});
			ev.put(5, "freeze 0.5");
			run.put(5, () -> Game.timeTotal = 0.5f);
			ev.put(7, "thaw 0");
			run.put(7, () -> {
				Emitter.freezeEmitters = false;
				Game.timeTotal = 0;
			});
			emit("frozen", 106L, e, fac, steps(26, 10, 0.04f), ev, run);
			Random.popGenerator();
		}
		{
			Random.pushGenerator(107L);
			Em e = new Em();
			Factory fac = new Factory("revive", false);
			e.pos(1, 2, 3, 4);
			e.burst(fac, 2);
			println("emitstart revive " + e.state());
			HashMap<Integer, String> ev = new HashMap<>();
			HashMap<Integer, Event> run = new HashMap<>();
			ev.put(20, "revive");
			run.put(20, () -> {
				e.visible = false;
				e.fillTarget = false;
				e.autoKill = false;
				e.revive();
				e.burst(fac, 3);
			});
			emit("revive", 107L, e, fac, steps(27, 40, 0.04f), ev, run);
			Random.popGenerator();
		}
	}
}
