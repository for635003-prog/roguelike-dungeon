import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ArtifactRecharge;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bleeding;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Combo;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Levitation;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MonkEnergy;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.PhysicalEmpower;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Recharging;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Belongings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.BrokenSeal;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfIdentify;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.Chasm;
import com.shatteredpixel.shatteredpixeldungeon.scenes.CellSelector;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;
import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;

// Prints what the original's Hero, HeroClass, HeroSubClass, Belongings, Talent and BrokenSeal give,
// for tests/spec/hero.spec.luau, which makes the same calls on the port:
//   bash tools/oracle/run-hero.sh > tests/fixtures/hero.txt
// The original is the one tools/oracle/run-levelgen.sh builds headless from ../spd-reference,
// unchanged, set up as DungeonOracle sets it up (a headless application, an empty profile, a new
// game started by Dungeon.init). Text that can hold spaces is printed as the hex of its UTF-8 bytes
// ("-" when empty); floats as Float.toString. The hero has no sprite after Dungeon.init; where a
// case needs one (Hearty Meal's heal, a level-up's messages) it gets a CharSprite that is not
// visible, so it shows nothing, as no scene is up. Hero.speed() casts the sprite to HeroSprite,
// which loads textures, so no case calls it.
public class HeroOracle {

	static final StringBuilder out = new StringBuilder();

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) out.append(' ');
			out.append(parts[i]);
		}
		out.append('\n');
	}

	static String hex(String s) {
		if (s == null) return "null";
		if (s.isEmpty()) return "-";
		StringBuilder b = new StringBuilder();
		for (byte x : s.getBytes(StandardCharsets.UTF_8)) b.append(String.format("%02x", x & 0xFF));
		return b.toString();
	}

	static final Field ATTACK_SKILL;
	static final Field DEFENSE_SKILL;
	static {
		try {
			ATTACK_SKILL = Hero.class.getDeclaredField("attackSkill");
			ATTACK_SKILL.setAccessible(true);
			DEFENSE_SKILL = Hero.class.getDeclaredField("defenseSkill");
			DEFENSE_SKILL.setAccessible(true);
		} catch (ReflectiveOperationException e) {
			throw new ExceptionInInitializerError(e);
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("hero-profile");
		int code = 0;
		try {
			run(profile);
			OutputStream o = System.out;
			o.write(out.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		} finally {
			deleteTree(profile);
		}
		System.exit(code);
	}

	static void deleteTree(Path p) throws java.io.IOException {
		if (!java.nio.file.Files.exists(p)) return;
		try (java.util.stream.Stream<Path> s = java.nio.file.Files.walk(p)) {
			s.sorted(java.util.Comparator.reverseOrder()).forEach(q -> q.toFile().delete());
		}
	}

	static void run(Path profile) throws Exception {
		java.util.Locale.setDefault(java.util.Locale.ENGLISH);
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());
		Game.version = "4.0.3";
		Game.versionCode = 932;
		String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);

		line("# HeroOracle: Shattered Pixel Dungeon 4.0.3 headless, JDK", System.getProperty("java.version"));

		GamesInProgress.selectedClass = null;
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Badges.loadGlobal();
		Journal.loadGlobal();

		for (HeroClass cls : HeroClass.values()) {
			init(cls, 1);
			kit(cls.name());
		}
		init(HeroClass.WARRIOR, 5429503678975L);
		kit("WARRIOR_2");

		classes();
		talents();
		levelling();
		combat();
		belongings();
		roundTrip();
		seal();
		// last: it sets a game object and a cell selector the cases above run without
		world();
	}

	// a new game, as DungeonOracle starts one
	static void init(HeroClass cls, long seed) {
		GamesInProgress.selectedClass = cls;
		GamesInProgress.randomizedClass = false;
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Dungeon.customSeedText = "";
		Dungeon.seed = seed;
		Actor.fixTime();
		Mob.clearHeldAllies();
		Dungeon.init();
	}

	static String heroBundle(Hero h) {
		Bundle b = new Bundle();
		b.put("hero", h);
		return b.toString();
	}

	static String items(Hero h) {
		StringBuilder b = new StringBuilder();
		for (Item i : h.belongings) {
			if (b.length() > 0) b.append(',');
			b.append(i.getClass().getSimpleName()).append(':').append(i.quantity());
		}
		return b.length() == 0 ? "-" : b.toString();
	}

	static String stats(Hero h) throws Exception {
		return h.STR() + " " + h.HT + " " + h.HP + " " + h.lvl + " " + h.exp + " " + ATTACK_SKILL.getInt(h) + " "
				+ DEFENSE_SKILL.getInt(h) + " " + h.maxExp() + " " + h.talentPointsAvailable(1) + " "
				+ h.talentPointsAvailable(2) + " " + h.talentPointsAvailable(3) + " " + h.talentPointsAvailable(4)
				+ " " + h.tier();
	}

	// what Dungeon.init left: the hero's bundle, its items in Belongings' order, the quickslots, the
	// known potion and scroll types, the stats
	static void kit(String tag) throws Exception {
		Hero h = Dungeon.hero;
		line("HERO", tag, heroBundle(h));
		line("ITEMS", tag, items(h));
		Bundle q = new Bundle();
		Dungeon.quickslot.storePlaceholders(q);
		line("QUICK", tag, q.toString());
		Bundle k = new Bundle();
		Scroll.save(k);
		Potion.save(k);
		StringBuilder known = new StringBuilder();
		for (String key : k.getKeys()) {
			if (key.endsWith("_known") && k.getBoolean(key)) {
				if (known.length() > 0) known.append(',');
				known.append(key);
			}
		}
		line("KNOWN", tag, known.length() == 0 ? "-" : known.toString());
		line("STATS", tag, stats(h), hex(h.className()), hex(h.name()));
		GamesInProgress.Info info = new GamesInProgress.Info();
		Bundle hb = new Bundle();
		h.storeInBundle(hb);
		Hero.preview(info, hb);
		line("PREVIEW", tag, info.level, info.str, info.strBonus, info.exp, info.hp, info.ht, info.shld,
				info.heroClass, info.subClass, info.armorTier);
	}

	// ---- HeroClass and HeroSubClass: text, sprites, subclasses, badges ----

	static void classes() {
		for (HeroClass c : HeroClass.values()) {
			StringBuilder subs = new StringBuilder();
			for (HeroSubClass s : c.subClasses()) {
				if (subs.length() > 0) subs.append(',');
				subs.append(s.name());
			}
			line("HC", c.name(), c.ordinal(), hex(c.title()), hex(c.desc()), hex(c.shortDesc()), hex(c.unlockMsg()),
					c.spritesheet(), c.splashArt(), subs, c.masteryBadge(), c.isUnlocked());
		}
		for (HeroSubClass s : HeroSubClass.values()) {
			// BATTLEMAGE's desc asks Game.scene(), and no Game instance runs headless
			String desc = s == HeroSubClass.BATTLEMAGE ? "x" : hex(s.desc());
			line("HS", s.name(), s.ordinal(), hex(s.title()), hex(s.shortDesc()), desc, s.icon());
		}
	}

	// ---- Talent ----

	static String tiers(ArrayList<LinkedHashMap<Talent, Integer>> talents) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < talents.size(); i++) {
			if (i > 0) b.append('|');
			StringBuilder t = new StringBuilder();
			for (Talent x : talents.get(i).keySet()) {
				if (t.length() > 0) t.append(',');
				t.append(x.name()).append(':').append(talents.get(i).get(x));
			}
			b.append(t.length() == 0 ? "-" : t.toString());
		}
		return b.toString();
	}

	static String tier1(Hero h) {
		return h.pointsInTalent(Talent.HEARTY_MEAL) + "," + h.pointsInTalent(Talent.VETERANS_INTUITION) + ","
				+ h.pointsInTalent(Talent.PROVOKED_ANGER) + "," + h.pointsInTalent(Talent.IRON_WILL);
	}

	static void talents() throws Exception {
		StringBuilder th = new StringBuilder();
		for (int t : Talent.tierLevelThresholds) th.append(th.length() > 0 ? "," : "").append(t);
		line("THRESHOLDS", th, Talent.MAX_TALENT_TIERS);

		// Dungeon.hero is the Warrior of the last init: HEROIC_ENERGY's icon is the Warrior's
		for (Talent t : Talent.values()) {
			line("T", t.name(), t.ordinal(), t.icon(), t.maxPoints(), hex(t.title()), hex(t.desc()), hex(t.desc(true)));
		}
		for (HeroClass c : HeroClass.values()) {
			ArrayList<LinkedHashMap<Talent, Integer>> talents = new ArrayList<>();
			Talent.initClassTalents(c, talents);
			line("CT", c.name(), tiers(talents));
		}
		for (HeroSubClass s : HeroSubClass.values()) {
			ArrayList<LinkedHashMap<Talent, Integer>> talents = new ArrayList<>();
			Talent.initSubclassTalents(s, talents);
			line("ST", s.name(), talents.isEmpty() ? "-" : tiers(talents));
		}

		// points per tier at every level, without and with a subclass
		Hero h = new Hero();
		h.heroClass = HeroClass.WARRIOR;
		Talent.initClassTalents(h);
		for (int lvl = 1; lvl <= 30; lvl++) {
			h.lvl = lvl;
			line("AVAIL", "NONE", lvl, h.talentPointsAvailable(1), h.talentPointsAvailable(2),
					h.talentPointsAvailable(3), h.talentPointsAvailable(4), h.bonusTalentPoints(1));
		}
		h.subClass = HeroSubClass.BERSERKER;
		Talent.initSubclassTalents(h);
		line("SUBTIERS", tiers(h.talents));
		for (int lvl = 1; lvl <= 30; lvl++) {
			h.lvl = lvl;
			line("AVAIL", "BERSERKER", lvl, h.talentPointsAvailable(1), h.talentPointsAvailable(2),
					h.talentPointsAvailable(3), h.talentPointsAvailable(4), h.bonusTalentPoints(3));
		}

		// upgrades on the Warrior of a new game; Veteran's Intuition at 2 identifies the worn armor
		init(HeroClass.WARRIOR, 1);
		h = Dungeon.hero;
		h.lvl = 6;
		h.belongings.armor = new ClothArmor();
		Talent[] ups = { Talent.HEARTY_MEAL, Talent.IRON_WILL, Talent.HEARTY_MEAL, Talent.VETERANS_INTUITION,
				Talent.VETERANS_INTUITION, Talent.PROVOKED_ANGER };
		for (Talent t : ups) {
			h.upgradeTalent(t);
			line("UP", t.name(), tier1(h), h.talentPointsSpent(1), h.talentPointsAvailable(1),
					h.talentPointsSpent(2), h.belongings.armor.isIdentified());
		}
		Bundle tb = new Bundle();
		Talent.storeTalentsInBundle(tb, h);
		line("TB", tb.toString());
		Hero r = new Hero();
		r.heroClass = HeroClass.WARRIOR;
		Talent.restoreTalentsFromBundle(tb, r);
		line("TR", tiers(r.talents));

		// identification speed: Veteran's Intuition at 0, 1, 2
		Item[] items = { new ClothArmor(), new WornShortsword(), new ThrowingStone(), new Food() };
		for (int pts = 0; pts <= 2; pts++) {
			h.talents.get(0).put(Talent.VETERANS_INTUITION, pts);
			StringBuilder f = new StringBuilder();
			for (Item i : items) f.append(f.length() > 0 ? "," : "").append(Float.toString(Talent.itemIDSpeedFactor(h, i)));
			line("IDSPEED", pts, f);
		}

		// Hearty Meal: heals below a third of HT
		h.sprite = new CharSprite();
		h.sprite.visible = false;
		for (int pts = 0; pts <= 2; pts++) {
			h.talents.get(0).put(Talent.HEARTY_MEAL, pts);
			for (int hp : new int[] { 1, 5, 6, 7, 10, 20 }) {
				h.HP = hp;
				Talent.onFoodEaten(h, 300, new Food());
				line("MEAL", pts, hp, h.HP, h.HT);
			}
		}

		// Provoked Anger: +1+2*points on the next attack while the tracker is on
		for (int pts = 0; pts <= 2; pts++) {
			h.talents.get(0).put(Talent.PROVOKED_ANGER, pts);
			Buff.affect(h, Talent.ProvokedAngerTracker.class, 5f);
			int dmg = Talent.onAttackProc(h, null, 3);
			line("ANGER", pts, dmg, h.buff(Talent.ProvokedAngerTracker.class) != null);
			Buff.detach(h, Talent.ProvokedAngerTracker.class);
		}
		h.sprite = null;
	}

	// ---- earnExp and level-ups, with a sprite (not visible) so the level-up messages run ----

	static void levelling() throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		h.sprite = new CharSprite();
		h.sprite.visible = false;
		line("EXP", 0, stats(h));
		int[] amounts = { 1, 4, 5, 10, 3, 20, 50, 100, 200, 500, 1000, 2000, 5000, 7 };
		for (int a : amounts) {
			h.earnExp(a, Mob.class);
			line("EXP", a, stats(h));
		}
		init(HeroClass.WARRIOR, 1);
		h = Dungeon.hero;
		h.earnExp(7, com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfExperience.class);
		line("EXPPOT", 7, stats(h));
		for (int l = 1; l <= 31; l++) line("MAXEXP", l, Hero.maxExp(l));
	}

	// ---- combat rolls with the Warrior's kit, in several set-ups, under pushed generators ----

	static final long[] ROLL_SEEDS = { 1L, 2L, 77L };

	static void scenario(String name) throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		switch (name) {
			case "str8": h.STR = 8; break;
			case "str13": h.STR = 13; break;
			case "upgraded":
				h.belongings.weapon.level(2);
				h.belongings.armor.level(1);
				break;
			case "unarmed": h.belongings.weapon = null; break;
			case "thrown": h.belongings.thrownWeapon = h.belongings.getItem(ThrowingStone.class); break;
			case "paralysed": h.paralysed = 1; break;
			case "empower": Buff.affect(h, PhysicalEmpower.class).set(3, 2); break;
			// armor two levels up wants 9 strength: its penalty takes the armor's roll down
			case "heavyarmor":
				h.STR = 8;
				h.belongings.armor.level(2);
				break;
			// Weapon Recharging multiplies the damage while the hero recharges
			case "recharge2":
				h.talents.get(1).put(Talent.WEAPON_RECHARGING, 2);
				Buff.affect(h, Recharging.class, 10f);
				break;
			case "artrecharge1":
				h.talents.get(1).put(Talent.WEAPON_RECHARGING, 1);
				Buff.affect(h, ArtifactRecharge.class);
				break;
			default:
		}
		// a thrown weapon's accuracy needs a target on a level (MissileWeapon.adjacentAccFactor)
		String acc = name.equals("thrown") ? "x" : Integer.toString(h.attackSkill(null));
		line("CS", name, acc, h.defenseSkill(null), Float.toString(h.attackDelay()), h.canSurpriseAttack(), h.STR());
		for (long seed : ROLL_SEEDS) {
			Random.pushGenerator(seed);
			StringBuilder d = new StringBuilder();
			StringBuilder r = new StringBuilder();
			for (int i = 0; i < 12; i++) {
				d.append(i > 0 ? "," : "").append(h.damageRoll());
				r.append(i > 0 ? "," : "").append(h.drRoll());
			}
			int next = Random.Int();
			Random.popGenerator();
			line("CR", name, seed, d, r, next);
		}
	}

	static void combat() throws Exception {
		for (String s : new String[] { "kit", "str8", "str13", "upgraded", "unarmed", "thrown", "paralysed", "empower",
				"heavyarmor", "recharge2", "artrecharge1" }) {
			scenario(s);
		}
		for (long seed : ROLL_SEEDS) {
			Random.pushGenerator(seed);
			StringBuilder v = new StringBuilder();
			for (int i = 0; i < 10; i++) v.append(i > 0 ? "," : "").append(Hero.heroDamageIntRange(1, 10));
			int next = Random.Int();
			Random.popGenerator();
			line("HDR", seed, v, next);
		}
	}

	// ---- Belongings: the order items are walked in as the backpack fills ----

	static void belongings() throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		Belongings b = h.belongings;
		line("BEL", "start", items(h), b.backpack.capacity(), b.getBags().size());
		Item[] add = { new PotionOfHealing(), new ScrollOfIdentify(), new Food(), new WornShortsword(), new ClothArmor() };
		for (Item i : add) {
			i.collect();
			line("BEL", i.getClass().getSimpleName(), items(h), b.backpack.capacity(), b.getBags().size());
		}
		line("BELQ", b.getAllItems(Item.class).size(), b.getItem(Food.class) != null, b.contains(b.weapon),
				b.getSimilar(new Food()) != null, b.getAllSimilar(new Food()).size(),
				b.getItem(WornShortsword.class) == b.weapon, b.attackingWeapon() == b.weapon);
		b.identify();
		line("BELID", items(h), heroBundle(h).length() > 0);
	}

	// ---- a hero changed every way the bundle keeps, stored, restored and stored again ----

	static void roundTrip() throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		h.earnExp(60, Mob.class);
		h.upgradeTalent(Talent.HEARTY_MEAL);
		h.upgradeTalent(Talent.IRON_WILL);
		h.upgradeTalent(Talent.IRON_WILL);
		h.STR = 12;
		h.HTBoost = 4;
		h.updateHT(true);
		h.HP = 17;
		h.belongings.weapon.level(1);
		new Food().collect();
		String text = heroBundle(h);
		line("RT", text);
		Bundle b = Bundle.read(new java.io.ByteArrayInputStream(text.getBytes(StandardCharsets.UTF_8)));
		Hero r = (Hero) b.get("hero");
		line("RT2", heroBundle(r));
		line("RTSTATS", stats(r), items(r), tier1(r));
	}

	// ---- BrokenSeal and its WarriorShield ----

	static void seal() throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		BrokenSeal seal = h.belongings.armor.checkSeal();
		h.lvl = 6;
		for (int pts = 0; pts <= 2; pts++) {
			if (pts > 0) h.upgradeTalent(Talent.IRON_WILL);
			line("SEAL", pts, seal.maxShield(1, 0), seal.maxShield(3, 2), seal.maxShield(5, 0));
		}
		line("SEALTEXT", hex(seal.name()), hex(seal.info()), seal.isUpgradable(), seal.unique, seal.bones);
		BrokenSeal.WarriorShield ws = h.buff(BrokenSeal.WarriorShield.class);
		line("WS", ws != null, ws.maxShield(), ws.shielding(), ws.coolingDown());
		ws.activate();
		line("WS2", ws.shielding(), ws.coolingDown(), ws.iconTextDisplay());
	}

	// ---- what needs a game object, a cell selector or a level: the defense verbs, remove(null),
	// damage, the Warrior's shield turn by turn, the chasm jump and search ----

	static final int W = 7, H = 7, HERO = 24, PIT = 25, SECRET = 17;

	// a SewerLevel with what Level.create resets, walls around an empty 5x5 floor, finished as a
	// built level, with no rooms
	static SewerLevel level() throws Exception {
		SewerLevel lv = new SewerLevel();
		lv.mobs = new java.util.HashSet<>();
		lv.heaps = new com.watabou.utils.SparseArray<>();
		lv.blobs = new java.util.HashMap<>();
		lv.plants = new com.watabou.utils.SparseArray<>();
		lv.traps = new com.watabou.utils.SparseArray<>();
		lv.transitions = new ArrayList<>();
		lv.setSize(W, H);
		for (int i = 0; i < lv.length(); i++) {
			int x = i % W, y = i / W;
			lv.map[i] = x == 0 || y == 0 || x == W - 1 || y == H - 1 ? Terrain.WALL : Terrain.EMPTY;
		}
		lv.buildFlagMaps();
		lv.cleanWalls();
		Field rooms = RegularLevel.class.getDeclaredField("rooms");
		rooms.setAccessible(true);
		rooms.set(lv, new ArrayList<>());
		return lv;
	}

	// a new Warrior on a new level(), at HERO, seeing every cell, with a sprite that is not visible
	static Hero onLevel() throws Exception {
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		Dungeon.level = level();
		h.pos = HERO;
		h.fieldOfView = new boolean[Dungeon.level.length()];
		java.util.Arrays.fill(h.fieldOfView, true);
		h.sprite = new CharSprite();
		h.sprite.visible = false;
		return h;
	}

	static String shieldBundle(Hero h) {
		BrokenSeal.WarriorShield ws = h.buff(BrokenSeal.WarriorShield.class);
		if (ws == null) return "null";
		Bundle b = new Bundle();
		ws.storeInBundle(b);
		return b.toString();
	}

	// search(false) beside one secret cell: whether it was found. A found cell's
	// ScrollOfMagicMapping.discover fails headless in CellEmitter.get (no scene); with one secret
	// cell nothing after it draws from the generator (smthFound only logs, plays and interrupts)
	static boolean searchOnce(Hero h, int terr) {
		try {
			h.search(false);
		} catch (NullPointerException e) {
			StackTraceElement[] st = e.getStackTrace();
			if (!(st.length > 2 && st[0].getClassName().endsWith(".CellEmitter")
					&& st[1].getClassName().endsWith(".ScrollOfMagicMapping") && st[2].getMethodName().equals("search"))) {
				throw e;
			}
		}
		return Dungeon.level.map[SECRET] != terr;
	}

	static void world() throws Exception {
		Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		f.setAccessible(true);
		sun.misc.Unsafe unsafe = (sun.misc.Unsafe) f.get(null);
		// Chasm.heroFall switches scene (Game.instance); Hero.interrupt resets the held keys of
		// GameScene.cellSelector: a game with no scene up, a selector with no keys held
		Game.instance = (Game) unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
		Field sel = GameScene.class.getDeclaredField("cellSelector");
		sel.setAccessible(true);
		sel.set(null, unsafe.allocateInstance(CellSelector.class));
		// the tutorial's setting stops search from finding anything
		SPDSettings.intro(false);

		// defenseVerb: Combo's parry and the Monk's focus answer with the Monk's "parried"
		init(HeroClass.WARRIOR, 1);
		Hero h = Dungeon.hero;
		line("VERB", "none", hex(h.defenseVerb()), false);
		Buff.affect(h, Combo.ParryTracker.class, 1f);
		line("VERB", "parry", hex(h.defenseVerb()), h.buff(Combo.ParryTracker.class) != null);
		Buff.affect(h, MonkEnergy.MonkAbility.Focus.FocusBuff.class);
		line("VERB", "focus", hex(h.defenseVerb()), h.buff(MonkEnergy.MonkAbility.Focus.FocusBuff.class) != null);

		// remove(null), as getCloser calls it for a hero on foot who jumps into a chasm
		int before = h.buffs().size();
		line("REMNULL", h.remove(h.buff(Levitation.class)), before, h.buffs().size());

		// damage from a source that is not a char: plain, under Iron Stomach's food immunity, and
		// deep enough to raise the Warrior's shield
		Object[][] hits = { { "plain", -1, 3 }, { "stomach0", 0, 7 }, { "stomach1", 1, 7 }, { "stomach2", 2, 7 },
				{ "stomach1big", 1, 13 }, { "seal", -1, 12 }, { "sealdeep", -1, 18 } };
		for (Object[] c : hits) {
			init(HeroClass.WARRIOR, 1);
			h = Dungeon.hero;
			h.sprite = new CharSprite();
			h.sprite.visible = false;
			int pts = (Integer) c[1];
			if (pts >= 0) {
				h.talents.get(1).put(Talent.IRON_STOMACH, pts);
				Buff.affect(h, Talent.WarriorFoodImmunity.class, 1f);
			}
			h.damage((Integer) c[2], new Bleeding());
			line("DMG", c[0], c[1], c[2], h.HP, h.shielding(), h.isAlive(), h.damageInterrupt, shieldBundle(h));
		}

		// the Warrior's shield raised (and partly spent) with no enemy in sight, turn by turn
		for (int spent = 0; spent <= 2; spent++) {
			init(HeroClass.WARRIOR, 1);
			h = Dungeon.hero;
			BrokenSeal.WarriorShield ws = h.buff(BrokenSeal.WarriorShield.class);
			ws.activate();
			if (spent > 0) ws.decShield(spent);
			for (int t = 1; t <= 7; t++) {
				ws.act();
				line("WSACT", spent, t, ws.shielding(), ws.coolingDown(), hex(ws.iconTextDisplay()), shieldBundle(h));
			}
		}

		// getCloser onto a chasm with the jump confirmed, on foot: the hero falls. The step before it
		// (Chasm.heroJump) shows a window, which cannot be made headless
		h = onLevel();
		Level.set(PIT, Terrain.CHASM, Dungeon.level);
		Chasm.jumpConfirmed = true;
		InterlevelScene.mode = InterlevelScene.Mode.NONE;
		InterlevelScene.fallIntoPit = true;
		java.lang.reflect.Method getCloser = Hero.class.getDeclaredMethod("getCloser", int.class);
		getCloser.setAccessible(true);
		boolean moved = (Boolean) getCloser.invoke(h, PIT);
		line("CHASM", moved, Chasm.jumpConfirmed, h.flying, InterlevelScene.mode, InterlevelScene.fallIntoPit, h.pos,
				h.buffs().size());

		// search(false) beside a secret trap or door, at two depths, many times under seeds
		h = onLevel();
		for (int depth : new int[] { 5, 25 }) {
			for (int terr : new int[] { Terrain.SECRET_TRAP, Terrain.SECRET_DOOR }) {
				for (long seed : ROLL_SEEDS) {
					Dungeon.depth = depth;
					Random.pushGenerator(seed);
					StringBuilder found = new StringBuilder();
					for (int t = 0; t < 200; t++) {
						Level.set(SECRET, terr, Dungeon.level);
						found.append(searchOnce(h, terr) ? '1' : '0');
					}
					int next = Random.Int();
					Random.popGenerator();
					line("SEARCH", depth, terr, seed, found, next);
				}
			}
		}
	}
}
