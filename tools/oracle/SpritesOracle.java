import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.graphics.GL20;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Crossbow;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Bolas;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.FishingSpear;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.HeavyBoomerang;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Javelin;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Kunai;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Shuriken;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingClub;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingSpear;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingSpike;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Tomahawk;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.Trident;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.Dart;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.ParalyticDart;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.GuardianTrap;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.*;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.noosa.MovieClip;
import com.watabou.noosa.tweeners.PosTweener;
import com.watabou.utils.Callback;
import com.watabou.utils.RectF;
import com.watabou.utils.Random;

import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.List;
import java.util.TreeMap;

// Prints what the original's sprite classes do, for tests/spec/sprites.spec.luau:
//   bash tools/oracle/run-sprites.sh > tests/fixtures/sprites.txt
// The original is compiled unchanged (run-levelgen.sh's build); nothing here replaces any of its
// classes. libGDX runs headless with a GL that does nothing, so textures load from the original's
// PNGs and nothing is drawn. Game.instance is a Game with no scene, Camera.main a 480x320 camera
// at zoom 2, and Dungeon.level a 12x10 SewerLevel. Floats print as Float.toString.
//
// Lines (the spec rebuilds every one from the port and compares them in order):
// - "S" and "A": every sprite of the package as constructed (texture size, raise, shadow, blood,
//   frame, colour) and each of its animations (fps as the delay, looped, every frame's rect);
//   StatueSprite.setArmor, MirrorSprite.updateArmor and HeroSprite's tiers and avatars.
// - "B", "E": scripted sequences on linked sprites under a fixed frame time, one "B" line per
//   frame (position, flip, animation and frame, flags, colour, shadow) and an "E" line for every
//   callback into the char or the caller, in the order they fire: place, move (motion end and
//   isMoving), attack with and without a callback, operate, zap, read, a paused attack completing
//   at once (PARALYSED), flash, jump, die and its fade, MobSprite.fall, idle and sprint.
// - "C": the State visuals: which effect each state adds and removes, paused, and the alpha of an
//   invisible sprite fading in and out. These run with a GameScene up (made without create(), its
//   groups set), on a generator of their own, because the effects (emitters, emotes, splashes)
//   draw from Random; the effects themselves are another package's.
// - "I", "IC", "IS": every ItemSpriteSheet and ItemSpriteSheet.Icons constant with its frame, and
//   an ItemSprite of each image (size and raise); "G" Glowing and a glowing sprite frame by frame;
//   "D" a heap's drop and drop(from) frame by frame (with the landing sound's pitch drawn on
//   water) and a DiscardedItemSprite; "M" MissileSprite angle, spin, flip, velocity and flight
//   time per item class and direction, and the frame its callback fires.
// - "F", "FG": the sprite subclasses' own overrides frame by frame with their callbacks ("E") into
//   the char: GnollTricksterSprite's ranged dart, GooSprite's pump and pumped attack, SentrySprite's
//   hover and zap, ImpSprite's death, MimicSprite.Ebony's alpha, MobSprite.update's sleeping.
// - "R": the generator's next Int() after a part, which shows the draws were the same.
// Holiday is pinned to NONE, so RatKingSprite's frames do not follow the date the fixture is printed.
public class SpritesOracle {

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

	static String color(com.watabou.noosa.Visual v) {
		return f(v.rm) + " " + f(v.gm) + " " + f(v.bm) + " " + f(v.am) + " " + f(v.ra) + " " + f(v.ga) + " " + f(v.ba) + " " + f(v.aa);
	}

	static void sprite(String name, CharSprite s, String... extra) {
		p("S " + name + " tex " + s.texture.width + "x" + s.texture.height
				+ " raise " + f((Float) get(s, "perspectiveRaise"))
				+ " shadow " + get(s, "renderShadow") + " " + f((Float) get(s, "shadowWidth")) + " "
				+ f((Float) get(s, "shadowHeight")) + " " + f((Float) get(s, "shadowOffset"))
				+ " blood " + s.blood() + " size " + f(s.width) + " " + f(s.height)
				+ " frame " + rect(s.frame()) + " cur " + get(s, "curFrame") + " " + animName(s, extra)
				+ " color " + color(s) + " flip " + s.flipHorizontal + " ooffov " + s.visibleOutOfFFOV);
		List<String> names = new ArrayList<>(List.of(ANIMS));
		names.addAll(List.of(extra));
		for (String n : names) {
			p("A " + name + " " + n + " " + anim((MovieClip.Animation) get(s, n)));
		}
	}

