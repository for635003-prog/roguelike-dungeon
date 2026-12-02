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
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Blindness;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.MailArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.HandAxe;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Mace;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Quarterstaff;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Spear;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Patch;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.HighGrass;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.Maze;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.MazeConnectionRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.AlarmTrap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.ChillingTrap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.ToxicTrap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.WornDartTrap;
import com.shatteredpixel.shatteredpixeldungeon.plants.Fadeleaf;
import com.shatteredpixel.shatteredpixeldungeon.plants.Firebloom;
import com.shatteredpixel.shatteredpixeldungeon.plants.Icecap;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSprite;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Point;
import com.watabou.utils.Random;
import com.watabou.utils.Rect;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

// Prints what the original's level core gives for fixed inputs and seeds, for
// tests/spec/level_core.spec.luau: Terrain's flags; Level's buildFlagMaps, cleanWalls, set (with
// updateCellFlags and updateOpenSpace), discover, drop, plant, setTrap, disarmTrap, uproot, create,
// storeInBundle and restoreFromBundle, updateFieldOfView for a mob, and its small helpers;
// Patch.generate; Maze.generate; LevelTransition; HighGrass.trample.
//
//   bash tools/oracle/run-levelcore.sh > tests/fixtures/level_core.json
//
// It runs against the whole original compiled headless by tools/oracle/run-levelgen.sh (nothing
// replaced), with the platform and a new Warrior game set up as LevelGenOracle does. The inputs
// (maps, cells, ops) come from a java.util.Random seeded here and are printed with the results, so
// the spec replays them instead of making them again. Level is abstract: TestLevel below makes it
// concrete (its build() sets a given map, and it records probes from the generator in build,
// createMobs and createItems). A probe is two Random.Int() draws from the generator on top of the
// stack, which tells where in the stream an operation left it.
//
// Headless, a heap gets no sprite (GameScene.add makes it only with a scene), and HighGrass.trample
// calls level.drop(...).sprite.drop(). TestLevel.drop gives every heap a sprite whose methods do
// nothing (NoSprite, made without a constructor), as the spec's fake heaps have. ItemSprite.drop
// draws from Random only for gold that was seen; no gold is dropped here.
public class LevelCoreOracle {

	static final String GAME_VERSION = "4.0.3";
	static final int GAME_VERSION_CODE = 932;

	static java.util.Random hr = new java.util.Random(20261130L);

	static ItemSprite NO_SPRITE;

	public static class NoSprite extends ItemSprite {
		@Override
		public void drop() {
		}

		@Override
		public void place(int p) {
		}

		@Override
		public ItemSprite view(Heap heap) {
			return this;
		}

		@Override
		public ItemSprite view(Item item) {
			return this;
		}

		@Override
		public void link(Heap heap) {
		}
	}

	public static class TestLevel extends Level {
		int[] buildMap;
		int buildW, buildH;
		int failFirst;
		int attempts;
		List<Object> probes = new ArrayList<>();

		@Override
		protected boolean build() {
			attempts++;
			probes.add(Random.Int());
			if (buildMap != null) {
				setSize(buildW, buildH);
				System.arraycopy(buildMap, 0, map, 0, buildMap.length);
			}
			return attempts > failFirst;
		}

		@Override
		protected void createMobs() {
			probes.add(Random.Int());
		}

		@Override
		protected void createItems() {
			probes.add(Random.Int());
		}

		@Override
		public Heap drop(Item item, int cell) {
			Heap heap = super.drop(item, cell);
			if (heap.sprite == null) {
				heap.sprite = NO_SPRITE;
			}
			return heap;
		}

		List<Item> spawn() {
			return itemsToSpawn;
		}
	}

	// ---------- JSON ----------

	static void json(StringBuilder b, Object v) {
		if (v == null) {
			b.append("null");
		} else if (v instanceof String) {
			b.append('"');
			for (char c : ((String) v).toCharArray()) {
				if (c == '"' || c == '\\') {
					b.append('\\').append(c);
				} else if (c == '\n') {
					b.append("\\n");
				} else if (c < 0x20 || c > 0x7e) {
					b.append(String.format("\\u%04x", (int) c));
				} else {
					b.append(c);
				}
			}
			b.append('"');
		} else if (v instanceof Map) {
			b.append('{');
			boolean first = true;
			for (Map.Entry<?, ?> e : ((Map<?, ?>) v).entrySet()) {
				if (!first) {
					b.append(',');
				}
				first = false;
				json(b, e.getKey().toString());
				b.append(':');
				json(b, e.getValue());
			}
			b.append('}');
		} else if (v instanceof List) {
			b.append('[');
			boolean first = true;
			for (Object o : (List<?>) v) {
				if (!first) {
					b.append(',');
				}
				first = false;
				json(b, o);
			}
			b.append(']');
		} else if (v instanceof Float) {
			// the double the float widens to, which reads back as the same float
			b.append(Double.toString((double) (Float) v));
		} else {
			b.append(v.toString());
		}
	}

	static Map<String, Object> obj(Object... kv) {
		Map<String, Object> m = new LinkedHashMap<>();
		for (int i = 0; i < kv.length; i += 2) {
			m.put((String) kv[i], kv[i + 1]);
		}
		return m;
	}

	static List<Object> ints(int[] a) {
		List<Object> l = new ArrayList<>();
		for (int x : a) {
			l.add(x);
		}
		return l;
	}

	static String bools(boolean[] a) {
		StringBuilder s = new StringBuilder();
		for (boolean x : a) {
			s.append(x ? '1' : '0');
		}
		return s.toString();
	}

	static String name(Object o) {
		return o == null ? null : name(o.getClass());
	}

	static String name(Class<?> c) {
		return c.getName().replace("com.shatteredpixel.shatteredpixeldungeon.", "");
	}

	static final String[] FLAGS = { "passable", "losBlocking", "flamable", "secret", "solid", "avoid", "water", "pit",
			"openSpace", "discoverable" };

