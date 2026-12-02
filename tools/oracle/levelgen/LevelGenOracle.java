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
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Blacksmith;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Imp;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Wandmaker;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SpecialRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.shatteredpixel.shatteredpixeldungeon.utils.DungeonSeed;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;

import java.io.IOException;
import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;

// Runs the original's new-game path headless and prints, for a seed, what floors 1-5 hold when
// Dungeon.newLevel() returns: map, flag arrays, rooms, doors, traps, plants, heaps, mobs, blobs,
// transitions, feeling, and the generator stack's position after every pushGenerator block.
// The original is compiled from ../spd-reference unchanged; see README.md for the format.
//
//   bash tools/oracle/run-levelgen.sh --seed 1 > tests/fixtures/levels/seed-1.json
//   bash tools/oracle/run-levelgen.sh --rooms --seed 1 > tests/fixtures/levels/rooms-seed-1.json
public class LevelGenOracle {

	static final String FORMAT = "levelgen-1";
	// desktop/build.gradle: appVersionName and appVersionCode, which the desktop jar's manifest carries
	static final String GAME_VERSION = "4.0.3";
	static final int GAME_VERSION_CODE = 932;

	static final String[] FLAGS = { "passable", "losBlocking", "flamable", "secret", "solid", "avoid",
			"water", "pit", "openSpace", "discoverable" };

	// Rooms that pick their items from a HashMap keyed by Class, or (ShopRoom's bag) by an object:
	// Java walks it in identity-hash order, which the seed does not decide (any change to the JVM or
	// its flags changes it), so the item classes these rooms hold are not part of what a seed
	// reproduces. See README.md.
	static final String[] IDENTITY_ORDERED = { "levels.rooms.secret.SecretLaboratoryRoom",
			"levels.rooms.secret.SecretLibraryRoom", "levels.rooms.special.ShopRoom" };

	static boolean roomsMode;
	// --returning: the profile a finished first run leaves behind instead of a first install
	static boolean returning;
	// --from F: floors before F are made but not printed; the dump starts at F and carries the game
	// file Dungeon.saveAll() wrote on the way down to F (`from`), so that a port can load the run
	// there instead of making every floor above it (README.md, "Starting deeper")
	static int fromDepth = 1;
	// --reload: on the way down to F the original loads the game file it has just written
	// (Dungeon.loadGame) before going on, as a port does with `from`; a check that the save holds
	// everything the floors below F read, not a mode fixtures are made in
	static boolean reloadAtFrom;
	// --mine: the hero goes down the main path until a floor has the Blacksmith's branch exit and
	// takes it into the mining level (branch 1). Only that floor is printed; `from` is the game file
	// saved on the way into it (README.md, "The mining level")
	static boolean mineMode;
	// --vault: as --mine, with the Imp's branch exit instead (AmbitiousImpRoom, floor 17, 18 or 19;
	// floor 19 always has it): the hero passes the Blacksmith's and takes the first branch exit of
	// floor 16 or deeper into the vault (VaultLevel, branch 1). Only that floor is printed
	// (README.md, "The vault")
	static boolean vaultMode;
	// --quest-type T: Blacksmith.Quest's private type is set to T (1 crystal, 2 gnoll, 3 fungi) by
	// reflection just before the hero takes the branch exit, so the saved game and the mining level
	// both have it; the original rolls 1 or 2 and never 3, whose level is still in the code
	static int questType;
	// rooms mode: what each builder run returned on the floor being made (filled by builtRooms)
	static final List<String> builds = new ArrayList<>();