	static final float E = 1 / 60f;
	static int frame = 0;

	static void step(Group g, float elapsed) {
		Game.elapsed = elapsed;
		Game.timeTotal += elapsed;
		frame++;
		g.update();
	}

	static void ev(String label, String what) {
		p("E " + label + " " + frame + " " + what);
	}

	// a frame of a scripted sequence
	static void b(String label, CharSprite s) {
		p("B " + label + " " + frame + " " + f(s.x) + " " + f(s.y) + " " + s.flipHorizontal + " "
				+ animName(s, "fly", "read") + " " + get(s, "curFrame") + " " + get(s, "finished") + " " + s.paused + " "
				+ s.isMoving + " " + f(s.am) + " " + f(s.ra) + " " + f(s.ga) + " " + f(s.ba) + " "
				+ f((Float) get(s, "shadowOffset")) + " " + s.exists);
	}

	// the chars the sequences link, recording the sprite's callbacks into them
	public static class RecRat extends Rat {
		@Override
		public void onAttackComplete() {
			ev("char", "attackComplete");
		}

		@Override
		public void onOperateComplete() {
			ev("char", "operateComplete");
		}

		@Override
		public void onMotionComplete() {
			ev("char", "motionComplete");
		}
	}

	public static class RecHero extends Hero {
		@Override
		public void onAttackComplete() {
			ev("hero", "attackComplete");
		}

		@Override
		public void onOperateComplete() {
			ev("hero", "operateComplete");
		}

		@Override
		public void onMotionComplete() {
			ev("hero", "motionComplete");
		}
	}

	static Callback cb(String what) {
		return () -> ev("callback", what);
	}

	static void frames(String label, Group g, CharSprite s, int n) {
		for (int i = 0; i < n; i++) {
			step(g, E);
			b(label, s);
		}
	}

	static SewerLevel level;
	static RecHero hero;

	public static void main(String[] args) {
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Gdx.gl = Gdx.gl20 = nothing(GL20.class);
			Game.version = "4.0.3";
			Game.versionCode = 932;
			Game.instance = (Game) unsafe().allocateInstance(Game.class);
			Camera.main = new Camera(0, 0, 480, 320, 2);
			run();
			System.out.print(out);
			System.out.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}

	static void run() throws Exception {
		// RatKingSprite picks its frames by Holiday.getCurrentHoliday(), which reads the system date
		// once and caches it: pin it to no holiday, so the fixture does not depend on the day it was
		// printed (the port has no Holiday yet and always takes that default case)
		Field holiday = com.shatteredpixel.shatteredpixeldungeon.utils.Holiday.class.getDeclaredField("cached");
		holiday.setAccessible(true);
		holiday.set(null, com.shatteredpixel.shatteredpixeldungeon.utils.Holiday.NONE);

		level = new SewerLevel();
		level.setSize(12, 10);
		for (int i = 0; i < level.length(); i++) level.map[i] = Terrain.EMPTY;
		level.water[26] = true;
		level.water[30] = true;
		level.map[31] = Terrain.EMPTY_SP;
		level.map[32] = Terrain.GRASS;
		level.map[33] = Terrain.HIGH_GRASS;
		Dungeon.level = level;
		Dungeon.depth = 1;

		hero = new RecHero();
		hero.pos = 40;
		Dungeon.hero = hero;

		Random.pushGenerator(1234);
		sprites();
		p("R sprites " + Random.Int());
		sequences();
		p("R sequences " + Random.Int());
		Random.popGenerator();

		states();

		Random.pushGenerator(4321);
		items();
		p("R items " + Random.Int());
		missiles();
		p("R missiles " + Random.Int());
		Random.popGenerator();

		scene(true);
		Random.pushGenerator(777);
		overrides();
		Random.popGenerator();
		scene(false);
	}

	// ---------------- A: the sprites as constructed ----------------

