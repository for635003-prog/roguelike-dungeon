import com.badlogic.gdx.Application;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.Graphics;
import com.badlogic.gdx.backends.headless.HeadlessFiles;
import com.badlogic.gdx.graphics.GL20;
import com.badlogic.gdx.graphics.Pixmap;
import com.badlogic.gdx.utils.GdxNativesLoader;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.effects.*;
import com.shatteredpixel.shatteredpixeldungeon.effects.particles.*;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.watabou.gltextures.SmartTexture;
import com.watabou.gltextures.TextureCache;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.Halo;
import com.watabou.noosa.Image;
import com.watabou.noosa.Visual;
import com.watabou.noosa.particles.Emitter;
import com.watabou.noosa.particles.PixelParticle;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.RectF;

import java.io.PrintStream;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Proxy;
import java.nio.FloatBuffer;
import java.nio.ShortBuffer;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.Map;

// Runs the original's effects and particles (compiled unchanged from ../spd-reference by
// tools/oracle/run-levelgen.sh) headless and prints, one record per line (words split by spaces,
// floats as Float.toString), what tests/spec/effects.spec.luau rebuilds on the port:
//
//   bash tools/oracle/run-effects.sh > tests/fixtures/effects.txt
//
// libGDX gets a GL, graphics and application that do nothing (as tools/fonts/BakePlatform.java),
// so textures load from the original's PNGs and nothing is drawn. Frame times are fixed per case.
//   F  NAME LIGHT                  a factory started on an Emitter at (10, 20, 8, 6) under a seed
//   P  NAME STEP I ...             every member of that emitter after each update: class, exists,
//                                  alive, x, y, left, lifespan, size, scale, angle, speed, acc,
//                                  the colour transform
//   FE NAME INT                    the generator's next Int(1000) after the run
//   MM, MMU                        MagicMissile.reset between points: placement, speed, time, the
//                                  factory; then x, y, time, on and the callback after each update
//   BM, BMU                        the four Beams: placement, angle and stretch; then the fade
//   LA, LU                         Lightning.Arc placement under a seed, Lightning's fade and callback
//   CH, CHU                        Chains: count, duration, rotation; each link's place per update
//   FL, FLV, FLU                   Flare: its fan's vertices and indices, then the show curve
//   CA                             CircleArc's fan at several sweeps
//   HA                             Halo's texture: the alpha of row 128 and of column 40
//   HU                             TorchHalo and ShieldHalo over a sprite, update by update
//   BL                             IceBlock, DarkBlock and GlowBlock tints on a sprite
//   WU                             Wound, Surprise and Ripple-like fades over a visual
//   ID                             Identification and Degradation specks, under a seed
//   PU                             Pushing as an actor: act, its effect's motion, the callback
//   EF, BS, SB, BH                 Effects and BannerSprites frames, ShadowBox, BadgeBanner
//                                  highlight points
// Not reached headless: whatever needs the scene or the tiles (CellEmitter, BlobEmitter, Ripple's
// cell placement, CheckedCell, TargetedCell, EmoIcon, SpellSprite, Fireball, Enchanting,
// Transmuting, FloatingText's texts and stacking, which need GameScene, DungeonTilemap,
// PixelScene, the interface and the sprites).
public class EffectsOracle {

	static PrintStream out;

	static void println(String s) {
		out.print(s + "\n");
	}

	static String f(float x) {
		return Float.toString(x);
	}