	public static void main(String[] args) throws Exception {
		Long seed = null;
		String seedText = null;
		// floors 1 to `floors`: a floor depends on the run state the ones before it leave behind
		int floors = 5;
		long unseeded = 0;
		for (int i = 0; i < args.length; i++) {
			switch (args[i]) {
				case "--seed":
					seed = Long.parseLong(args[++i]);
					// what initSeed gives without a custom seed (DungeonSeed.randomSeed), the path --seed
					// replays. Other seeds come from a custom seed (negative numbers, through
					// --seed-text) or a daily run (lastDaily + TOTAL_SEEDS), which is not replayed.
					if (seed < 0 || seed >= DungeonSeed.TOTAL_SEEDS) {
						throw new IllegalArgumentException("--seed " + seed + " is outside [0, "
								+ DungeonSeed.TOTAL_SEEDS + "), where a new game's seed lies when no custom seed"
								+ " is set; give a negative custom seed as --seed-text, daily runs are not replayed");
					}
					break;
				case "--seed-text":
					seedText = args[++i];
					break;
				case "--floors":
					floors = Integer.parseInt(args[++i]);
					break;
				case "--unseeded":
					unseeded = Long.parseLong(args[++i]);
					break;
				case "--rooms":
					roomsMode = true;
					break;
				case "--returning":
					returning = true;
					break;
				case "--from":
					fromDepth = Integer.parseInt(args[++i]);
					break;
				case "--reload":
					reloadAtFrom = true;
					break;
				case "--mine":
					mineMode = true;
					break;
				case "--vault":
					vaultMode = true;
					break;
				case "--quest-type":
					questType = Integer.parseInt(args[++i]);
					break;
				default:
					throw new IllegalArgumentException("unknown argument " + args[i] + "\nusage: [--rooms] [--returning]"
							+ " (--seed N | --seed-text TEXT) [--floors 5] [--from 1] [--reload] [--mine [--quest-type T] | --vault]"
							+ " [--unseeded N]");
			}
		}
		if ((seed == null) == (seedText == null)) {
			throw new IllegalArgumentException("give exactly one of --seed N or --seed-text TEXT");
		}
		if (floors < 1) {
			throw new IllegalArgumentException("--floors must be 1 or more");
		}
		if (fromDepth < 1 || fromDepth > floors) {
			throw new IllegalArgumentException("--from must be between 1 and --floors");
		}
		if (mineMode && (fromDepth != 1 || roomsMode)) {
			throw new IllegalArgumentException("--mine prints the mining level only: no --from, no --rooms");
		}
		if (vaultMode && (mineMode || fromDepth != 1 || roomsMode)) {
			throw new IllegalArgumentException("--vault prints the vault only: no --mine, no --from, no --rooms");
		}
		if (questType != 0 && !mineMode) {
			throw new IllegalArgumentException("--quest-type needs --mine");
		}
		if (reloadAtFrom && fromDepth == 1) {
			throw new IllegalArgumentException("--reload needs --from 2 or deeper");
		}

		Path profile = java.nio.file.Files.createTempDirectory("levelgen-profile");
		int code = 0;
		try {
			String out = run(profile, seed, seedText, floors, unseeded);
			OutputStream o = System.out;
			o.write(out.getBytes(StandardCharsets.UTF_8));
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

	static String run(Path profile, Long seed, String seedText, int toDepth, long unseeded) throws Exception {
		// ---- the platform, as DesktopLauncher sets it up, on libGDX's headless backend ----
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());
		Game.version = GAME_VERSION;
		Game.versionCode = GAME_VERSION_CODE;
		String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);

		LevelGenRng.install(unseeded);
		// java.util.Collections' own static generator (a bare Collections.shuffle(list): the vault's
		// consumables, VaultLevel.setupConsumables) is made clock-seeded on its first use; it gets
		// the fixed seed `unseeded` too (run-levelgen.sh opens java.util for it)
		Field collectionsR = java.util.Collections.class.getDeclaredField("r");
		collectionsR.setAccessible(true);
		collectionsR.set(null, new java.util.Random(unseeded));
		LevelGenRng.Section init = new LevelGenRng.Section("init");
		LevelGenRng.begin(init);

		if (returning) {
			// ---- a returning player: what a finished first run leaves in the profile ----
			// The intro is over (GameScene.endIntro, or HeroSelectScene.update once Rankings holds a
			// run) and every page of the adventurer's guide has been found and read. Written to the
			// temporary profile as the original writes them, then the journal is unloaded so that
			// HeroSelectScene's Journal.loadGlobal() below reads it back from the file.
			SPDSettings.intro(false);
			for (String page : Document.ADVENTURERS_GUIDE.pageNames()) {
				Document.ADVENTURERS_GUIDE.findPage(page);
				Document.ADVENTURERS_GUIDE.readPage(page);
			}
			Journal.saveGlobal(true);
			Journal.unload();
		}

		// ---- TitleScene (no games in progress): Play ----
		GamesInProgress.selectedClass = null;
		GamesInProgress.curSlot = 1;

		// ---- HeroSelectScene.create, then the Warrior is picked ----
		Dungeon.hero = null;
		Badges.loadGlobal();
		Journal.loadGlobal();
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		GamesInProgress.randomizedClass = false;

		// ---- the start button ----
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		if (seedText != null) {
			SPDSettings.customSeed(seedText);
			Dungeon.initSeed();
		} else {
			// what initSeed does when no custom seed is set, with the seed fixed instead of random
			Dungeon.customSeedText = "";
			Dungeon.seed = seed;
		}

		// the profile as the new game finds it: the parts of it that level generation reads
		boolean intro = SPDSettings.intro();
		List<Object> guidePages = guidePages();

		// ---- InterlevelScene's loader, mode DESCEND, hero == null: descend() ----
		Actor.fixTime();
		Mob.clearHeldAllies();
		LevelGenRng.beforeInit();
		Dungeon.init();
		LevelGenRng.reinstallAfterReset();
		LevelGenRng.end(init);
		String initRun = runState(true);

		List<String> floors = new ArrayList<>();
		String from = null;
		Level level = null;
		boolean inMine = false;
		for (int depth = 1; depth <= toDepth; depth++) {
			LevelTransition exit = null;
			if (depth > 1) {
				// the hero takes the exit at once: Level.activateTransition, then InterlevelScene's
				// loader, mode DESCEND, hero != null: descend()
				exit = level.getTransition(LevelTransition.Type.REGULAR_EXIT);
				if (mineMode || (vaultMode && Dungeon.depth >= 16)) {
					// --mine: the Blacksmith's branch exit, when this floor has one, instead; --vault:
					// the Imp's, on floor 16 or deeper
					for (LevelTransition t : level.transitions) {
						if (t.type == LevelTransition.Type.BRANCH_EXIT) {
							exit = t;
							inMine = true;
							depth--; // the mining level is at the same depth, in branch 1
							break;
						}
					}
					if (inMine && questType != 0) {
						Field type = Blacksmith.Quest.class.getDeclaredField("type");
						type.setAccessible(true);
						type.setInt(null, questType);
					}
				}
				Level.beforeTransition();
				Actor.fixTime();
				Mob.holdAllies(Dungeon.level);
				Dungeon.saveAll();
				if (depth == fromDepth || inMine) {
					// the game file as saveAll wrote it: what a port loads to start here
					Bundle game = FileUtils.bundleFromFile(GamesInProgress.gameFile(GamesInProgress.curSlot));
					from = LevelGenJson.obj("depth", exit.destDepth, "branch", exit.destBranch, "destType",
							exit.destType, "game", game.toString());
					if (reloadAtFrom) {
						LevelGenRng.pause(true);
						Dungeon.loadGame(GamesInProgress.curSlot);
						LevelGenRng.pause(false);
					}
				}
				Dungeon.depth = exit.destDepth;
				Dungeon.branch = exit.destBranch;
				if (Dungeon.levelHasBeenGenerated(Dungeon.depth, Dungeon.branch)) {
					throw new IllegalStateException("depth " + Dungeon.depth + " was generated already");
				}
			}

			LevelGenRng.pause(true);
			long levelSeed = Dungeon.seedCurDepth();
			LevelGenRng.pause(false);

			LevelGenRng.Section sec = new LevelGenRng.Section("depth " + Dungeon.depth);
			builds.clear();
			LevelGenRng.begin(sec);
			level = Dungeon.newLevel();
			LevelGenRng.end(sec);

			// some storeInBundle methods read Dungeon.level (Blob: its length), which the real game
			// has set by the time it saves; it is set for the dump only and put back
			if (mineMode || vaultMode ? inMine : depth >= fromDepth) {
				Dungeon.level = level;
				floors.add(roomsMode ? roomsFloor(level, levelSeed) : floor(level, levelSeed, sec));
				Dungeon.level = null;
			}

			if (depth == 1 && !inMine) {
				Dungeon.switchLevel(level, -1);
			} else {
				LevelTransition dest = level.getTransition(exit.destType);
				Dungeon.switchLevel(level, dest.cell());
			}
			if (inMine) {
				break;
			}
		}
		if (mineMode && !inMine) {
			throw new IllegalStateException("no floor down to " + toDepth + " has the Blacksmith's branch exit");
		}
		if (vaultMode && !inMine) {
			throw new IllegalStateException("no floor from 16 down to " + toDepth + " has the Imp's branch exit");
		}

		StringBuilder b = new StringBuilder();
		b.append("{\n");
		b.append("\"format\": ").append(LevelGenJson.quote(FORMAT)).append(",\n");
		b.append("\"mode\": ").append(LevelGenJson.quote(roomsMode ? "rooms" : "full")).append(",\n");
		b.append("\"original\": ").append(LevelGenJson.quote("Shattered Pixel Dungeon " + GAME_VERSION))
				.append(",\n");
		b.append("\"versionCode\": ").append(GAME_VERSION_CODE).append(",\n");
		b.append("\"jdk\": ").append(LevelGenJson.quote(System.getProperty("java.version"))).append(",\n");
		b.append("\"seed\": ").append(LevelGenJson.quote(Long.toString(Dungeon.seed))).append(",\n");
		// convertToCode takes only [0, TOTAL_SEEDS); a negative custom seed ("-5") has no code
		boolean hasCode = Dungeon.seed >= 0 && Dungeon.seed < DungeonSeed.TOTAL_SEEDS;
		b.append("\"seedCode\": ").append(LevelGenJson.val(hasCode ? DungeonSeed.convertToCode(Dungeon.seed) : null))
				.append(",\n");
		b.append("\"customSeed\": ").append(LevelGenJson.quote(Dungeon.customSeedText)).append(",\n");
		b.append("\"heroClass\": ").append(LevelGenJson.quote(HeroClass.WARRIOR.name())).append(",\n");
		b.append("\"profile\": ").append(LevelGenJson.quote(returning ? "returning" : "first-install")).append(",\n");
		b.append("\"intro\": ").append(intro).append(",\n");
		b.append("\"guidePages\": ").append(LevelGenJson.obj(guidePages.toArray())).append(",\n");
		b.append("\"unseeded\": ").append(LevelGenJson.quote(Long.toString(unseeded))).append(",\n");
		if (from != null) {
			b.append("\"from\": ").append(from).append(",\n");
		}
		b.append("\"identityOrdered\": ").append(LevelGenJson.val(List.of((Object[]) IDENTITY_ORDERED)))
				.append(",\n");
		if (!roomsMode) {
			b.append("\"init\": {\n");
			b.append("\"rng\": ").append(LevelGenJson.lines(phases(init), "")).append(",\n");
			b.append("\"baseDraws\": ").append(init.baseDraws).append(",\n");
			b.append("\"run\": ").append(initRun).append("\n");
			b.append("},\n");
		}
		b.append("\"floors\": [\n");
		for (int i = 0; i < floors.size(); i++) {
			b.append(floors.get(i)).append(i + 1 < floors.size() ? ",\n" : "\n");
		}
		b.append("]\n}\n");
		return b.toString();
	}

