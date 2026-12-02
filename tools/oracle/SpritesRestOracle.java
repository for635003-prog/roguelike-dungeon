import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.PrismaticImage;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultBossElemental;
import com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.effects.Speck;
import com.shatteredpixel.shatteredpixeldungeon.effects.particles.*;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfRegrowth;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfWarding;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.*;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonWallsTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.RaisedTerrainTilemap;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.MovieClip;
import com.watabou.noosa.Visual;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Callback;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.RectF;
import com.watabou.utils.Signal;

import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;

import oracle.Rec;

// Prints what the original's mob and NPC sprites outside the sewers do, for
// tests/spec/sprites_rest.spec.luau:
//   bash tools/oracle/run-sprites-rest.sh > tests/fixtures/sprites_rest.txt
// The original is compiled unchanged (run-levelgen.sh's build) and runs headless as in
// SpritesOracle.java: libGDX with a GL that does nothing, Game.instance a Game with no scene,
// Camera.main a 480x320 camera at zoom 2, Dungeon.level a 12x10 SewerLevel. The view classes of the
// effects package that draw from the game's generator or fly over frames (MagicMissile, Beam,
// Lightning, Splash) and Sample are replaced by recording stubs (tools/oracle/stubs-sprites-rest),
// which the spec fakes the same way. A GameScene is made without create(), with its groups, so
// GameScene.emitter() gives the original's emitters (never updated: no particle is emitted), the
// particle factories and Speck are the original's, and so are the halos. Floats print as
// Float.toString.
//
// Lines (the spec rebuilds every one from the port and compares them in order):
// - "L": each particle factory the sprites pour or burst, with its lightMode (the spec's fakes);
// - "S" and "A": every sprite as constructed and each of its animations; "K" a sprite's bolt type;
//   "T" the variants a sprite switches between (Ward tiers, DM-300 enraged, the vault elemental's
//   forms, the prismatic tint at several times);
// - "B" a sprite frame by frame in a scripted sequence, "E" each callback into its char (and each
//   bolt or lightning landing, fired by the oracle), "F" each call into a recorded view class, "X"
//   each emitter the sprite takes from the scene, "V" other fields a sequence checks;
// - "R": the generator's next Int() after a part, which shows the draws were the same.
public class SpritesRestOracle {