	static void sprites() {
		sprite("RatSprite", new RatSprite());
		sprite("AlbinoSprite", new AlbinoSprite());
		sprite("SnakeSprite", new SnakeSprite());
		sprite("GnollSprite", new GnollSprite());
		sprite("GnollExileSprite", new GnollExileSprite());
		sprite("GnollTricksterSprite", new GnollTricksterSprite(), "cast");
		sprite("SwarmSprite", new SwarmSprite());
		sprite("CrabSprite", new CrabSprite());
		sprite("HermitCrabSprite", new HermitCrabSprite());
		sprite("GreatCrabSprite", new GreatCrabSprite());
		sprite("SlimeSprite", new SlimeSprite());
		sprite("CausticSlimeSprite", new CausticSlimeSprite());
		sprite("WraithSprite", new WraithSprite());
		sprite("BeeSprite", new BeeSprite());
		sprite("SheepSprite", new SheepSprite());
		sprite("StatueSprite", new StatueSprite());
		sprite("PiranhaSprite", new PiranhaSprite());
		sprite("PhantomPiranhaSprite", new PhantomPiranhaSprite());
		sprite("GooSprite", new GooSprite(), "pump", "pumpAttack");
		sprite("MimicSprite", new MimicSprite(), "hiding", "advancedHiding");
		sprite("MimicSprite$Golden", new MimicSprite.Golden(), "hiding", "advancedHiding");
		sprite("MimicSprite$Crystal", new MimicSprite.Crystal(), "hiding", "advancedHiding");
		sprite("MimicSprite$Ebony", new MimicSprite.Ebony(), "hiding", "advancedHiding");
		sprite("RatKingSprite", new RatKingSprite());
		sprite("MirrorSprite", new MirrorSprite());
		sprite("GhostSprite", new GhostSprite());
		sprite("ShopkeeperSprite", new ShopkeeperSprite());
		sprite("ImpSprite", new ImpSprite());
		sprite("ThiefSprite", new ThiefSprite());
		sprite("BanditSprite", new BanditSprite());
		sprite("FetidRatSprite", new FetidRatSprite());
		sprite("SentrySprite$Red", new SentrySprite.Red(), "charging");
		sprite("SentrySprite$VaultScan", new SentrySprite.VaultScan(), "charging");
		sprite("SentrySprite$VaultLaser", new SentrySprite.VaultLaser(), "charging");
		sprite("GuardianTrap$GuardianSprite", new GuardianTrap.GuardianSprite());

		StatueSprite statue = new StatueSprite();
		for (int t = -1; t <= 6; t++) {
			statue.setArmor(t);
			p("T statue " + t + " " + anim((MovieClip.Animation) get(statue, "idle")) + " | "
					+ anim((MovieClip.Animation) get(statue, "run")) + " | "
					+ anim((MovieClip.Animation) get(statue, "attack")) + " | " + rect(statue.frame()));
		}
		MirrorSprite mirror = new MirrorSprite();
		for (int t = 0; t <= 6; t++) {
			mirror.updateArmor(t);
			p("T mirror " + t + " " + anim((MovieClip.Animation) get(mirror, "idle")) + " | "
					+ anim((MovieClip.Animation) get(mirror, "run")) + " | "
					+ anim((MovieClip.Animation) get(mirror, "die")) + " | "
					+ anim((MovieClip.Animation) get(mirror, "attack")));
		}
		for (int t = 0; t <= 6; t++) {
			p("T tiers " + t + " " + rect(HeroSprite.tiers().get(t)) + " "
					+ rect(HeroSprite.avatar(com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass.WARRIOR, t).frame()));
		}

		HeroSprite hs = new HeroSprite();
		sprite("HeroSprite", hs, "fly", "read");
		hs.sprint(1.5f);
		p("T sprint " + f(((MovieClip.Animation) get(hs, "run")).delay));
	}

	// ---------------- B: scripted sequences ----------------

