import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ArtifactRecharge;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.*;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.*;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.*;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;

// Prints what the original gives for the melee weapons, the enchantments and the weapon curses, for
// tests/spec/melee.spec.luau. The original is the build of tools/oracle/levelgen (../spd-reference
// compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-melee.sh > tests/fixtures/melee.txt
// Lines are tab-separated; text has its backslashes and newlines escaped.
//   W   per weapon and level 0-3, unidentified then identified: stats, augments, value, texts
//   WB  the weapon's save (identified; level 2 also enchanted with Blazing)
//   N   each enchantment's and curse's name on "Sword" and its description
//   R   Weapon.random() under a seed: level, cursed, enchantment, the generator's next int
//   E   Enchantment.random*() and Weapon.enchant() under a seed
//   U   Weapon.upgrade(enchant) of enchanted, hardened and cursed weapons under a seed
//   P   an enchantment's proc on two characters under a seed, step by step
//   HC  Crystal's proc with the hero as the attacker: wear, the durability alerts and the shatter
//   HD  the surprise-attack damageRoll of Dagger, Dirk and AssassinsBlade (and Sword's) for a hero
//   HK  Kinetic.ConservedDamage decaying turn by turn
//   HG  MeleeWeapon.Charger gaining charge turn by turn on a hero
//   HB  MeleeWeapon.beforeAbilityUsed on a Duelist: the charge spent and Aggressive Barrier
// Headless there is no scene: CellEmitter.center (Venomous) and Flare.show (Eldritch) throw at the
// end of the proc, after its effects; the oracle prints EXC for the return value there and the state
// after. Procs that need a level or another package (Shocking, Blooming, Elastic, Unstable,
// Corrupting and the curses that teleport, explode, beckon, blind or zap) are not run.
public class MeleeOracle {

	static final StringBuilder out = new StringBuilder();

