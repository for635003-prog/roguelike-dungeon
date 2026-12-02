import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mimic;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.watabou.noosa.Game;
import com.watabou.utils.Point;
import com.watabou.utils.Random;
import com.watabou.utils.Reflection;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

// Prints what the original's standard, entrance, exit and connection rooms paint, for
// tests/spec/room_paint.spec.luau:
//   bash tools/oracle/run-room-paint.sh > tests/fixtures/room_paint.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
//
// A case: Dungeon.depth set, Random.pushGenerator(seed), Generator.fullReset(), a 32x32 SewerLevel
// of walls (half the cases with a Gold in itemsToSpawn for findPrizeItem), the room made by
// Reflection.newInstance, forced to one size category (setSizeCat(o, o)), sized by setSize() and
// moved to (4, 4), then 1-4 doors drawn on its edges (see doors()), each to an EmptyRoom or a room
// of the same class; then room.paint(level). The profile has the intro over and every guide page
// read, so EntranceRoom.placeEarlyGuidePages draws nothing from its unseeded generator. The rooms
// in FIXED also get cases whose two doors are set by a fixed pattern (see fixedDoors()).
//
// Lines: "N <class> <cat> <seed> <depth> <why>" for a case the room refuses (no such size category,
// no size, no room for the pattern's doors), and
// "R <class> <cat> <seed> <depth> <l,t,r,b> <doors> <map> <doorTypes> <heaps> <mobs> <traps>
//  <plants> <transitions> <customTiles> <blobs> <next> <placements> <merging> <merges>"
// with the map run-length coded (v or v*n, comma separated), "-" for an empty list, <next> the
// next Random.Int() of the case's generator, and the last three what the painters ask of the
// painted room (see placements(), merging() and merges()). A fixed-door case is "D<n>" or "N<n>"
// for pattern n.
public class RoomPaintOracle {

	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.";
	static final int W = 32, H = 32;