	static void sequences() {
		Group g = new Group();

		RecRat rat = new RecRat();
		rat.state = rat.WANDERING;
		rat.pos = 25;
		RatSprite s = new RatSprite();
		g.add(s);
		s.link(rat);
		b("link", s);

		rat.pos = 26;
		s.move(25, 26);
		b("move", s);
		frames("move", g, s, 8);

		s.attack(24);
		frames("attack", g, s, 22);

		s.attack(27, cb("attack"));
		frames("attackCb", g, s, 22);

		s.flash();
		b("flash", s);
		frames("flash", g, s, 5);

		s.jump(26, 28, cb("jump"));
		b("jump", s);
		frames("jump", g, s, 14);
		rat.pos = 28;

		s.jump(28, 26, 5f, 0.2f, cb("jump5"));
		frames("jump5", g, s, 14);
		rat.pos = 26;

		s.attack(25);
		step(g, E);
		b("paused", s);
		s.add(CharSprite.State.PARALYSED);
		b("paused", s);
		frames("paused", g, s, 3);
		s.remove(CharSprite.State.PARALYSED);
		frames("paused", g, s, 2);

		s.interruptMotion();
		s.move(26, 27);
		rat.pos = 27;
		frames("interrupt", g, s, 2);
		s.interruptMotion();
		frames("interrupt", g, s, 2);
		p("B dest " + f(s.destinationCenter().x) + " " + f(s.destinationCenter().y));

		s.idle();
		frames("idle", g, s, 3);

		s.die();
		b("die", s);
		for (int i = 0; i < 200 && s.exists; i++) {
			step(g, E);
			b("die", s);
		}
		s.play((MovieClip.Animation) get(s, "idle"));
		b("dead", s);

		// a mob falling into a chasm
		RecRat rat2 = new RecRat();
		rat2.state = rat2.WANDERING;
		rat2.pos = 50;
		RatSprite s2 = new RatSprite();
		g.add(s2);
		s2.link(rat2);
		s2.fall();
		for (int i = 0; i < 70 && s2.exists; i++) {
			step(g, E);
			p("~B fall " + frame + " " + f(s2.x) + " " + f(s2.y) + " " + f(s2.scale.x) + " " + f(s2.scale.y)
					+ " " + f(s2.am) + " " + f(s2.angularSpeed) + " " + f(s2.angle) + " " + f(s2.origin.x)
					+ " " + f(s2.origin.y) + " " + s2.exists);
		}

		// the hero's sprite: operate, zap, read, move, fly, jump
		hero.pos = 40;
		HeroSprite h = new HeroSprite();
		g.add(h);
		b("hero", h);
		h.operate(41);
		frames("operate", g, h, 32);
		h.zap(39);
		frames("zap", g, h, 18);
		h.zap(41, cb("zap"));
		frames("zapCb", g, h, 18);
		h.read();
		frames("read", g, h, 32);
		hero.pos = 41;
		h.move(40, 41);
		frames("heroMove", g, h, 8);
		hero.flying = true;
		h.idle();
		b("fly", h);
		hero.flying = false;
		h.jump(41, 43, cb("heroJump"));
		b("heroJump", h);
		frames("heroJump", g, h, 14);
		hero.pos = 43;
		h.idle();
		frames("heroIdle", g, h, 2);
	}

	// ---------------- C: the State visuals ----------------

	static final String[] EFFECTS = {"burning", "levitation", "invisible", "iceBlock", "light", "chilled",
			"darkBlock", "marked", "healing", "shield", "hearts", "glowBlock", "aura"};

	static String effects(CharSprite s) {
		StringBuilder b = new StringBuilder();
		for (String n : EFFECTS) b.append(get(s, n) != null ? '1' : '0');
		return b.toString();
	}

	static void c(String label, CharSprite s) {
		p("C " + label + " " + frame + " " + effects(s) + " " + s.paused + " " + f(s.am) + " " + f(s.aa)
				+ " " + f(s.ra) + " " + f(s.ga) + " " + f(s.ba));
	}

