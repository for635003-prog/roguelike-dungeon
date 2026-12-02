import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SpecialRoom;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.GameSettings;
import com.watabou.utils.Random;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.BooleanSupplier;

// Prints what the original's Dungeon, Statistics, GamesInProgress, SPDSettings and the journal
// give, for tests/spec/dungeon.spec.luau, which makes the same calls on the port:
//   bash tools/oracle/run-dungeon.sh > tests/fixtures/dungeon.txt
// The original is the one tools/oracle/run-levelgen.sh builds headless from ../spd-reference,
// unchanged, set up the same way (a headless application, a temporary empty profile). Generator
// states are the 48-bit state of the java.util.Random on top of the original's stack. Strings
// that can hold spaces are printed as the hex of their UTF-8 bytes ("-" when empty).
public class DungeonOracle {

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

	// ---- the generator stack, read through reflection (needs --add-opens java.base/java.util) ----

	static final Field SEED;
	static final Field GENERATORS;
	static {
		try {
			SEED = java.util.Random.class.getDeclaredField("seed");
			SEED.setAccessible(true);
			GENERATORS = Random.class.getDeclaredField("generators");
			GENERATORS.setAccessible(true);
		} catch (ReflectiveOperationException e) {
			throw new ExceptionInInitializerError(e);
		}
	}

	@SuppressWarnings("unchecked")
	static long topState() throws Exception {
		ArrayDeque<java.util.Random> g = (ArrayDeque<java.util.Random>) GENERATORS.get(null);
		return ((AtomicLong) SEED.get(g.peekFirst())).get();
	}

	@SuppressWarnings("unchecked")
	static int stackSize() throws Exception {
		return ((ArrayDeque<java.util.Random>) GENERATORS.get(null)).size();
	}

	static final long[] SEEDS = { 0L, 1L, 2L, 3L, 10L, 5429503678975L, -5L, 3141592653589L };

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("dungeon-profile");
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