	// ---------- one floor ----------

	static String floor(Level level, long levelSeed, LevelGenRng.Section sec) throws Exception {
		List<String> f = new ArrayList<>();
		head(f, level, levelSeed);
		f.add(kv("width", level.width()));
		f.add(kv("height", level.height()));
		f.add(kv("viewDistance", level.viewDistance));
		f.add(kv("locked", level.locked));
		f.add(kv("entrance", level.entrance()));
		f.add(kv("exit", level.exit()));

		List<String> rows = new ArrayList<>();
		for (int y = 0; y < level.height(); y++) {
			StringBuilder r = new StringBuilder("[");
			for (int x = 0; x < level.width(); x++) {
				if (x > 0) {
					r.append(',');
				}
				r.append(level.map[x + y * level.width()]);
			}
			rows.add(r.append(']').toString());
		}
		f.add("\"map\": " + LevelGenJson.lines(rows, ""));

		for (String name : FLAGS) {
			boolean[] a = (boolean[]) Level.class.getField(name).get(level);
			List<String> fr = new ArrayList<>();
			for (int y = 0; y < level.height(); y++) {
				StringBuilder r = new StringBuilder();
				for (int x = 0; x < level.width(); x++) {
					r.append(a[x + y * level.width()] ? '1' : '0');
				}
				fr.add(LevelGenJson.quote(r.toString()));
			}
			f.add(LevelGenJson.quote(name) + ": " + LevelGenJson.lines(fr, ""));
		}
		// what the level saves of itself: visited and mapped as rows, like the flags, and the rest of
		// its bundle without what the floor already lists (README.md, "Format")
		for (String name : new String[] { "visited", "mapped" }) {
			boolean[] a = (boolean[]) Level.class.getField(name).get(level);
			List<String> fr = new ArrayList<>();
			for (int y = 0; y < level.height(); y++) {
				StringBuilder r = new StringBuilder();
				for (int x = 0; x < level.width(); x++) {
					r.append(a[x + y * level.width()] ? '1' : '0');
				}
				fr.add(LevelGenJson.quote(r.toString()));
			}
			f.add(LevelGenJson.quote(name) + ": " + LevelGenJson.lines(fr, ""));
		}
		f.add("\"levelBundle\": " + levelBundle(level));

		IdentityHashMap<Room, Integer> index = indexOf(level instanceof RegularLevel ? rooms(level) : null);
		if (level instanceof RegularLevel) {
			List<Room> rooms = rooms(level);
			f.add(kv("roomEntrance", index.getOrDefault((Room) field(level, "roomEntrance"), -1)));
			f.add(kv("roomExit", index.getOrDefault((Room) field(level, "roomExit"), -1)));

			IdentityHashMap<Room.Door, Integer> doorIndex = new IdentityHashMap<>();
			List<String> doors = new ArrayList<>();
			List<String> roomLines = new ArrayList<>();
			for (Room r : rooms) {
				for (Map.Entry<Room, Room.Door> e : r.connected.entrySet()) {
					Room.Door d = e.getValue();
					if (d != null && !doorIndex.containsKey(d)) {
						doorIndex.put(d, doors.size());
						doors.add(LevelGenJson.obj("i", doors.size(), "cell", level.pointToCell(d), "x", d.x, "y",
								d.y, "type", d.type, "rooms", List.of(index.get(r), index.getOrDefault(e.getKey(), -1))));
					}
				}
				roomLines.add(room(r, index, doorIndex));
			}
			f.add("\"rooms\": " + LevelGenJson.lines(roomLines, ""));
			f.add("\"doors\": " + LevelGenJson.lines(doors, ""));
		}

		List<String> transitions = new ArrayList<>();
		for (LevelTransition t : level.transitions) {
			transitions.add(LevelGenJson.obj("type", t.type, "cell", t.cell(), "left", t.left, "top", t.top,
					"right", t.right, "bottom", t.bottom, "destDepth", t.destDepth, "destBranch", t.destBranch,
					"destType", t.destType));
		}
		f.add("\"transitions\": " + LevelGenJson.lines(transitions, ""));

		List<Trap> traps = new ArrayList<>(level.traps.valueList());
		traps.sort(Comparator.comparingInt(t -> t.pos));
		List<String> trapLines = new ArrayList<>();
		for (Trap t : traps) {
			trapLines.add(LevelGenJson.obj("cell", t.pos, "room", roomAt(level, index, t.pos), "class",
					name(t.getClass()), "visible", t.visible,
					"active", t.active, "bundle", LevelGenJson.raw(LevelGenJson.bundle(t))));
		}
		f.add("\"traps\": " + LevelGenJson.lines(trapLines, ""));

		List<Plant> plants = new ArrayList<>(level.plants.valueList());
		plants.sort(Comparator.comparingInt(p -> p.pos));
		List<String> plantLines = new ArrayList<>();
		for (Plant p : plants) {
			plantLines.add(LevelGenJson.obj("cell", p.pos, "room", roomAt(level, index, p.pos), "class",
					name(p.getClass()), "bundle",
					LevelGenJson.raw(LevelGenJson.bundle(p))));
		}
		f.add("\"plants\": " + LevelGenJson.lines(plantLines, ""));

		List<Heap> heaps = new ArrayList<>(level.heaps.valueList());
		heaps.sort(Comparator.comparingInt(h -> h.pos));
		List<String> heapLines = new ArrayList<>();
		for (Heap h : heaps) {
			List<Object> items = new ArrayList<>();
			for (Item it : h.items) {
				items.add(name(it.getClass()));
			}
			heapLines.add(LevelGenJson.obj("cell", h.pos, "room", roomAt(level, index, h.pos), "type", h.type,
					"items", items, "bundle",
					LevelGenJson.raw(LevelGenJson.bundle(h))));
		}
		f.add("\"heaps\": " + LevelGenJson.lines(heapLines, ""));

		// level.mobs is a HashSet of objects with identity hashes: its order differs run to run
		List<Mob> mobs = new ArrayList<>(level.mobs);
		mobs.sort(Comparator.<Mob>comparingInt(m -> m.pos).thenComparing(m -> m.getClass().getName()));
		List<String> mobLines = new ArrayList<>();
		for (Mob m : mobs) {
			mobLines.add(LevelGenJson.obj("cell", m.pos, "room", roomAt(level, index, m.pos), "class",
					name(m.getClass()), "bundle",
					LevelGenJson.raw(LevelGenJson.bundle(m))));
		}
		f.add("\"mobs\": " + LevelGenJson.lines(mobLines, ""));

		// level.blobs is a HashMap keyed by Class (identity hashes): sorted by class name
		List<Blob> blobs = new ArrayList<>(level.blobs.values());
		blobs.sort(Comparator.comparing(bl -> bl.getClass().getName()));
		List<String> blobLines = new ArrayList<>();
		for (Blob bl : blobs) {
			blobLines.add(LevelGenJson.obj("class", name(bl.getClass()), "volume", bl.volume, "bundle",
					LevelGenJson.raw(LevelGenJson.bundle(bl))));
		}
		f.add("\"blobs\": " + LevelGenJson.lines(blobLines, ""));

		f.add("\"customTiles\": " + LevelGenJson.lines(tilemaps(level.customTiles), ""));
		f.add("\"customTerrain\": " + LevelGenJson.lines(tilemaps(level.customTerrain), ""));
		f.add("\"customWalls\": " + LevelGenJson.lines(tilemaps(level.customWalls), ""));

		f.add("\"rng\": " + LevelGenJson.lines(phases(sec), ""));
		f.add(kv("baseDraws", sec.baseDraws));
		f.add("\"run\": " + runState(false));
		return "{\n" + String.join(",\n", f) + "\n}";
	}

