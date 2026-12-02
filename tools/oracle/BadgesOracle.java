import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.Rankings;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.Endure;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.ChaliceOfBlood;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.MagicalHolster;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.PotionBandolier;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.ScrollHolder;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.VelvetPouch;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.Pickaxe;
import com.shatteredpixel.shatteredpixeldungeon.items.remains.SealShard;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfMight;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.journal.Bestiary;
import com.shatteredpixel.shatteredpixeldungeon.journal.Catalog;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;

import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collections;

// Prints what the original's Badges, Catalog and Bestiary do, for tests/spec/badges.spec.luau,
// which makes the same calls on the port. The original is the build of tools/oracle/levelgen
// (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-badges.sh > tests/fixtures/badges.txt
//
// Every validator is driven through its thresholds from a fresh profile (badges.dat in a temporary
// folder). After each step a line "S <label> <local count> g=<the profile's badges> f=<the run's
// shown badges> log=<GLog lines>" is printed. The profile's badges are sorted by ordinal (Java walks
// its HashSet in identity-hash order, which no two runs share); the run's are
// filterReplacedBadges(false), which the original sorts itself. Catalog and Bestiary print their
// lists ("C"/"B" lines), and their seen marks, the journal badges and the store() arrays as the
// catalogs fill. Game.instance is a bare ShatteredPixelDungeon, so Game.scene() is null and
// PixelScene.showBadge's banner is skipped, as with no scene in the port.
public class BadgesOracle {

	static final StringBuilder out = new StringBuilder();
	static final StringBuilder LOG = new StringBuilder();
	static Path profile;

	static void p(String s) {
		out.append(s).append('\n');
	}

	static String log() {
		String s = LOG.toString();
		LOG.setLength(0);
		return s;
	}

	static String names(Iterable<Badges.Badge> badges) {
		StringBuilder b = new StringBuilder();
		for (Badges.Badge x : badges) {
			if (b.length() > 0) b.append(',');
			b.append(x.name());
		}
		return b.toString();
	}

	static void dump(String label) {
		ArrayList<Badges.Badge> g = new ArrayList<>(Badges.allUnlocked());
		Collections.sort(g);
		p("S " + label + " " + Badges.totalUnlocked(false) + " g=" + names(g) + " f="
				+ names(Badges.filterReplacedBadges(false)) + " log=" + log());
	}

	// a fresh profile and run: no badges anywhere, the stats at zero, a warrior with no items
	static Hero fresh() throws Exception {
		Badges.unload();
		java.nio.file.Files.deleteIfExists(profile.resolve(Badges.BADGES_FILE));
		Badges.loadGlobal();
		Statistics.reset();
		Dungeon.customSeedText = "";
		Dungeon.depth = 1;
		Hero hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		Dungeon.hero = hero;
		Rankings.INSTANCE.totalNumber = 0;
		Rankings.INSTANCE.wonNumber = 0;
		log();
		return hero;
	}