	// region codes: S sewers, P prison, C caves, T city, H halls, G any region, E first floors
	static final String[][] CLASSES = {
		{"standard.AquariumRoom", "G"}, {"standard.BurnedRoom", "G"}, {"standard.CaveRoom", "C"},
		{"standard.CavesFissureRoom", "C"}, {"standard.CellBlockRoom", "P"}, {"standard.ChasmBridgeRoom", "P"},
		{"standard.ChasmRoom", "H"}, {"standard.CircleBasinRoom", "S"}, {"standard.CirclePitRoom", "C"},
		{"standard.CircleWallRoom", "C"}, {"standard.EmptyRoom", "G"}, {"standard.FissureRoom", "G"},
		{"standard.GrassyGraveRoom", "G"}, {"standard.HallwayRoom", "T"}, {"standard.LibraryHallRoom", "T"},
		{"standard.LibraryRingRoom", "T"}, {"standard.MinefieldRoom", "G"}, {"standard.PillarsRoom", "P"},
		{"standard.PlantsRoom", "G"}, {"standard.PlatformRoom", "G"}, {"standard.RegionDecoBridgeRoom", "C"},
		{"standard.RegionDecoLineRoom", "P"}, {"standard.RegionDecoPatchRoom", "S"}, {"standard.RingRoom", "S"},
		{"standard.RitualRoom", "H"}, {"standard.RuinsRoom", "H"}, {"standard.SegmentedLibraryRoom", "T"},
		{"standard.SegmentedRoom", "P"}, {"standard.SewerPipeRoom", "S"}, {"standard.SkullsRoom", "H"},
		{"standard.StatueLineRoom", "T"}, {"standard.StatuesRoom", "T"}, {"standard.StripedRoom", "G"},
		{"standard.StudyRoom", "G"}, {"standard.SuspiciousChestRoom", "G"}, {"standard.WaterBridgeRoom", "S"},

		{"standard.entrance.EntranceRoom", "E"}, {"standard.entrance.CaveEntranceRoom", "C"},
		{"standard.entrance.CavesFissureEntranceRoom", "C"}, {"standard.entrance.CellBlockEntranceRoom", "P"},
		{"standard.entrance.ChasmBridgeEntranceRoom", "P"}, {"standard.entrance.ChasmEntranceRoom", "H"},
		{"standard.entrance.CircleBasinEntranceRoom", "S"}, {"standard.entrance.HallwayEntranceRoom", "T"},
		{"standard.entrance.LibraryHallEntranceRoom", "T"}, {"standard.entrance.LibraryRingEntranceRoom", "T"},
		{"standard.entrance.PillarsEntranceRoom", "P"}, {"standard.entrance.RegionDecoBridgeEntranceRoom", "C"},
		{"standard.entrance.RegionDecoLineEntranceRoom", "P"}, {"standard.entrance.RegionDecoPatchEntranceRoom", "E"},
		{"standard.entrance.RingEntranceRoom", "S"}, {"standard.entrance.RitualEntranceRoom", "H"},
		{"standard.entrance.RuinsEntranceRoom", "H"}, {"standard.entrance.StatueLineEntranceRoom", "T"},
		{"standard.entrance.StatuesEntranceRoom", "T"}, {"standard.entrance.WaterBridgeEntranceRoom", "E"},

		{"standard.exit.ExitRoom", "E"}, {"standard.exit.CaveExitRoom", "C"},
		{"standard.exit.CavesFissureExitRoom", "C"}, {"standard.exit.CellBlockExitRoom", "P"},
		{"standard.exit.ChasmBridgeExitRoom", "P"}, {"standard.exit.ChasmExitRoom", "H"},
		{"standard.exit.CircleBasinExitRoom", "S"}, {"standard.exit.CircleWallEntranceRoom", "C"},
		{"standard.exit.CircleWallExitRoom", "C"}, {"standard.exit.HallwayExitRoom", "T"},
		{"standard.exit.LibraryHallExitRoom", "T"}, {"standard.exit.LibraryRingExitRoom", "T"},
		{"standard.exit.PillarsExitRoom", "P"}, {"standard.exit.RegionDecoBridgeExitRoom", "C"},
		{"standard.exit.RegionDecoLineExitRoom", "P"}, {"standard.exit.RegionDecoPatchExitRoom", "E"},
		{"standard.exit.RingExitRoom", "S"}, {"standard.exit.RitualExitRoom", "H"},
		{"standard.exit.RuinsExitRoom", "H"}, {"standard.exit.StatueLineExitRoom", "T"},
		{"standard.exit.StatuesExitRoom", "T"}, {"standard.exit.WaterBridgeExitRoom", "E"},

		{"connection.BridgeRoom", "G"}, {"connection.MazeConnectionRoom", "G"}, {"connection.PerimeterRoom", "G"},
		{"connection.RingBridgeRoom", "G"}, {"connection.RingTunnelRoom", "G"}, {"connection.TunnelRoom", "G"},
		{"connection.WalkwayRoom", "G"},
	};

	static int[] depths(String region) {
		switch (region) {
			case "S": return new int[]{1, 2, 3, 4};
			case "P": return new int[]{6, 7, 8, 9};
			case "C": return new int[]{11, 12, 13, 14};
			case "T": return new int[]{16, 17, 18, 19};
			case "H": return new int[]{21, 22, 23, 24};
			case "E": return new int[]{1, 2, 3, 4};
			default: return new int[]{2, 7, 12, 17, 22};
		}
	}

	static final int SEEDS = 4;