	static void run(Path profile) throws Exception {
		// Messages picks its language from the default locale on a first install: English, as the
		// port has only English text
		java.util.Locale.setDefault(java.util.Locale.ENGLISH);
		// the platform as tools/oracle/levelgen/LevelGenOracle sets it up
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());
		Game.version = "4.0.3";
		Game.versionCode = 932;
		String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);

		line("# DungeonOracle: Shattered Pixel Dungeon 4.0.3 headless, JDK", System.getProperty("java.version"));

		settings();
		challenges();
		files();
		seedsForDepth();
		needs();

		// a new game, as tools/oracle/levelgen/LevelGenOracle starts one
		GamesInProgress.selectedClass = null;
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Badges.loadGlobal();
		Journal.loadGlobal();
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		GamesInProgress.randomizedClass = false;

		for (long seed : SEEDS) {
			initBlock(seed);
			Dungeon.hero = null;
			Dungeon.daily = Dungeon.dailyReplay = false;
			Dungeon.customSeedText = "";
			Dungeon.seed = seed;
			Actor.fixTime();
			Mob.clearHeldAllies();
			Dungeon.init();
			runState(seed);
		}

		saves();
		journal();
	}

	// ---- SPDSettings over GameSettings: defaults on an empty profile, then clamping and bad text ----

	static void settings() {
		line("SET version", SPDSettings.version());
		line("SET zoom", SPDSettings.zoom());
		line("SET brightness", SPDSettings.brightness());
		line("SET visualGrid", SPDSettings.visualGrid());
		line("SET cameraFollow", SPDSettings.cameraFollow());
		line("SET screenShake", SPDSettings.screenShake());
		line("SET scale", SPDSettings.scale());
		line("SET quickSwapper", SPDSettings.quickSwapper());
		line("SET flipToolbar", SPDSettings.flipToolbar());
		line("SET flipTags", SPDSettings.flipTags());
		line("SET quickslotWaterskin", SPDSettings.quickslotWaterskin());
		line("SET vibration", SPDSettings.vibration());
		line("SET gamesInProgressSort", hex(SPDSettings.gamesInProgressSort()));
		line("SET intro", SPDSettings.intro());
		line("SET lastClass", SPDSettings.lastClass());
		line("SET challenges", SPDSettings.challenges());
		line("SET customSeed", hex(SPDSettings.customSeed()));
		line("SET lastDaily", SPDSettings.lastDaily());
		line("SET supportNagged", SPDSettings.supportNagged());
		line("SET victoryNagged", SPDSettings.victoryNagged());
		line("SET vaultInjureWarns", SPDSettings.vaultInjureWarns());
		line("SET controllerPointerSensitivity", SPDSettings.controllerPointerSensitivity());
		line("SET movementHoldSensitivity", SPDSettings.movementHoldSensitivity());
		line("SET news", SPDSettings.news());
		line("SET updates", SPDSettings.updates());
		line("SET betas", SPDSettings.betas());
		line("SET WiFi", SPDSettings.WiFi());
		line("SET newsLastRead", SPDSettings.newsLastRead());
		line("SET music", SPDSettings.music());
		line("SET musicVol", SPDSettings.musicVol());
		line("SET soundFx", SPDSettings.soundFx());
		line("SET SFXVol", SPDSettings.SFXVol());
		line("SET ignoreSilentMode", SPDSettings.ignoreSilentMode());
		line("SET playMusicInBackground", SPDSettings.playMusicInBackground());
		line("SET windowMaximized", SPDSettings.windowMaximized());
		line("SET fulLScreenMonitor", SPDSettings.fulLScreenMonitor());
		line("SET windowResolution", SPDSettings.windowResolution().x, SPDSettings.windowResolution().y);

		// out of range: getInt puts the gated value back, so the second read sees it stored
		SPDSettings.brightness(5);
		line("CLAMP brightness", SPDSettings.brightness(), GameSettings.getInt(SPDSettings.KEY_BRIGHTNESS, 99));
		SPDSettings.challenges(1000);
		line("CLAMP challenges", SPDSettings.challenges(), GameSettings.getInt(SPDSettings.KEY_CHALLENGES, 99));
		SPDSettings.lastClass(-4);
		line("CLAMP lastClass", SPDSettings.lastClass(), GameSettings.getInt(SPDSettings.KEY_LAST_CLASS, 99));
		GameSettings.put(SPDSettings.KEY_WINDOW_WIDTH, 100);
		line("CLAMP windowWidth", SPDSettings.windowResolution().x,
				GameSettings.getInt(SPDSettings.KEY_WINDOW_WIDTH, 99));
		// longer than 20 characters: the custom seed goes back to its default
		SPDSettings.customSeed("abcdefghijklmnopqrstuvwxyz");
		line("CLAMP customSeed", hex(SPDSettings.customSeed()),
				hex(GameSettings.getString(SPDSettings.KEY_CUSTOM_SEED, "unset")));
		SPDSettings.customSeed("12345678901234567890");
		line("CLAMP customSeed20", hex(SPDSettings.customSeed()));
		// text where a number is kept: reported, and the default is put back
		GameSettings.put(SPDSettings.KEY_ZOOM, "abc");
		line("BAD zoom", SPDSettings.zoom(), hex(GameSettings.getString(SPDSettings.KEY_ZOOM, "unset")));
		GameSettings.put(SPDSettings.KEY_LAST_DAILY, "12x");
		line("BAD lastDaily", SPDSettings.lastDaily(), hex(GameSettings.getString(SPDSettings.KEY_LAST_DAILY, "unset")));
		// a boolean that holds other text reads as false, and nothing is put back
		GameSettings.put(SPDSettings.KEY_INTRO, "yes");
		line("BAD intro", SPDSettings.intro(), hex(GameSettings.getString(SPDSettings.KEY_INTRO, "unset")));
		GameSettings.put(SPDSettings.KEY_INTRO, "TRUE");
		line("BAD introUpper", SPDSettings.intro());
		// an int key read as a long and a long beyond an int read as an int
		GameSettings.put("spec_long", 5000000000L);
		line("BAD longAsInt", GameSettings.getInt("spec_long", 7), GameSettings.getLong("spec_long", 7));
		GameSettings.put("spec_int", -12);
		line("BAD intAsLong", GameSettings.getLong("spec_int", 7), GameSettings.contains("spec_int"),
				GameSettings.contains("spec_none"));

		// put the profile back as a first install has it
		for (String k : new String[] { SPDSettings.KEY_BRIGHTNESS, SPDSettings.KEY_CHALLENGES, SPDSettings.KEY_LAST_CLASS,
				SPDSettings.KEY_WINDOW_WIDTH, SPDSettings.KEY_CUSTOM_SEED, SPDSettings.KEY_ZOOM, SPDSettings.KEY_LAST_DAILY,
				SPDSettings.KEY_INTRO, "spec_long", "spec_int" }) {
			removeSetting(k);
		}
	}

	static void removeSetting(String key) {
		try {
			Field f = GameSettings.class.getDeclaredField("prefs");
			f.setAccessible(true);
			com.badlogic.gdx.Preferences p = (com.badlogic.gdx.Preferences) f.get(null);
			p.remove(key);
			p.flush();
		} catch (ReflectiveOperationException e) {
			throw new IllegalStateException(e);
		}
	}

	static void challenges() {
		int[] masks = { 0, 1, 2, 3, 7, 128, 255, 256, 384, 511, 512, 1023, -1 };
		for (int m : masks) {
			line("CHAL", m, Challenges.activeChallenges(m));
		}
		line("CHAL max", Challenges.MAX_VALUE, Challenges.MAX_CHALS, String.join(",", Challenges.NAME_IDS));
	}

	static void files() {
		line("FILES", GamesInProgress.MAX_SLOTS, GamesInProgress.gameFolder(1), GamesInProgress.gameFile(3),
				GamesInProgress.depthFile(1, 4, 0), GamesInProgress.depthFile(2, 12, 1), GamesInProgress.depthFile(6, 17, 2));
	}

	// Dungeon.seedForDepth for a few run seeds, every depth and branch it is asked for
	static void seedsForDepth() {
		long[] seeds = { 1L, 2L, 5429503678975L, -5L };
		for (long seed : seeds) {
			Dungeon.seed = seed;
			for (int branch = 0; branch <= 2; branch++) {
				for (int depth = 0; depth <= 30; depth++) {
					line("SFD", seed, depth, branch, Dungeon.seedForDepth(depth, branch));
				}
			}
		}
	}

	// The item quotas: each one under a generator pushed with a seed made from the case, so the
	// draws they make show in the state after
	static void needs() throws Exception {
		String[] names = { "pos", "sou", "as", "ench", "int", "trinket", "lab" };
		Dungeon.LimitedDrops[] drops = { Dungeon.LimitedDrops.STRENGTH_POTIONS, Dungeon.LimitedDrops.UPGRADE_SCROLLS,
				Dungeon.LimitedDrops.ARCANE_STYLI, Dungeon.LimitedDrops.ENCH_STONE, Dungeon.LimitedDrops.INT_STONE,
				Dungeon.LimitedDrops.TRINKET_CATA, Dungeon.LimitedDrops.LAB_ROOM };
		BooleanSupplier[] fns = { Dungeon::posNeeded, Dungeon::souNeeded, Dungeon::asNeeded, Dungeon::enchStoneNeeded,
				Dungeon::intStoneNeeded, Dungeon::trinketCataNeeded, Dungeon::labRoomNeeded };
		for (int f = 0; f < names.length; f++) {
			for (int depth = 1; depth <= 26; depth++) {
				for (int count = 0; count <= 12; count++) {
					Dungeon.LimitedDrops.reset();
					Dungeon.depth = depth;
					drops[f].count = count;
					long seed = 1000L * f + 31L * depth + count;
					Random.pushGenerator(seed);
					boolean r = fns[f].getAsBoolean();
					long state = topState();
					Random.popGenerator();
					line("NEED", names[f], depth, count, seed, r, state);
				}
			}
		}
		Dungeon.LimitedDrops.reset();
	}

	// Document's pages as the profile starts, their order, and what each call does to them (run
	// last: the pages found change what later floors place)
	static void journal() {
		for (Document doc : Document.values()) {
			List<String> pages = new ArrayList<>(doc.pageNames());
			StringBuilder states = new StringBuilder();
			for (String p : pages) {
				states.append(doc.isPageRead(p) ? 2 : doc.isPageFound(p) ? 1 : 0);
			}
			line("DOC", doc.name(), doc.isLoreDoc(), doc.anyPagesFound(), doc.allPagesFound(), String.join(",", pages),
					states);
		}
		Document g = Document.ADVENTURERS_GUIDE;
		line("DOCOP findPage", g.findPage("Intro"), g.findPage("Intro"), g.findPage("Nope"), g.findPage(3),
				g.isPageFound("Intro"), g.isPageRead("Intro"), g.isPageFound(3), g.anyPagesFound(), g.allPagesFound());
		line("DOCOP readPage", g.readPage("Examining"), g.readPage("Nope"), g.readPage(0), g.isPageRead(0),
				g.isPageRead("Examining"), g.isPageFound("Examining"));
		line("DOCOP unreadPage", g.unreadPage("Examining"), g.unreadPage("Examining"), g.isPageRead("Examining"),
				g.isPageFound("Examining"), g.unreadPage(3), g.isPageFound(3));
		line("DOCOP deletePage", g.deletePage("Intro"), g.deletePage("Intro"), g.deletePage(1), g.isPageFound(1),
				g.pageIdx("Searching"), g.pageIdx("Nope"));
		Document.INTROS.findPage("Sewers");
		Document.HALLS_KING.readPage("thing");
		Bundle b = new Bundle();
		Document.store(b);
		line("DOCSTORE", b.toString());
		Document.unload();
		Bundle empty = new Bundle();
		Document.store(empty);
		line("DOCUNLOAD", empty.toString(), Document.INTROS.isPageRead("Dungeon"));
		Document.restore(b);
		Bundle again = new Bundle();
		Document.store(again);
		line("DOCRESTORE", again.toString());
		Journal.unload();

		// Notes: landmarks sort by landmark, keys after them; records save in that order
		Notes.reset();
		Notes.add(Notes.Landmark.WELL_OF_HEALTH, 3);
		Notes.add(Notes.Landmark.SHOP, 6);
		Notes.add(Notes.Landmark.CHASM_FLOOR, 2);
		boolean again2 = Notes.add(Notes.Landmark.SHOP, 6);
		Notes.add(Notes.Landmark.GHOST, 2);
		boolean removed = Notes.remove(Notes.Landmark.CHASM_FLOOR, 2);
		boolean removedNone = Notes.remove(Notes.Landmark.CHASM_FLOOR, 2);
		Notes.add(Notes.Landmark.ALCHEMY, 2);
		Bundle nb = new Bundle();
		Notes.storeInBundle(nb);
		StringBuilder byDepth = new StringBuilder();
		for (Notes.Record r : Notes.getRecords(2)) byDepth.append(r.depth()).append(':').append(((Notes.LandmarkRecord) r).title()).append(';');
		line("NOTES", again2, removed, removedNone, Notes.contains(Notes.Landmark.SHOP, 6), Notes.contains(Notes.Landmark.SHOP, 5),
				Notes.getRecords(Notes.LandmarkRecord.class).size(), hex(byDepth.toString()), nb.toString());
		Notes.reset();
	}

	// the pushed block of Dungeon.init, its lines repeated: the generator's state before each call
	static void initBlock(long seed) throws Exception {
		Random.pushGenerator(seed + 1);
		long s0 = topState();
		Scroll.initLabels();
		long s1 = topState();
		Potion.initColors();
		long s2 = topState();
		Ring.initGems();
		long s3 = topState();
		SpecialRoom.initForRun();
		long s4 = topState();
		SecretRoom.initForRun();
		long s5 = topState();
		Generator.fullReset();
		long s6 = topState();
		Random.resetGenerators();
		line("INIT", seed, s0, s1, s2, s3, s4, s5, s6);
	}

	// what Dungeon.init leaves in the state Dungeon and its bookkeeping own
	static void runState(long seed) throws Exception {
		Bundle stats = new Bundle();
		Statistics.storeInBundle(stats);
		Bundle lim = new Bundle();
		Dungeon.LimitedDrops.store(lim);
		Bundle notes = new Bundle();
		Notes.storeInBundle(notes);
		Bundle quick = new Bundle();
		Dungeon.quickslot.storePlaceholders(quick);
		Bundle badges = new Bundle();
		Badges.saveLocal(badges);
		Bundle ids = new Bundle();
		Actor.storeNextID(ids);
		line("RUN", seed, Dungeon.initialVersion, Dungeon.version, Dungeon.challenges, Dungeon.mobsToChampion,
				Dungeon.depth, Dungeon.branch, Dungeon.gold, Dungeon.energy, Dungeon.generatedLevels.size(),
				Dungeon.droppedItems.size, Dungeon.chapters.size(), Dungeon.level == null, stackSize(),
				Dungeon.hero != null);
		line("RUNSTATS", seed, sorted(stats));
		line("RUNBUNDLES", seed, lim.toString(), notes.toString(), quick.toString(), badges.toString(), ids.toString());
	}

	// a bundle's JSON with item_types_discovered (a HashSet<Class>) sorted, as the levelgen dump does
	static String sorted(Bundle b) throws Exception {
		Class<?>[] cls = b.getClassArray("item_types_discovered");
		if (cls != null) {
			java.util.Arrays.sort(cls, Comparator.comparing(Class::getName));
			b.put("item_types_discovered", cls);
		}
		return b.toString();
	}

	// A new game for seed 1, floors 1 and 2 as the levelgen oracle makes them: game.dat as each
	// saveAll writes it, what GamesInProgress reads back from it, then deleteGame
	static void saves() throws Exception {
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Dungeon.customSeedText = "";
		Dungeon.seed = 1;
		Actor.fixTime();
		Mob.clearHeldAllies();
		Dungeon.init();
		Level level = Dungeon.newLevel();
		Dungeon.switchLevel(level, -1);
		gameFile("floor1");

		LevelTransition exit = level.getTransition(LevelTransition.Type.REGULAR_EXIT);
		Level.beforeTransition();
		Actor.fixTime();
		Mob.holdAllies(Dungeon.level);
		Dungeon.saveAll();
		Dungeon.depth = exit.destDepth;
		Dungeon.branch = exit.destBranch;
		level = Dungeon.newLevel();
		Dungeon.switchLevel(level, level.getTransition(exit.destType).cell());
		gameFile("floor2");

		Dungeon.deleteGame(1, true);
		StringBuilder names = new StringBuilder();
		for (String f : FileUtils.filesInDir(GamesInProgress.gameFolder(1))) names.append(f).append(',');
		line("DELETED", names, FileUtils.fileLength(GamesInProgress.gameFile(1)), GamesInProgress.check(1) == null,
				GamesInProgress.gameExists(1), GamesInProgress.firstEmpty());
	}

	static void gameFile(String tag) throws Exception {
		Bundle b = FileUtils.bundleFromFile(GamesInProgress.gameFile(1));
		line("GAMEDAT", tag, b.toString());
		StringBuilder names = new StringBuilder();
		List<String> files = new ArrayList<>(FileUtils.filesInDir(GamesInProgress.gameFolder(1)));
		files.sort(Comparator.naturalOrder());
		for (String f : files) names.append(f).append(',');
		GamesInProgress.setUnknown(1);
		GamesInProgress.Info i = GamesInProgress.check(1);
		line("INFO", tag, names, i.slot, i.depth, i.version, i.challenges, i.seed, hex(i.customSeed), i.daily,
				i.dailyReplay, i.lastPlayed, i.goldCollected, i.maxDepth, i.level, i.heroClass, i.armorTier,
				GamesInProgress.firstEmpty(), GamesInProgress.checkAll().size());
	}

	static void deleteTree(Path p) throws java.io.IOException {
		if (!java.nio.file.Files.exists(p)) {
			return;
		}
		try (var walk = java.nio.file.Files.walk(p)) {
			List<Path> all = new ArrayList<>();
			walk.forEach(all::add);
			all.sort(Comparator.reverseOrder());
			for (Path q : all) {
				java.nio.file.Files.deleteIfExists(q);
			}
		}
	}
}