	public static void main(String[] args) throws Exception {
		profile = java.nio.file.Files.createTempDirectory("badges-profile");
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = "4.0.3";
			Game.versionCode = 932;
			Field unsafeField = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
			unsafeField.setAccessible(true);
			sun.misc.Unsafe unsafe = (sun.misc.Unsafe) unsafeField.get(null);
			Game.instance = (Game) unsafe.allocateInstance(ShatteredPixelDungeon.class);
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			SPDSettings.language(Languages.ENGLISH);
			Messages.setup(Languages.ENGLISH);
			GLog.update.add(new Signal.Listener<String>() {
				@Override
				public boolean onSignal(String text) {
					if (LOG.length() > 0) LOG.append('|');
					LOG.append(text.replace("\n", "\\n"));
					return false;
				}
			});

			tiers();
			others();
			bosses();
			items();
			catalogs();
			System.out.write(out.toString().getBytes(StandardCharsets.UTF_8));
			System.out.flush();
		} catch (Throwable t) {
			System.out.write(out.toString().getBytes(StandardCharsets.UTF_8));
			System.out.flush();
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	static void tiers() throws Exception {
		Hero hero = fresh();
		for (int n : new int[]{ 9, 10, 49, 50, 99, 100, 250, 500 }) {
			Statistics.enemiesSlain = n;
			Badges.validateMonstersSlain();
			dump("slain " + n);
		}
		// straight past every tier: the lower ones go to the profile without a line
		fresh();
		Statistics.enemiesSlain = 600;
		Badges.validateMonstersSlain();
		dump("slain jump");
		// already in the profile: endorsed, not new
		Badges.validateMonstersSlain();
		dump("slain again");
		// saved, unloaded and loaded back: the profile keeps them, the run starts empty
		Badges.saveGlobal();
		Badges.unload();
		Badges.loadGlobal();
		Badges.validateMonstersSlain();
		dump("slain reloaded");

		fresh();
		for (int n : new int[]{ 249, 250, 1000, 2500, 7500, 15000 }) {
			Statistics.goldCollected = n;
			Badges.validateGoldCollected();
			dump("gold " + n);
		}
		hero = fresh();
		for (int n : new int[]{ 5, 6, 12, 18, 24, 30 }) {
			hero.lvl = n;
			Badges.validateLevelReached();
			dump("lvl " + n);
		}
		hero = fresh();
		for (int n : new int[]{ 11, 12, 14, 16, 18, 20 }) {
			hero.STR = n;
			Badges.validateStrengthAttained();
			dump("str " + n);
		}
		fresh();
		for (int n : new int[]{ 9, 10, 20, 30, 40, 50 }) {
			Statistics.foodEaten = n;
			Badges.validateFoodEaten();
			dump("food " + n);
		}
		fresh();
		for (int n : new int[]{ 2, 3, 8, 15, 24, 35 }) {
			Statistics.itemsCrafted = n;
			Badges.validateItemsCrafted();
			dump("crafted " + n);
		}
		fresh();
		for (int n : new int[]{ 4999, 5000, 30000, 100000, 250000, 1000000 }) {
			Badges.validateHighScore(n);
			dump("score " + n);
		}
		fresh();
		Badges.validateHighScore(2000000);
		dump("score jump");
		fresh();
		for (int n : new int[]{ 0, 1, 3, 6 }) {
			Badges.validateChampion(n);
			dump("champion " + n);
		}
		fresh();
		int[][] games = { { 9, 0 }, { 10, 0 }, { 0, 3 }, { 50, 0 }, { 0, 10 }, { 1000, 0 } };
		for (int[] g : games) {
			Rankings.INSTANCE.totalNumber = g[0];
			Rankings.INSTANCE.wonNumber = g[1];
			Badges.validateGamesPlayed();
			dump("games " + g[0] + " " + g[1]);
		}
		// a seeded run: no local badge is shown or kept in the profile
		fresh();
		Dungeon.customSeedText = "ABC-DEF-GHI";
		Statistics.enemiesSlain = 60;
		Badges.validateMonstersSlain();
		dump("seeded slain");
		Dungeon.customSeedText = "";
	}

	static void others() throws Exception {
		Hero hero = fresh();
		// the deaths, one after another, then again in a new run with the profile kept
		for (int round = 1; round <= 2; round++) {
			if (round == 2) {
				Badges.saveGlobal();
				Badges.unload();
				Badges.loadGlobal();
			}
			Badges.validateDeathFromFire();
			dump("death fire " + round);
			Badges.validateDeathFromPoison();
			dump("death poison " + round);
			Badges.validateDeathFromGas();
			dump("death gas " + round);
			Badges.validateDeathFromHunger();
			dump("death hunger " + round);
			Badges.validateDeathFromFalling();
			dump("death falling " + round);
			Badges.validateDeathFromEnemyMagic();
			dump("death enemy " + round);
			Badges.validateDeathFromFriendlyMagic();
			dump("death friendly " + round);
			Badges.validateDeathFromSacrifice();
			dump("death sacrifice " + round);
			Badges.validateDeathFromGrimOrDisintTrap();
			dump("death grim " + round);
		}

		hero = fresh();
		for (HeroClass cls : HeroClass.values()) {
			hero.heroClass = cls;
			Badges.validateMastery();
			dump("mastery " + cls.name());
		}
		Badges.validateRatmogrify();
		dump("ratmogrify");
		for (int n : new int[]{ 0, 1 }) {
			Statistics.upgradesUsed = n;
			Badges.validateMageUnlock();
			dump("mage " + n);
		}
		for (int n : new int[]{ 9, 10 }) {
			Statistics.sneakAttacks = n;
			Badges.validateRogueUnlock();
			dump("rogue " + n);
		}
		for (int n : new int[]{ 9, 10 }) {
			Statistics.thrownAttacks = n;
			Badges.validateHuntressUnlock();
			dump("huntress " + n);
		}
		Badges.validateClericUnlock();
		dump("cleric");
		Badges.validateClericUnlock();
		dump("cleric again");
		for (int n : new int[]{ 9, 10, 10 }) {
			Badges.validateMasteryCombo(n);
			dump("combo " + n);
		}
		Statistics.completedWithNoKilling = false;
		Badges.validateNoKilling();
		dump("nokilling false");
		Statistics.completedWithNoKilling = true;
		Badges.validateNoKilling();
		dump("nokilling true " + Statistics.completedWithNoKilling);
		Badges.validateGrimWeapon();
		dump("grim");
		Badges.validateGrimWeapon();
		dump("grim again");
		Badges.validateManyBuffs();
		dump("buffs");
		Badges.validateManyBuffs();
		dump("buffs again");
		Badges.validateHazardAssists();
		dump("hazard 0");
		Statistics.hazardAssistedKills = 10;
		Badges.validateHazardAssists();
		dump("hazard 10");
		Badges.validatePiranhasKilled();
		dump("piranhas 0");
		Statistics.piranhasKilled = 6;
		Badges.validatePiranhasKilled();
		dump("piranhas 6");

		// the victory for every class, the random one with a subclass and an armor ability
		hero = fresh();
		Statistics.qualifiedForRandomVictoryBadge = true;
		for (HeroClass cls : HeroClass.values()) {
			hero.heroClass = cls;
			hero.armorAbility = cls == HeroClass.MAGE ? new Endure() : null;
			Badges.validateVictory();
			dump("victory " + cls.name());
		}
		hero = fresh();
		Badges.validateHappyEnd();
		dump("happy");
		hero.belongings.backpack.items.add(new SealShard());
		Badges.validateHappyEnd();
		dump("happy remains");

		hero = fresh();
		Pickaxe pick = new Pickaxe();
		hero.belongings.weapon = pick;
		Badges.validateTakingTheMick(hero);
		dump("mick 0");
		pick.level(20);
		Badges.validateTakingTheMick(new Object());
		dump("mick other");
		Badges.validateTakingTheMick(hero);
		dump("mick 20");
	}

	static void progress(String label) {
		for (Badges.Badge b : new Badges.Badge[]{ Badges.Badge.BOSS_SLAIN_1_ALL_CLASSES,
				Badges.Badge.VICTORY_ALL_CLASSES, Badges.Badge.BOSS_SLAIN_3_ALL_SUBCLASSES }) {
			String s = Badges.showCompletionProgress(b);
			p("P " + label + " " + b.name() + " " + (s == null ? "null" : s.replace("\n", "\\n")));
		}
	}

	static void bosses() throws Exception {
		Hero hero = fresh();
		progress("none");
		for (int depth : new int[]{ 3, 5, 10, 15, 20, 25 }) {
			Dungeon.depth = depth;
			Badges.validateBossSlain();
			dump("boss " + depth);
			Badges.validateBossChallengeCompleted();
			dump("challenge " + depth);
		}
		Dungeon.depth = 5;
		for (HeroClass cls : HeroClass.values()) {
			hero.heroClass = cls;
			Badges.validateBossSlain();
			dump("boss5 " + cls.name());
			if (cls == HeroClass.ROGUE) progress("three");
		}
		Dungeon.depth = 15;
		for (HeroSubClass sub : HeroSubClass.values()) {
			hero.subClass = sub;
			Badges.validateBossSlain();
			dump("boss15 " + sub.name());
			if (sub == HeroSubClass.SNIPER) progress("seven");
		}
		progress("all");
		// the remains badge
		hero = fresh();
		Dungeon.depth = 10;
		Statistics.qualifiedForBossRemainsBadge = true;
		Badges.validateBossSlain();
		dump("boss remains none");
		hero.belongings.backpack.items.add(new SealShard());
		Badges.validateBossSlain();
		dump("boss remains");
		Statistics.qualifiedForBossRemainsBadge = false;
		hero.belongings.backpack.items.clear();
	}

	static void items() throws Exception {
		Hero hero = fresh();
		Sword s = new Sword();
		s.level(5);
		Badges.validateItemLevelAquired(s);
		dump("item unknown");
		s.levelKnown = true;
		for (int n : new int[]{ 2, 3, 6, 9, 12, 15 }) {
			s.level(n);
			Badges.validateItemLevelAquired(s);
			dump("item sword " + n);
		}
		fresh();
		ChaliceOfBlood chalice = new ChaliceOfBlood();
		chalice.levelKnown = true;
		chalice.level(10);
		Badges.validateItemLevelAquired(chalice);
		dump("item artifact");
		RingOfMight ring = new RingOfMight();
		ring.levelKnown = true;
		ring.level(9);
		Badges.validateItemLevelAquired(ring);
		dump("item ring 9");

		// the duelist: a tier 3 sword (14 strength) in hand
		int[][] duel = { { 13, 0, 0 }, { 14, 0, 0 }, { 13, 1, 0 }, { 14, 1, 0 }, { 13, 1, 1 }, { 12, 1, 2 } };
		for (int[] d : duel) {
			hero = fresh();
			hero.STR = d[0];
			Sword w = new Sword();
			w.levelKnown = d[1] == 1;
			w.cursedKnown = d[1] == 1;
			w.level(d[2]);
			hero.belongings.weapon = w;
			Badges.validateDuelistUnlock();
			dump("duelist " + d[0] + " " + d[1] + " " + d[2] + " " + w.STRReq() + " " + w.STRReq(0) + " "
					+ hero.STR());
		}
		hero = fresh();
		hero.STR = 20;
		hero.belongings.weapon = new com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword();
		Badges.validateDuelistUnlock();
		dump("duelist tier1");
		Sword known = new Sword();
		known.levelKnown = true;
		known.level(3);
		Badges.validateItemLevelAquired(known);
		dump("duelist from item");

		fresh();
		Badges.validateAllBagsBought(new Sword());
		dump("bag none");
		Badges.validateAllBagsBought(new VelvetPouch());
		dump("bag pouch");
		Badges.validateAllBagsBought(new ScrollHolder());
		dump("bag holder");
		Badges.validateAllBagsBought(new PotionBandolier());
		dump("bag bandolier");
		Badges.validateAllBagsBought(new MagicalHolster());
		dump("bag holster");
		Badges.validateAllBagsBought(new VelvetPouch());
		dump("bag again");
		Bundle local = new Bundle();
		Badges.saveLocal(local);
		String[] saved = local.getStringArray("badges");
		java.util.Arrays.sort(saved);
		p("L " + String.join(",", saved));
	}

	static String classes(Iterable<Class<?>> list) {
		StringBuilder b = new StringBuilder();
		for (Class<?> c : list) b.append(' ').append(c.getName());
		return b.toString();
	}

	static void stored(Bundle b, String cls, String seen, String counts) {
		Class<?>[] c = b.getClassArray(cls);
		boolean[] sn = b.getBooleanArray(seen);
		int[] n = b.getIntArray(counts);
		p("W " + cls + " " + c.length);
		for (int i = 0; i < c.length; i++) p("w " + c[i].getName() + " " + sn[i] + " " + n[i]);
	}

	static int seenAll() {
		int seen = 0;
		for (Catalog cat : Catalog.values()) seen += cat.totalSeen();
		for (Bestiary cat : Bestiary.values()) seen += cat.totalSeen();
		return seen;
	}

	static void mark(String label) {
		String l = log();
		if (!l.isEmpty()) {
			ArrayList<Badges.Badge> g = new ArrayList<>(Badges.allUnlocked());
			Collections.sort(g);
			p("M " + label + " " + seenAll() + " g=" + names(g) + " log=" + l);
		}
	}

	static void catalogs() throws Exception {
		for (Catalog cat : Catalog.values()) {
			p("C " + cat.name() + " " + cat.totalItems() + classes(cat.items()));
		}
		for (Bestiary cat : Bestiary.values()) {
			p("B " + cat.name() + " " + cat.totalEntities() + classes(cat.entities()));
		}

		Hero hero = fresh();
		// conversions and counts
		Bestiary.setSeen(com.shatteredpixel.shatteredpixeldungeon.items.quest.CorpseDust.DustWraith.class);
		Bestiary.countEncounter(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DwarfKing.DKGhoul.class);
		Bestiary.countEncounters(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat.class, 7);
		Catalog.countUses(Sword.class, 5);
		Catalog.countUse(Sword.class);
		p("X " + Bestiary.isSeen(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Wraith.class) + " "
				+ Bestiary.encounterCount(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul.class) + " "
				+ Bestiary.encounterCount(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DwarfKing.DKGhoul.class)
				+ " " + Bestiary.encounterCount(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat.class) + " "
				+ Catalog.useCount(Sword.class) + " " + Catalog.isSeen(Sword.class) + " " + seenAll());
		log();

		// every potion and scroll known: the catalog badge for them
		Random.pushGenerator(5);
		Potion.initColors();
		Scroll.initLabels();
		Random.popGenerator();
		for (Class<?> c : Generator.Category.POTION.classes) {
			((Potion) c.getDeclaredConstructor().newInstance()).setKnown();
			mark("potion " + c.getSimpleName());
		}
		for (Class<?> c : Generator.Category.SCROLL.classes) {
			((Scroll) c.getDeclaredConstructor().newInstance()).setKnown();
			mark("scroll " + c.getSimpleName());
		}

		// everything seen, catalog by catalog
		for (Catalog cat : Catalog.values()) {
			for (Class<?> c : cat.items()) {
				Catalog.setSeen(c);
				mark("catalog " + c.getSimpleName());
			}
		}
		for (Bestiary cat : Bestiary.values()) {
			for (Class<?> c : cat.entities()) {
				Bestiary.setSeen(c);
				mark("bestiary " + c.getSimpleName());
			}
		}
		for (Document doc : Document.values()) {
			if (doc.isLoreDoc()) continue;
			for (String page : doc.pageNames()) {
				doc.findPage(page);
				mark("page " + doc.name() + " " + page);
			}
		}
		Document.HALLS_KING.readPage(Document.KING_ATTRITION);
		mark("rodney");
		p("T " + seenAll());

		Bundle b = new Bundle();
		Catalog.store(b);
		Bestiary.store(b);
		stored(b, "catalog_classes", "catalog_seen", "catalog_uses");
		stored(b, "bestiary_classes", "bestiary_seen", "bestiary_encounters");
		Catalog.unload();
		Bestiary.unload();
		p("U " + seenAll());
		Catalog.restore(b);
		Bestiary.restore(b);
		p("R " + seenAll() + " " + Catalog.useCount(Sword.class) + " "
				+ Bestiary.encounterCount(com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul.class));
		Catalog.unload();
		Bestiary.unload();
		Potion.clearColors();
		Scroll.clearLabels();
	}
}