	static Map<String, Object> arrays(Level level) throws Exception {
		Map<String, Object> m = new LinkedHashMap<>();
		m.put("map", ints(level.map));
		for (String f : FLAGS) {
			boolean[] a = (boolean[]) Level.class.getField(f).get(level);
			m.put(f, a == null ? null : bools(a));
		}
		return m;
	}

	static List<Object> probe() {
		List<Object> l = new ArrayList<>();
		l.add(Random.Int());
		l.add(Random.Int());
		return l;
	}

	// ---------- inputs ----------

	// every terrain id, the common ones weighted up
	static final int[] TERRAINS;
	static {
		List<Integer> t = new ArrayList<>();
		for (int i = 0; i <= 39; i++) {
			t.add(i);
		}
		for (int i = 0; i < 8; i++) {
			t.add(Terrain.EMPTY);
			t.add(Terrain.WALL);
		}
		for (int i = 0; i < 3; i++) {
			t.add(Terrain.WATER);
			t.add(Terrain.GRASS);
			t.add(Terrain.HIGH_GRASS);
			t.add(Terrain.CHASM);
			t.add(Terrain.DOOR);
		}
		TERRAINS = new int[t.size()];
		for (int i = 0; i < TERRAINS.length; i++) {
			TERRAINS[i] = t.get(i);
		}
	}

	static int terrain() {
		return TERRAINS[hr.nextInt(TERRAINS.length)];
	}

	static int[] randomMap(int w, int h) {
		int[] m = new int[w * h];
		for (int i = 0; i < m.length; i++) {
			m[i] = terrain();
		}
		return m;
	}

	// the containers Level.create makes before each build()
	static <T extends Level> T fresh(T level) {
		level.transitions = new ArrayList<>();
		level.mobs = new java.util.HashSet<>();
		level.heaps = new com.watabou.utils.SparseArray<>();
		level.blobs = new java.util.HashMap<>();
		level.plants = new com.watabou.utils.SparseArray<>();
		level.traps = new com.watabou.utils.SparseArray<>();
		level.customTiles = new ArrayList<>();
		level.customTerrain = new ArrayList<>();
		level.customWalls = new ArrayList<>();
		return level;
	}

	static <T extends Level> T levelWith(T level, int w, int h, int[] map) {
		fresh(level);
		level.setSize(w, h);
		System.arraycopy(map, 0, level.map, 0, map.length);
		level.buildFlagMaps();
		level.cleanWalls();
		return level;
	}

	static List<Object> trapList(Level level) {
		List<Object> l = new ArrayList<>();
		for (Trap t : level.traps.valueList()) {
			l.add(obj("pos", t.pos, "class", name(t), "visible", t.visible, "active", t.active));
		}
		return l;
	}

	static List<Object> plantList(Level level) {
		List<Object> l = new ArrayList<>();
		for (Plant p : level.plants.valueList()) {
			l.add(obj("pos", p.pos, "class", name(p)));
		}
		return l;
	}

	static List<Object> heapList(Level level) {
		List<Object> l = new ArrayList<>();
		for (Heap h : level.heaps.valueList()) {
			List<Object> items = new ArrayList<>();
			for (Item i : h.items) {
				items.add(name(i));
			}
			l.add(obj("pos", h.pos, "type", h.type.name(), "seen", h.seen, "items", items));
		}
		return l;
	}

	static Trap newTrap(int k) {
		switch (k % 4) {
			case 0:
				return new WornDartTrap();
			case 1:
				return new ChillingTrap();
			case 2:
				return new ToxicTrap();
			default:
				return new AlarmTrap();
		}
	}

	// ---------- the cases ----------

	static Object terrainCase() {
		List<Object> flags = new ArrayList<>();
		List<Object> disc = new ArrayList<>();
		for (int i = 0; i < 256; i++) {
			flags.add(Terrain.flags[i]);
			disc.add(Terrain.discover(i));
		}
		return obj("flags", flags, "discover", disc);
	}

	static Object flagMapsCase() throws Exception {
		List<Object> out = new ArrayList<>();
		int[][] sizes = { { 3, 3 }, { 4, 3 }, { 5, 7 }, { 8, 8 }, { 12, 9 }, { 16, 11 }, { 21, 17 }, { 32, 32 }, { 40, 25 } };
		for (int[] s : sizes) {
			int[] map = randomMap(s[0], s[1]);
			TestLevel level = levelWith(new TestLevel(), s[0], s[1], map);
			Map<String, Object> c = obj("w", s[0], "h", s[1], "input", ints(map));
			c.putAll(arrays(level));
			out.add(c);
		}
		return out;
	}