	static String esc(Object o) {
		if (o == null) return "null";
		return o.toString().replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t");
	}

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) out.append('\t');
			out.append(esc(parts[i]));
		}
		out.append('\n');
	}

	static String simple(Object o) {
		if (o == null) return "null";
		Class<?> c = o instanceof Class ? (Class<?>) o : o.getClass();
		return c.getName().replaceAll(".*\\.", "");
	}

	static final Class<?>[] WEAPONS = { WornShortsword.class, Gloves.class, Dagger.class, Rapier.class,
			Cudgel.class, MagesStaff.class, Shortsword.class, HandAxe.class, Spear.class, Quarterstaff.class,
			Dirk.class, Sickle.class, Sword.class, Mace.class, Scimitar.class, RoundShield.class, Sai.class,
			Whip.class, Longsword.class, BattleAxe.class, Flail.class, RunicBlade.class, AssassinsBlade.class,
			Crossbow.class, Katana.class, Greatsword.class, WarHammer.class, Glaive.class, Greataxe.class,
			Greatshield.class, Gauntlet.class, WarScythe.class };

	static final Class<?>[] ENCHANTS = { Blazing.class, Chilling.class, Kinetic.class, Shocking.class,
			Venomous.class, Blocking.class, Blooming.class, Eldritch.class, Elastic.class, Lucky.class,
			Projecting.class, Unstable.class, Vorpal.class, Corrupting.class, Crystal.class, Grim.class,
			Vampiric.class, Annoying.class, Displacing.class, Dazzling.class, Explosive.class, Friendly.class,
			Polarized.class, Pressurized.class, Sacrificial.class, Wayward.class, Wondrous.class };

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("melee-profile");
		// GLog also prints each line to standard output: only the fixture goes there
		java.io.PrintStream real = System.out;
		System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = "4.0.3";
			Game.versionCode = 932;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			SPDSettings.language(Languages.ENGLISH);
			Messages.setup(Languages.ENGLISH);

			weapons();
			names();
			draws();
			procs();
			heroCases();
			OutputStream o = real;
			o.write(out.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	static MeleeWeapon make(Class<?> c) throws Exception {
		return (MeleeWeapon) c.getDeclaredConstructor().newInstance();
	}

	// ---------- W, WB: the weapons ----------

	static void weapons() throws Exception {
		Dungeon.hero = null;
		for (Class<?> c : WEAPONS) {
			for (int lvl = 0; lvl <= 3; lvl++) {
				MeleeWeapon w = make(c);
				w.level(lvl);
				line("W", simple(c), lvl, "U", w.tier, w.min(), w.max(), w.STRReq(), Float.toString(w.ACC),
						Float.toString(w.DLY), w.RCH, w.defenseFactor(null), w.value(), w.name(), w.info(),
						w.abilityInfo(), w.statsInfo(), w.upgradeAbilityStat(lvl), w.targetingPrompt());
				w.identify();
				line("W", simple(c), lvl, "K", w.tier, w.min(), w.max(), w.STRReq(), Float.toString(w.ACC),
						Float.toString(w.DLY), w.RCH, w.defenseFactor(null), w.value(), w.name(), w.info(),
						w.abilityInfo(), w.statsInfo(), w.upgradeAbilityStat(lvl), w.targetingPrompt());
				for (Weapon.Augment a : new Weapon.Augment[] { Weapon.Augment.SPEED, Weapon.Augment.DAMAGE }) {
					w.augment = a;
					line("W", simple(c), lvl, a.name(), a.damageFactor(w.min()), a.damageFactor(w.max()),
							Float.toString(a.delayFactor(w.DLY)), w.upgradeAbilityStat(lvl), w.abilityInfo(),
							w.info());
				}
				w.augment = Weapon.Augment.NONE;
				if (lvl == 2) {
					w.enchant(new Blazing());
					w.cursedKnown = true;
				}
				Bundle b = new Bundle();
				b.put("item", w);
				line("WB", simple(c), lvl, w.value(), w.name(), b.toString());
			}
		}
	}

	// ---------- N: enchantment names and descriptions ----------

	static void names() throws Exception {
		for (Class<?> c : ENCHANTS) {
			Weapon.Enchantment e = (Weapon.Enchantment) c.getDeclaredConstructor().newInstance();
			line("N", simple(c), e.curse(), e.name("Sword"), e.name(), e.desc());
		}
	}

	// ---------- R, E, U: the draws ----------

	static String ench(Weapon w) {
		return w.enchantment == null ? "null" : simple(w.enchantment);
	}

	static void draws() throws Exception {
		Dungeon.hero = null;
		for (int seed = 1; seed <= 240; seed++) {
			Class<?> c = WEAPONS[seed % WEAPONS.length];
			Random.pushGenerator(seed);
			MeleeWeapon w = make(c);
			w.random();
			line("R", seed, simple(c), w.level(), w.cursed, ench(w), Random.Int());
			Random.popGenerator();
		}

		for (int seed = 1; seed <= 60; seed++) {
			Random.pushGenerator(seed * 31L);
			String a = simple(Weapon.Enchantment.random());
			String b = simple(Weapon.Enchantment.randomCommon());
			String c = simple(Weapon.Enchantment.randomUncommon(Blocking.class, Lucky.class));
			String d = simple(Weapon.Enchantment.randomRare(Grim.class));
			String e = simple(Weapon.Enchantment.randomCurse(Annoying.class));
			String f = simple(Weapon.Enchantment.random(Blazing.class, Chilling.class));
			Sword s = new Sword();
			s.enchant(new Kinetic());
			s.enchant();
			line("E", seed, a, b, c, d, e, f, ench(s), Random.Int());
			Random.popGenerator();
		}

		Class<?>[] start = { Blazing.class, Crystal.class, Annoying.class, null };
		for (int seed = 1; seed <= 40; seed++) {
			for (int k = 0; k < start.length; k++) {
				for (int lvl : new int[] { 3, 5, 7, 9 }) {
					for (int hardened = 0; hardened <= 1; hardened++) {
						Random.pushGenerator(seed * 1000L + k * 100 + lvl * 2 + hardened);
						Mace m = new Mace();
						m.level(lvl);
						if (start[k] != null) m.enchant((Weapon.Enchantment) start[k].getDeclaredConstructor().newInstance());
						m.enchantHardened = hardened == 1;
						m.cursed = start[k] == Annoying.class;
						m.upgrade(seed % 5 == 0);
						line("U", seed, simple(start[k]), lvl, hardened, m.level(), ench(m), m.enchantHardened, m.cursed,
								Random.Int());
						Random.popGenerator();
					}
				}
			}
		}
	}

	// ---------- P: procs on two characters ----------

	static final List<String> LOG = new ArrayList<>();

	public static class RecSprite extends CharSprite {
		final String tag;

		public RecSprite(String tag) {
			super();
			this.tag = tag;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			LOG.add(tag + " status " + Integer.toHexString(color) + " " + icon + " " + text);
		}

		@Override
		public void add(State state) {
			LOG.add(tag + " add " + state.name());
		}

		@Override
		public void remove(State state) {
			LOG.add(tag + " remove " + state.name());
		}

		@Override
		public void flash() {
		}

		@Override
		public Emitter emitter() {
			return new Emitter();
		}

		@Override
		public Emitter centerEmitter() {
			return new Emitter();
		}

		@Override
		public PointF center() {
			return new PointF();
		}

		@Override
		public void die() {
			LOG.add(tag + " die");
		}

		@Override
		public void bloodBurstA(PointF from, int damage) {
		}
	}

	public static class TestChar extends Char {
		final String tag;

		public TestChar(String tag, Alignment a, int hp, int ht) {
			this.tag = tag;
			alignment = a;
			HP = hp;
			HT = ht;
			sprite = new RecSprite(tag);
		}

		@Override
		public String name() {
			return tag;
		}
	}

	static final String[] FIELDS = { "conservedDamage", "preservedDamage", "maxChance", "qualifiesForBadge",
			"powerMulti", "ringLevel", "object", "ignoreNextHit", "level", "left", "shielding" };

	static String buffs(Char ch) throws Exception {
		StringBuilder s = new StringBuilder();
		for (Buff b : ch.buffs()) {
			if (s.length() > 0) s.append(';');
			s.append(simple(b)).append(':').append(Float.toString(b.cooldown()));
			for (String n : FIELDS) {
				for (Class<?> k = b.getClass(); k != null && k != Actor.class; k = k.getSuperclass()) {
					Field f;
					try {
						f = k.getDeclaredField(n);
					} catch (NoSuchFieldException e) {
						continue;
					}
					f.setAccessible(true);
					Object v = f.get(b);
					if (v instanceof Float) v = Float.toString((Float) v);
					s.append(',').append(n).append('=').append(v);
					break;
				}
			}
		}
		return s.length() == 0 ? "-" : s.toString();
	}

	static final Class<?>[] PROCS = { Blazing.class, Chilling.class, Kinetic.class, Venomous.class,
			Blocking.class, Eldritch.class, Lucky.class, Projecting.class, Vorpal.class, Crystal.class, Grim.class,
			Vampiric.class, Polarized.class, Friendly.class, Sacrificial.class, Wayward.class };

	static void procs() throws Exception {
		// the view's constants the procs pass to the sprite (not ported yet: the spec takes them from here)
		line("C", CharSprite.DEFAULT, CharSprite.POSITIVE, CharSprite.NEGATIVE, CharSprite.WARNING,
				CharSprite.NEUTRAL, com.shatteredpixel.shatteredpixeldungeon.effects.FloatingText.NO_ICON,
				com.shatteredpixel.shatteredpixeldungeon.effects.FloatingText.SHIELDING,
				com.shatteredpixel.shatteredpixeldungeon.effects.FloatingText.HEALING);
		for (Field f : com.shatteredpixel.shatteredpixeldungeon.effects.FloatingText.class.getFields()) {
			if (java.lang.reflect.Modifier.isStatic(f.getModifiers()) && f.getType() == int.class) {
				line("CF", f.getName(), f.getInt(null));
			}
		}
		// AntiMagic.RESISTS picks Char.damage's icon (the armor glyphs are another package)
		for (Class<?> c : com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.AntiMagic.RESISTS) {
			line("CA", c.getName().replace("com.shatteredpixel.shatteredpixeldungeon.", ""));
		}
		Dungeon.hero = new Hero();
		Dungeon.depth = 7;
		for (Class<?> c : PROCS) {
			for (int lvl : new int[] { 0, 4 }) {
				for (int seed = 1; seed <= 3; seed++) {
					Actor.clear();
					LOG.clear();
					Random.pushGenerator(seed * 7919L + lvl);
					Weapon.Enchantment e = (Weapon.Enchantment) c.getDeclaredConstructor().newInstance();
					Sword w = new Sword();
					w.level(lvl);
					TestChar a = new TestChar("A", Char.Alignment.ALLY, 12, 40);
					TestChar d = new TestChar("D", Char.Alignment.ENEMY, 300, 300);
					if (c == Kinetic.class) Buff.affect(a, Kinetic.ConservedDamage.class).setBonus(6);
					// Poison.attachTo calls CellEmitter when the target has a sprite, which throws with no
					// scene before the poison is delayed and extended: the poisoned character has none
					if (c == Venomous.class) d.sprite = null;
					for (int i = 0; i < 12; i++) {
						int dmg = 3 + i * 2;
						String ret;
						try {
							ret = Integer.toString(e.proc(w, a, d, dmg));
						} catch (NullPointerException ex) {
							ret = "EXC";
						}
						line("P", simple(c), lvl, seed, i, dmg, ret, a.HP, d.HP, buffs(a), buffs(d), String.join("|", LOG));
						LOG.clear();
					}
					line("PE", simple(c), lvl, seed, Random.Int());
					Random.popGenerator();
				}
			}
		}
		Dungeon.hero = null;
	}

	// ---------- HC, HD, HK, HG, HB: the paths that need the hero ----------

	public static class TestLevel extends Level {
		@Override
		protected boolean build() {
			return true;
		}

		@Override
		protected void createMobs() {
		}

		@Override
		protected void createItems() {
		}
	}

	// a mob that the hero always catches by surprise
	public static class TestMob extends Mob {
		@Override
		public boolean surprisedBy(Char enemy, boolean attacking) {
			return true;
		}
	}

	static Object field(Object o, String name) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field f = k.getDeclaredField(name);
				f.setAccessible(true);
				Object v = f.get(o);
				return v instanceof Float ? Float.toString((Float) v) : v;
			} catch (NoSuchFieldException e) {
				// up to the superclass
			}
		}
		throw new NoSuchFieldException(name);
	}

	static void heroCases() throws Exception {
		GLog.update.add(new Signal.Listener<String>() {
			@Override
			public boolean onSignal(String text) {
				LOG.add("glog " + text);
				return false;
			}
		});
		// Splash.at finds the cell's place through the level's width (GameScene.emitter() is null
		// headless, so nothing is drawn)
		TestLevel level = new TestLevel();
		level.setSize(8, 8);
		Dungeon.level = level;
		Dungeon.depth = 7;

		// Crystal with the hero as the attacker (no sprite: Hero.add says nothing then)
		for (int lvl : new int[] { 0, 4 }) {
			for (int seed = 1; seed <= 3; seed++) {
				Actor.clear();
				LOG.clear();
				Random.pushGenerator(seed * 104729L + lvl);
				Hero h = new Hero();
				h.pos = 9;
				Dungeon.hero = h;
				TestChar d = new TestChar("D", Char.Alignment.ENEMY, 300, 300);
				Sword w = new Sword();
				w.level(lvl);
				Crystal e = new Crystal();
				w.enchant(e);
				for (int i = 0; i < 30; i++) {
					int dmg = 3 + i * 2;
					int ret = e.proc(w, h, d, dmg);
					line("HC", lvl, seed, i, dmg, ret, field(e, "durability"), field(e, "visualDurability"), ench(w),
							h.HP, d.HP, buffs(h), buffs(d), String.join("|", LOG));
					LOG.clear();
				}
				line("HCE", lvl, seed, Random.Int());
				Random.popGenerator();
			}
		}

		// the surprise-attack damage rolls
		Field attackTarget = Hero.class.getDeclaredField("attackTarget");
		attackTarget.setAccessible(true);
		Class<?>[] rollers = { Dagger.class, Dirk.class, AssassinsBlade.class, Sword.class };
		for (Class<?> c : rollers) {
			for (int lvl : new int[] { 0, 1, 2, 3, 7 }) {
				for (Weapon.Augment a : Weapon.Augment.values()) {
					for (int str : new int[] { 10, 18 }) {
						for (int mob = 0; mob <= 1; mob++) {
							for (int seed = 1; seed <= 3; seed++) {
								Actor.clear();
								Hero h = new Hero();
								h.STR = str;
								Dungeon.hero = h;
								attackTarget.set(h, mob == 1 ? new TestMob()
										: new TestChar("D", Char.Alignment.ENEMY, 30, 30));
								MeleeWeapon w = make(c);
								w.level(lvl);
								w.augment = a;
								Random.pushGenerator(seed * 7L + lvl * 1000L + str);
								int dmg = w.damageRoll(h);
								line("HD", simple(c), lvl, a.name(), str, mob, seed, dmg, Random.Int());
								Random.popGenerator();
							}
						}
					}
				}
			}
		}

		// Kinetic's preserved damage decaying
		for (int bonus : new int[] { 1, 6, 40 }) {
			Actor.clear();
			TestChar a = new TestChar("A", Char.Alignment.ALLY, 12, 40);
			Kinetic.ConservedDamage cd = Buff.affect(a, Kinetic.ConservedDamage.class);
			cd.setBonus(bonus);
			for (int step = 0; step < 200 && a.buff(Kinetic.ConservedDamage.class) != null; step++) {
				cd.act();
				line("HK", bonus, step, field(cd, "preservedDamage"), cd.damageBonus(),
						Float.toString(cd.cooldown()), a.buff(Kinetic.ConservedDamage.class) != null);
			}
		}

		// the Duelist's weapon charge
		for (int lvl : new int[] { 1, 4, 10, 19 }) {
			for (int start = 0; start <= 1; start++) {
				for (int art = 0; art <= 1; art++) {
					Actor.clear();
					Hero h = new Hero();
					h.lvl = lvl;
					Dungeon.hero = h;
					MeleeWeapon.Charger c = Buff.affect(h, MeleeWeapon.Charger.class);
					c.charges = start;
					if (art == 1) Buff.affect(h, ArtifactRecharge.class);
					for (int step = 0; step < 60; step++) {
						c.act();
						line("HG", lvl, start, art, step, c.chargeCap(), c.charges, Float.toString(c.partialCharge),
								Float.toString(c.cooldown()));
					}
				}
			}
		}

		// beforeAbilityUsed on a Duelist, with and without Aggressive Barrier
		Method before = MeleeWeapon.class.getDeclaredMethod("beforeAbilityUsed", Hero.class, Char.class);
		before.setAccessible(true);
		String[] wieldings = { "Sword", "Sword+cleave", "Dagger" };
		int[][] charges = { { 2, 0 }, { 1, 5 }, { 0, 3 } };
		for (String wield : wieldings) {
			for (int pts = 0; pts <= 2; pts++) {
				for (int hp : new int[] { 5, 10, 11 }) {
					for (int[] ch : charges) {
						Actor.clear();
						LOG.clear();
						Hero h = new Hero();
						h.heroClass = HeroClass.DUELIST;
						if (pts > 0) {
							LinkedHashMap<Talent, Integer> tier = new LinkedHashMap<>();
							tier.put(Talent.AGGRESSIVE_BARRIER, pts);
							h.talents.add(tier);
						}
						h.HP = hp;
						h.sprite = new RecSprite("H");
						Dungeon.hero = h;
						MeleeWeapon w = wield.equals("Dagger") ? new Dagger() : new Sword();
						if (wield.equals("Sword+cleave")) Buff.affect(h, Sword.CleaveTracker.class, 5f);
						MeleeWeapon.Charger c = Buff.affect(h, MeleeWeapon.Charger.class);
						c.charges = ch[0];
						c.partialCharge = ch[1] / 10f;
						LOG.clear();
						before.invoke(w, h, null);
						line("HB", wield, pts, hp, ch[0], ch[1], c.charges, Float.toString(c.partialCharge),
								h.belongings.abilityWeapon == w, buffs(h), String.join("|", LOG));
					}
				}
			}
		}

		LOG.clear();
		Dungeon.hero = null;
		Dungeon.level = null;
	}
}