	static void head(List<String> f, Level level, long levelSeed) {
		f.add(kv("depth", Dungeon.depth));
		f.add(kv("branch", Dungeon.branch));
		f.add(kv("level", name(level.getClass())));
		f.add(kv("levelSeed", Long.toString(levelSeed)));
		f.add(kv("feeling", level.feeling));
	}

	static String roomsFloor(Level level, long levelSeed) {
		List<String> f = new ArrayList<>();
		head(f, level, levelSeed);
		f.add("\"builds\": " + LevelGenJson.lines(new ArrayList<>(builds), ""));
		return "{\n" + String.join(",\n", f) + "\n}";
	}

	// Called through JDI by LevelGenRooms at the line of RegularLevel.build() that hands the
	// builder's rooms to the painter (`return painter().paint(this, rooms);`). Reads, never writes.
	@SuppressWarnings("unchecked")
	public static void builtRooms(Object levelObj, Object initRoomsObj) throws Exception {
		Level level = (Level) levelObj;
		List<Room> rooms = rooms(level);
		List<Room> input = (List<Room>) initRoomsObj;
		IdentityHashMap<Room, Integer> index = indexOf(rooms);
		List<Object> in = new ArrayList<>();
		for (Room r : input) {
			in.add(LevelGenJson.raw(LevelGenJson.obj("class", name(r.getClass()), "out", index.getOrDefault(r, -1))));
		}
		List<String> out = new ArrayList<>();
		for (Room r : rooms) {
			out.add(room(r, index, null));
		}
		builds.add(LevelGenJson.obj("build", builds.size() + 1, "phase", LevelGenRng.topPhase(), "draws",
				LevelGenRng.topDraws(), "state", LevelGenRng.topState(), "input", in, "rooms",
				LevelGenJson.raw(LevelGenJson.lines(out, "  "))));
	}