	static Object setCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 4; k++) {
			boolean sewer = k % 2 == 1;
			int w = 9 + hr.nextInt(10), h = 7 + hr.nextInt(8);
			int[] map = randomMap(w, h);
			Level level = levelWith(sewer ? new SewerLevel() : new TestLevel(), w, h, map);
			Dungeon.level = level;
			List<Object> traps0 = new ArrayList<>();
			for (int i = 0; i < map.length; i++) {
				if (map[i] == Terrain.TRAP || map[i] == Terrain.SECRET_TRAP || map[i] == Terrain.INACTIVE_TRAP
						|| hr.nextInt(12) == 0) {
					level.setTrap(newTrap(i), i);
					traps0.add(i);
				}
			}
			List<Object> ops = new ArrayList<>();
			for (int i = 0; i < 80; i++) {
				int cell = hr.nextInt(level.length());
				int t = terrain();
				// both overloads: set(cell, terrain, level) and set(cell, terrain) on Dungeon.level
				boolean explicit = hr.nextBoolean();
				if (explicit) {
					Level.set(cell, t, level);
				} else {
					Level.set(cell, t);
				}
				ops.add(List.of(cell, t, explicit));
			}
			Map<String, Object> c = obj("sewer", sewer, "w", w, "h", h, "input", ints(map), "traps0", traps0, "ops", ops);
			c.putAll(arrays(level));
			c.put("traps", trapList(level));
			out.add(c);
		}
		Dungeon.level = null;
		return out;
	}

	static Object discoverCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 3; k++) {
			int w = 10 + hr.nextInt(8), h = 8 + hr.nextInt(6);
			int[] map = randomMap(w, h);
			for (int i = 0; i < map.length; i++) {
				int r = hr.nextInt(6);
				if (r == 0) {
					map[i] = Terrain.SECRET_DOOR;
				} else if (r == 1) {
					map[i] = Terrain.SECRET_TRAP;
				}
			}
			TestLevel level = levelWith(new TestLevel(), w, h, map);
			Dungeon.level = level;
			List<Object> traps0 = new ArrayList<>();
			for (int i = 0; i < map.length; i++) {
				if (map[i] == Terrain.SECRET_TRAP || map[i] == Terrain.TRAP) {
					Trap t = level.setTrap(newTrap(i), i);
					if (map[i] == Terrain.SECRET_TRAP) {
						t.hide();
					} else {
						t.reveal();
					}
					traps0.add(List.of(i, map[i] == Terrain.TRAP));
				}
			}
			List<Object> cells = new ArrayList<>();
			for (int i = 0; i < map.length; i++) {
				if (map[i] == Terrain.SECRET_DOOR || map[i] == Terrain.SECRET_TRAP || hr.nextInt(10) == 0) {
					level.discover(i);
					cells.add(i);
				}
			}
			Map<String, Object> c = obj("w", w, "h", h, "input", ints(map), "traps0", traps0, "cells", cells);
			c.putAll(arrays(level));
			c.put("traps", trapList(level));
			out.add(c);
		}
		Dungeon.level = null;
		return out;
	}

	static Item newItem(int k) {
		switch (k % 8) {
			case 0:
				return new Dagger();
			case 1:
				return new Sword();
			case 2:
				return new Mace();
			case 3:
				return new Quarterstaff();
			case 4:
				return new Spear();
			case 5:
				return new HandAxe();
			case 6:
				return new LeatherArmor();
			default:
				return new MailArmor();
		}
	}

	static Object dropCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 4; k++) {
			int w = 12 + hr.nextInt(6), h = 9 + hr.nextInt(5);
			int[] map = new int[w * h];
			for (int y = 0; y < h; y++) {
				for (int x = 0; x < w; x++) {
					int r = hr.nextInt(10);
					map[x + y * w] = x == 0 || y == 0 || x == w - 1 || y == h - 1 ? Terrain.WALL
							: r == 0 ? Terrain.CHASM : r == 1 ? Terrain.WALL : r == 2 ? Terrain.TRAP : Terrain.EMPTY;
				}
			}
			TestLevel level = levelWith(new TestLevel(), w, h, map);
			// Dungeon.level is the level in cases 0 and 2, another level in 1 and none in 3
			Dungeon.level = k == 1 ? new TestLevel() : k == 3 ? null : level;
			for (int i = 0; i < level.length(); i++) {
				level.heroFOV[i] = hr.nextInt(3) == 0;
			}
			Dungeon.depth = 2 + k;
			Dungeon.droppedItems = new com.watabou.utils.SparseArray<>();
			// chests, made as rooms make them: a heap dropped, then its type set
			List<Object> chests = new ArrayList<>();
			for (int n = 0; n < 4; n++) {
				int cell;
				do {
					cell = hr.nextInt(level.length());
				} while (level.map[cell] != Terrain.EMPTY || level.heaps.get(cell) != null);
				Heap heap = level.drop(newItem(n), cell);
				heap.type = n % 2 == 0 ? Heap.Type.LOCKED_CHEST : Heap.Type.CRYSTAL_CHEST;
				chests.add(List.of(cell, n, heap.type.name()));
			}
			List<Item> items = new ArrayList<>();
			for (int n = 0; n < 40; n++) {
				items.add(newItem(n + k));
			}
			long seed = 5000 + k;
			Random.pushGenerator(seed);
			List<Object> ops = new ArrayList<>();
			for (int n = 0; n < items.size(); n++) {
				int cell;
				do {
					cell = hr.nextInt(level.length());
				} while (level.map[cell] == Terrain.WALL);
				Heap heap = level.drop(items.get(n), cell);
				ops.add(List.of(cell, name(items.get(n)), heap.pos));
			}
			List<Object> probes = probe();
			Random.popGenerator();
			List<Object> chasm = new ArrayList<>();
			ArrayList<Item> dropped = Dungeon.droppedItems.get(Dungeon.depth + 1);
			if (dropped != null) {
				for (Item i : dropped) {
					chasm.add(name(i));
				}
			}
			out.add(obj("w", w, "h", h, "input", ints(map), "dungeonLevel", k == 1 ? "other" : k == 3 ? "none" : "self",
					"depth", Dungeon.depth, "heroFOV", bools(level.heroFOV), "chests", chests, "seed", seed, "ops", ops,
					"heaps", heapList(level), "chasm", chasm, "probes", probes));
		}
		Dungeon.level = null;
		return out;
	}

	static Plant.Seed newSeed(int k) {
		switch (k % 4) {
			case 0:
				return new Sungrass.Seed();
			case 1:
				return new Firebloom.Seed();
			case 2:
				return new Icecap.Seed();
			default:
				return new Fadeleaf.Seed();
		}
	}

	static final int[] PLANT_TERRAINS = { Terrain.HIGH_GRASS, Terrain.FURROWED_GRASS, Terrain.EMPTY, Terrain.EMBERS,
			Terrain.EMPTY_DECO, Terrain.GRASS, Terrain.WATER, Terrain.EMPTY_SP, Terrain.TRAP };

	static Object plantCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 3; k++) {
			int w = 10 + hr.nextInt(6), h = 8 + hr.nextInt(5);
			int[] map = new int[w * h];
			for (int y = 0; y < h; y++) {
				for (int x = 0; x < w; x++) {
					map[x + y * w] = x == 0 || y == 0 || x == w - 1 || y == h - 1 ? Terrain.WALL
							: PLANT_TERRAINS[hr.nextInt(PLANT_TERRAINS.length)];
				}
			}
			SewerLevel level = levelWith(new SewerLevel(), w, h, map);
			Dungeon.level = level;
			List<Plant.Seed> seeds = new ArrayList<>();
			for (int n = 0; n < 4; n++) {
				seeds.add(newSeed(n));
			}
			long seed = 7000 + k;
			Random.pushGenerator(seed);
			List<Object> ops = new ArrayList<>();
			for (int n = 0; n < 45; n++) {
				int cell;
				do {
					cell = hr.nextInt(level.length());
				} while (level.map[cell] == Terrain.WALL);
				int s = hr.nextInt(seeds.size());
				Plant p = level.plant(seeds.get(s), cell);
				ops.add(List.of(cell, s, p == null ? "null" : name(p)));
			}
			List<Object> probes = probe();
			Random.popGenerator();
			List<Object> seedNames = new ArrayList<>();
			for (Plant.Seed s : seeds) {
				seedNames.add(name(s));
			}
			Map<String, Object> c = obj("w", w, "h", h, "input", ints(map), "seeds", seedNames, "seed", seed, "ops", ops);
			c.putAll(arrays(level));
			c.put("plants", plantList(level));
			c.put("probes", probes);
			out.add(c);
		}
		Dungeon.level = null;
		return out;
	}

	static Object trapsCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 3; k++) {
			int w = 10 + hr.nextInt(6), h = 8 + hr.nextInt(5);
			int[] map = randomMap(w, h);
			TestLevel level = levelWith(new TestLevel(), w, h, map);
			Dungeon.level = level;
			List<Object> ops = new ArrayList<>();
			for (int n = 0; n < 70; n++) {
				int cell = hr.nextInt(level.length());
				int op = hr.nextInt(4);
				if (op == 0 || op == 1) {
					Trap t = level.setTrap(newTrap(n), cell);
					ops.add(List.of("setTrap", cell, name(t)));
				} else if (op == 2) {
					level.disarmTrap(cell);
					ops.add(List.of("disarmTrap", cell, ""));
				} else {
					Plant.Seed s = newSeed(n);
					if (hr.nextBoolean()) {
						level.plant(s, cell);
						ops.add(List.of("plant", cell, name(s)));
					} else {
						level.uproot(cell);
						ops.add(List.of("uproot", cell, ""));
					}
				}
			}
			Map<String, Object> c = obj("w", w, "h", h, "input", ints(map), "ops", ops);
			c.putAll(arrays(level));
			c.put("traps", trapList(level));
			c.put("plants", plantList(level));
			out.add(c);
		}
		Dungeon.level = null;
		return out;
	}

	static Object patchCase() {
		List<Object> out = new ArrayList<>();
		// sizes, fills, clustering and force of the original's callers (painters, PatchRoom) and around them
		Object[][] params = { { 30, 25, 0.30f, 5, true }, { 30, 25, 0.20f, 4, true }, { 36, 33, 0.85f, 5, true },
				{ 36, 33, 0.80f, 4, true }, { 10, 8, 0.5f, 0, false }, { 10, 8, 0.5f, 0, true }, { 7, 9, 0.45f, 1, true },
				{ 9, 7, 0.3f, 3, false }, { 2, 6, 0.6f, 2, true }, { 6, 2, 0.4f, 2, true }, { 3, 3, 0.9f, 1, true },
				{ 15, 12, 0.05f, 2, true }, { 15, 12, 0.95f, 2, true }, { 1, 1, 0.5f, 1, true }, { 20, 20, 0.0f, 1, true },
				{ 20, 20, 1.0f, 1, true }, { 12, 14, 0.25f, 6, true }, { 48, 40, 0.30f, 5, true },
				// length * fill rounds to x.5 only as a float: 35 * 0.7f is 24.4999996 as a double
				{ 7, 5, 0.7f, 2, true }, { 5, 7, 0.7f, 1, true } };
		for (int i = 0; i < params.length; i++) {
			Object[] p = params[i];
			long seed = 9000 + i;
			Random.pushGenerator(seed);
			boolean[] r = Patch.generate((Integer) p[0], (Integer) p[1], (Float) p[2], (Integer) p[3], (Boolean) p[4]);
			List<Object> probes = probe();
			Random.popGenerator();
			out.add(obj("w", p[0], "h", p[1], "fill", p[2], "clustering", p[3], "force", p[4], "seed", seed, "result",
					bools(r), "probes", probes));
		}
		return out;
	}

	static List<Object> maze(boolean[][] m) {
		List<Object> cols = new ArrayList<>();
		for (boolean[] col : m) {
			cols.add(bools(col));
		}
		return cols;
	}

	static Object mazeCase() {
		List<Object> out = new ArrayList<>();
		for (int i = 0; i < 14; i++) {
			long seed = 11000 + i;
			Maze.allowDiagonals = (i / 3) % 2 == 1;
			Map<String, Object> c = obj("kind", "", "seed", seed, "allowDiagonals", Maze.allowDiagonals);
			Random.pushGenerator(seed);
			boolean[][] m;
			// generate(int, int) and generate(Rect) start with no filled cell, where the search for a wall
			// point never ends (nothing calls them); the other three overloads are run
			int kind = i % 3;
			if (kind == 0) {
				int w = 5 + hr.nextInt(12), h = 5 + hr.nextInt(12);
				boolean[][] start = new boolean[w][h];
				List<Object> filled = new ArrayList<>();
				for (int x = 0; x < w; x++) {
					for (int y = 0; y < h; y++) {
						start[x][y] = x == 0 || y == 0 || x == w - 1 || y == h - 1 || hr.nextInt(9) == 0;
					}
					filled.add(bools(start[x]));
				}
				c.put("kind", "array");
				c.put("start", filled);
				m = Maze.generate(start);
			} else if (kind == 1) {
				int width = 20;
				int[] terrain = new int[width * 18];
				for (int n = 0; n < terrain.length; n++) {
					terrain[n] = hr.nextInt(5) == 0 ? Terrain.WALL : Terrain.EMPTY;
				}
				int l = hr.nextInt(4), t = hr.nextInt(4);
				Rect r = new Rect(l, t, l + 6 + hr.nextInt(10), t + 6 + hr.nextInt(8));
				c.put("kind", "terrain");
				c.put("rect", List.of(r.left, r.top, r.right, r.bottom));
				c.put("terrain", ints(terrain));
				c.put("width", width);
				m = Maze.generate(r, terrain, width, Terrain.WALL);
			} else {
				MazeConnectionRoom room = new MazeConnectionRoom();
				int l = hr.nextInt(6) - 3, t = hr.nextInt(6) - 3;
				room.set(l, t, l + 5 + hr.nextInt(9), t + 5 + hr.nextInt(9));
				List<Object> doors = new ArrayList<>();
				int nd = 1 + hr.nextInt(3);
				for (int d = 0; d < nd; d++) {
					// a door on the edge, away from the corners
					int x, y;
					if (hr.nextBoolean()) {
						x = room.left + 1 + hr.nextInt(room.width() - 2);
						y = hr.nextBoolean() ? room.top : room.bottom;
					} else {
						x = hr.nextBoolean() ? room.left : room.right;
						y = room.top + 1 + hr.nextInt(room.height() - 2);
					}
					room.connected.put(new MazeConnectionRoom(), new Room.Door(x, y));
					doors.add(List.of(x, y));
				}
				c.put("kind", "room");
				c.put("rect", List.of(room.left, room.top, room.right, room.bottom));
				c.put("doors", doors);
				m = Maze.generate(room);
			}
			c.put("maze", maze(m));
			c.put("probes", probe());
			Random.popGenerator();
			out.add(c);
		}
		Maze.allowDiagonals = false;
		return out;
	}

	static Map<String, Object> transition(LevelTransition t) {
		Bundle b = new Bundle();
		t.storeInBundle(b);
		return obj("left", t.left, "top", t.top, "right", t.right, "bottom", t.bottom, "cell", t.cell(), "type",
				t.type == null ? null : t.type.name(), "destDepth", t.destDepth, "destBranch", t.destBranch, "destType",
				t.destType == null ? null : t.destType.name(), "width", t.width(), "height", t.height(), "bundle",
				b.toString());
	}

	static Object transitionsCase() {
		Map<String, Object> out = new LinkedHashMap<>();
		TestLevel level = fresh(new TestLevel());
		level.setSize(11, 9);
		Dungeon.level = level;
		Dungeon.depth = 3;
		Dungeon.branch = 0;

		List<Object> made = new ArrayList<>();
		LevelTransition.Type[] types = LevelTransition.Type.values();
		for (int i = 0; i < types.length; i++) {
			made.add(transition(new LevelTransition(level, 12 + 7 * i, types[i])));
		}
		Dungeon.branch = 1;
		made.add(transition(new LevelTransition(level, 30, LevelTransition.Type.REGULAR_EXIT)));
		Dungeon.branch = 0;
		made.add(transition(new LevelTransition(level, 40, LevelTransition.Type.BRANCH_EXIT, 7, 2, null)));
		made.add(transition(new LevelTransition(level, 41, LevelTransition.Type.BRANCH_ENTRANCE, 2, 1,
				LevelTransition.Type.BRANCH_EXIT)));
		out.put("made", made);

		// inside(cell) over every cell for a wide transition, and center() for every parity
		LevelTransition wide = new LevelTransition(level, 25, LevelTransition.Type.REGULAR_EXIT);
		wide.set(2, 1, 6, 4);
		StringBuilder inside = new StringBuilder();
		for (int i = 0; i < level.length(); i++) {
			inside.append(wide.inside(i) ? '1' : '0');
		}
		out.put("wide", transition(wide));
		out.put("inside", inside.toString());
		List<Object> centers = new ArrayList<>();
		Random.pushGenerator(12345);
		int[][] rects = { { 0, 0, 0, 0 }, { 0, 0, 1, 0 }, { 0, 0, 0, 1 }, { 1, 1, 2, 2 }, { 1, 1, 4, 3 }, { -3, -2, 2, 3 },
				{ -4, -4, -1, -2 }, { 2, 3, 7, 3 }, { 5, 0, 8, 7 } };
		for (int[] r : rects) {
			LevelTransition t = new LevelTransition(level, 0, LevelTransition.Type.SURFACE);
			t.set(r[0], r[1], r[2], r[3]);
			for (int n = 0; n < 4; n++) {
				Point p = t.center();
				centers.add(List.of(r[0], r[1], r[2], r[3], p.x, p.y));
			}
		}
		out.put("centers", centers);
		out.put("centerProbes", probe());
		Random.popGenerator();

		// entrance(), exit(), getTransition(type) and getTransition(cell) over a few transition lists
		List<Object> lists = new ArrayList<>();
		LevelTransition.Type[][] orders = { {}, { LevelTransition.Type.REGULAR_EXIT },
				{ LevelTransition.Type.REGULAR_ENTRANCE, LevelTransition.Type.REGULAR_EXIT },
				{ LevelTransition.Type.REGULAR_EXIT, LevelTransition.Type.SURFACE },
				{ LevelTransition.Type.BRANCH_EXIT, LevelTransition.Type.BRANCH_ENTRANCE, LevelTransition.Type.REGULAR_EXIT },
				{ LevelTransition.Type.BRANCH_EXIT }, { LevelTransition.Type.BRANCH_EXIT, LevelTransition.Type.REGULAR_ENTRANCE } };
		for (LevelTransition.Type[] order : orders) {
			level.transitions = new ArrayList<>();
			List<Object> cells = new ArrayList<>();
			for (int i = 0; i < order.length; i++) {
				int cell = 13 + 11 * i + i;
				LevelTransition t = new LevelTransition(level, cell, order[i]);
				if (i == 1) {
					t.set(t.left, t.top, t.right + 1, t.bottom + 1);
				}
				level.transitions.add(t);
				cells.add(List.of(order[i].name(), cell, t.left, t.top, t.right, t.bottom));
			}
			Map<String, Object> l = obj("list", cells, "entrance", level.entrance(), "exit", level.exit());
			Map<String, Object> byType = new LinkedHashMap<>();
			LevelTransition n = level.getTransition((LevelTransition.Type) null);
			byType.put("null", n == null ? -1 : level.transitions.indexOf(n));
			for (LevelTransition.Type t : types) {
				LevelTransition g = level.getTransition(t);
				byType.put(t.name(), g == null ? -1 : level.transitions.indexOf(g));
			}
			l.put("byType", byType);
			List<Object> byCell = new ArrayList<>();
			for (int i = 0; i < level.length(); i++) {
				LevelTransition g = level.getTransition(i);
				byCell.add(g == null ? -1 : level.transitions.indexOf(g));
			}
			l.put("byCell", byCell);
			lists.add(l);
		}
		out.put("lists", lists);
		Dungeon.level = null;
		return out;
	}

	static Object miscCase() throws Exception {
		Map<String, Object> out = new LinkedHashMap<>();
		int w = 13, h = 9;
		int[] map = randomMap(w, h);
		for (int i = 0; i <= 39; i++) {
			map[i + w] = i;
		}
		TestLevel level = levelWith(new TestLevel(), w, h, map);
		out.put("w", w);
		out.put("h", h);
		out.put("input", ints(map));

		List<Object> dist = new ArrayList<>();
		for (int n = 0; n < 200; n++) {
			int a = hr.nextInt(level.length()), b = hr.nextInt(level.length());
			dist.add(List.of(a, b, level.distance(a, b), level.adjacent(a, b), (double) level.trueDistance(a, b)));
		}
		out.put("distance", dist);
		StringBuilder inside = new StringBuilder();
		for (int t = -20; t < level.length() + 20; t++) {
			inside.append(level.insideMap(t) ? '1' : '0');
		}
		out.put("insideMap", inside.toString());
		List<Object> points = new ArrayList<>();
		for (int i = 0; i < level.length(); i++) {
			Point p = level.cellToPoint(i);
			points.add(List.of(p.x, p.y, level.pointToCell(p)));
		}
		out.put("cellToPoint", points);
		StringBuilder invalid = new StringBuilder();
		List<Object> names = new ArrayList<>();
		List<Object> descs = new ArrayList<>();
		for (int t = 0; t <= 40; t++) {
			if (t <= 39) {
				invalid.append(level.invalidHeroPos(t + w) ? '1' : '0');
			}
			names.add(level.tileName(t));
			descs.add(level.tileDesc(t));
		}
		out.put("invalidHeroPos", invalid.toString());
		out.put("tileName", names);
		out.put("tileDesc", descs);
		List<Object> feelings = new ArrayList<>();
		for (Level.Feeling f : Level.Feeling.values()) {
			level.feeling = f;
			TestLevel sized = new TestLevel();
			sized.feeling = f;
			sized.setSize(4, 3);
			feelings.add(obj("name", f.name(), "title", f.title(), "desc", f.desc(), "tunnelTile", level.tunnelTile(),
					"fill", sized.map[0]));
		}
		level.feeling = Level.Feeling.NONE;
		out.put("feelings", feelings);
		out.put("mobLimit", level.mobLimit());
		out.put("levelExplorePercent", (double) level.levelExplorePercent(3));
		out.put("viewDistance", level.viewDistance);
		out.put("color1", level.color1);
		out.put("color2", level.color2);
		out.put("tilesTex", level.tilesTex());
		out.put("waterTex", level.waterTex());

		// respawn cooldown on a normal and a dark level (no amulet, no sundial)
		Dungeon.level = level;
		Dungeon.depth = 1;
		out.put("respawnCooldown", (double) level.respawnCooldown());
		level.feeling = Level.Feeling.DARK;
		out.put("respawnCooldownDark", (double) level.respawnCooldown());
		level.feeling = Level.Feeling.NONE;

		// randomRespawnCell, randomDestination and fallCell, with the hero's field of view and traps
		for (int i = 0; i < level.length(); i++) {
			level.heroFOV[i] = hr.nextInt(2) == 0;
		}
		List<Object> trapCells = new ArrayList<>();
		for (int i = 0; i < level.length(); i++) {
			if (level.passable[i] && hr.nextInt(4) == 0) {
				level.setTrap(new WornDartTrap(), i);
				trapCells.add(i);
			}
		}
		out.put("heroFOV", bools(level.heroFOV));
		out.put("trapCells", trapCells);
		Random.pushGenerator(31337);
		List<Object> cells = new ArrayList<>();
		for (int n = 0; n < 30; n++) {
			cells.add(List.of(level.randomRespawnCell(null), level.randomDestination(null), level.fallCell(n % 2 == 0)));
		}
		out.put("cells", cells);
		// the level is not Dungeon.level: the hero's field of view does not count
		Dungeon.level = null;
		List<Object> cells2 = new ArrayList<>();
		for (int n = 0; n < 10; n++) {
			cells2.add(level.randomRespawnCell(null));
		}
		out.put("cellsNotCurrent", cells2);
		out.put("cellsProbes", probe());
		Random.popGenerator();

		// findPrizeItem, with and without a class to match
		List<Object> prizes = new ArrayList<>();
		Random.pushGenerator(4242);
		for (int k = 0; k < 3; k++) {
			TestLevel l = new TestLevel();
			List<Object> pool = new ArrayList<>();
			for (int n = 0; n < 6 + k; n++) {
				Item it = newItem(n * 3 + k);
				l.addItemToSpawn(it);
				pool.add(name(it));
			}
			if (k == 1) {
				l.addItemToSpawn(new TrinketCatalyst());
				pool.add(name(TrinketCatalyst.class));
			}
			l.addItemToSpawn(null);
			List<Object> got = new ArrayList<>();
			got.add(name(l.findPrizeItem(Dagger.class)));
			got.add(name(l.findPrizeItem(com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor.class)));
			for (int n = 0; n < 12; n++) {
				got.add(name(l.findPrizeItem()));
			}
			prizes.add(obj("pool", pool, "got", got));
		}
		out.put("prizes", prizes);
		out.put("prizeProbes", probe());
		Random.popGenerator();
		return out;
	}

	static Object trampleCase() throws Exception {
		List<Object> out = new ArrayList<>();
		// thousands of tramples, so that a loot chance a little off changes some draw
		for (int k = 0; k < 4; k++) {
			int w = 30 + hr.nextInt(10), h = 25 + hr.nextInt(6);
			int[] map = new int[w * h];
			for (int y = 0; y < h; y++) {
				for (int x = 0; x < w; x++) {
					int r = hr.nextInt(6);
					map[x + y * w] = x == 0 || y == 0 || x == w - 1 || y == h - 1 ? Terrain.WALL
							: r < 3 ? Terrain.HIGH_GRASS : r == 3 ? Terrain.FURROWED_GRASS : Terrain.EMPTY;
				}
			}
			TestLevel level = levelWith(new TestLevel(), w, h, map);
			level.feeling = k % 2 == 1 ? Level.Feeling.GRASS : Level.Feeling.NONE;
			Dungeon.level = level;
			long seed = 13000 + k;
			Random.pushGenerator(seed);
			List<Object> ops = new ArrayList<>();
			List<Integer> order = new ArrayList<>();
			for (int i = 0; i < level.length(); i++) {
				if (level.map[i] == Terrain.HIGH_GRASS || level.map[i] == Terrain.FURROWED_GRASS) {
					order.add(i);
				}
			}
			java.util.Collections.shuffle(order, hr);
			for (int cell : order) {
				HighGrass.trample(level, cell);
				ops.add(cell);
			}
			List<Object> probes = probe();
			Random.popGenerator();
			Map<String, Object> c = obj("w", w, "h", h, "input", ints(map), "feeling", level.feeling.name(), "seed", seed,
					"ops", ops);
			c.putAll(arrays(level));
			c.put("heaps", heapList(level));
			c.put("probes", probes);
			out.add(c);
		}
		Dungeon.level = null;
		return out;
	}

	static Object saveCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 2; k++) {
			int w = 12 + 3 * k, h = 9 + k;
			int[] map = randomMap(w, h);
			TestLevel level = levelWith(new TestLevel(), w, h, map);
			Dungeon.level = level;
			Dungeon.depth = 4;
			for (int i = 0; i < level.length(); i++) {
				level.visited[i] = hr.nextBoolean();
				level.mapped[i] = hr.nextInt(3) == 0;
			}
			level.transitions = new ArrayList<>();
			level.transitions.add(new LevelTransition(level, w + 2, LevelTransition.Type.REGULAR_ENTRANCE));
			level.transitions.add(new LevelTransition(level, 2 * w + 5, LevelTransition.Type.REGULAR_EXIT));
			if (k == 1) {
				level.transitions.add(new LevelTransition(level, 3 * w + 3, LevelTransition.Type.BRANCH_EXIT, 7, 1, null));
			}
			level.locked = k == 0;
			level.feeling = k == 0 ? Level.Feeling.DARK : Level.Feeling.WATER;
			Bundle bundle = new Bundle();
			level.storeInBundle(bundle);
			String text = bundle.toString();

			TestLevel back = new TestLevel();
			back.restoreFromBundle(Bundle.read(new java.io.ByteArrayInputStream(text.getBytes(StandardCharsets.UTF_8))));
			Map<String, Object> restored = arrays(back);
			restored.put("visited", bools(back.visited));
			restored.put("mapped", bools(back.mapped));
			restored.put("width", back.width());
			restored.put("height", back.height());
			restored.put("length", back.length());
			restored.put("version", back.version);
			restored.put("locked", back.locked);
			restored.put("feeling", back.feeling.name());
			restored.put("viewDistance", back.viewDistance);
			List<Object> ts = new ArrayList<>();
			for (LevelTransition t : back.transitions) {
				ts.add(transition(t));
			}
			restored.put("transitions", ts);
			restored.put("entrance", back.entrance());
			restored.put("exit", back.exit());

			out.add(obj("w", w, "h", h, "input", ints(map), "visited", bools(level.visited), "mapped",
					bools(level.mapped), "locked", level.locked, "feeling", level.feeling.name(), "bundle", text,
					"restored", restored));
		}
		Dungeon.level = null;
		return out;
	}

	static Object createCase() throws Exception {
		List<Object> out = new ArrayList<>();
		long[] seeds = { 1, 2, 3, 7, 42, 12345, 5429503678975L };
		int[][] places = { { 1, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 }, { 2, 1 } };
		int n = 0;
		for (long seed : seeds) {
			for (int[] place : places) {
				n++;
				for (Dungeon.LimitedDrops d : Dungeon.LimitedDrops.values()) {
					d.count = 0;
				}
				// earlier drops this run: some of the limited drops already made
				List<Object> before = new ArrayList<>();
				for (Dungeon.LimitedDrops d : Dungeon.LimitedDrops.values()) {
					if (hr.nextInt(4) == 0) {
						d.count = hr.nextInt(3);
					}
					before.add(d.count);
				}
				Dungeon.seed = seed;
				Dungeon.depth = place[0];
				Dungeon.branch = place[1];
				TestLevel level = new TestLevel();
				int w = 8 + hr.nextInt(8), h = 6 + hr.nextInt(6);
				level.buildW = w;
				level.buildH = h;
				level.buildMap = randomMap(w, h);
				level.failFirst = n % 3 == 0 ? 1 : 0;
				long levelSeed = Dungeon.seedCurDepth();
				level.create();
				List<Object> spawn = new ArrayList<>();
				for (Item i : level.spawn()) {
					spawn.add(name(i));
				}
				List<Object> after = new ArrayList<>();
				List<Object> dropNames = new ArrayList<>();
				for (Dungeon.LimitedDrops d : Dungeon.LimitedDrops.values()) {
					after.add(d.count);
					dropNames.add(d.name());
				}
				Map<String, Object> c = obj("seed", Long.toString(seed), "depth", place[0], "branch", place[1],
						"levelSeed", Long.toString(levelSeed), "w", w, "h", h, "input", ints(level.buildMap),
						"failFirst", level.failFirst, "limitedDrops", dropNames, "before", before, "after", after,
						"feeling", level.feeling.name(), "viewDistance", level.viewDistance, "itemsToSpawn", spawn,
						"probes", level.probes, "attempts", level.attempts, "transitions", level.transitions.size());
				c.putAll(arrays(level));
				out.add(c);
			}
		}
		for (Dungeon.LimitedDrops d : Dungeon.LimitedDrops.values()) {
			d.count = 0;
		}
		return out;
	}

	static Object fovCase() throws Exception {
		List<Object> out = new ArrayList<>();
		for (int k = 0; k < 4; k++) {
			int w = 20 + hr.nextInt(10), h = 16 + hr.nextInt(8);
			int[] map = new int[w * h];
			for (int i = 0; i < map.length; i++) {
				int r = hr.nextInt(10);
				map[i] = r < 2 ? Terrain.WALL : r == 2 ? Terrain.HIGH_GRASS : r == 3 ? Terrain.DOOR : Terrain.EMPTY;
			}
			TestLevel level = levelWith(new TestLevel(), w, h, map);
			Dungeon.level = level;
			Rat rat = new Rat();
			boolean blind = k % 2 == 1;
			if (blind) {
				Buff.affect(rat, Blindness.class, 5f);
			}
			List<Object> views = new ArrayList<>();
			for (int n = 0; n < 6; n++) {
				// inside the wall border, as every character stands
				rat.pos = 1 + hr.nextInt(w - 2) + (1 + hr.nextInt(h - 2)) * w;
				boolean[] fov = new boolean[level.length()];
				level.updateFieldOfView(rat, fov);
				views.add(List.of(rat.pos, bools(fov)));
			}
			Map<String, Object> c = obj("w", w, "h", h, "input", ints(map), "blind", blind, "viewDistance",
					rat.viewDistance, "alive", rat.isAlive(), "views", views);
			out.add(c);
		}
		Dungeon.level = null;
		return out;
	}

	// ---------- main ----------

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("levelcore-profile");
		int code = 0;
		try {
			String text = run(profile);
			OutputStream o = System.out;
			o.write(text.getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		} finally {
			java.nio.file.Files.walk(profile).sorted(Comparator.reverseOrder()).forEach(p -> p.toFile().delete());
		}
		// the headless application's loop thread is not a daemon
		System.exit(code);
	}

	static String run(Path profile) throws Exception {
		// ---- the platform and a new Warrior game, as LevelGenOracle sets them up ----
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());
		Game.version = GAME_VERSION;
		Game.versionCode = GAME_VERSION_CODE;
		String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
		// the port has the original's English text: the profile says English, whatever the system's
		// locale (SPDSettings.language() falls back to it)
		SPDSettings.language(com.shatteredpixel.shatteredpixeldungeon.messages.Languages.ENGLISH);
		com.shatteredpixel.shatteredpixeldungeon.messages.Messages.setup(
				com.shatteredpixel.shatteredpixeldungeon.messages.Languages.ENGLISH);

		GamesInProgress.selectedClass = null;
		GamesInProgress.curSlot = 1;
		Dungeon.hero = null;
		Badges.loadGlobal();
		Journal.loadGlobal();
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		GamesInProgress.randomizedClass = false;
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Dungeon.customSeedText = "";
		Dungeon.seed = 1;
		Actor.fixTime();
		Mob.clearHeldAllies();
		// seeds the Generator's categories (Generator.random then draws from their own generators)
		Dungeon.init();
		Actor.clear();
		Dungeon.level = null;

		Field f = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		f.setAccessible(true);
		sun.misc.Unsafe unsafe = (sun.misc.Unsafe) f.get(null);
		NO_SPRITE = (ItemSprite) unsafe.allocateInstance(NoSprite.class);
		// Level.drop and HighGrass.trample ask ShatteredPixelDungeon.scene() (Game.scene(), which reads
		// Game.instance) whether a GameScene is up: a game with no scene says no, as on the title
		// screen. Levels are made with Dungeon.level null, which skips that question.
		Game.instance = (Game) unsafe.allocateInstance(com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);

		Map<String, Object> out = new LinkedHashMap<>();
		out.put("format", "level-core-1");
		out.put("original", "Shattered Pixel Dungeon " + GAME_VERSION);
		out.put("versionCode", GAME_VERSION_CODE);
		out.put("jdk", System.getProperty("java.version"));
		out.put("terrain", terrainCase());
		out.put("flagMaps", flagMapsCase());
		out.put("set", setCase());
		out.put("discover", discoverCase());
		out.put("drop", dropCase());
		out.put("plant", plantCase());
		out.put("traps", trapsCase());
		out.put("patch", patchCase());
		out.put("maze", mazeCase());
		out.put("transitions", transitionsCase());
		out.put("misc", miscCase());
		out.put("trample", trampleCase());
		out.put("save", saveCase());
		out.put("create", createCase());
		out.put("fov", fovCase());

		StringBuilder b = new StringBuilder();
		b.append("{\n");
		boolean first = true;
		for (Map.Entry<String, Object> e : out.entrySet()) {
			if (!first) {
				b.append(",\n");
			}
			first = false;
			json(b, e.getKey());
			b.append(": ");
			json(b, e.getValue());
		}
		b.append("\n}\n");
		return b.toString();
	}
}