	public static void main(String[] args) {
		try {
			run();
		} catch (Throwable t) {
			// the headless application's thread would keep the JVM alive after a failure
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}

	static void run() throws Exception {
		new HeadlessApplication(new ApplicationAdapter() {}, new HeadlessApplicationConfiguration());
		Game.version = "4.0.3";
		Game.versionCode = 932;
		String base = java.nio.file.Files.createTempDirectory("roompaint").toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		// a returning player: the intro is over and every guide page has been found and read
		SPDSettings.intro(false);
		for (String page : Document.ADVENTURERS_GUIDE.pageNames()) {
			Document.ADVENTURERS_GUIDE.findPage(page);
			Document.ADVENTURERS_GUIDE.readPage(page);
		}
		Dungeon.hero = null;
		Dungeon.challenges = 0;

		for (int ci = 0; ci < CLASSES.length; ci++) {
			Class<?> cls = Class.forName(PKG + CLASSES[ci][0]);
			int[] ds = depths(CLASSES[ci][1]);
			boolean standard = StandardRoom.class.isAssignableFrom(cls);
			int cats = standard ? 3 : 1;
			// connection rooms have no size category: three times the seeds instead
			int seeds = standard ? SEEDS : 3 * SEEDS;
			for (int o = 0; o < cats; o++) {
				for (int k = 0; k < seeds; k++) {
					long seed = 1000L * (ci + 1) + 100L * o + k + 1;
					int depth = ds[k % ds.length];
					System.out.println(paintCase(cls, standard ? o : -1, seed, depth, k, -1));
				}
				// fixed doors on opposite walls, for the routing rooms (see FIXED and fixedDoors())
				if (FIXED.contains(cls.getSimpleName())) {
					for (int pattern = 0; pattern < 4; pattern++) {
						for (int k = 0; k < 2 * SEEDS; k++) {
							long seed = 1000L * (ci + 1) + 100L * o + 60 + 10 * pattern + k + 1;
							int depth = ds[k % ds.length];
							System.out.println(paintCase(cls, standard ? o : -1, seed, depth, k, pattern));
						}
					}
				}
			}
		}
	}

	// the rooms that route paths between doors along their walls: fixedDoors() puts two doors on
	// opposite walls, which random doors seldom do
	static final List<String> FIXED = java.util.Arrays.asList("PerimeterRoom", "WalkwayRoom", "SewerPipeRoom");

	static String paintCase(Class<?> cls, int o, long seed, int depth, int k, int pattern) {
		String name = cls.getSimpleName();
		String head = name + " " + o + " " + seed + " " + depth;
		String kind = pattern < 0 ? "R" : "D" + pattern;
		Dungeon.depth = depth;
		Random.pushGenerator(seed);
		try {
			Generator.fullReset();

			SewerLevel level = new SewerLevel();
			// what Level.create resets before each build
			level.transitions = new ArrayList<>();
			level.mobs = new java.util.HashSet<>();
			level.heaps = new com.watabou.utils.SparseArray<>();
			level.blobs = new java.util.HashMap<>();
			level.plants = new com.watabou.utils.SparseArray<>();
			level.traps = new com.watabou.utils.SparseArray<>();
			level.customTiles = new ArrayList<>();
			level.customWalls = new ArrayList<>();
			level.setSize(W, H);
			if (k % 2 == 1) {
				level.addItemToSpawn(new Gold(10 + k));
			}

			Room room = (Room) Reflection.newInstance(cls);
			if (o >= 0 && !((StandardRoom) room).setSizeCat(o, o)) {
				return (pattern < 0 ? "N " : "N" + pattern + " ") + head + " sizeCat";
			}
			if (!room.setSize()) {
				return (pattern < 0 ? "N " : "N" + pattern + " ") + head + " size";
			}
			room.setPos(4, 4);
			String doors = pattern < 0 ? doors(room, cls) : fixedDoors(room, pattern);
			if (pattern >= 0 && room.connected.isEmpty()) {
				// a room too small for the pattern's doors; paths need at least one
				return "N" + pattern + " " + head + " doors";
			}

			room.paint(level);

			StringBuilder b = new StringBuilder(kind).append(' ').append(head).append(' ');
			b.append(room.left).append(',').append(room.top).append(',').append(room.right).append(',').append(room.bottom);
			b.append(' ').append(doors).append(' ').append(map(level));
			List<String> types = new ArrayList<>();
			for (Room.Door d : room.connected.values()) types.add(d.type.name());
			b.append(' ').append(list(types));
			b.append(' ').append(heaps(level));
			b.append(' ').append(mobs(level));
			List<String> traps = new ArrayList<>();
			for (int cell : level.traps.keyArray()) {
				Trap t = level.traps.get(cell);
				traps.add(cell + ":" + t.getClass().getSimpleName() + ":" + (t.visible ? 1 : 0) + ":" + (t.active ? 1 : 0));
			}
			b.append(' ').append(list(traps));
			List<String> plants = new ArrayList<>();
			for (int cell : level.plants.keyArray()) {
				plants.add(cell + ":" + level.plants.get(cell).getClass().getSimpleName());
			}
			b.append(' ').append(list(plants));
			List<String> trans = new ArrayList<>();
			for (LevelTransition t : level.transitions) trans.add(t.cell() + ":" + t.type.name());
			b.append(' ').append(list(trans));
			List<String> tiles = new ArrayList<>();
			for (CustomTilemap t : level.customTiles) {
				tiles.add(t.getClass().getSimpleName() + ":" + t.tileX + ":" + t.tileY + ":" + t.tileW + ":" + t.tileH);
			}
			for (CustomTilemap t : level.customWalls) {
				tiles.add("wall." + t.getClass().getSimpleName() + ":" + t.tileX + ":" + t.tileY + ":" + t.tileW + ":" + t.tileH);
			}
			b.append(' ').append(list(tiles));
			List<String> blobs = new ArrayList<>();
			for (Blob bl : level.blobs.values()) blobs.add(bl.getClass().getSimpleName() + ":" + bl.volume);
			Collections.sort(blobs);
			b.append(' ').append(list(blobs));
			b.append(' ').append(Random.Int());
			// what the painters ask of the painted room; nothing above draws after this point
			b.append(' ').append(placements(room, level));
			b.append(' ').append(merging(room, cls, level));
			b.append(' ').append(merges(room, cls, level));
			return b.toString();
		} finally {
			Random.popGenerator();
		}
	}

	// 1-4 doors (at least the room's minimum, at most its maximum), each on an edge away from the
	// corners, not next to another door, where room.canConnect(p) allows one and the side has room
	// for one more (maxConnections); 100 tries. A door's other room is a room of the same class one
	// time in three, an EmptyRoom otherwise, set beside the edge; it is a neighbour as well.
	static String doors(Room room, Class<?> cls) {
		int n = 1 + Random.Int(4);
		n = Math.max(n, room.minConnections(Room.ALL));
		n = Math.min(n, room.maxConnections(Room.ALL));
		int[] perSide = new int[4];
		List<Point> placed = new ArrayList<>();
		for (int t = 0; t < 100 && placed.size() < n; t++) {
			int side = Random.Int(4);
			Point p;
			if (side == 0) p = new Point(room.left, Random.IntRange(room.top + 1, room.bottom - 1));
			else if (side == 1) p = new Point(Random.IntRange(room.left + 1, room.right - 1), room.top);
			else if (side == 2) p = new Point(room.right, Random.IntRange(room.top + 1, room.bottom - 1));
			else p = new Point(Random.IntRange(room.left + 1, room.right - 1), room.bottom);
			if (!room.canConnect(p) || perSide[side] >= room.maxConnections(side + 1)) continue;
			boolean near = false;
			for (Point q : placed) {
				if (Math.abs(q.x - p.x) <= 1 && Math.abs(q.y - p.y) <= 1) near = true;
			}
			if (near) continue;
			Room other = Random.Int(3) == 0 ? (Room) Reflection.newInstance(cls) : new EmptyRoom();
			if (side == 0) other.set(p.x - 6, p.y - 3, p.x, p.y + 3);
			else if (side == 1) other.set(p.x - 3, p.y - 6, p.x + 3, p.y);
			else if (side == 2) other.set(p.x, p.y - 3, p.x + 6, p.y + 3);
			else other.set(p.x - 3, p.y, p.x + 3, p.y + 6);
			Room.Door door = new Room.Door(p);
			room.connected.put(other, door);
			other.connected.put(room, door);
			room.neigbours.add(other);
			other.neigbours.add(room);
			perSide[side]++;
			placed.add(p);
		}
		List<String> out = new ArrayList<>();
		for (Room r : room.connected.keySet()) {
			Room.Door d = room.connected.get(r);
			out.add(d.x + ":" + d.y + ":" + r.getClass().getSimpleName());
		}
		return list(out);
	}

	// two doors on opposite walls, each to an EmptyRoom set beside the edge as in doors(); a door
	// that would not be strictly inside its edge, or that room.canConnect(p) refuses, is left out.
	// Pattern 0: top and bottom near the left wall (routed along the left); 1: top near the left,
	// bottom near the right (a tie, routed along the left); 2: both near the right wall; 3: left and
	// right walls, near the top and near the bottom (a tie, routed along the top). "Near" is 2 cells
	// from the wall, 3 in a SewerPipeRoom, whose paths run 2 cells inside its walls (at 2 a door's
	// path point would be a corner of those paths).
	static String fixedDoors(Room room, int pattern) {
		int l = room.left, t = room.top, r = room.right, b = room.bottom;
		int off = room.getClass().getSimpleName().equals("SewerPipeRoom") ? 3 : 2;
		Point[] ps;
		if (pattern == 0) ps = new Point[]{new Point(l + off, t), new Point(l + off, b)};
		else if (pattern == 1) ps = new Point[]{new Point(l + off, t), new Point(r - off, b)};
		else if (pattern == 2) ps = new Point[]{new Point(r - off, t), new Point(r - off, b)};
		else ps = new Point[]{new Point(l, t + off), new Point(r, b - off)};
		for (Point p : ps) {
			boolean vertical = p.x == l || p.x == r;
			boolean onEdge = vertical ? (p.y > t && p.y < b) : (p.x > l && p.x < r);
			if (!onEdge || !room.canConnect(p)) continue;
			Room other = new EmptyRoom();
			if (p.x == l) other.set(p.x - 6, p.y - 3, p.x, p.y + 3);
			else if (p.y == t) other.set(p.x - 3, p.y - 6, p.x + 3, p.y);
			else if (p.x == r) other.set(p.x, p.y - 3, p.x + 6, p.y + 3);
			else other.set(p.x - 3, p.y, p.x + 3, p.y + 6);
			Room.Door door = new Room.Door(p);
			room.connected.put(other, door);
			other.connected.put(room, door);
			room.neigbours.add(other);
			other.neigbours.add(room);
		}
		List<String> out = new ArrayList<>();
		for (Room o : room.connected.keySet()) {
			Room.Door d = room.connected.get(o);
			out.add(d.x + ":" + d.y + ":" + o.getClass().getSimpleName());
		}
		return list(out);
	}

	static String rle(List<Integer> vs) {
		if (vs.isEmpty()) return "-";
		StringBuilder b = new StringBuilder();
		int i = 0;
		while (i < vs.size()) {
			int v = vs.get(i), j = i;
			while (j < vs.size() && vs.get(j) == v) j++;
			if (b.length() > 0) b.append(',');
			b.append(v);
			if (j - i > 1) b.append('*').append(j - i);
			i = j;
		}
		return b.toString();
	}

	// for every point of the room's bounds, rows top to bottom: canPlaceWater 1, canPlaceGrass 2,
	// canPlaceTrap 4, canPlaceItem 8, canPlaceCharacter 16
	static String placements(Room room, Level level) {
		List<Integer> vs = new ArrayList<>();
		for (int y = room.top; y <= room.bottom; y++) {
			for (int x = room.left; x <= room.right; x++) {
				Point p = new Point(x, y);
				int v = 0;
				if (room.canPlaceWater(p)) v |= 1;
				if (room.canPlaceGrass(p)) v |= 2;
				if (room.canPlaceTrap(p)) v |= 4;
				if (room.canPlaceItem(p, level)) v |= 8;
				if (room.canPlaceCharacter(p, level)) v |= 16;
				vs.add(v);
			}
		}
		return rle(vs);
	}

	static final int[] MERGE_TERRAINS = {Terrain.EMPTY, Terrain.CHASM, Terrain.REGION_DECO};

	// the edge points without the corners, as RegularPainter.mergeRooms walks them: top, bottom,
	// left, right
	static List<Point> edge(Room room) {
		List<Point> ps = new ArrayList<>();
		for (int x = room.left + 1; x < room.right; x++) ps.add(new Point(x, room.top));
		for (int x = room.left + 1; x < room.right; x++) ps.add(new Point(x, room.bottom));
		for (int y = room.top + 1; y < room.bottom; y++) ps.add(new Point(room.left, y));
		for (int y = room.top + 1; y < room.bottom; y++) ps.add(new Point(room.right, y));
		return ps;
	}

	// canMerge(level, other, p, terrain) at every edge point: bit 3*i+j for other i (an EmptyRoom,
	// a room of the same class) and terrain j (EMPTY, CHASM, REGION_DECO)
	static String merging(Room room, Class<?> cls, Level level) {
		Room[] others = {new EmptyRoom(), (Room) Reflection.newInstance(cls)};
		List<Integer> vs = new ArrayList<>();
		for (Point p : edge(room)) {
			int v = 0;
			for (int i = 0; i < others.length; i++) {
				for (int j = 0; j < MERGE_TERRAINS.length; j++) {
					if (room.canMerge(level, others[i], p, MERGE_TERRAINS[j])) v |= 1 << (3 * i + j);
				}
			}
			vs.add(v);
		}
		return rle(vs);
	}

	static final String[] PARTNERS = {"standard.EmptyRoom", "standard.ChasmRoom", "standard.PlatformRoom",
		"standard.GrassyGraveRoom", "standard.PlantsRoom", "standard.StripedRoom", "standard.HallwayRoom"};

	// room.merge() through the first door, as RegularPainter.mergeRooms calls it with a 3-cell rect
	// across the door, once for each partner room (the room's own class, then PARTNERS) standing in
	// for the door's other room in `connected`, and each terrain of EMPTY and CHASM. Each merge is
	// undone before the next. A token is the rect's three cells and the door's cell after the merge,
	// dot separated, with "+n" when n other cells changed.
	static String merges(Room room, Class<?> cls, Level level) {
		if (room.connected.isEmpty()) return "-";
		List<Room> keys = new ArrayList<>(room.connected.keySet());
		List<Room.Door> doors = new ArrayList<>(room.connected.values());
		Room.Door door = doors.get(0);
		com.watabou.utils.Rect rect;
		if (door.x == room.left || door.x == room.right) {
			rect = new com.watabou.utils.Rect(door.x, door.y - 1, door.x + 1, door.y + 2);
		} else {
			rect = new com.watabou.utils.Rect(door.x - 1, door.y, door.x + 2, door.y + 1);
		}
		List<Room> partners = new ArrayList<>();
		partners.add((Room) Reflection.newInstance(cls));
		for (String p : PARTNERS) partners.add((Room) Reflection.newInstance(Reflection.forName(PKG + p)));
		List<String> out = new ArrayList<>();
		for (Room partner : partners) {
			for (int terrain : new int[]{Terrain.EMPTY, Terrain.CHASM}) {
				int[] before = level.map.clone();
				room.connected.clear();
				for (int i = 0; i < keys.size(); i++) room.connected.put(i == 0 ? partner : keys.get(i), doors.get(i));
				room.merge(level, partner, rect, terrain);
				StringBuilder b = new StringBuilder();
				int changed = 0;
				List<Integer> cells = new ArrayList<>();
				for (int y = rect.top; y < rect.bottom; y++) {
					for (int x = rect.left; x < rect.right; x++) cells.add(level.pointToCell(new Point(x, y)));
				}
				int dc = level.pointToCell(door);
				for (int c : cells) b.append(level.map[c]).append('.');
				b.append(level.map[dc]);
				for (int c = 0; c < level.length(); c++) {
					if (level.map[c] != before[c] && c != dc && !cells.contains(c)) changed++;
				}
				if (changed > 0) b.append('+').append(changed);
				out.add(b.toString());
				System.arraycopy(before, 0, level.map, 0, before.length);
				room.connected.clear();
				for (int i = 0; i < keys.size(); i++) room.connected.put(keys.get(i), doors.get(i));
			}
		}
		return list(out);
	}

	static String list(List<String> l) {
		return l.isEmpty() ? "-" : String.join(",", l);
	}

	static String map(Level l) {
		StringBuilder b = new StringBuilder();
		int i = 0;
		while (i < l.length()) {
			int v = l.map[i], j = i;
			while (j < l.length() && l.map[j] == v) j++;
			if (b.length() > 0) b.append(',');
			b.append(v);
			if (j - i > 1) b.append('*').append(j - i);
			i = j;
		}
		return b.toString();
	}

	static String item(Item it) {
		return it.getClass().getSimpleName() + "/" + it.quantity() + "/" + it.level() + "/" + (it.cursed ? 1 : 0);
	}

	static String heaps(Level l) {
		List<String> out = new ArrayList<>();
		for (int cell : l.heaps.keyArray()) {
			Heap h = l.heaps.get(cell);
			StringBuilder b = new StringBuilder().append(cell).append(':').append(h.type.name());
			for (Item it : h.items) b.append(':').append(item(it));
			out.add(b.toString());
		}
		return list(out);
	}

	// a HashSet of mobs iterates in identity-hash order, so mobs are listed by cell; a mimic lists
	// the items it holds
	static String mobs(Level l) {
		List<Mob> ms = new ArrayList<>(l.mobs);
		ms.sort((a, b) -> a.pos - b.pos);
		List<String> out = new ArrayList<>();
		for (Mob m : ms) {
			StringBuilder b = new StringBuilder(m.getClass().getSimpleName()).append('@').append(m.pos);
			if (m instanceof Mimic) {
				for (Item it : ((Mimic) m).items) b.append(':').append(item(it));
			}
			out.add(b.toString());
		}
		return list(out);
	}
}