	@SuppressWarnings("unchecked")
	static <T> T nothing(Class<T> iface) {
		final int[] ids = { 0 };
		return (T) Proxy.newProxyInstance(iface.getClassLoader(), new Class<?>[] { iface }, (proxy, m, args) -> {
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

	@SuppressWarnings("unchecked")
	static ArrayList<Gizmo> members(Group g) {
		return (ArrayList<Gizmo>) get(g, Group.class, "members");
	}

	// a visual's transform, motion and colour
	static String vis(Visual v) {
		return f(v.x) + " " + f(v.y) + " " + f(v.scale.x) + " " + f(v.scale.y) + " " + f(v.angle) + " "
				+ f(v.speed.x) + " " + f(v.speed.y) + " " + f(v.acc.x) + " " + f(v.acc.y) + " "
				+ f(v.angularSpeed) + " " + f(v.rm) + " " + f(v.gm) + " " + f(v.bm) + " " + f(v.am) + " "
				+ f(v.ra) + " " + f(v.ga) + " " + f(v.ba) + " " + f(v.aa);
	}

	static String simple(Object o) {
		String n = o.getClass().getName();
		return n.substring(n.lastIndexOf('.') + 1);
	}

	public static void main(String[] args) throws Exception {
		out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
		GdxNativesLoader.load();
		Gdx.gl = Gdx.gl20 = nothing(GL20.class);
		Gdx.graphics = nothing(Graphics.class);
		Gdx.app = nothing(Application.class);
		Gdx.files = new HeadlessFiles();
		Game.version = "4.0.3";

		Dungeon.level = new SewerLevel();
		java.lang.reflect.Method setSize = com.shatteredpixel.shatteredpixeldungeon.levels.Level.class
				.getDeclaredMethod("setSize", int.class, int.class);
		setSize.setAccessible(true);
		setSize.invoke(Dungeon.level, 16, 16);
		Dungeon.depth = 1;

		factories();
		specks();
		missiles();
		beams();
		lightning();
		chains();
		flares();
		halos();
		blocks();
		fades();
		dots();
		pushing();
		frames();
	}

	// ---------- factories ----------

	interface Make {
		Emitter.Factory make() throws Exception;
	}

	static final float STEP = 0.07f;
	static final int STEPS = 12;

	// a member of an emitter: what it is and where its curves are
	static String member(Gizmo g) {
		if (g == null) return "null";
		String extra;
		if (g instanceof PixelParticle) {
			PixelParticle p = (PixelParticle) g;
			extra = f((Float) get(p, PixelParticle.class, "left")) + " " + f((Float) get(p, PixelParticle.class, "lifespan"))
					+ " " + f((Float) get(p, PixelParticle.class, "size"));
		} else if (g instanceof Speck) {
			extra = f((Float) get(g, Speck.class, "left")) + " " + f((Float) get(g, Speck.class, "lifespan")) + " -";
		} else {
			extra = "- - -";
		}
		return simple(g) + " " + g.exists + " " + g.alive + " " + extra + " " + vis((Visual) g);
	}

	// a factory poured from an emitter at (10, 20, 8, 6) every STEP / 2, three times, under a seed
	static void run(String name, long seed, Make make) throws Exception {
		Random.pushGenerator(seed);
		Emitter.Factory fac = make.make();
		Emitter e = new Emitter();
		e.pos(10, 20, 8, 6);
		e.start(fac, STEP / 2, 3);
		println("F " + name + " " + fac.lightMode());
		for (int step = 0; step < STEPS; step++) {
			Game.elapsed = STEP;
			e.update();
			for (int i = 0; i < members(e).size(); i++) {
				println("P " + name + " " + step + " " + i + " " + member(members(e).get(i)));
			}
		}
		println("FE " + name + " " + Random.Int(1000));
		Random.popGenerator();
	}

	static void factories() throws Exception {
		// WindParticle's static initializer draws: it runs here first, under its own seed
		Random.pushGenerator(77);
		Emitter.Factory wind = WindParticle.FACTORY;
		println("WI " + f((Float) get(null, WindParticle.class, "angle")) + " " + Random.Int(1000));
		Random.popGenerator();

		LinkedHashMap<String, Make> all = new LinkedHashMap<>();
		all.put("Blast", () -> BlastParticle.FACTORY);
		all.put("Blood", () -> BloodParticle.FACTORY);
		all.put("BloodBurst", () -> BloodParticle.BURST);
		all.put("Challenge", () -> ChallengeParticle.FACTORY);
		all.put("CorrosionMissile", () -> CorrosionParticle.MISSILE);
		all.put("CorrosionSplash", () -> CorrosionParticle.SPLASH);
		all.put("Earth", () -> EarthParticle.FACTORY);
		all.put("EarthSmall", () -> EarthParticle.SMALL);
		all.put("EarthFalling", () -> EarthParticle.FALLING);
		all.put("Elmo", () -> ElmoParticle.FACTORY);
		all.put("Energy", () -> EnergyParticle.FACTORY);
		all.put("Flame", () -> FlameParticle.FACTORY);
		all.put("Flow", () -> FlowParticle.FACTORY);
		all.put("LeafGeneral", () -> LeafParticle.GENERAL);
		all.put("LeafLevel", () -> LeafParticle.LEVEL_SPECIFIC);
		all.put("Pitfall4", () -> PitfallParticle.FACTORY4);
		all.put("Pitfall8", () -> PitfallParticle.FACTORY8);
		all.put("PoisonMissile", () -> PoisonParticle.MISSILE);
		all.put("PoisonSplash", () -> PoisonParticle.SPLASH);
		all.put("PurpleMissile", () -> PurpleParticle.MISSILE);
		all.put("PurpleBurst", () -> PurpleParticle.BURST);
		all.put("RainbowBurst", () -> RainbowParticle.BURST);
		all.put("Sacrificial", () -> SacrificialParticle.FACTORY);
		all.put("ShadowMissile", () -> ShadowParticle.MISSILE);
		all.put("ShadowCurse", () -> ShadowParticle.CURSE);
		all.put("ShadowUp", () -> ShadowParticle.UP);
		all.put("Shaft", () -> ShaftParticle.FACTORY);
		all.put("Smoke", () -> SmokeParticle.FACTORY);
		all.put("SmokeSpew", () -> SmokeParticle.SPEW);
		all.put("Snow", () -> SnowParticle.FACTORY);
		all.put("Spark", () -> SparkParticle.FACTORY);
		all.put("SparkStatic", () -> SparkParticle.STATIC);
		all.put("Web", () -> WebParticle.FACTORY);
		all.put("Wind", () -> WindParticle.FACTORY);
		all.put("Wool", () -> WoolParticle.FACTORY);
		all.put("MMMagic", () -> MagicMissile.MagicParticle.FACTORY);
		all.put("MMMagicAttract", () -> MagicMissile.MagicParticle.ATTRACTING);
		all.put("MMEarth", () -> MagicMissile.EarthParticle.FACTORY);
		all.put("MMEarthBurst", () -> MagicMissile.EarthParticle.BURST);
		all.put("MMEarthAttract", () -> MagicMissile.EarthParticle.ATTRACT);
		all.put("MMShamanRed", () -> MagicMissile.ShamanParticle.RED);
		all.put("MMShamanBlue", () -> MagicMissile.ShamanParticle.BLUE);
		all.put("MMShamanPurple", () -> MagicMissile.ShamanParticle.PURPLE);
		all.put("MMShamanElmo", () -> MagicMissile.ShamanParticle.ELMO);
		all.put("MMWhite", () -> MagicMissile.WhiteParticle.FACTORY);
		all.put("MMWhiteYellow", () -> MagicMissile.WhiteParticle.YELLOW);
		all.put("MMWhiteWall", () -> MagicMissile.WhiteParticle.WALL);
		all.put("MMSlow", () -> MagicMissile.SlowParticle.FACTORY);
		all.put("MMForce", () -> MagicMissile.ForceParticle.FACTORY);
		all.put("MMWard", () -> MagicMissile.WardParticle.FACTORY);
		all.put("MMWardUp", () -> MagicMissile.WardParticle.UP);
		all.put("Splash", () -> splash(0xCC0000, -1.5707963f, 3.1415926f));
		all.put("SplashCone", () -> splash(0x5bc1e3, 0.25f, 0.5f));
		long seed = 1000;
		for (Map.Entry<String, Make> m : all.entrySet()) {
			run(m.getKey(), seed++, m.getValue());
		}
		// the spectral wall's bricks by region
		for (int depth : new int[] { 1, 7, 12, 17, 22 }) {
			Dungeon.depth = depth;
			run("SpectralWall" + depth, 2000 + depth, () -> SpectralWallParticle.FACTORY);
		}
		Dungeon.depth = 1;
	}

	// Splash's private factory, with its colour, direction and cone set as Splash.at sets them
	static Emitter.Factory splash(int color, float dir, float cone) throws Exception {
		Class<?> c = Class.forName("com.shatteredpixel.shatteredpixeldungeon.effects.Splash$SplashFactory");
		Constructor<?> k = c.getDeclaredConstructor();
		k.setAccessible(true);
		Emitter.Factory fac = (Emitter.Factory) k.newInstance();
		set(fac, c, "color", color);
		set(fac, c, "dir", dir);
		set(fac, c, "cone", cone);
		return fac;
	}

	static final int[] SPECKS = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 101, 102, 103, 104, 105, 106,
			107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121 };

	static void specks() throws Exception {
		for (int type : SPECKS) {
			run("Speck" + type, 3000 + type, () -> Speck.factory(type));
		}
		// image(type): a still speck
		Speck still = new Speck().image(Speck.COIN);
		println("SI " + member(still) + " " + f(still.width) + " " + f(still.height));
	}

	// ---------- MagicMissile ----------

	static final int[] MISSILES = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 100, 101, 102, 103, 104,
			105, 107, 108, 109, 110, 111, 112, 113, 114, 1000 + Speck.TOXIC, 1000 + Speck.STAR, 999 };

	static String emitter(Emitter e) {
		Class<?> E = Emitter.class;
		return f(e.x) + " " + f(e.y) + " " + f(e.width) + " " + f(e.height) + " " + e.on + " " + get(e, E, "lightMode")
				+ " " + f((Float) get(e, E, "interval")) + " " + get(e, E, "quantity") + " " + get(e, E, "count") + " "
				+ f((Float) get(e, E, "time")) + " " + members(e).size();
	}

	static void missiles() throws Exception {
		for (int type : MISSILES) {
			Random.pushGenerator(4000 + type);
			MagicMissile m = new MagicMissile();
			final boolean[] landed = { false };
			m.reset(type, new PointF(12.5f, 40.25f), new PointF(80, -3.5f), () -> landed[0] = true);
			println("MM " + type + " " + emitter(m) + " " + f((Float) get(m, MagicMissile.class, "sx")) + " "
					+ f((Float) get(m, MagicMissile.class, "sy")) + " " + f((Float) get(m, MagicMissile.class, "time")));
			for (int step = 0; step < 30 && m.exists; step++) {
				Game.elapsed = 0.017f;
				m.update();
				println("MMU " + type + " " + step + " " + emitter(m) + " "
						+ f((Float) get(m, MagicMissile.class, "time")) + " " + landed[0]);
			}
			println("MME " + type + " " + Random.Int(1000));
			Random.popGenerator();
		}
		// setSpeed halfway
		MagicMissile m = new MagicMissile();
		m.reset(MagicMissile.FIRE, new PointF(0, 0), new PointF(30, 40), null);
		Game.elapsed = 0.1f;
		m.update();
		m.setSpeed(50);
		println("MMS " + f(m.x) + " " + f(m.y) + " " + f((Float) get(m, MagicMissile.class, "sx")) + " "
				+ f((Float) get(m, MagicMissile.class, "sy")) + " " + f((Float) get(m, MagicMissile.class, "time")));
	}

	// ---------- Beam ----------

	static void beams() {
		PointF[][] ends = { { new PointF(10, 20), new PointF(74.5f, 52) }, { new PointF(100, 8), new PointF(3, 90.25f) },
				{ new PointF(5, 5), new PointF(5, 61) } };
		for (int k = 0; k < ends.length; k++) {
			PointF s = ends[k][0], e = ends[k][1];
			Beam[] beams = { new Beam.DeathRay(s, e), new Beam.LightRay(s, e), new Beam.SunRay(s, e),
					new Beam.HealthRay(s, e) };
			Group g = new Group();
			for (Beam b : beams) {
				g.add(b);
				println("BM " + k + " " + simple(b) + " " + f(b.width) + " " + f(b.height) + " " + f(b.origin.x) + " "
						+ f(b.origin.y) + " " + vis(b));
				for (int step = 0; step < 70 && b.exists; step += 1) {
					Game.elapsed = 0.017f;
					b.update();
					println("BMU " + k + " " + simple(b) + " " + step + " " + b.exists + " " + vis(b));
				}
			}
		}
	}

	// ---------- Lightning ----------

	static String image(Image i) {
		return f(i.width) + " " + f(i.height) + " " + f(i.origin.x) + " " + f(i.origin.y) + " " + vis(i);
	}

	static void lightning() {
		Random.pushGenerator(5000);
		Lightning.Arc a1 = new Lightning.Arc(new PointF(10, 20), new PointF(60, 35.5f));
		Lightning.Arc a2 = new Lightning.Arc(new PointF(-4, 7), new PointF(-40, 70));
		for (Lightning.Arc a : new Lightning.Arc[] { a1, a2 }) {
			println("LA " + image((Image) get(a, Lightning.Arc.class, "arc1")) + " "
					+ image((Image) get(a, Lightning.Arc.class, "arc2")));
		}
		final int[] called = { 0 };
		Lightning l = new Lightning(Arrays.asList(a1, a2), () -> called[0]++);
		for (int step = 0; step < 25 && l.exists; step++) {
			Game.elapsed = 0.017f;
			l.update();
			println("LU " + step + " " + l.exists + " " + called[0] + " "
					+ f((Float) get(l, Lightning.class, "life")) + " "
					+ image((Image) get(a1, Lightning.Arc.class, "arc1")) + " "
					+ image((Image) get(a2, Lightning.Arc.class, "arc2")));
		}
		println("LE " + Random.Int(1000));
		Random.popGenerator();
	}

	// ---------- Chains ----------

	static void chains() {
		final int[] called = { 0 };
		Chains c = new Chains(new PointF(8, 8), new PointF(70, 31), Effects.Type.CHAIN, () -> called[0]++);
		Image[] links = (Image[]) get(c, Chains.class, "chains");
		println("CH " + links.length + " " + f((Float) get(c, Chains.class, "duration")) + " "
				+ f((Float) get(c, Chains.class, "rotation")) + " " + f((Float) get(c, Chains.class, "distance")));
		for (int step = 0; step < 30 && c.exists; step++) {
			Game.elapsed = 0.017f;
			c.update();
			StringBuilder b = new StringBuilder();
			for (Image i : links) b.append(' ').append(f(i.x)).append(' ').append(f(i.y));
			println("CHU " + step + " " + c.exists + " " + called[0] + b);
		}
	}

	// ---------- Flare and CircleArc ----------

	static String floats(FloatBuffer b, int n) {
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < n; i++) s.append(' ').append(f(b.get(i)));
		return s.toString();
	}

