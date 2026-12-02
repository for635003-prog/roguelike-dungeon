import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.watabou.noosa.Game;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

// Prints the files the original's saves write for a new Warrior game, for the save round trip of
// tests/spec/boot_smoke.spec.luau:
//   bash tools/oracle/run-boot.sh > tests/fixtures/boot.txt
// The game is started as InterlevelScene starts one (Dungeon.init, newLevel, switchLevel, which
// saves), with the custom seed the smoke run types ("BOOT-112"), then goes down to floor 2 as
// InterlevelScene's descend does (saveAll, newLevel, switchLevel), then is restored as
// InterlevelScene's restore does after a relaunch (loadGame, loadLevel, switchLevel, which saves
// again). After each step every file of the game folder is printed: "F <step> <path> <json>".
// Set up as GameSceneOracle sets up a game: a headless application, a temporary profile, the
// unseeded generators new java.util.Random(4242) and (31 * 4242), the tutorial off and the first
// guide pages found (EntranceRoom places them from a generator no run repeats), no holiday.
public class BootOracle {

	static final StringBuilder out = new StringBuilder();
	static String SEED = "BOOT-112";

	static void set(Object o, Class<?> c, String name, Object v) throws Exception {
		Field f = c.getDeclaredField(name);
		f.setAccessible(true);
		f.set(o, v);
	}

	static void unseeded() throws Exception {
		ArrayDeque<java.util.Random> gens = new ArrayDeque<>();
		gens.push(new java.util.Random(4242));
		set(null, Random.class, "generators", gens);
		set(null, Collections.class, "r", new java.util.Random(31 * 4242));
	}

	static void files(String step) throws Exception {
		List<String> names = new ArrayList<>(FileUtils.filesInDir(GamesInProgress.gameFolder(1)));
		names.sort(Comparator.naturalOrder());
		for (String n : names) {
			String path = GamesInProgress.gameFolder(1) + "/" + n;
			out.append("F ").append(step).append(' ').append(path).append(' ')
					.append(FileUtils.bundleFromFile(path).toString()).append('\n');
		}
	}

	public static void main(String[] args) throws Exception {
		if (args.length > 0) SEED = args[0];
		Path profile = java.nio.file.Files.createTempDirectory("boot-profile");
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
			try (var walk = java.nio.file.Files.walk(profile)) {
				List<Path> all = new ArrayList<>();
				walk.forEach(all::add);
				all.sort(Comparator.reverseOrder());
				for (Path p : all) java.nio.file.Files.deleteIfExists(p);
			}
		}
		System.exit(code);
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

		unseeded();
		SPDSettings.intro(false);
		set(null, com.shatteredpixel.shatteredpixeldungeon.utils.Holiday.class, "cached",
				com.shatteredpixel.shatteredpixeldungeon.utils.Holiday.NONE);
		Document.ADVENTURERS_GUIDE.findPage(Document.GUIDE_INTRO);
		Document.ADVENTURERS_GUIDE.readPage(Document.GUIDE_INTRO);
		Document.ADVENTURERS_GUIDE.findPage(Document.GUIDE_SEARCHING);
		SPDSettings.customSeed(SEED);
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		GamesInProgress.randomizedClass = false;
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;

		// InterlevelScene.create() takes the seed, then descend() with no hero makes a new game
		Dungeon.initSeed();
		Mob.clearHeldAllies();
		Dungeon.init();
		Level level = Dungeon.newLevel();
		Dungeon.switchLevel(level, -1);
		out.append("S seed ").append(Dungeon.seed).append(' ').append(Dungeon.customSeedText).append('\n');
		files("floor1");

		// InterlevelScene.descend() with a hero: down the regular exit
		LevelTransition exit = level.getTransition(LevelTransition.Type.REGULAR_EXIT);
		Level.beforeTransition();
		Mob.holdAllies(Dungeon.level);
		Dungeon.saveAll();
		Dungeon.depth = exit.destDepth;
		Dungeon.branch = exit.destBranch;
		level = Dungeon.newLevel();
		Dungeon.switchLevel(level, level.getTransition(exit.destType).cell());
		files("floor2");

		// InterlevelScene.restore(): the game read back from its files
		Dungeon.hero = null;
		Dungeon.level = null;
		Mob.clearHeldAllies();
		Dungeon.loadGame(1);
		level = Dungeon.loadLevel(1);
		Dungeon.switchLevel(level, Dungeon.hero.pos);
		files("restored");
	}
}
