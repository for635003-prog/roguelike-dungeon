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
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Electricity;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Adrenaline;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AllyBuff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Amok;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barkskin;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bleeding;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Burning;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Charm;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Chill;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Corrosion;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Cripple;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Daze;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Doom;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Dread;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.FlavourBuff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Frost;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Fury;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Haste;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hex;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hunger;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Invulnerability;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MagicalSleep;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Ooze;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Paralysis;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Sleep;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Slow;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Speed;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Stamina;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Terror;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Vertigo;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Vulnerable;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Weakness;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Elemental;
import com.shatteredpixel.shatteredpixeldungeon.items.BrokenSeal;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfRetribution;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfFireblast;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Grim;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Shocking;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Group;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;

import java.io.OutputStream;
import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandles;
import java.lang.invoke.MethodType;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

// Runs the original's Char (compiled unchanged from ../spd-reference by tools/oracle/levelgen) on
// characters with fixed stats and buffs, and prints one JSON object per line: the case's inputs
// and what the original did with them (results, HP, buffs in order, the sprite and log calls in
// order, the next number the seeded generator gives). tests/spec/char.spec.luau replays every
// case on the port.
//
//   bash tools/oracle/run-char.sh > tests/fixtures/char.txt
//
// The characters are a Char subclass with the stats as fields (TestChar, mirrored in the spec);
// their sprites record what Char asks of them instead of drawing. The Warrior's shield needs a
// Hero to work out its size, so those cases run Char.damage itself on a Hero, skipping Hero's
// override, through a MethodHandle.
public class CharOracle {

	static final String GAME_VERSION = "4.0.3";
	static final int GAME_VERSION_CODE = 932;

	static final int W = 7, H = 7;

	static final List<String> LOG = new ArrayList<>();
	static final StringBuilder OUT = new StringBuilder();

	static void log(String s) {
		LOG.add(s);
	}

	// ---------------- the test characters ----------------

	public static class TestChar extends Char {
		public final String tag;
		public int acu = 0, def = 0, dmgMin = 1, dmgMax = 1, drMin = 0, drMax = 0;

		public TestChar(String tag) {
			this.tag = tag;
			alignment = Alignment.ENEMY;
			HP = HT = 20;
		}

		@Override
		public String name() {
			return tag;
		}

		@Override
		public int attackSkill(Char target) {
			return acu;
		}

		@Override
		public int defenseSkill(Char enemy) {
			return def;
		}

		@Override
		public int damageRoll() {
			return Random.NormalIntRange(dmgMin, dmgMax);
		}

		@Override
		public int drRoll() {
			return super.drRoll() + Random.NormalIntRange(drMin, drMax);
		}

		public void prop(Property p) {
			properties.add(p);
		}

		public void resistTo(Class<?> c) {
			resistances.add(c);
		}

		public void immuneTo(Class<?> c) {
			immunities.add(c);
		}

		public void doSpend(float t) {
			spend(t);
		}

		public int prevPos() {
			return previousPos;
		}

		public void setPrevPos(int p) {
			previousPos = p;
		}

		public void doSpendConstant(float t) {
			spendConstant(t);
		}
	}

	// a buff that grants a resistance, so resist() reads a buff's resistances
	public static class ResistBuff extends Buff {
		{
			resistances.add(Poison.class);
		}
	}

	public static class RecSprite extends CharSprite {
		final String tag;

		public RecSprite(String tag) {
			super();
			this.tag = tag;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			log(tag + " status " + Integer.toHexString(color) + " " + icon + " " + text);
		}

		@Override
		public void die() {
			log(tag + " die");
		}

		@Override
		public void bloodBurstA(PointF from, int damage) {
			log(tag + " blood " + damage);
		}

		@Override
		public void flash() {
			log(tag + " flash");
		}

		@Override
		public void move(int from, int to) {
			log(tag + " move " + from + " " + to);
		}

		@Override
		public void place(int cell) {
			log(tag + " place " + cell);
		}

		@Override
		public void turnTo(int from, int to) {
			log(tag + " turn " + from + " " + to);
		}

		@Override
		public void add(State state) {
		}

		@Override
		public void remove(State state) {
		}

		@Override
		public void aura(int color, int nRays) {
		}

		@Override
		public void clearAura() {
		}

		@Override
		public PointF center() {
			return new PointF();
		}
	}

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