	static String shorts(ShortBuffer b, int n) {
		StringBuilder s = new StringBuilder();
		for (int i = 0; i < n; i++) s.append(' ').append(b.get(i));
		return s.toString();
	}

	static void flares() throws Exception {
		int[][] shapes = { { 6, 32 }, { 5, 24 }, { 8, 16 }, { 3, 64 } };
		for (int[] sh : shapes) {
			Flare fl = new Flare(sh[0], sh[1]);
			int n = sh[0];
			println("FLV " + n + " " + sh[1] + floats((FloatBuffer) get(fl, Flare.class, "vertices"), (n * 2 + 1) * 4)
					+ " |" + shorts((ShortBuffer) get(fl, Flare.class, "indices"), n * 3));
		}
		Flare fl = new Flare(6, 32).color(0xFFFF00, true);
		Group g = new Group();
		fl.show(g, new PointF(40, 50), 2f);
		println("FL " + vis(fl));
		for (int step = 0; step < 40 && fl.exists; step++) {
			Game.elapsed = 0.06f;
			fl.update();
			println("FLU " + step + " " + fl.exists + " " + vis(fl));
		}
		java.lang.reflect.Method upd = CircleArc.class.getDeclaredMethod("updateTriangles");
		upd.setAccessible(true);
		for (float sweep : new float[] { 1f, 0.75f, 0.3f, 0.05f }) {
			CircleArc a = new CircleArc(12, 9.5f);
			a.setSweep(sweep);
			upd.invoke(a);
			println("CA " + f(sweep) + floats((FloatBuffer) get(a, CircleArc.class, "verticesBuffer"), (12 * 2 + 1) * 4)
					+ " |" + shorts((ShortBuffer) get(a, CircleArc.class, "indices"), 12 * 3));
		}
		CircleArc a = new CircleArc(6, 20);
		a.show(g, new PointF(3, 4), 0.5f);
		for (int step = 0; step < 12 && a.exists; step++) {
			Game.elapsed = 0.06f;
			a.update();
			println("CAU " + step + " " + a.exists + " " + f(a.getSweep()) + " " + vis(a));
		}
	}