	// ---------- pieces ----------

	static String room(Room r, IdentityHashMap<Room, Integer> index, IdentityHashMap<Room.Door, Integer> doors) {
		List<Object> connected = new ArrayList<>();
		for (Map.Entry<Room, Room.Door> e : r.connected.entrySet()) {
			Integer d = (doors == null || e.getValue() == null) ? null : doors.get(e.getValue());
			connected.add(LevelGenJson.raw(LevelGenJson.arr(java.util.Arrays.asList(index.getOrDefault(e.getKey(), -1), d))));
		}
		List<Object> neighbours = new ArrayList<>();
		for (Room n : r.neigbours) {
			neighbours.add(index.getOrDefault(n, -1));
		}
		String sizeCat = r instanceof StandardRoom && ((StandardRoom) r).sizeCat != null
				? ((StandardRoom) r).sizeCat.name() : null;
		return LevelGenJson.obj("i", index.get(r), "class", name(r.getClass()), "left", r.left, "top", r.top,
				"right", r.right, "bottom", r.bottom, "sizeCat", sizeCat, "connected", connected, "neighbours",
				neighbours);
	}

	// Level.storeInBundle's keys whose values the floor lists already, or as rows (visited, mapped)
	static final String[] LEVEL_BUNDLE_ELSEWHERE = { "map", "visited", "mapped", "transitions", "heaps", "plants",
			"traps", "customTiles", "customTerrain", "customWalls", "mobs", "blobs" };