		@Override
		public void occupyCell(Char ch) {
			log("occupy " + tag(ch) + " " + ch.pos);
		}
	}

	static String tag(Char ch) {
		if (ch instanceof TestChar) return ((TestChar) ch).tag;
		if (ch == Dungeon.hero) return "H";
		return "?";
	}

	// ---------------- names the cases use ----------------

	static final Map<String, Class<?>> CLASSES = new LinkedHashMap<>();
	static {
		Class<?>[] all = { Actor.class, Char.class, Buff.class, FlavourBuff.class, Blob.class, Adrenaline.class,
				AllyBuff.class, Amok.class, Barkskin.class, Bleeding.class, Bless.class, Burning.class, Charm.class,
				Chill.class, Corrosion.class, Cripple.class, Daze.class, Doom.class, Dread.class, Frost.class,
				Fury.class, Haste.class, Hex.class, Hunger.class, Invulnerability.class, MagicalSleep.class,
				Ooze.class, Paralysis.class, Poison.class, Sleep.class, Slow.class, Speed.class, Stamina.class,
				Terror.class, Vertigo.class, Vulnerable.class, Weakness.class, ToxicGas.class, Electricity.class,
				Grim.class, Blazing.class, Shocking.class, WandOfFireblast.class, ScrollOfRetribution.class,
				Elemental.FireElemental.class, ResistBuff.class };
		for (Class<?> c : all) CLASSES.put(c.getSimpleName(), c);
	}

	@SuppressWarnings("unchecked")
	static Class<? extends Buff> buffClass(String name) {
		return (Class<? extends Buff>) CLASSES.get(name);
	}

	static Object newSource(String name, Char ch) throws Exception {
		if (name.equals("char")) return ch;
		return CLASSES.get(name).getDeclaredConstructor().newInstance();
	}

	// ---------------- output ----------------

	static String q(String s) {
		StringBuilder b = new StringBuilder("\"");
		for (char c : s.toCharArray()) {
			if (c == '"' || c == '\\') b.append('\\').append(c);
			else if (c == '\n') b.append("\\n");
			else if (c < 0x20) b.append(String.format("\\u%04x", (int) c));
			else b.append(c);
		}
		return b.append('"').toString();
	}

	static String strs(List<String> list) {
		StringBuilder b = new StringBuilder("[");
		for (int i = 0; i < list.size(); i++) {
			if (i > 0) b.append(',');
			b.append(q(list.get(i)));
		}
		return b.append(']').toString();
	}

	static String strs(String[] list) {
		return strs(java.util.Arrays.asList(list));
	}

	static String ints(int[] list) {
		StringBuilder b = new StringBuilder("[");
		for (int i = 0; i < list.length; i++) {
			if (i > 0) b.append(',');
			b.append(list[i]);
		}
		return b.append(']').toString();
	}

	static String f(float x) {
		return Double.toString((double) x);
	}

	// the buffs of a char in order: [simple class name, time, id]
	static String buffList(Char ch) {
		List<String> out = new ArrayList<>();
		for (Buff b : ch.buffs()) {
			out.add("[" + q(b.getClass().getSimpleName()) + "," + f(b.cooldown() + Actor.now()) + "," + idOf(b) + "]");
		}
		return "[" + String.join(",", out) + "]";
	}

	static Field ACTOR_ID, HIT_MISS_ICON;

	static int idOf(Actor a) {
		try {
			return ACTOR_ID.getInt(a);
		} catch (IllegalAccessException e) {
			throw new RuntimeException(e);
		}
	}

	static int hitMissIcon() {
		try {
			return HIT_MISS_ICON.getInt(null);
		} catch (IllegalAccessException e) {
			throw new RuntimeException(e);
		}
	}

	static void emit(String json) {
		OUT.append(json).append('\n');
	}

	// ---------------- the world ----------------

	static TestLevel level;
	static Hero hero;

	// 7x7, walls around; a pillar at 24 (3,3), a hole at 30 (2,4) that is avoid but not passable,
	// and 18 (4,2) passable but not open space
	static TestLevel makeLevel() {
		TestLevel l = new TestLevel();
		l.setSize(W, H);
		for (int i = 0; i < l.length(); i++) {
			int x = i % W, y = i / W;
			boolean wall = x == 0 || y == 0 || x == W - 1 || y == H - 1;
			l.map[i] = wall ? Terrain.WALL : Terrain.EMPTY;
			l.passable[i] = !wall;
			l.openSpace[i] = !wall;
		}
		l.passable[24] = false;
		l.openSpace[24] = false;
		l.passable[30] = false;
		l.avoid[30] = true;
		l.openSpace[30] = false;
		l.openSpace[18] = false;
		return l;
	}

	static String flags(boolean[] a) {
		StringBuilder b = new StringBuilder();
		for (boolean x : a) b.append(x ? '1' : '0');
		return b.toString();
	}

	static void reset(int... fov) {
		Actor.clear();
		Actor.resetNextID();
		java.util.Arrays.fill(level.heroFOV, false);
		for (int c : fov) level.heroFOV[c] = true;
		Dungeon.hero = hero;
		LOG.clear();
	}

	static TestChar make(String tag, int pos) {
		TestChar c = new TestChar(tag);
		c.pos = pos;
		c.sprite = new RecSprite(tag);
		return c;
	}

	// Buff.affect(ch, cl, duration) for a FlavourBuff, Buff.affect(ch, cl) for any other buff
	@SuppressWarnings("unchecked")
	static Buff affect(Char ch, String name, float duration) {
		Class<? extends Buff> cl = buffClass(name);
		if (FlavourBuff.class.isAssignableFrom(cl)) {
			return Buff.affect(ch, (Class<FlavourBuff>) (Class<?>) cl, duration);
		} else {
			return Buff.affect(ch, cl);
		}
	}

	static void addBuffs(Char ch, String[] names, float duration) {
		for (String n : names) affect(ch, n, duration);
	}

	static int next() {
		int n = Random.Int(1000000);
		Random.popGenerator();
		return n;
	}

	// ---------------- cases ----------------

	static final String[][] HIT_BUFFS = { {}, { "Bless" }, { "Hex" }, { "Daze" }, { "Bless", "Hex" },
			{ "Hex", "Daze" } };

	static void hitCases() {
		int[] acus = { 4, 9, 15, 30 };
		int[] defs = { 0, 2, 7, 18 };
		float[] accs = { 1f, 2f, 0.5f };
		for (int i = 0; i < 180; i++) {
			reset();
			long seed = 1000 + i;
			int acu = acus[i % 4], def = defs[(i / 4) % 4];
			if (i >= 160 && i < 170) {
				// no accuracy against no evasion: both rolls are 0, and a tie hits
				acu = 0;
				def = (i % 2 == 0) ? 0 : 3;
			} else if (i >= 170) {
				// infinite accuracy and evasion
				acu = (i % 2 == 0) ? Char.INFINITE_ACCURACY : 10;
				def = (i % 3 == 0) ? Char.INFINITE_EVASION : 5;
			}
			String[] ab = HIT_BUFFS[(i / 16) % 6];
			String[] db = HIT_BUFFS[(i / 3 + i / 7) % 6];
			float acc = accs[i % 3];
			String form = (i % 5 == 2) ? "magic" : "acc";
			boolean magic = (i % 10) < 5;
			int inv = (i % 11 == 0) ? 1 : 0;
			int para = (i % 13 == 5) ? 1 : 0;

			TestChar a = make("A", 16), d = make("D", 17);
			a.acu = acu;
			d.def = def;
			a.invisible = inv;
			d.paralysed = para;
			addBuffs(a, ab, 10f);
			addBuffs(d, db, 10f);
			LOG.clear();

			Random.pushGenerator(seed);
			boolean res = form.equals("magic") ? Char.hit(a, d, magic) : Char.hit(a, d, acc, false);
			int icon = hitMissIcon();
			// the icon hit() leaves is shown by the next damage the defender takes
			d.damage(0, a);
			int n = next();
			emit("{\"kind\":\"hit\",\"seed\":" + seed + ",\"acu\":" + acu + ",\"def\":" + def + ",\"ab\":"
					+ strs(ab) + ",\"db\":" + strs(db) + ",\"form\":" + q(form) + ",\"acc\":" + f(acc)
					+ ",\"magic\":" + magic + ",\"inv\":" + inv + ",\"para\":" + para + ",\"res\":" + res
					+ ",\"icon\":" + icon + ",\"log\":" + strs(LOG) + ",\"next\":" + n + "}");
		}
	}

	static void attackCases() {
		int[] acus = { 8, 12, 25 };
		int[][] dmgs = { { 1, 4 }, { 2, 8 }, { 5, 12 } };
		int[] defs = { 2, 5, 10 };
		int[][] drs = { { 0, 0 }, { 0, 1 }, { 1, 3 } };
		int[] hps = { 8, 20, 3 };
		String[][] aBuffs = { {}, { "Fury" }, { "Weakness" }, { "Fury", "Weakness" } };
		float[] multis = { 1f, 1.5f, 0.75f };
		float[] bonuses = { 0f, 0f, 2f };
		float[] accs = { 1f, 1f, 2f };
		for (int i = 0; i < 150; i++) {
			long seed = 2000 + i;
			int acu = acus[i % 3];
			int[] dmg = dmgs[(i / 3) % 3];
			boolean ally = (i / 9) % 2 == 1;
			int def = defs[(i / 2) % 3];
			int[] dr = drs[(i / 5) % 3];
			int hp = hps[(i / 7) % 3];
			int bark = (i % 10 == 3) ? 2 : 0;
			String[] ab = aBuffs[(i / 4) % 4];
			String[] db = (i % 17 == 4) ? new String[] { "Invulnerability" }
					: (i % 3 == 1) ? new String[] { "Vulnerable" } : new String[] {};
			float multi = multis[(i / 6) % 3];
			float bonus = bonuses[(i / 8) % 3];
			float acc = accs[(i / 12) % 3];
			boolean visible = i % 4 != 1;
			boolean object = i % 19 == 7;
			boolean oneArg = i % 5 == 0;
			if (oneArg) {
				multi = 1f;
				bonus = 0f;
				acc = 1f;
			}

			if (visible) reset(16);
			else reset();
			TestChar a = make("A", 16), d = make("D", 17);
			a.acu = acu;
			a.dmgMin = dmg[0];
			a.dmgMax = dmg[1];
			if (ally) a.alignment = Char.Alignment.ALLY;
			d.def = def;
			d.drMin = dr[0];
			d.drMax = dr[1];
			d.HP = hp;
			if (object) d.prop(Char.Property.OBJECT);
			Actor.add(a);
			Actor.add(d);
			addBuffs(a, ab, 10f);
			addBuffs(d, db, 10f);
			if (bark > 0) Buff.affect(d, Barkskin.class).set(bark, 10);
			LOG.clear();

			Random.pushGenerator(seed);
			boolean res = oneArg ? a.attack(d) : a.attack(d, multi, bonus, acc);
			int hpAfter = d.HP;
			boolean alive = d.isAlive();
			boolean inActor = Actor.chars().contains(d);
			String dBuffs = buffList(d);
			int n = next();
			emit("{\"kind\":\"attack\",\"seed\":" + seed + ",\"acu\":" + acu + ",\"dmg\":" + ints(dmg)
					+ ",\"ally\":" + ally + ",\"def\":" + def + ",\"dr\":" + ints(dr) + ",\"hp\":" + hp
					+ ",\"bark\":" + bark + ",\"ab\":" + strs(ab) + ",\"db\":" + strs(db) + ",\"multi\":"
					+ f(multi) + ",\"bonus\":" + f(bonus) + ",\"acc\":" + f(acc) + ",\"visible\":" + visible
					+ ",\"object\":" + object + ",\"oneArg\":" + oneArg + ",\"res\":" + res + ",\"hpAfter\":"
					+ hpAfter + ",\"alive\":" + alive + ",\"inActor\":" + inActor + ",\"buffs\":" + dBuffs
					+ ",\"log\":" + strs(LOG) + ",\"next\":" + n + "}");
		}
	}

	static void damageCases() throws Exception {
		String[] srcs = { "char", "Poison", "Burning", "Bleeding", "ToxicGas", "Corrosion", "Electricity", "Hunger",
				"Ooze", "Chill", "Grim", "Frost", "WandOfFireblast" };
		String[][] props = { {}, { "INORGANIC" }, { "FIERY" }, { "ACIDIC" }, { "ELECTRIC" }, { "BOSS" },
				{ "INORGANIC", "FIERY" }, { "STATIC" } };
		String[][] resists = { {}, { "Buff" }, { "Poison", "Buff" }, { "Blob" } };
		String[][] immunes = { {}, { "Burning" }, { "Buff" } };
		String[][] buffs = { {}, { "Doom" }, { "Terror" }, { "Charm" }, { "Frost" }, { "MagicalSleep" },
				{ "Doom", "Terror" }, { "Dread" } };
		int[] dmgs = { 7, 12, 1, 30 };
		int[] hps = { 20, 5 };
		float[] durations = { 3f, 8f };
		for (int i = 0; i < 208; i++) {
			long seed = 3000 + i;
			String src = srcs[i % srcs.length];
			String[] pr = props[(i / 3) % props.length];
			String[] rs = resists[(i / 5) % resists.length];
			String[] im = immunes[(i / 11) % immunes.length];
			String[] bf = buffs[(i / 2) % buffs.length];
			int dmg = dmgs[(i / 4) % dmgs.length];
			int hp = hps[(i / 13) % hps.length];
			float dur = durations[(i / 7) % durations.length];

			reset();
			TestChar t = make("T", 17);
			TestChar s = make("S", 16);
			t.HP = hp;
			for (String p : pr) t.prop(Char.Property.valueOf(p));
			for (String r : rs) t.resistTo(CLASSES.get(r));
			for (String m : im) t.immuneTo(CLASSES.get(m));
			Actor.add(t);
			addBuffs(t, bf, dur);
			LOG.clear();
			Object source = newSource(src, s);

			Random.pushGenerator(seed);
			t.damage(dmg, source);
			int hpAfter = t.HP;
			boolean alive = t.isAlive();
			String tBuffs = buffList(t);
			int n = next();
			emit("{\"kind\":\"damage\",\"seed\":" + seed + ",\"src\":" + q(src) + ",\"props\":" + strs(pr)
					+ ",\"resists\":" + strs(rs) + ",\"immunes\":" + strs(im) + ",\"buffs\":" + strs(bf)
					+ ",\"dur\":" + f(dur) + ",\"dmg\":" + dmg + ",\"hp\":" + hp + ",\"hpAfter\":" + hpAfter
					+ ",\"alive\":" + alive + ",\"buffsAfter\":" + tBuffs + ",\"log\":" + strs(LOG)
					+ ",\"next\":" + n + "}");
		}
	}

	// the Warrior's shield: Char.damage on a Hero wearing cloth armour with the broken seal
	static void shieldCases() throws Throwable {
		MethodHandle charDamage = MethodHandles.privateLookupIn(Hero.class, MethodHandles.lookup()).findSpecial(
				Char.class, "damage", MethodType.methodType(void.class, int.class, Object.class), Hero.class);
		int[][] hpHt = { { 20, 20 }, { 12, 20 }, { 10, 20 }, { 9, 20 }, { 15, 30 }, { 16, 30 }, { 30, 30 } };
		int[] dmgs = { 3, 6, 11, 1 };
		String[] pre = { "fresh", "cooling", "negative", "shielded" };
		for (int i = 0; i < 56; i++) {
			long seed = 4000 + i;
			int hp = hpHt[i % hpHt.length][0], ht = hpHt[i % hpHt.length][1];
			// never lethal: a dead hero runs Hero.die, which is not Char's
			int dmg = Math.min(dmgs[(i / 7) % dmgs.length], hp - 1);
			String precondition = pre[(i / 3) % pre.length];
			String src = (i % 9 == 4) ? "Hunger" : "char";

			reset();
			Hero h = new Hero();
			h.heroClass = HeroClass.WARRIOR;
			h.pos = 24;
			h.sprite = new RecSprite("H");
			Dungeon.hero = h;
			ClothArmor armor = new ClothArmor();
			h.belongings.armor = armor;
			armor.affixSeal(new BrokenSeal());
			BrokenSeal.WarriorShield ws = h.buff(BrokenSeal.WarriorShield.class);
			h.HT = ht;
			h.HP = hp;
			int maxShield = ws.maxShield();
			switch (precondition) {
				case "cooling":
					ws.activate();
					ws.decShield(ws.shielding());
					break;
				case "negative":
					ws.reduceCooldown(1.5f);
					break;
				case "shielded":
					ws.activate();
					ws.reduceCooldown(1f);
					break;
			}
			int shieldBefore = h.shielding();
			TestChar s = make("S", 16);
			LOG.clear();
			Object source = newSource(src, s);

			Random.pushGenerator(seed);
			charDamage.invoke(h, dmg, source);
			int hpAfter = h.HP;
			int shieldAfter = h.shielding();
			boolean cooling = ws.coolingDown();
			int n = next();
			emit("{\"kind\":\"shield\",\"seed\":" + seed + ",\"hp\":" + hp + ",\"ht\":" + ht + ",\"dmg\":" + dmg
					+ ",\"pre\":" + q(precondition) + ",\"src\":" + q(src) + ",\"maxShield\":" + maxShield
					+ ",\"shieldBefore\":" + shieldBefore + ",\"hpAfter\":" + hpAfter + ",\"shieldAfter\":"
					+ shieldAfter + ",\"cooling\":" + cooling + ",\"log\":" + strs(LOG) + ",\"next\":" + n + "}");
		}
		Dungeon.hero = hero;
	}

	static void resistCases() {
		String[] queries = { "Buff", "FlavourBuff", "Actor", "Blob", "Poison", "Burning", "Bleeding", "ToxicGas",
				"Corrosion", "Ooze", "Electricity", "Grim", "Blazing", "Shocking", "WandOfFireblast", "FireElemental",
				"ScrollOfRetribution", "Dread", "Terror", "Paralysis", "Frost", "Chill", "Slow", "Speed", "Vertigo",
				"Sleep", "Amok", "Charm", "AllyBuff", "Doom", "Hunger" };
		String[][] props = { {}, { "BOSS" }, { "MINIBOSS" }, { "INORGANIC" }, { "FIERY" }, { "ICY" }, { "ACIDIC" },
				{ "ELECTRIC" }, { "IMMOVABLE" }, { "STATIC" }, { "BOSS", "FIERY", "ICY" }, { "LARGE", "UNDEAD" } };
		String[][] resists = { {}, { "Buff" }, { "Poison", "Buff" }, { "FlavourBuff", "Chill" } };
		String[][] immunes = { {}, { "Blob" }, { "FlavourBuff" } };
		String[][] buffs = { {}, { "Dread" }, { "Frost" }, { "Invulnerability" }, { "ResistBuff" },
				{ "ResistBuff", "Dread" } };
		for (int i = 0; i < 48; i++) {
			String[] pr = props[i % props.length];
			String[] rs = resists[(i / 3) % resists.length];
			String[] im = immunes[(i / 4) % immunes.length];
			String[] bf = buffs[(i / 2) % buffs.length];
			reset();
			TestChar t = make("T", 17);
			for (String p : pr) t.prop(Char.Property.valueOf(p));
			for (String r : rs) t.resistTo(CLASSES.get(r));
			for (String m : im) t.immuneTo(CLASSES.get(m));
			addBuffs(t, bf, 5f);
			List<String> res = new ArrayList<>();
			for (String qn : queries) {
				Class<?> c = CLASSES.get(qn);
				res.add("[" + q(qn) + "," + f(t.resist(c)) + "," + t.isImmune(c) + "]");
			}
			emit("{\"kind\":\"resist\",\"props\":" + strs(pr) + ",\"resists\":" + strs(rs) + ",\"immunes\":"
					+ strs(im) + ",\"buffs\":" + strs(bf) + ",\"buffsAfter\":" + buffList(t) + ",\"results\":["
					+ String.join(",", res) + "]}");
		}
	}

	// attach, detach, save and restore in order
	static void buffCases() {
		for (int i = 0; i < 2; i++) {
			reset();
			TestChar c = make("C", 10);
			c.HP = 13;
			c.setPrevPos(9);
			if (i == 0) Actor.add(c);
			Buff.affect(c, Bless.class, 5f);
			Buff.affect(c, Hex.class, 3f);
			Buff.append(c, Bless.class, 2f);
			Buff.affect(c, Bless.class, 4f);
			Buff.prolong(c, Daze.class, 6f);
			Buff.affect(c, Fury.class);
			c.buff(Hex.class).detach();
			Buff.affect(c, Hex.class, 7f);
			Buff.detach(c, Daze.class);
			Buff.append(c, Doom.class);
			c.remove(Doom.class);
			Buff.affect(c, Weakness.class, 2.5f);
			String order = buffList(c);
			boolean exactFlavour = c.buff(FlavourBuff.class) != null;
			int flavours = c.buffs(FlavourBuff.class).size();
			int blesses = c.buffs(Bless.class).size();
			int all = c.buffs(Buff.class).size();
			c.doSpendConstant(1.5f);

			Bundle b = new Bundle();
			c.storeInBundle(b);
			List<String> saved = new ArrayList<>();
			for (Bundle e : b.getBundleArray("buffs")) {
				saved.add("[" + q(e.getString("__className")) + "," + f(e.getFloat("time")) + "," + e.getInt("id") + "]");
			}
			String fields = "\"pos\":" + b.getInt("pos") + ",\"prev_pos\":" + b.getInt("prev_pos") + ",\"HP\":"
					+ b.getInt("HP") + ",\"HT\":" + b.getInt("HT") + ",\"time\":" + f(b.getFloat("time")) + ",\"id\":"
					+ b.getInt("id");
			List<String> log1 = new ArrayList<>(LOG);
			LOG.clear();

			TestChar r = new TestChar("R");
			r.restoreFromBundle(b);
			emit("{\"kind\":\"buffs\",\"inActor\":" + (i == 0) + ",\"order\":" + order + ",\"exactFlavour\":"
					+ exactFlavour + ",\"flavours\":" + flavours + ",\"blesses\":" + blesses + ",\"all\":" + all
					+ ",\"saved\":{" + fields + ",\"buffs\":[" + String.join(",", saved) + "]},\"restored\":" + buffList(r)
					+ ",\"restoredPos\":" + r.pos + ",\"restoredPrev\":" + r.prevPos() + ",\"restoredHP\":" + r.HP
					+ ",\"restoredTime\":" + f(r.cooldown()) + ",\"restoredId\":" + r.id() + ",\"log\":" + strs(log1)
					+ ",\"restoreLog\":" + strs(LOG) + "}");
		}
	}

	static void speedCases() {
		String[] speedBuffs = { "Cripple", "Stamina", "Adrenaline", "Haste", "Dread" };
		for (int mask = 0; mask < 32; mask++) {
			reset();
			TestChar c = make("C", 10);
			List<String> names = new ArrayList<>();
			for (int k = 0; k < 5; k++) if ((mask & (1 << k)) != 0) names.add(speedBuffs[k]);
			addBuffs(c, names.toArray(new String[0]), 10f);
			emit("{\"kind\":\"speed\",\"buffs\":" + strs(names) + ",\"speed\":" + f(c.speed()) + "}");
		}
		float[] spends = { 1f, 0.7f, 3f };
		float[] chills = { 2f, 7f };
		for (int i = 0; i < 48; i++) {
			reset();
			TestChar c = make("C", 10);
			List<String> names = new ArrayList<>();
			if ((i & 1) != 0) names.add("Slow");
			if ((i & 2) != 0) names.add("Chill");
			if ((i & 4) != 0) names.add("Speed");
			float chill = chills[(i / 8) % 2];
			float t = spends[(i / 16) % 3];
			for (String n : names) affect(c, n, n.equals("Chill") ? chill : 10f);
			c.doSpend(t);
			emit("{\"kind\":\"spend\",\"buffs\":" + strs(names) + ",\"chill\":" + f(chill) + ",\"spend\":" + f(t)
					+ ",\"time\":" + f(c.cooldown()) + "}");
		}
	}

	static void moveCases() {
		int[] steps = { 18, 10, 23, 31, 25, 24 };
		for (int i = 0; i < 48; i++) {
			long seed = 5000 + i;
			int step = steps[i % steps.length];
			boolean vertigo = (i / 6) % 2 == 1;
			boolean travelling = (i / 12) % 4 != 3;
			boolean large = (i / 12) % 4 == 2;
			boolean seen = i % 3 != 0;
			if (seen) reset(17, 18, 23, 10);
			else reset();
			TestChar m = make("M", 17);
			TestChar blocker = make("B", 11);
			Actor.add(m);
			Actor.add(blocker);
			if (vertigo) Buff.affect(m, Vertigo.class, 5f);
			if (large) m.prop(Char.Property.LARGE);
			LOG.clear();

			Random.pushGenerator(seed);
			if (travelling) m.move(step);
			else m.move(step, false);
			int n = next();
			emit("{\"kind\":\"move\",\"seed\":" + seed + ",\"step\":" + step + ",\"vertigo\":" + vertigo
					+ ",\"travelling\":" + travelling + ",\"large\":" + large + ",\"seen\":" + seen + ",\"pos\":" + m.pos
					+ ",\"prev\":" + m.prevPos() + ",\"visible\":" + m.sprite.visible + ",\"log\":" + strs(LOG)
					+ ",\"next\":" + n + "}");
		}
	}

	static void interactCases() {
		int[][] places = { { 17, 16 }, { 17, 18 }, { 16, 23 }, { 30, 31 }, { 17, 10 } };
		for (int i = 0; i < 60; i++) {
			int apos = places[i % places.length][0], cpos = places[i % places.length][1];
			String cond = new String[] { "none", "none", "paralysed", "rooted", "vertigoA", "vertigoC", "immovable",
					"largeA", "largeC", "flying", "haste", "none" }[(i / 5) % 12];
			boolean parent = i % 2 == 0;
			// a Visual is visible only inside a camera: one at 0,0 holds the sprite, which is at 0,0
			boolean camera = (i / 2) % 2 == 0;
			boolean seen = i % 3 != 1;
			if (seen) reset(apos);
			else reset();
			TestChar a = make("A", apos), c = make("C", cpos);
			Actor.add(a);
			Actor.add(c);
			if (parent) a.sprite.parent = new Group();
			if (camera) a.sprite.camera = new Camera(0, 0, 100, 100, 1);
			switch (cond) {
				case "paralysed":
					a.paralysed = 1;
					break;
				case "rooted":
					c.rooted = true;
					break;
				case "vertigoA":
					Buff.affect(a, Vertigo.class, 5f);
					break;
				case "vertigoC":
					Buff.affect(c, Vertigo.class, 5f);
					break;
				case "immovable":
					c.prop(Char.Property.IMMOVABLE);
					break;
				case "largeA":
					a.prop(Char.Property.LARGE);
					break;
				case "largeC":
					c.prop(Char.Property.LARGE);
					break;
				case "flying":
					c.flying = true;
					break;
				case "haste":
					Buff.affect(c, Haste.class, 5f);
					break;
			}
			LOG.clear();
			boolean ret = a.interact(c);
			emit("{\"kind\":\"interact\",\"apos\":" + apos + ",\"cpos\":" + cpos + ",\"cond\":" + q(cond)
					+ ",\"parent\":" + parent + ",\"camera\":" + camera + ",\"seen\":" + seen + ",\"ret\":" + ret + ",\"aposAfter\":" + a.pos
					+ ",\"cposAfter\":" + c.pos + ",\"aprev\":" + a.prevPos() + ",\"cprev\":" + c.prevPos()
					+ ",\"ctime\":" + f(c.cooldown()) + ",\"log\":" + strs(LOG) + "}");
		}
	}

	static void dieCases() {
		for (int i = 0; i < 4; i++) {
			reset();
			TestChar v = make("V", 17), x = make("X", 10), y = make("Y", 11), z = make("Z", 12);
			Actor.add(v);
			Actor.add(x);
			Actor.add(y);
			Actor.add(z);
			Buff.affect(v, Bless.class, 5f);
			Buff.affect(v, Doom.class);
			Buff.affect(x, Charm.class, 5f).object = v.id();
			Buff.affect(y, Terror.class, 5f).object = v.id();
			Buff.affect(z, Terror.class, 5f).object = y.id();
			Buff.affect(z, Dread.class).object = (i % 2 == 0) ? v.id() : x.id();
			LOG.clear();
			Object src = (i < 2) ? (Object) make("K", 16) : Chasm.class;
			v.die(src);
			emit("{\"kind\":\"die\",\"src\":" + q(i < 2 ? "char" : "Chasm") + ",\"dreadOnV\":" + (i % 2 == 0)
					+ ",\"hp\":" + v.HP + ",\"inActor\":" + Actor.chars().contains(v) + ",\"v\":" + buffList(v)
					+ ",\"x\":" + buffList(x) + ",\"y\":" + buffList(y) + ",\"z\":" + buffList(z) + ",\"log\":"
					+ strs(LOG) + "}");
		}
	}

	// ---------------- main ----------------

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("char-oracle-profile");
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = GAME_VERSION;
			Game.versionCode = GAME_VERSION_CODE;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			// the port has the English text only; without this the system's language is used
			SPDSettings.language(Languages.ENGLISH);

			ACTOR_ID = Actor.class.getDeclaredField("id");
			ACTOR_ID.setAccessible(true);
			HIT_MISS_ICON = Char.class.getDeclaredField("hitMissIcon");
			HIT_MISS_ICON.setAccessible(true);

			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					log("glog " + text);
					return false;
				}
			});

			level = makeLevel();
			Dungeon.level = level;
			hero = new Hero();
			hero.heroClass = HeroClass.WARRIOR;
			hero.pos = 24;
			Dungeon.hero = hero;

			emit("{\"kind\":\"level\",\"width\":" + W + ",\"height\":" + H + ",\"passable\":" + q(flags(level.passable))
					+ ",\"avoid\":" + q(flags(level.avoid)) + ",\"openSpace\":" + q(flags(level.openSpace))
					+ ",\"heroPos\":" + hero.pos + "}");
			hitCases();
			attackCases();
			damageCases();
			shieldCases();
			resistCases();
			buffCases();
			speedCases();
			moveCases();
			interactCases();
			dieCases();

			OutputStream o = System.out;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		} finally {
			deleteTree(profile);
		}
		// the headless application's loop thread is not a daemon
		System.exit(code);
	}

	static void deleteTree(Path p) {
		try {
			if (java.nio.file.Files.isDirectory(p)) {
				try (java.util.stream.Stream<Path> s = java.nio.file.Files.list(p)) {
					s.forEach(CharOracle::deleteTree);
				}
			}
			java.nio.file.Files.deleteIfExists(p);
		} catch (java.io.IOException e) {
			// a temporary profile left behind does no harm
		}
	}
}