	// ---------- halos and blocks ----------

	static CharSprite sprite() {
		CharSprite s = new CharSprite();
		s.x = 30;
		s.y = 40;
		s.width = 12;
		s.height = 15;
		return s;
	}

	static void halos() {
		new Halo();
		Pixmap pm = TextureCache.get(Halo.class).bitmap;
		StringBuilder row = new StringBuilder(), col = new StringBuilder();
		for (int i = 0; i < pm.getWidth(); i++) {
			row.append(' ').append(pm.getPixel(i, 128) & 0xFF);
			col.append(' ').append(pm.getPixel(40, i) & 0xFF);
		}
		println("HA row" + row);
		println("HA col" + col);
		println("HA rgb " + Integer.toHexString(pm.getPixel(128, 128)) + " " + Integer.toHexString(pm.getPixel(3, 3)));

		CharSprite s = sprite();
		TorchHalo t = new TorchHalo(s);
		ShieldHalo h = new ShieldHalo(s);
		println("HU init " + f(t.width) + " " + f(t.height) + " " + vis(t) + " " + vis(h));
		for (int step = 0; step < 30; step++) {
			Game.elapsed = 0.05f;
			if (step == 12) t.putOut();
			if (step == 4) h.putOut();
			if (t.exists) t.update();
			if (h.exists) h.update();
			s.x += 1.5f;
			println("HU " + step + " " + t.exists + " " + vis(t) + " " + h.exists + " " + vis(h));
		}
	}