	static void p(String s) {
		Rec.p(s);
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

	static Field field(Class<?> c, String name) {
		for (Class<?> k = c; k != null; k = k.getSuperclass()) {
			try {
				Field fl = k.getDeclaredField(name);
				fl.setAccessible(true);
				return fl;
			} catch (NoSuchFieldException e) {
				// up
			}
		}
		throw new RuntimeException("no field " + name + " in " + c);
	}

	static Object get(Object o, String name) {
		try {
			return field(o.getClass(), name).get(o);
		} catch (IllegalAccessException e) {
			throw new RuntimeException(e);
		}
	}

	static Object get(Object o, Class<?> c, String name) {
		try {
			return field(c, name).get(o);
		} catch (IllegalAccessException e) {
			throw new RuntimeException(e);
		}
	}

	static void set(Object o, String name, Object v) {
		try {
			field(o.getClass(), name).set(o, v);
		} catch (IllegalAccessException e) {
			throw new RuntimeException(e);
		}
	}

	static String rect(RectF r) {
		return r == null ? "null" : f(r.left) + "," + f(r.top) + "," + f(r.right) + "," + f(r.bottom);
	}

	static final String[] ANIMS = {"idle", "run", "attack", "operate", "zap", "die"};

	static String anim(MovieClip.Animation a) {
		if (a == null) return "null";
		StringBuilder b = new StringBuilder();
		b.append(f(a.delay)).append(' ').append(a.looped);
		for (RectF r : a.frames) b.append(' ').append(rect(r));
		return b.toString();
	}

	// the name of the field holding the sprite's current animation
	static String animName(MovieClip s, String... extra) {
		Object cur = get(s, "curAnim");
		if (cur == null) return "null";
		List<String> names = new ArrayList<>(List.of(ANIMS));
		names.addAll(List.of(extra));
		for (String n : names) {
			try {
				if (get(s, n) == cur) return n;
			} catch (RuntimeException e) {
				// a sprite without that field
			}
		}
		return "other";
	}

	static String color(Visual v) {
		return f(v.rm) + " " + f(v.gm) + " " + f(v.bm) + " " + f(v.am) + " " + f(v.ra) + " " + f(v.ga) + " " + f(v.ba) + " " + f(v.aa);
	}

	static void sprite(String name, CharSprite s, String... extra) {
		p("S " + name + " tex " + s.texture.width + "x" + s.texture.height
				+ " raise " + f((Float) get(s, "perspectiveRaise"))
				+ " shadow " + get(s, "renderShadow") + " " + f((Float) get(s, "shadowWidth")) + " "
				+ f((Float) get(s, "shadowHeight")) + " " + f((Float) get(s, "shadowOffset"))
				+ " blood " + s.blood() + " size " + f(s.width) + " " + f(s.height)
				+ " scale " + f(s.scale.x) + " " + f(s.scale.y)
				+ " frame " + rect(s.frame()) + " cur " + get(s, "curFrame") + " " + animName(s, extra)
				+ " color " + color(s) + " flip " + s.flipHorizontal + " ooffov " + s.visibleOutOfFFOV);
		List<String> names = new ArrayList<>(List.of(ANIMS));
		names.addAll(List.of(extra));
		for (String n : names) {
			p("A " + name + " " + n + " " + anim((MovieClip.Animation) get(s, n)));
		}
	}

	static final float E = 1 / 60f;

	static void step(Group g, float elapsed) {
		Game.elapsed = elapsed;
		Game.timeTotal += elapsed;
		Rec.frame++;
		g.update();
	}

	static void ev(String what) {
		p("E " + Rec.frame + " " + what);
	}

	// a frame of a scripted sequence
	static void b(String label, CharSprite s, String... extra) {
		p("B " + label + " " + Rec.frame + " " + f(s.x) + " " + f(s.y) + " " + s.flipHorizontal + " "
				+ animName(s, extra) + " " + get(s, "curFrame") + " " + get(s, "finished") + " " + s.paused + " "
				+ s.isMoving + " " + color(s) + " " + f((Float) get(s, "shadowOffset")) + " " + s.visible + " "
				+ s.exists + " " + rect(s.frame()));
	}

	static void frames(String label, Group g, CharSprite s, int n, String... extra) {
		for (int i = 0; i < n; i++) {
			step(g, E);
			b(label, s, extra);
		}
	}

	// fires the first callback a bolt or a lightning kept
	static void land(String label) {
		Callback c = Rec.pending.remove(0);
		ev("land " + label + " " + (c != null));
		if (c != null) c.call();
	}

	static Callback cb(String what) {
		return () -> ev("callback " + what);
	}

	// ---------------- the particle factories, by name ----------------

	static final Map<Emitter.Factory, String> FACTORIES = new LinkedHashMap<>();

	static void factories() {
		FACTORIES.put(ShadowParticle.UP, "ShadowParticle.UP");
		FACTORIES.put(ShadowParticle.CURSE, "ShadowParticle.CURSE");
		FACTORIES.put(ShadowParticle.MISSILE, "ShadowParticle.MISSILE");
		FACTORIES.put(ElmoParticle.FACTORY, "ElmoParticle.FACTORY");
		FACTORIES.put(FlameParticle.FACTORY, "FlameParticle.FACTORY");
		FACTORIES.put(SparkParticle.STATIC, "SparkParticle.STATIC");
		FACTORIES.put(EarthParticle.SMALL, "EarthParticle.SMALL");
		FACTORIES.put(BlastParticle.FACTORY, "BlastParticle.FACTORY");
		FACTORIES.put(LeafParticle.LEVEL_SPECIFIC, "LeafParticle.LEVEL_SPECIFIC");
		FACTORIES.put(LeafParticle.GENERAL, "LeafParticle.GENERAL");
		FACTORIES.put(CorrosionParticle.MISSILE, "CorrosionParticle.MISSILE");
		FACTORIES.put(RainbowParticle.BURST, "RainbowParticle.BURST");
		FACTORIES.put(SnowParticle.FACTORY, "SnowParticle.FACTORY");
		FACTORIES.put(MagicMissile.MagicParticle.FACTORY, "MagicMissile.MagicParticle.FACTORY");
		FACTORIES.put(MagicMissile.MagicParticle.ATTRACTING, "MagicMissile.MagicParticle.ATTRACTING");
		FACTORIES.put(MagicMissile.WardParticle.UP, "MagicMissile.WardParticle.UP");
		int[] specks = {Speck.HEALING, Speck.BONE, Speck.WOOL, Speck.HEART, Speck.FORGE, Speck.RATTLE, Speck.JET,
				Speck.TOXIC};
		for (int t : specks) FACTORIES.put(Speck.factory(t), "Speck.factory(" + t + ")");
		for (Map.Entry<Emitter.Factory, String> e : FACTORIES.entrySet()) {
			p("L " + e.getValue() + " " + e.getKey().lightMode());
		}
	}

	static String factory(Emitter.Factory fa) {
		if (fa == null) return "null";
		String n = FACTORIES.get(fa);
		return n == null ? "other" : n;
	}

	// ---------------- the scene's emitters ----------------

	static GameScene scene;
	static int seen = 0;

	// GameScene.scene: a GameScene made without create(), with every group it keeps, or none
	static void scene(boolean up) throws Exception {
		Field sc = GameScene.class.getDeclaredField("scene");
		sc.setAccessible(true);
		if (!up) {
			sc.set(null, null);
			return;
		}
		GameScene gs = (GameScene) unsafe().allocateInstance(GameScene.class);
		for (Field fl : GameScene.class.getDeclaredFields()) {
			if (!Modifier.isStatic(fl.getModifiers()) && fl.getType() == Group.class) {
				fl.setAccessible(true);
				fl.set(gs, new Group());
			}
		}
		sc.set(null, gs);
		scene = gs;
		seen = 0;
	}

	@SuppressWarnings("unchecked")
	static List<Gizmo> emitters() {
		return (List<Gizmo>) get(get(scene, GameScene.class, "emitters"), "members");
	}

	static String emitter(Emitter e, Visual owner) {
		if (e == null) return "null";
		Object t = get(e, "target");
		String target = t == null ? "null" : t == owner ? "self" : "other";
		return factory((Emitter.Factory) get(e, "factory")) + " " + e.on + " " + get(e, "started") + " " + e.autoKill
				+ " " + e.fillTarget + " " + f(e.x) + " " + f(e.y) + " " + f(e.width) + " " + f(e.height) + " " + target
				+ " " + f((Float) get(e, "interval")) + " " + get(e, "quantity") + " " + get(e, "lightMode") + " " + e.visible
				+ " " + e.exists;
	}

	// the emitters taken from the scene since the last call
	static void xs(String label, Visual owner) {
		List<Gizmo> list = emitters();
		for (; seen < list.size(); seen++) {
			p("X " + label + " " + Rec.frame + " " + emitter((Emitter) list.get(seen), owner));
		}
	}

	// one emitter a sprite keeps
	static void x(String label, Object e, Visual owner) {
		p("X " + label + " " + Rec.frame + " " + emitter((Emitter) e, owner));
	}

	static void shake() {
		p("V shake " + f((Float) get(Camera.main, "shakeMagX")) + " " + f((Float) get(Camera.main, "shakeMagY")) + " "
				+ f((Float) get(Camera.main, "shakeTime")) + " " + f((Float) get(Camera.main, "shakeDuration")));
	}

	// ---------------- the chars the sequences link ----------------

	public static class RecRat extends Rat {
		@Override public void onAttackComplete() { ev("attackComplete"); }
		@Override public void onOperateComplete() { ev("operateComplete"); }
		@Override public void onMotionComplete() { ev("motionComplete"); }
		@Override public void next() { ev("next"); }
	}

	public static class RecWarlock extends Warlock {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecShaman extends Shaman.RedShaman {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecSpinner extends Spinner {
		@Override public void shootWeb() { ev("shootWeb"); }
	}

	public static class RecFungalSpinner extends FungalSpinner {
		@Override public void shootWeb() { ev("shootWeb"); }
	}

	public static class RecDM200 extends DM200 {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecDM201 extends DM201 {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecDM300 extends DM300 {
		boolean supercharged = false;
		@Override public void onZapComplete() { ev("zapComplete"); }
		@Override public void onSlamComplete() { ev("slamComplete"); }
		@Override public boolean isSupercharged() { return supercharged; }
		@Override public void onAttackComplete() { ev("attackComplete"); }
	}

	public static class RecElemental extends Elemental.FireElemental {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecFist extends YogFist.BurningFist {
		@Override public void onZapComplete() { ev("zapComplete"); }
		@Override public void onAttackComplete() { ev("attackComplete"); }
	}

	public static class RecGolem extends Golem {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecWisp extends CrystalWisp {
		@Override public void onZapComplete() { ev("zapComplete"); }
		@Override public void onAttackComplete() { ev("attackComplete"); }
	}

	public static class RecEye extends Eye {
		@Override public void deathGaze() { ev("deathGaze"); }
		@Override public void next() { ev("next"); }
	}

	public static class RecNecromancer extends Necromancer {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	public static class RecVaultBoss extends VaultBossElemental {
		VaultBossElemental.ElementalForm form = null;
		@Override public void onZapComplete() { ev("zapComplete"); }
		@Override public VaultBossElemental.ElementalForm curForm() { return form; }
	}

	public static class RecPylon extends Pylon {
		@Override public void onAttackComplete() { ev("attackComplete"); }
	}

	public static class RecGnollGuard extends GnollGuard {
		@Override public boolean hasSapper() { return true; }
	}

	public static class RecGeomancer extends GnollGeomancer {
		@Override public boolean hasSapper() { return true; }
	}

	public static class RecGuardian extends CrystalGuardian {
		boolean rec = true;
		@Override public boolean recovering() { return rec; }
	}

	public static class RecWard extends WandOfWarding.Ward {
		@Override public void onZapComplete() { ev("zapComplete"); }
	}

	// a mob made on a generator of its own: some constructors draw (CrystalWisp picks a colour), and
	// the spec's stand-ins for these mobs draw nothing
	interface Maker<T> {
		T make();
	}

	static <T extends Char> T mob(Maker<T> m, int pos) {
		Random.pushGenerator(7);
		T ch = m.make();
		Random.popGenerator();
		ch.pos = pos;
		if (ch instanceof com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob) {
			com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob mb = (com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob) ch;
			mb.state = mb.WANDERING;
		}
		return ch;
	}

	static SewerLevel level;
	static Hero hero;

	public static void main(String[] args) {
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Gdx.gl = Gdx.gl20 = nothing(GL20.class);
			// GLog's lines go to the recording listener only, in English
			Gdx.app.setLogLevel(com.badlogic.gdx.Application.LOG_NONE);
			SPDSettings.language(Languages.ENGLISH);
			Messages.setup(Languages.ENGLISH);
			Game.version = "4.0.3";
			Game.versionCode = 932;
			Game.instance = (Game) unsafe().allocateInstance(Game.class);
			Camera.main = new Camera(0, 0, 480, 320, 2);
			run();
			System.out.print(Rec.out);
			System.out.flush();
		} catch (Throwable t) {
			System.out.print(Rec.out);
			System.out.flush();
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}

	static void run() throws Exception {
		level = new SewerLevel();
		level.setSize(12, 10);
		for (int i = 0; i < level.length(); i++) level.map[i] = Terrain.EMPTY;
		set(level, "rooms", new ArrayList<>());
		Dungeon.level = level;
		Dungeon.depth = 1;

		hero = new Hero();
		hero.pos = 40;
		Dungeon.hero = hero;

		GLog.update.add(new Signal.Listener<String>() {
			@Override
			public boolean onSignal(String text) {
				Rec.fx("GLog " + text);
				return false;
			}
		});

		factories();

		Random.pushGenerator(1234);
		sprites();
		p("R sprites " + Random.Int());
		variants();
		p("R variants " + Random.Int());
		Random.popGenerator();

		Random.pushGenerator(5678);
		sequences();
		p("R sequences " + Random.Int());
		Random.popGenerator();
	}

	// ---------------- S, A, K: the sprites as constructed ----------------

	static void sprites() {
		sprite("AcidicSprite", new AcidicSprite());
		sprite("BatSprite", new BatSprite());
		sprite("BlacksmithSprite", new BlacksmithSprite());
		sprite("BruteSprite", new BruteSprite());
		sprite("CrystalGuardianSprite$Blue", new CrystalGuardianSprite.Blue(), "crumple");
		sprite("CrystalGuardianSprite$Green", new CrystalGuardianSprite.Green(), "crumple");
		sprite("CrystalGuardianSprite$Red", new CrystalGuardianSprite.Red(), "crumple");
		sprite("CrystalSpireSprite$Blue", new CrystalSpireSprite.Blue());
		sprite("CrystalSpireSprite$Green", new CrystalSpireSprite.Green());
		sprite("CrystalSpireSprite$Red", new CrystalSpireSprite.Red());
		sprite("CrystalWispSprite$Blue", new CrystalWispSprite.Blue());
		sprite("CrystalWispSprite$Green", new CrystalWispSprite.Green());
		sprite("CrystalWispSprite$Red", new CrystalWispSprite.Red());
		sprite("DM100Sprite", new DM100Sprite());
		sprite("DM100Sprite$Vault", new DM100Sprite.Vault());
		sprite("DM200Sprite", new DM200Sprite());
		sprite("DM200Sprite$Vault", new DM200Sprite.Vault());
		sprite("DM201Sprite", new DM201Sprite());
		sprite("DM300Sprite", new DM300Sprite(), "charge", "slam");
		sprite("EarthGuardianSprite", new EarthGuardianSprite());
		ElementalSprite[] elementals = {new ElementalSprite.Fire(), new ElementalSprite.NewbornFire(),
				new ElementalSprite.Frost(), new ElementalSprite.Shock(), new ElementalSprite.Chaos()};
		for (ElementalSprite s : elementals) {
			String n = "ElementalSprite$" + s.getClass().getSimpleName();
			sprite(n, s);
			p("K " + n + " " + get(s, ElementalSprite.class, "boltType"));
		}
		sprite("EyeSprite", new EyeSprite(), "charging");
		FistSprite[] fists = {new FistSprite.Burning(), new FistSprite.Soiled(), new FistSprite.Rotting(),
				new FistSprite.Rusted(), new FistSprite.Bright(), new FistSprite.Dark()};
		for (FistSprite s : fists) {
			String n = "FistSprite$" + s.getClass().getSimpleName();
			sprite(n, s);
			p("K " + n + " " + get(s, FistSprite.class, "boltType"));
		}
		sprite("FungalCoreSprite", new FungalCoreSprite());
		sprite("FungalSentrySprite", new FungalSentrySprite());
		sprite("FungalSpinnerSprite", new FungalSpinnerSprite());
		sprite("GhoulSprite", new GhoulSprite(), "crumple");
		sprite("GnollGeomancerSprite", new GnollGeomancerSprite());
		sprite("GnollGuardSprite", new GnollGuardSprite());
		sprite("GnollSapperSprite", new GnollSapperSprite());
		sprite("GolemSprite", new GolemSprite());
		sprite("GuardSprite", new GuardSprite());
		sprite("KingSprite", new KingSprite());
		sprite("LarvaSprite", new LarvaSprite());
		sprite("LotusSprite", new LotusSprite());
		sprite("MonkSprite", new MonkSprite(), "kick");
		sprite("NecromancerSprite", new NecromancerSprite(), "charging");
		sprite("NewbornElementalSprite", new NewbornElementalSprite());
		sprite("PrismaticSprite", new PrismaticSprite());
		sprite("PylonSprite", new PylonSprite(), "activeIdle");
		sprite("RipperSprite", new RipperSprite(), "stab", "prep", "leap");
		sprite("RotHeartSprite", new RotHeartSprite());
		sprite("RotLasherSprite", new RotLasherSprite());
		sprite("ScorpioSprite", new ScorpioSprite());
		sprite("SeniorSprite", new SeniorSprite(), "kick");
		ShamanSprite[] shamans = {new ShamanSprite.Red(), new ShamanSprite.Blue(), new ShamanSprite.Purple(),
				new ShamanSprite.Vault()};
		for (ShamanSprite s : shamans) {
			String n = "ShamanSprite$" + s.getClass().getSimpleName();
			sprite(n, s);
			p("K " + n + " " + get(s, ShamanSprite.class, "boltType"));
		}
		sprite("ShieldedSprite", new ShieldedSprite());
		sprite("SkeletonSprite", new SkeletonSprite());
		sprite("SkeletonSprite$Vault", new SkeletonSprite.Vault());
		sprite("SpawnerSprite", new SpawnerSprite());
		sprite("SpectralNecromancerSprite", new SpectralNecromancerSprite(), "charging");
		sprite("SpinnerSprite", new SpinnerSprite());
		sprite("SuccubusSprite", new SuccubusSprite());
		sprite("TenguSprite", new TenguSprite());
		sprite("TormentedSpiritSprite", new TormentedSpiritSprite());
		sprite("UndeadSprite", new UndeadSprite());
		sprite("VaultBossElementalSprite", new VaultBossElementalSprite());
		sprite("VaultMirrorSprite", new VaultMirrorSprite());
		sprite("VaultTokenDoorSprite", new VaultTokenDoorSprite());
		sprite("WandmakerSprite", new WandmakerSprite());
		sprite("WardSprite", new WardSprite());
		sprite("WarlockSprite", new WarlockSprite());
		sprite("YogSprite", new YogSprite());
	}

	// ---------------- T: the variants a sprite switches between ----------------

	static void variants() {
		WardSprite ward = new WardSprite();
		for (int t = 1; t <= 6; t++) {
			ward.updateTier(t);
			p("T ward " + t + " " + anim((MovieClip.Animation) get(ward, "idle")) + " | "
					+ anim((MovieClip.Animation) get(ward, "die")) + " | " + f((Float) get(ward, "shadowWidth")) + " "
					+ f((Float) get(ward, "shadowHeight")) + " " + f((Float) get(ward, "perspectiveRaise")) + " "
					+ color(ward) + " " + rect(ward.frame()));
		}
		ward.linkVisuals(new RecRat());
		p("T ward linkVisuals " + anim((MovieClip.Animation) get(ward, "idle")));

		DM300Sprite dm = new DM300Sprite();
		dm.updateChargeState(true);
		p("T dm300 enraged " + anim((MovieClip.Animation) get(dm, "idle")) + " | "
				+ anim((MovieClip.Animation) get(dm, "run")) + " | " + anim((MovieClip.Animation) get(dm, "attack"))
				+ " | " + anim((MovieClip.Animation) get(dm, "zap")) + " | " + animName(dm, "charge", "slam"));
		dm.charge();
		dm.updateChargeState(false);
		p("T dm300 calm " + anim((MovieClip.Animation) get(dm, "idle")) + " | " + animName(dm, "charge", "slam"));

		for (int i = 0; i < 6; i++) {
			VaultBossElementalSprite v = new VaultBossElementalSprite();
			p("T vault random " + i + " " + rect(v.frame()) + " " + v.blood());
		}
		VaultBossElementalSprite v = new VaultBossElementalSprite();
		VaultBossElemental.ElementalForm[] forms = {VaultBossElemental.ElementalForm.FROST,
				VaultBossElemental.ElementalForm.SHOCK, VaultBossElemental.ElementalForm.FIRE};
		for (VaultBossElemental.ElementalForm form : forms) {
			v.setForm(form);
			p("T vault " + form.name() + " " + anim((MovieClip.Animation) get(v, "idle")) + " | "
					+ anim((MovieClip.Animation) get(v, "die")) + " | " + anim((MovieClip.Animation) get(v, "operate"))
					+ " | " + v.blood());
		}

		float[] times = {0f, 1.5f, 2.75f, 4f, 5.5f, 7.25f, 8.9f, 12.6f};
		float saved = Game.timeTotal;
		for (float t : times) {
			Game.timeTotal = t;
			PrismaticSprite ps = new PrismaticSprite();
			p("T prismatic " + f(t) + " " + color(ps));
		}
		Game.timeTotal = saved;

		SkeletonSprite sk = new SkeletonSprite.Vault();
		p("T skeleton vault " + rect(sk.frame()) + " " + f(sk.height));
		GhoulSprite gh = new GhoulSprite();
		gh.crumple();
		gh.die();
		p("T ghoul crumpled die " + anim((MovieClip.Animation) get(gh, "die")) + " | " + animName(gh, "crumple"));
		gh = new GhoulSprite();
		gh.die();
		p("T ghoul die " + anim((MovieClip.Animation) get(gh, "die")));
	}

	// ---------------- B, E, F, X, V: scripted sequences ----------------

	static Group g;

	static <S extends CharSprite> S linked(String label, S s, Char ch, String... extra) {
		g.add(s);
		s.link(ch);
		b(label, s, extra);
		xs(label, s);
		return s;
	}

	static void sequences() throws Exception {
		scene(true);
		g = new Group();
		for (int i = 0; i < level.length(); i++) level.heroFOV[i] = true;

		simple();
		melee();
		zappers();
		emitting();
		summoners();
		bosses();
		floating();

		scene(false);
		walls();
	}

	// sprites whose own code is a die, a link or an onComplete
	static void simple() {
		GuardSprite guard = linked("guard", new GuardSprite(), mob(RecRat::new, 50));
		guard.die();
		b("guard", guard);
		xs("guard", guard);
		frames("guard", g, guard, 3);

		SuccubusSprite succ = linked("succubus", new SuccubusSprite(), mob(RecRat::new, 51));
		succ.die();
		xs("succubus", succ);

		VaultTokenDoorSprite door = linked("door", new VaultTokenDoorSprite(), mob(RecRat::new, 52));
		p("V door " + get(door, "renderShadow") + " " + f((Float) get(door, "perspectiveRaise")) + " "
				+ door.visibleOutOfFFOV);

		GnollSapperSprite sapper = linked("sapper", new GnollSapperSprite(), mob(RecRat::new, 53));
		sapper.zap(55);
		frames("sapper", g, sapper, 16);

		LarvaSprite larva = linked("larva", new LarvaSprite(), mob(RecRat::new, 54));
		larva.die();
		frames("larva", g, larva, 2);

		UndeadSprite undead = linked("undead", new UndeadSprite(), mob(RecRat::new, 55));
		undead.die();
		xs("undead", undead);
		level.heroFOV[56] = false;
		UndeadSprite undead2 = linked("undead2", new UndeadSprite(), mob(RecRat::new, 56));
		undead2.die();
		xs("undead2", undead2);
		level.heroFOV[56] = true;

		YogSprite yog = linked("yog", new YogSprite(), mob(RecRat::new, 57));
		p("V yog " + get(yog, "renderShadow"));
		yog.die();

		VaultMirrorSprite mirror = linked("vaultMirror", new VaultMirrorSprite(), mob(RecRat::new, 58));
		mirror.turnTo(58, 57);
		p("V vaultMirror " + mirror.flipHorizontal + " " + get(mirror, "renderShadow"));

		SkeletonSprite sk = linked("skeleton", new SkeletonSprite(), mob(RecRat::new, 59));
		sk.die();
		xs("skeleton", sk);
		SkeletonSprite skv = linked("skeletonVault", new SkeletonSprite.Vault(), mob(RecRat::new, 60));
		skv.die();
		xs("skeletonVault", skv);

		GhoulSprite ghoul = linked("ghoul", new GhoulSprite(), mob(RecRat::new, 61), "crumple");
		ghoul.add(CharSprite.State.PARALYSED);
		ghoul.crumple();
		frames("ghoul", g, ghoul, 6, "crumple");
		ghoul.die();
		frames("ghoul", g, ghoul, 8, "crumple");

		NewbornElementalSprite newborn = linked("newborn", new NewbornElementalSprite(), mob(RecRat::new, 62));
		step(g, E);
		xs("newborn", newborn);
		p("V newborn " + (get(newborn, "burning") != null));
		newborn.die();
		p("V newborn " + (get(newborn, "burning") != null));

		WandmakerSprite maker = linked("wandmaker", new WandmakerSprite(), mob(RecRat::new, 63));
		step(g, E);
		// CharSprite's shield: WandmakerSprite's own private field of that name is never set
		p("V wandmaker " + (get(maker, CharSprite.class, "shield") != null));
		maker.die();
		xs("wandmaker", maker);

		RotHeartSprite heart = linked("rotHeart", new RotHeartSprite(), mob(RecRat::new, 64));
		x("rotHeart cloud", get(heart, "cloud"), heart);
		heart.turnTo(64, 62);
		frames("rotHeart", g, heart, 2);
		heart.die();
		x("rotHeart cloud", get(heart, "cloud"), heart);

		PylonSprite pylon = new PylonSprite();
		RecPylon pc = mob(RecPylon::new, 65);
		pc.alignment = Char.Alignment.ENEMY;
		linked("pylon", pylon, pc, "activeIdle");
		pylon.attack(66);
		frames("pylon", g, pylon, 3, "activeIdle");
		pylon.die();
		xs("pylon", pylon);
		b("pylon", pylon, "activeIdle");
		PylonSprite pylon2 = linked("pylon2", new PylonSprite(), mob(RecPylon::new, 67), "activeIdle");
		p("V pylon2 " + animName(pylon2, "activeIdle"));

		CrystalGuardianSprite cg = new CrystalGuardianSprite.Green();
		RecGuardian rg = mob(RecGuardian::new, 68);
		linked("guardian", cg, rg, "crumple");
		cg.endCrumple();
		b("guardian", cg, "crumple");
		cg.endCrumple();
		rg.rec = false;
		CrystalGuardianSprite cg2 = linked("guardian2", new CrystalGuardianSprite.Red(), rg, "crumple");
		cg2.crumple();
		b("guardian2", cg2, "crumple");
	}

	// sprites with their own attacks: kicks, stabs, leaps, ranged shots
	static void melee() {
		MonkSprite monk = linked("monk", new MonkSprite(), mob(RecRat::new, 50), "kick");
		for (int i = 0; i < 4; i++) {
			monk.attack(51);
			frames("monk", g, monk, 20, "kick");
		}
		SeniorSprite senior = linked("senior", new SeniorSprite(), mob(RecRat::new, 52), "kick");
		for (int i = 0; i < 4; i++) {
			senior.attack(51);
			frames("senior", g, senior, 20, "kick");
		}

		RipperSprite ripper = linked("ripper", new RipperSprite(), mob(RecRat::new, 53), "stab", "prep", "leap");
		for (int i = 0; i < 3; i++) {
			ripper.attack(54);
			frames("ripper", g, ripper, 20, "stab", "prep", "leap");
		}
		ripper.leapPrep(51);
		b("ripper", ripper, "stab", "prep", "leap");
		ripper.jump(53, 51, cb("leap"));
		frames("ripper", g, ripper, 12, "stab", "prep", "leap");

		ScorpioSprite scorpio = linked("scorpio", new ScorpioSprite(), mob(RecRat::new, 74));
		scorpio.attack(75);
		frames("scorpio", g, scorpio, 16);
		scorpio.attack(78);
		frames("scorpio", g, scorpio, 30);
		AcidicSprite acidic = linked("acidic", new AcidicSprite(), mob(RecRat::new, 86));
		acidic.attack(26);
		frames("acidic", g, acidic, 30);

		FungalSentrySprite sentry = linked("fungalSentry", new FungalSentrySprite(), mob(RecRat::new, 76));
		sentry.attack(77);
		frames("fungalSentry", g, sentry, 4);
		sentry.attack(79);
		frames("fungalSentry", g, sentry, 4);
		land("fungalSentry");
		sentry.turnTo(76, 74);
		b("fungalSentry", sentry);

		TenguSprite tengu = new TenguSprite();
		b("tengu", tengu);
		RecRat tc = mob(RecRat::new, 87);
		linked("tengu", tengu, tc);
		frames("tengu", g, tengu, 8);
		tc.pos = 89;
		tengu.move(87, 89);
		b("tengu", tengu);
		frames("tengu", g, tengu, 8);
		tengu.attack(90);
		frames("tengu", g, tengu, 16);
		tengu.attack(65);
		frames("tengu", g, tengu, 40);
		tengu.attack(90);
		step(g, E);
		tengu.add(CharSprite.State.PARALYSED);
		frames("tengu", g, tengu, 12);
		tengu.remove(CharSprite.State.PARALYSED);

		FistSprite fist = linked("fist", new FistSprite.Soiled(), mob(RecFist::new, 92));
		x("fist particles", get(fist, FistSprite.class, "particles"), fist);
		fist.attack(93);
		frames("fist", g, fist, 24);
		shake();
		fist.zap(20);
		frames("fist", g, fist, 24);
		land("fist");
		FistSprite bright = linked("bright", new FistSprite.Bright(), mob(RecFist::new, 94));
		bright.zap(30);
		frames("bright", g, bright, 24);
		bright.die();
		x("bright particles", get(bright, FistSprite.class, "particles"), bright);
		bright.kill();
		x("bright particles", get(bright, FistSprite.class, "particles"), bright);
		FistSprite[] fists = {new FistSprite.Burning(), new FistSprite.Rotting(), new FistSprite.Rusted(),
				new FistSprite.Dark()};
		for (FistSprite fs : fists) {
			linked("fists", fs, mob(RecFist::new, 95));
			x("fists " + fs.getClass().getSimpleName(), get(fs, FistSprite.class, "particles"), fs);
		}
	}

	// sprites that zap: bolts, rays and lightning
	static void zappers() {
		WarlockSprite warlock = linked("warlock", new WarlockSprite(), mob(RecWarlock::new, 50));
		warlock.zap(53);
		frames("warlock", g, warlock, 14);
		land("warlock");

		ShamanSprite[] shamans = {new ShamanSprite.Red(), new ShamanSprite.Blue(), new ShamanSprite.Purple(),
				new ShamanSprite.Vault()};
		for (ShamanSprite s : shamans) {
			linked("shaman", s, mob(RecShaman::new, 51));
			s.zap(49);
			frames("shaman", g, s, 14);
			land("shaman");
		}

		SpinnerSprite spinner = linked("spinner", new SpinnerSprite(), mob(RecSpinner::new, 52));
		spinner.zap(55);
		frames("spinner", g, spinner, 24);
		land("spinner");
		FungalSpinnerSprite fspinner = linked("fungalSpinner", new FungalSpinnerSprite(), mob(RecFungalSpinner::new, 53));
		fspinner.zap(56);
		frames("fungalSpinner", g, fspinner, 24);
		land("fungalSpinner");

		DM200Sprite dm200 = linked("dm200", new DM200Sprite(), mob(RecDM200::new, 54));
		dm200.zap(58);
		frames("dm200", g, dm200, 20);
		land("dm200");
		dm200.die();
		xs("dm200", dm200);
		DM200Sprite dm200v = linked("dm200v", new DM200Sprite.Vault(), mob(RecDM200::new, 55));
		dm200v.zap(30);
		land("dm200v");
		DM201Sprite dm201 = linked("dm201", new DM201Sprite(), mob(RecDM201::new, 56));
		dm201.zap(59);
		frames("dm201", g, dm201, 20);
		land("dm201");
		dm201.die();
		xs("dm201", dm201);

		RecRat target = mob(RecRat::new, 70);
		RatSprite ts = new RatSprite();
		g.add(ts);
		ts.link(target);
		Actor.add(target);
		DM100Sprite dm100 = linked("dm100", new DM100Sprite(), mob(RecRat::new, 67));
		dm100.zap(70);
		frames("dm100", g, dm100, 14);
		land("dm100");
		dm100.zap(64);
		frames("dm100", g, dm100, 14);
		land("dm100");
		dm100.die();
		xs("dm100", dm100);
		DM100Sprite dm100v = linked("dm100v", new DM100Sprite.Vault(), mob(RecRat::new, 69));
		dm100v.zap(66);
		land("dm100v");

		GolemSprite golem = linked("golem", new GolemSprite(), mob(RecGolem::new, 72));
		x("golem tele", get(golem, "teleParticles"), golem);
		golem.teleParticles(true);
		x("golem tele", get(golem, "teleParticles"), golem);
		golem.zap(75);
		x("golem tele", get(golem, "teleParticles"), golem);
		frames("golem", g, golem, 16);
		land("golem");
		golem.die();
		frames("golem", g, golem, 24);
		xs("golem", golem);
		GolemSprite golem2 = linked("golem2", new GolemSprite(), mob(RecRat::new, 73));
		golem2.zap(75);
		land("golem2");

		EyeSprite eye = linked("eye", new EyeSprite(), mob(RecEye::new, 80), "charging");
		x("eye charge", get(eye, "chargeParticles"), eye);
		eye.charge(70);
		x("eye charge", get(eye, "chargeParticles"), eye);
		frames("eye", g, eye, 3, "charging");
		eye.zap(70);
		x("eye charge", get(eye, "chargeParticles"), eye);
		frames("eye", g, eye, 20, "charging");
		eye.zap(84);
		frames("eye", g, eye, 20, "charging");
		RecEye charged = mob(RecEye::new, 81);
		charged.beamCharged = true;
		EyeSprite eye2 = linked("eye2", new EyeSprite(), charged, "charging");
		x("eye2 charge", get(eye2, "chargeParticles"), eye2);
		eye2.die();
		frames("eye2", g, eye2, 30, "charging");
		x("eye2 charge", get(eye2, "chargeParticles"), eye2);

		ElementalSprite[] elementals = {new ElementalSprite.Fire(), new ElementalSprite.NewbornFire(),
				new ElementalSprite.Frost(), new ElementalSprite.Shock(), new ElementalSprite.Chaos()};
		for (ElementalSprite s : elementals) {
			String n = "elemental " + s.getClass().getSimpleName();
			linked(n, s, mob(RecElemental::new, 82));
			x(n, get(s, ElementalSprite.class, "particles"), s);
			s.zap(46);
			frames(n, g, s, 14);
			if (!Rec.pending.isEmpty()) land(n);
			s.die();
			x(n, get(s, ElementalSprite.class, "particles"), s);
		}

		Actor.remove(target);
	}

	// sprites that keep emitters of their own
	static void emitting() {
		GnollGuardSprite guard = linked("gnollGuard", new GnollGuardSprite(), mob(RecGnollGuard::new, 50));
		x("gnollGuard armor", get(guard, "earthArmor"), guard);
		guard.loseArmor();
		x("gnollGuard armor", get(guard, "earthArmor"), guard);
		guard.setupArmor();
		guard.die();
		x("gnollGuard armor", get(guard, "earthArmor"), guard);
		xs("gnollGuard", guard);
		GnollGuardSprite guard2 = linked("gnollGuard2", new GnollGuardSprite(), mob(RecRat::new, 51));
		x("gnollGuard2 armor", get(guard2, "earthArmor"), guard2);

		RecGeomancer geo = mob(RecGeomancer::new, 52);
		GnollGeomancerSprite gs = linked("geomancer", new GnollGeomancerSprite(), geo);
		x("geomancer armor", get(gs, "earthArmor"), gs);
		p("V geomancer " + get(gs, "isStatue") + " " + gs.blood());
		Buff.affect(geo, GnollGeomancer.RockArmor.class);
		gs.idle();
		p("V geomancer " + get(gs, "isStatue") + " " + gs.blood() + " " + anim((MovieClip.Animation) get(gs, "idle")));
		GnollGeomancerSprite gs2 = linked("geomancer2", new GnollGeomancerSprite(), geo);
		p("V geomancer2 " + get(gs2, "isStatue") + " " + anim((MovieClip.Animation) get(gs2, "idle")));
		Buff.detach(geo, GnollGeomancer.RockArmor.class);
		gs2.zap(54);
		frames("geomancer2", g, gs2, 16);
		p("V geomancer2 " + get(gs2, "isStatue") + " " + anim((MovieClip.Animation) get(gs2, "idle")));
		gs2.kill();
		x("geomancer2 armor", get(gs2, "earthArmor"), gs2);

		WandOfRegrowth.Lotus lotus = mob(WandOfRegrowth.Lotus::new, 53);
		set(lotus, "wandLvl", 1);
		level.solid[54] = true;
		LotusSprite ls = linked("lotus", new LotusSprite(), lotus);
		level.solid[54] = false;
		ls.visible = false;
		step(g, E);
		b("lotus", ls);
		ls.turnTo(53, 50);
		ls.die();
		p("V lotus " + (get(ls, "grassVfx") == null));
		LotusSprite ls2 = linked("lotus2", new LotusSprite(), mob(RecRat::new, 55));
		p("V lotus2 " + (get(ls2, "grassVfx") == null));

		Group still = new Group();
		BlacksmithSprite smith = new BlacksmithSprite();
		still.add(smith);
		smith.link(mob(RecRat::new, 44));
		b("blacksmith", smith);
		for (int i = 0; i < 60; i++) {
			Game.elapsed = E;
			Game.timeTotal += E;
			Rec.frame++;
			smith.update();
		}
		x("blacksmith emitter", get(smith, "emitter"), smith);

		VaultBossElementalSprite boss = new VaultBossElementalSprite();
		RecVaultBoss vb = mob(RecVaultBoss::new, 57);
		vb.form = VaultBossElemental.ElementalForm.SHOCK;
		linked("vaultBoss", boss, vb);
		x("vaultBoss particles", get(boss, "particles"), boss);
		p("V vaultBoss " + boss.blood() + " " + (get(boss, "doorLockVfx") == null));
		boss.zap(54);
		frames("vaultBoss", g, boss, 14);
		land("vaultBoss");
		boss.setForm(VaultBossElemental.ElementalForm.FROST);
		xs("vaultBoss", boss);
		boss.zap(56);
		boss.setForm(VaultBossElemental.ElementalForm.FIRE);
		xs("vaultBoss", boss);
		boss.zap(58);
		land("vaultBoss");
		vb.form = VaultBossElemental.ElementalForm.FROST;
		boss.updateForm();
		p("V vaultBoss " + boss.blood());
		boss.die();
		x("vaultBoss particles", get(boss, "particles"), boss);
		VaultBossElementalSprite boss2 = linked("vaultBoss2", new VaultBossElementalSprite(), mob(RecRat::new, 59));
		p("V vaultBoss2 " + boss2.blood());
	}

	// the necromancers: summoning, charging, finishing and cancelling
	static void summoners() {
		RecNecromancer nc = mob(RecNecromancer::new, 50);
		nc.summoning = true;
		nc.summoningPos = 52;
		NecromancerSprite ns = linked("necro", new NecromancerSprite(), nc, "charging");
		frames("necro", g, ns, 30, "charging");
		level.heroFOV[52] = false;
		step(g, E);
		x("necro bones", get(ns, "summoningBones"), ns);
		level.heroFOV[52] = true;
		step(g, E);
		ns.finishSummoning();
		x("necro bones", get(ns, "summoningBones"), ns);
		b("necro", ns, "charging");
		nc.summoning = false;
		ns.zap(53);
		frames("necro", g, ns, 30, "charging");
		ns.cancelSummoning();
		// a summon cancelled, then finished in view: the bones neither rattle nor burst
		nc.summoning = true;
		ns.zap(52);
		xs("necro", ns);
		x("necro bones", get(ns, "summoningBones"), ns);
		ns.cancelSummoning();
		ns.finishSummoning();
		x("necro bones", get(ns, "summoningBones"), ns);
		b("necro", ns, "charging");
		nc.summoning = false;
		ns.die();
		NecromancerSprite ns2 = linked("necro2", new NecromancerSprite(), mob(RecRat::new, 51), "charging");
		ns2.zap(53);
		frames("necro2", g, ns2, 30, "charging");

		RecNecromancer sc = mob(RecNecromancer::new, 60);
		sc.summoning = true;
		sc.summoningPos = 62;
		SpectralNecromancerSprite ss = linked("spectral", new SpectralNecromancerSprite(), sc, "charging");
		frames("spectral", g, ss, 30, "charging");
		x("spectral particles", get(ss, "summoningParticles"), ss);
		ss.finishSummoning();
		p("V spectral " + (get(ss, "summoningParticles") == null));
		xs("spectral", ss);
		level.heroFOV[62] = false;
		ss.zap(62);
		Object hidden = get(ss, "summoningParticles");
		ss.finishSummoning();
		x("spectral hidden", hidden, ss);
		level.heroFOV[62] = true;
		ss.zap(62);
		ss.cancelSummoning();
		p("V spectral " + (get(ss, "summoningParticles") == null));
		sc.summoning = false;
		ss.zap(63);
		frames("spectral", g, ss, 30, "charging");
		ss.kill();
	}

	// DM-300: enrage, charge, slam, vent and its death
	static void bosses() {
		RecDM300 dc = mob(RecDM300::new, 50);
		DM300Sprite dm = linked("dm300", new DM300Sprite(), dc, "charge", "slam");
		x("dm300 sparks", get(dm, "superchargeSparks"), dm);
		dm.updateChargeState(true);
		x("dm300 sparks", get(dm, "superchargeSparks"), dm);
		dm.charge();
		frames("dm300", g, dm, 4, "charge", "slam");
		dm.slam(52);
		shake();
		frames("dm300", g, dm, 16, "charge", "slam");
		dm.zap(53);
		frames("dm300", g, dm, 20, "charge", "slam");
		land("dm300");
		dm.updateChargeState(false);
		dm.die();
		x("dm300 sparks", get(dm, "superchargeSparks"), dm);
		frames("dm300", g, dm, 70, "charge", "slam");
		xs("dm300", dm);
		dc.supercharged = true;
		DM300Sprite dm2 = linked("dm300b", new DM300Sprite(), dc, "charge", "slam");
		x("dm300b sparks", get(dm2, "superchargeSparks"), dm2);
		dm2.kill();
		x("dm300b sparks", get(dm2, "superchargeSparks"), dm2);
	}

	// sprites that bob up and down: the spawner, the wards, the wisps; the prismatic image
	static void floating() {
		SpawnerSprite spawner = linked("spawner", new SpawnerSprite(), mob(RecRat::new, 50));
		frames("spawner", g, spawner, 20);
		spawner.bloodBurstA(new PointF(10, 10), 3);
		spawner.die();
		b("spawner", spawner);
		spawner.bloodBurstA(new PointF(10, 10), 3);

		for (int tier = 1; tier <= 6; tier++) {
			RecWard wc = mob(RecWard::new, 60 + tier);
			wc.tier = tier;
			wc.totalZaps = tier == 2 ? 1 : 0;
			WardSprite ws = linked("ward" + tier, new WardSprite(), wc);
			frames("ward" + tier, g, ws, 4);
			if (tier == 1) {
				wc.totalZaps = 1;
				ws.resetColor();
				b("ward1", ws);
			}
			if (tier == 3) {
				ws.zap(20);
				xs("ward3", ws);
				frames("ward3", g, ws, 3);
			}
			if (tier == 5) {
				ws.die();
				xs("ward5", ws);
				frames("ward5", g, ws, 130);
			}
		}
		WardSprite plain = linked("wardPlain", new WardSprite(), mob(RecRat::new, 70));
		frames("wardPlain", g, plain, 2);

		CrystalWispSprite wisp = linked("wisp", new CrystalWispSprite.Green(), mob(RecWisp::new, 72));
		Visual light = (Visual) get(wisp, CrystalWispSprite.class, "light");
		p("V wisp light " + color(light) + " " + light.visible);
		frames("wisp", g, wisp, 6);
		wisp.attack(73);
		frames("wisp", g, wisp, 20);
		p("V wisp light " + color(light));
		wisp.zap(84);
		frames("wisp", g, wisp, 20);
		p("V wisp light " + color(light));
		wisp.point(new PointF(40, 50));
		frames("wisp", g, wisp, 2);
		wisp.die();
		frames("wisp", g, wisp, 4);
		wisp.kill();

		PrismaticImage pi = mob(PrismaticImage::new, 74);
		pi.armTier = 3;
		PrismaticSprite ps = linked("prismatic", new PrismaticSprite(), pi);
		p("V prismatic " + anim((MovieClip.Animation) get(ps, "idle")));
		frames("prismatic", g, ps, 4);
		ps.flash();
		frames("prismatic", g, ps, 6);
	}

	// sprites that hide the walls above them (no scene up: GameScene.updateMap would need its tilemaps)
	static void walls() {
		DungeonWallsTilemap.skipCells.clear();
		RaisedTerrainTilemap.skipCells.clear();
		FungalCoreSprite core = linked("fungalCore", new FungalCoreSprite(), mob(RecRat::new, 51));
		frames("fungalCore", g, core, 1);
		p("V skip " + new TreeSet<>(DungeonWallsTilemap.skipCells) + " " + new TreeSet<>(RaisedTerrainTilemap.skipCells));
		core.visible = false;
		frames("fungalCore", g, core, 1);
		p("V skip " + new TreeSet<>(DungeonWallsTilemap.skipCells) + " " + new TreeSet<>(RaisedTerrainTilemap.skipCells));
		core.visible = true;
		frames("fungalCore", g, core, 1);
		core.die();
		p("V skip " + new TreeSet<>(DungeonWallsTilemap.skipCells) + " " + new TreeSet<>(RaisedTerrainTilemap.skipCells));

		RecRat sc = mob(RecRat::new, 64);
		CrystalSpireSprite spire = linked("spire", new CrystalSpireSprite.Blue(), sc);
		frames("spire", g, spire, 1);
		p("V skip " + new TreeSet<>(DungeonWallsTilemap.skipCells) + " " + new TreeSet<>(RaisedTerrainTilemap.skipCells));
		int[] hps = {6, 5, 4, 3, 2, 1};
		sc.HT = 6;
		for (int hp : hps) {
			sc.HP = hp;
			spire.updateIdle();
			b("spire", spire);
		}
		spire.visible = false;
		frames("spire", g, spire, 1);
		p("V skip " + new TreeSet<>(DungeonWallsTilemap.skipCells) + " " + new TreeSet<>(RaisedTerrainTilemap.skipCells));
		spire.visible = true;
		frames("spire", g, spire, 1);
		spire.die();
		p("V skip " + new TreeSet<>(DungeonWallsTilemap.skipCells) + " " + new TreeSet<>(RaisedTerrainTilemap.skipCells));
		spire.turnTo(64, 60);
		b("spire", spire);
	}
}