	// GameScene.scene: a GameScene made without create(), with every group it keeps, so the states'
	// effects (emitters, halos, emotes) have somewhere to go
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
	}

	static void states() throws Exception {
		scene(true);
		Random.pushGenerator(99);
		Group g = new Group();
		RecRat rat = new RecRat();
		rat.state = rat.WANDERING;
		rat.pos = 50;
		RatSprite s = new RatSprite();
		g.add(s);
		s.link(rat);
		c("link", s);

		CharSprite.State[] states = {CharSprite.State.BURNING, CharSprite.State.LEVITATING,
				CharSprite.State.FROZEN, CharSprite.State.ILLUMINATED, CharSprite.State.CHILLED,
				CharSprite.State.DARKENED, CharSprite.State.MARKED, CharSprite.State.HEALING,
				CharSprite.State.SHIELDED, CharSprite.State.HEARTS, CharSprite.State.GLOWING};
		for (CharSprite.State st : states) {
			s.add(st);
			c("add " + st.name(), s);
			step(g, E);
			p("C added " + st.name() + " " + effects(s));
			s.remove(st);
			step(g, E);
			p("C removed " + st.name() + " " + effects(s));
		}
		s.aura(0xFF00FF, 5);
		step(g, E);
		p("C aura " + effects(s));
		s.clearAura();
		step(g, E);
		p("C clearAura " + effects(s));

		s.add(CharSprite.State.PARALYSED);
		c("paralysed", s);
		step(g, E);
		c("paralysed", s);
		s.remove(CharSprite.State.PARALYSED);
		c("unparalysed", s);

		// an add and a remove in the same frame: the remove wins
		s.add(CharSprite.State.BURNING);
		s.remove(CharSprite.State.BURNING);
		step(g, E);
		p("C addRemove " + effects(s));

		// invisibility on a sprite of its own: the effects above leave holes in their group, which a
		// new tweener fills (and so updates a frame later)
		g = new Group();
		RecRat rat2 = new RecRat();
		rat2.state = rat2.WANDERING;
		rat2.pos = 51;
		s = new RatSprite();
		g.add(s);
		s.link(rat2);
		s.add(CharSprite.State.INVISIBLE);
		for (int i = 0; i < 28; i++) {
			step(g, E);
			c("invisible", s);
		}
		s.flash();
		for (int i = 0; i < 5; i++) {
			step(g, E);
			c("invisibleFlash", s);
		}
		s.remove(CharSprite.State.INVISIBLE);
		step(g, E);
		c("visible", s);

		s.add(CharSprite.State.BURNING);
		s.add(CharSprite.State.HEALING);
		s.add(CharSprite.State.INVISIBLE);
		step(g, E);
		c("before kill", s);
		s.kill();
		c("kill", s);

		Random.popGenerator();
		scene(false);
	}

	// ---------------- D: ItemSpriteSheet, ItemSprite, Glowing, drops ----------------

	static TreeMap<String, Integer> constants(Class<?> c) throws Exception {
		TreeMap<String, Integer> m = new TreeMap<>();
		for (Field fl : c.getDeclaredFields()) {
			int mod = fl.getModifiers();
			if (Modifier.isPublic(mod) && Modifier.isStatic(mod) && Modifier.isFinal(mod) && fl.getType() == int.class) {
				m.put(fl.getName(), fl.getInt(null));
			}
		}
		return m;
	}

	static void d(String label, ItemSprite s) {
		p("~D " + label + " " + frame + " " + f(s.x) + " " + f(s.y) + " " + f(s.speed.x) + " " + f(s.speed.y)
				+ " " + f(s.acc.y) + " " + f((Float) get(s, "shadowOffset")) + " " + f((Float) get(s, "dropInterval"))
				+ " " + s.visible + " " + f(s.am) + " " + f(s.scale.x) + " " + s.exists);
	}

	static void items() throws Exception {
		TreeMap<String, Integer> sheet = constants(ItemSpriteSheet.class);
		java.util.TreeSet<Integer> images = new java.util.TreeSet<>();
		for (java.util.Map.Entry<String, Integer> e : sheet.entrySet()) {
			int v = e.getValue();
			String r = e.getKey().equals("SIZE") ? "-" : rect(ItemSpriteSheet.film.get(v)) + " " + f(ItemSpriteSheet.film.height(v));
			p("I " + e.getKey() + " " + v + " " + r);
			if (!e.getKey().equals("SIZE")) images.add(v);
		}
		for (java.util.Map.Entry<String, Integer> e : constants(ItemSpriteSheet.Icons.class).entrySet()) {
			int v = e.getValue();
			String r = e.getKey().equals("SIZE") ? "-" : rect(ItemSpriteSheet.Icons.film.get(v));
			p("IC " + e.getKey() + " " + v + " " + r);
		}
		for (int v : images) {
			ItemSprite s = new ItemSprite(v);
			p("IS " + v + " " + f(s.width) + " " + f(s.height) + " " + f((Float) get(s, "perspectiveRaise")) + " " + rect(s.frame()));
		}
		p("IP " + ItemSprite.pick(ItemSpriteSheet.DART, 7, 7) + " " + ItemSprite.pick(ItemSpriteSheet.GOLD, 3, 5)
				+ " " + ItemSprite.pick(0, 0, 0));

		int[][] glows = {{0xFF0000}, {0x123456, 0}, {0x80FF8000, 1}};
		float[] periods = {1f, 0.5f, 2.5f};
		for (int i = 0; i < glows.length; i++) {
			ItemSprite.Glowing gl = glows[i].length == 1 ? new ItemSprite.Glowing(glows[i][0]) : new ItemSprite.Glowing(glows[i][0], periods[i]);
			p("G " + i + " " + gl.color + " " + f(gl.red) + " " + f(gl.green) + " " + f(gl.blue) + " " + f(gl.period));
		}

		Group g = new Group();
		ItemSprite glowing = new ItemSprite(ItemSpriteSheet.RING_GARNET, new ItemSprite.Glowing(0x123456, 0.5f));
		g.add(glowing);
		for (int i = 0; i < 70; i++) {
			step(g, E);
			p("G glow " + frame + " " + color(glowing));
		}
		glowing.glow(null);
		p("G none " + color(glowing));

		// a heap dropped on water, on floor, on grass and high grass, and from another cell
		int[] cells = {30, 31, 32, 33, 34};
		for (int cell : cells) {
			Heap heap = new Heap();
			heap.pos = cell;
			heap.seen = true;
			heap.drop(new Dart());
			ItemSprite s = new ItemSprite();
			g.add(s);
			heap.sprite = s;
			s.link(heap);
			d("link " + cell, s);
			if (cell == 34) {
				s.drop(cell - level.width() - 1);
			} else {
				s.drop();
			}
			d("drop " + cell, s);
			for (int i = 0; i < 28; i++) {
				step(g, E);
				d("drop " + cell, s);
			}
			p("R drop " + cell + " " + Random.Int(1000));
		}

		Heap heap = new Heap();
		heap.pos = 35;
		heap.seen = true;
		heap.drop(new Dart());
		DiscardedItemSprite ds = new DiscardedItemSprite();
		g.add(ds);
		ds.link(heap);
		ds.drop();
		d("discard", ds);
		for (int i = 0; i < 70 && ds.parent != null; i++) {
			step(g, E);
			d("discard", ds);
		}
		p("D discarded " + (ds.parent == null));
	}

	// ---------------- E: MissileSprite ----------------

	static PosTweener tweenerOf(Group g, Object visual) {
		PosTweener found = null;
		for (Object o : (List<?>) get(g, "members")) {
			if (o instanceof PosTweener && ((PosTweener) o).visual == visual && ((PosTweener) o).alive) {
				found = (PosTweener) o;
			}
		}
		return found;
	}

	static boolean landed;

	static void missile(Group g, String name, Item item, Object from, Object to) {
		MissileSprite m = (MissileSprite) g.recycle(MissileSprite.class);
		landed = false;
		Callback land = () -> {
			landed = true;
			ev("missile", name);
		};
		if (from instanceof Integer && to instanceof Integer) {
			m.reset((int) (Integer) from, (int) (Integer) to, item, land);
		} else if (to instanceof Integer) {
			m.reset((com.watabou.noosa.Visual) from, (int) (Integer) to, item, land);
		} else if (from instanceof Integer) {
			m.reset((int) (Integer) from, (com.watabou.noosa.Visual) to, item, land);
		} else {
			m.reset((com.watabou.noosa.Visual) from, (com.watabou.noosa.Visual) to, item, land);
		}
		PosTweener t = tweenerOf(g, m);
		p("M " + name + " " + f(m.angle) + " " + f(m.angularSpeed) + " " + m.flipHorizontal + " " + f(m.speed.x)
				+ " " + f(m.speed.y) + " " + f(t.interval) + " " + f(m.x) + " " + f(m.y) + " " + f(t.end.x) + " "
				+ f(t.end.y) + " " + f(m.origin.x) + " " + f(m.origin.y) + " " + f(m.width) + " " + f(m.height));
		int n = 0;
		while (!landed && n < 120) {
			step(g, E);
			n++;
		}
		p("M " + name + " landed " + n + " " + m.exists);
	}

	static void missiles() {
		Group g = new Group();
		Item[] items = {new Dart(), new ParalyticDart(), new ThrowingKnife(), new ThrowingSpike(), new FishingSpear(),
				new ThrowingSpear(), new Kunai(), new Javelin(), new Trident(), new HeavyBoomerang(), new Bolas(),
				new Shuriken(), new ThrowingStone(), new ThrowingClub(), new Tomahawk()};
		int[][] pairs = {{25, 29}, {29, 25}, {25, 85}, {85, 25}, {26, 63}, {63, 26}};
		for (Item it : items) {
			for (int[] pr : pairs) {
				missile(g, it.getClass().getSimpleName() + " " + pr[0] + "-" + pr[1], it, pr[0], pr[1]);
			}
		}
		hero.belongings.weapon = new Crossbow();
		missile(g, "Dart crossbow", new Dart(), 25, 29);
		missile(g, "ThrowingKnife crossbow", new ThrowingKnife(), 25, 29);
		hero.belongings.weapon = null;

		hero.pos = 40;
		HeroSprite h = new HeroSprite();
		g.add(h);
		RecRat rat = new RecRat();
		rat.state = rat.WANDERING;
		rat.pos = 70;
		RatSprite rs = new RatSprite();
		g.add(rs);
		rs.link(rat);
		missile(g, "visual-cell", new Shuriken(), h, 70);
		missile(g, "cell-visual", new Javelin(), 40, rs);
		missile(g, "visual-visual", new Bolas(), h, rs);
	}

	// ---------------- F: the subclasses' own overrides and their callbacks into the turn loop ----------------

	static final String[] EXTRA = {"cast", "pump", "pumpAttack", "charging", "hiding", "advancedHiding"};

	static void fl(String label, CharSprite s) {
		p("F " + label + " " + frame + " " + f(s.x) + " " + f(s.y) + " " + s.flipHorizontal + " "
				+ animName(s, EXTRA) + " " + get(s, "curFrame") + " " + get(s, "finished") + " " + s.paused + " "
				+ s.isMoving + " " + f(s.am) + " " + f(s.ra) + " " + f((Float) get(s, "shadowOffset")) + " " + s.exists
				+ " " + get(s, "sleeping") + " " + s.visibleOutOfFFOV);
	}

	static void ff(String label, Group g, CharSprite s, int n) {
		for (int i = 0; i < n; i++) {
			step(g, E);
			fl(label, s);
		}
	}

	static void goo(String label, GooSprite s) {
		p("FG " + label + " " + frame + " " + animName(s, EXTRA) + " " + get(s, "pumpUpEmitterDist") + " "
				+ ((List<?>) get(s, "pumpUpEmitters")).size());
	}

	public static class RecSentry extends com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SentryRoom.Sentry {
		@Override
		public void onZapComplete() {
			ev("sentry", "zapComplete");
		}
	}

	static RecRat recRat(int pos) {
		RecRat r = new RecRat();
		r.state = r.WANDERING;
		r.pos = pos;
		return r;
	}

	// runs with the GameScene of states() up: the sprites' emitters (Goo's spray and warning cells, a
	// sentry's charge, an imp's wool) come from it. The emote a sleeping mob shows (EmoIcon) draws from
	// the generator and is not ported, so no "R" line follows this part.
	static void overrides() {
		Group g = new Group();

		// GnollTricksterSprite: a dart thrown from range lands and completes the attack; next to its
		// target it attacks as any mob
		RecRat tr = recRat(25);
		GnollTricksterSprite ts = new GnollTricksterSprite();
		g.add(ts);
		ts.link(tr);
		ts.attack(29);
		fl("trickster", ts);
		ff("trickster", g, ts, 24);
		ts.attack(26);
		ff("tricksterNear", g, ts, 18);

		// GooSprite: pump up, the pumped attack keeps the warning until it lands, then the emitters fire,
		// it idles and completes the attack; a plain attack drops the warning at once
		// the warning cells are the ones Goo sees: its field of view needs the level's blobs, which
		// create() would make, sight blocked at the edges and the floor within passable, as a level's
		// walls and floor are (the shadow caster runs off an open map, and Ballistica stops at once on
		// a cell that is not passable)
		level.blobs = new java.util.HashMap<>();
		for (int i = 0; i < level.length(); i++) {
			int x = i % level.width(), y = i / level.width();
			if (x == 0 || y == 0 || x == level.width() - 1 || y == level.height() - 1) level.losBlocking[i] = true;
			else level.passable[i] = true;
		}
		RecRat gr = recRat(64);
		GooSprite gs = new GooSprite();
		g.add(gs);
		gs.link(gr);
		goo("link", gs);
		gs.pumpUp(1);
		goo("pumpUp", gs);
		step(g, E);
		goo("pumpUp", gs);
		gs.pumpAttack();
		goo("pumpAttack", gs);
		for (int i = 0; i < 22; i++) {
			step(g, E);
			goo("pumpAttack", gs);
		}
		gs.pumpUp(2);
		goo("pumpUp2", gs);
		gs.attack(65);
		goo("attack", gs);
		for (int i = 0; i < 18; i++) {
			step(g, E);
			goo("attack", gs);
		}
		gs.pumpUp(1);
		gr.pos = 65;
		step(g, E);
		goo("moved", gs);
		gs.idle();
		goo("idle", gs);

		// SentrySprite: it hovers with the time, not while paused; charging, then a zap completes at once
		RecSentry sentry = new RecSentry();
		sentry.pos = 60;
		SentrySprite ss = new SentrySprite.Red();
		g.add(ss);
		ss.link(sentry);
		fl("sentry", ss);
		ff("sentry", g, ss, 4);
		ss.add(CharSprite.State.PARALYSED);
		ff("sentryPaused", g, ss, 2);
		ss.remove(CharSprite.State.PARALYSED);
		ff("sentry", g, ss, 2);
		ss.charge();
		fl("charge", ss);
		ff("charge", g, ss, 2);
		ss.zap(64);
		fl("zap", ss);
		ff("zap", g, ss, 3);

		// ImpSprite: its death bursts wool and erases it at once, with no fade
		ImpSprite is = new ImpSprite();
		g.add(is);
		is.link(recRat(66));
		is.die();
		fl("imp", is);
		ff("imp", g, is, 10);
		p("F impErased " + (is.parent == null));

		// MimicSprite.Ebony: hidden it is faint, a colour reset keeps it faint, any other animation
		// restores its alpha
		MimicSprite es = new MimicSprite.Ebony();
		g.add(es);
		es.hideMimic(new com.shatteredpixel.shatteredpixeldungeon.actors.mobs.EbonyMimic());
		fl("ebonyHidden", es);
		es.resetColor();
		fl("ebonyReset", es);
		es.play((MovieClip.Animation) get(es, "hiding"));
		fl("ebonyHiding", es);
		es.alpha(0.2f);
		es.play((MovieClip.Animation) get(es, "idle"));
		fl("ebonyIdle", es);
		es.hideMimic(new com.shatteredpixel.shatteredpixeldungeon.actors.mobs.EbonyMimic());
		es.play((MovieClip.Animation) get(es, "run"));
		fl("ebonyRun", es);

		// MobSprite.update: a living sleeping mob's sprite sleeps, an awake or dead one does not
		RecRat sr = recRat(70);
		RatSprite rs = new RatSprite();
		g.add(rs);
		rs.link(sr);
		ff("awake", g, rs, 1);
		sr.state = sr.SLEEPING;
		ff("asleep", g, rs, 2);
		sr.HP = 0;
		ff("asleepDead", g, rs, 1);
		sr.HP = sr.HT;
		ff("asleepAlive", g, rs, 1);
		sr.state = sr.HUNTING;
		ff("hunting", g, rs, 1);
	}
}