	static void blocks() {
		CharSprite s = sprite();
		IceBlock ice = IceBlock.freeze(s);
		for (int step = 0; step < 10; step++) {
			Game.elapsed = 0.07f;
			ice.update();
			println("BL ice " + step + " " + vis(s));
		}
		s.resetColor();
		DarkBlock dark = DarkBlock.darken(s);
		dark.update();
		println("BL dark " + vis(s));
		dark.lighten();
		println("BL light " + vis(s) + " " + dark.exists);
		GlowBlock glow = GlowBlock.lighten(s);
		for (int step = 0; step < 6; step++) {
			Game.timeTotal = 0.13f * step;
			glow.update();
			println("BL glow " + step + " " + vis(s));
		}
		Game.timeTotal = 0;
		glow.darken();
		println("BL dim " + vis(s));
	}

	// ---------- Wound, Surprise ----------

	static void fades() {
		Visual v = new Visual(20, 30, 16, 15);
		Group g = new Group();
		Wound w = new Wound();
		g.add(w);
		w.reset(v);
		w.angle = 30;
		Surprise s = new Surprise();
		g.add(s);
		s.reset(v);
		println("WU init " + image(w) + " " + image(s));
		for (int step = 0; step < 20; step++) {
			Game.elapsed = 0.06f;
			if (w.exists) w.update();
			if (s.exists) s.update();
			println("WU " + step + " " + w.exists + " " + vis(w) + " " + s.exists + " " + vis(s));
		}
	}