	// What Bundle.put(key, level) stores for the level, without LEVEL_BUNDLE_ELSEWHERE: the version,
	// size, feeling, lock, the mobs to spawn, the respawner, targeted cells and, for a RegularLevel,
	// its rooms.
	static String levelBundle(Level level) {
		Bundle outer = new Bundle();
		outer.put("o", level);
		org.json.JSONObject o = new org.json.JSONObject(outer.toString()).getJSONObject("o");
		for (String k : LEVEL_BUNDLE_ELSEWHERE) {
			o.remove(k);
		}
		return LevelGenJson.canon(o);
	}

	static List<String> tilemaps(List<CustomTilemap> list) {
		List<String> out = new ArrayList<>();
		for (CustomTilemap t : list) {
			out.add(LevelGenJson.obj("class", name(t.getClass()), "tileX", t.tileX, "tileY", t.tileY, "tileW",
					t.tileW, "tileH", t.tileH, "bundle", LevelGenJson.raw(LevelGenJson.bundle(t))));
		}
		return out;
	}

	static List<String> phases(LevelGenRng.Section s) {
		List<String> out = new ArrayList<>();
		for (LevelGenRng.Phase p : s.phases) {
			out.add(LevelGenJson.obj("n", p.n, "parent", p.parent, "depth", p.depth, "at", p.at, "seeded", p.seeded,
					"start", p.start, "draws", p.draws, "end", p.end, "parentDraws", p.parentDraws, "parentState",
					p.parentState, "closedBy", p.closedBy));
		}
		return out;
	}