	// ---------- Identification and Degradation ----------

	static void dots() {
		Map<String, Group> groups = new LinkedHashMap<>();
		Random.pushGenerator(6000);
		groups.put("identify", new Identification(new PointF(50, 60)));
		groups.put("weapon", Degradation.weapon(new PointF(10, 20)));
		groups.put("armor", Degradation.armor(new PointF(-5, 7.5f)));
		groups.put("ring", Degradation.ring(new PointF(0, 0)));
		groups.put("wand", Degradation.wand(new PointF(33, 3)));
		for (Map.Entry<String, Group> e : groups.entrySet()) {
			Group g = e.getValue();
			for (int step = 0; step < 36 && g.exists; step++) {
				Game.elapsed = 0.06f;
				g.update();
				StringBuilder b = new StringBuilder();
				for (int i = 0; i < members(g).size(); i += 5) b.append(" | ").append(member(members(g).get(i)));
				println("ID " + e.getKey() + " " + step + " " + g.exists + " " + members(g).size() + b);
			}
		}
		println("IDE " + Random.Int(1000));
		Random.popGenerator();
	}

	// ---------- Pushing ----------

	// a sprite in a group whose cells map to fixed points (the spec's sprite maps them the same way)
	static class PushSprite extends CharSprite {
		@Override
		public PointF worldToCamera(int cell) {
			return new PointF(cell * 3.5f, cell * 1.25f - 4);
		}
	}