	// The adventurer's guide, page by page in the document's order, as alternating names and states:
	// 0 not found, 1 found, 2 read (Document.NOT_FOUND, FOUND, READ).
	static List<Object> guidePages() {
		List<Object> out = new ArrayList<>();
		for (String page : Document.ADVENTURERS_GUIDE.pageNames()) {
			out.add(page);
			out.add(Document.ADVENTURERS_GUIDE.isPageRead(page) ? Document.READ
					: Document.ADVENTURERS_GUIDE.isPageFound(page) ? Document.FOUND : Document.NOT_FOUND);
		}
		return out;
	}

	// The run-wide state that carries from floor to floor, stored as Dungeon.saveGame stores it.
	static String runState(boolean withLabels) {
		Bundle b = new Bundle();
		Bundle limDrops = new Bundle();
		Dungeon.LimitedDrops.store(limDrops);
		b.put("limited_drops", limDrops);
		Bundle quests = new Bundle();
		Ghost.Quest.storeInBundle(quests);
		Wandmaker.Quest.storeInBundle(quests);
		Blacksmith.Quest.storeInBundle(quests);
		Imp.Quest.storeInBundle(quests);
		b.put("quests", quests);
		SpecialRoom.storeRoomsInBundle(b);
		SecretRoom.storeRoomsInBundle(b);
		Statistics.storeInBundle(b);
		Generator.storeInBundle(b);
		if (withLabels) {
			Scroll.save(b);
			Potion.save(b);
			Ring.save(b);
		}
		return LevelGenJson.bundle(b);
	}

	@SuppressWarnings("unchecked")
	static List<Room> rooms(Level level) throws Exception {
		return (List<Room>) field(level, "rooms");
	}

	static Object field(Object o, String name) throws Exception {
		Field f = RegularLevel.class.getDeclaredField(name);
		f.setAccessible(true);
		return f.get(o);
	}

	static IdentityHashMap<Room, Integer> indexOf(List<Room> rooms) {
		IdentityHashMap<Room, Integer> index = new IdentityHashMap<>();
		if (rooms != null) {
			for (int i = 0; i < rooms.size(); i++) {
				index.put(rooms.get(i), i);
			}
		}
		return index;
	}

	static String name(Class<?> c) {
		String n = c.getName();
		return n.startsWith(LevelGenRng.PKG) ? n.substring(LevelGenRng.PKG.length()) : n;
	}

	// The index of the room RegularLevel.room(cell) finds for a cell, or -1.
	static int roomAt(Level level, IdentityHashMap<Room, Integer> index, int cell) {
		if (!(level instanceof RegularLevel)) {
			return -1;
		}
		Room r = ((RegularLevel) level).room(cell);
		return r == null ? -1 : index.getOrDefault(r, -1);
	}

	static String kv(String k, Object v) {
		return LevelGenJson.quote(k) + ": " + LevelGenJson.val(v);
	}

	static void deleteTree(Path p) throws IOException {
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