	static boolean act(Actor a) throws Exception {
		java.lang.reflect.Method m = Actor.class.getDeclaredMethod("act");
		m.setAccessible(true);
		return (Boolean) m.invoke(a);
	}

	static void pushing() throws Exception {
		Actor.clear();
		Group parent = new Group();
		Rat r1 = new Rat(), r2 = new Rat(), r3 = new Rat();
		r1.sprite = new PushSprite();
		r2.sprite = new PushSprite();
		parent.add(r1.sprite);
		parent.add(r2.sprite);
		r1.sprite.visible = false;
		Dungeon.level.heroFOV[37] = true;
		final int[] called = { 0, 0, 0 };
		Pushing p1 = new Pushing(r1, 20, 37, () -> called[0]++);
		Pushing p2 = new Pushing(r2, 50, 51, () -> called[1]++);
		Pushing p3 = new Pushing(r3, 5, 6, () -> called[2]++);
		Actor.add(p1);
		Actor.add(p2);
		Actor.add(p3);
		println("PU prio " + p1.actPriority() + " " + Pushing.pushingExistsForChar(r1) + " "
				+ Pushing.pushingExistsForChar(r3));
		boolean a3 = act(p3);
		boolean a1 = act(p1);
		boolean a2 = act(p2);
		println("PU act " + a3 + " " + a1 + " " + a2 + " " + r1.sprite.visible + " " + r2.sprite.visible + " "
				+ members(parent).size() + " " + Actor.all().size());
		for (int step = 0; step < 14; step++) {
			Game.elapsed = 0.017f;
			parent.update();
			println("PU " + step + " " + f(r1.sprite.x) + " " + f(r1.sprite.y) + " " + f(r2.sprite.x) + " "
					+ f(r2.sprite.y) + " " + called[0] + " " + called[1] + " " + called[2] + " "
					+ Pushing.pushingExistsForChar(r1));
		}
		Actor.clear();
	}

	// ---------- frames of Effects, BannerSprites, ShadowBox, BadgeBanner ----------

	static String frame(Image i) {
		RectF r = i.frame();
		return f(r.left) + " " + f(r.top) + " " + f(r.right) + " " + f(r.bottom) + " " + f(i.width) + " " + f(i.height);
	}

	static void frames() {
		for (Effects.Type t : Effects.Type.values()) println("EF " + t.name() + " " + frame(Effects.get(t)));
		for (BannerSprites.Type t : BannerSprites.Type.values()) {
			println("BS " + t.name() + " " + frame(BannerSprites.get(t)));
		}
		ShadowBox box = new ShadowBox();
		box.boxRect(10, 20, 100, 50);
		println("SB " + f(box.x) + " " + f(box.y) + " " + f(box.width) + " " + f(box.height) + " " + f(box.scale.x)
				+ " " + f(box.scale.y) + " " + f(box.width()) + " " + f(box.height()));
		SmartTexture tx = TextureCache.get(com.shatteredpixel.shatteredpixeldungeon.Assets.Interfaces.BADGES);
		int n = (tx.width / 16) * (tx.height / 16);
		Group g = new Group();
		for (int i = 0; i < n; i++) {
			Image img = BadgeBanner.image(i);
			img.x = 7;
			img.y = 9;
			g.add(img);
			BadgeBanner.highlight(img, i);
			Speck star = (Speck) members(g).get(members(g).size() - 1);
			println("BH " + i + " " + f(star.x) + " " + f(star.y));
		}
	}
}
