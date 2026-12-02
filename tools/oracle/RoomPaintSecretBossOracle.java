import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.Key;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrapMechanism;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.Maze;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.SewerBossEntranceRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.EntranceRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.ExitRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.watabou.noosa.Game;
import com.watabou.utils.PathFinder;
import com.watabou.utils.Point;
import com.watabou.utils.Random;
import com.watabou.utils.Reflection;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

// Prints what the original's secret rooms and sewer boss rooms paint, for
// tests/spec/room_paint_secret_boss.spec.luau:
//   bash tools/oracle/run-room-paint-secret-boss.sh > tests/fixtures/room_paint_secret_boss.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
// A sibling of RoomPaintOracle.java (#71) and RoomPaintSpecialBOracle.java (#82), whose
// placements/merging/merges/connects this prints the same way.
//
// A case: a size w x h the room allows and a door layout. A secret room has one connection: layout
// s (0 left, 1 top, 2 right, 3 bottom) is one door on that side, away from the corners, redrawn
// while room.canConnect(p) refuses it (SecretWellRoom). The boss rooms take several: layout 4 is
// 1-4 doors drawn as #71 draws them (doors()). Dungeon.depth set, a fresh Dungeon.hero,
// Maze.allowDiagonals = true (so that SecretMazeRoom's setting shows), Random.pushGenerator(seed),
// Generator.fullReset(), a 32x32 SewerLevel of walls (not Dungeon.level, as in #71) with a Gold in
// itemsToSpawn for odd cases, the room made by Reflection.newInstance, forceSize(w, h), moved to
// (4, 4), the doors drawn to EmptyRooms set beside the edges, PathFinder.setMapSize(7, 7); then
// room.paint(level). Last come SecretSummoningRoom's cases with a TrapMechanism of level m (0-3) in
// the hero's backpack, so that revealHiddenTrapChance() reveals some traps: layout "<s>m<m>".
//
// Line: "R <class> <w> <h> <layout> <seed> <depth> <l,t,r,b> <doors> <map> <doorTypes> <heaps> <mobs>
//  <traps> <plants> <transitions> <customTiles> <blobs> <itemsToSpawn> <fields> <next> <placements>
//  <merging> <merges> <connects>", or "N <class> <w> <h> <layout> <seed> <depth> size" when
// forceSize refuses. The map is run-length coded (v or v*n, comma separated), "-" is an empty list,
// <fields> the static fields painting sets (PathFinder.distance's length, set to 7x7 right before
// paint(), and Maze.allowDiagonals),
// <next> the next Random.Int() of the case's generator; see item(), heaps(), mobs(), blobs() and
// connects().
public class RoomPaintSecretBossOracle {

	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.";
	static final int W = 32, H = 32;

	static final String[] SECRET = {
		"RatKingRoom", "SecretArtilleryRoom", "SecretChestChasmRoom", "SecretGardenRoom", "SecretHoardRoom",
		"SecretHoneypotRoom", "SecretLaboratoryRoom", "SecretLarderRoom", "SecretLibraryRoom", "SecretMazeRoom",
		"SecretRunestoneRoom", "SecretSummoningRoom", "SecretWellRoom",
	};

	static final String[] BOSS = {
		"DiamondGooRoom", "ThickPillarsGooRoom", "ThinPillarsGooRoom", "WalledGooRoom",
		"SewerBossEntranceRoom", "SewerBossExitRoom",
	};

	static final int[] DEPTHS = {1, 2, 3, 4, 5, 7, 11, 14, 18, 23};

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
		String base = java.nio.file.Files.createTempDirectory("roompaintsb").toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		// a returning player: the intro is over and every guide page has been found and read
		SPDSettings.intro(false);
		for (String page : Document.ADVENTURERS_GUIDE.pageNames()) {
			Document.ADVENTURERS_GUIDE.findPage(page);
			Document.ADVENTURERS_GUIDE.readPage(page);
		}
		Dungeon.hero = null;
		Dungeon.challenges = 0;

		int ci = 0;
		for (String name : SECRET) {
			Class<?> cls = Class.forName(PKG + "secret." + name);
			Room probe = (Room) Reflection.newInstance(cls);
			int minW = probe.minWidth(), maxW = probe.maxWidth(), minH = probe.minHeight(), maxH = probe.maxHeight();
			int sizes = (maxW - minW + 1) * (maxH - minH + 1);
			// every size; two sides each when that gives enough cases, else every side, repeated
			boolean twoSides = sizes * 4 >= 96;
			int reps = twoSides ? 1 : Math.max(1, (48 + sizes * 4 - 1) / (sizes * 4));
			int k = 0;
			for (int w = minW; w <= maxW; w++) {
				for (int h = minH; h <= maxH; h++) {
					for (int s = 0; s < 4; s++) {
						if (twoSides && s != (w + h) % 4 && s != (w + h + 2) % 4) continue;
						for (int r = 0; r < reps; r++) {
							long seed = 100000L * (ci + 1) + 1000L * r + 100L * w + 10L * h + s + 1;
							System.out.println(paintCase(cls, w, h, s, seed, DEPTHS[k % DEPTHS.length], k, -1));
							k++;
						}
					}
				}
			}
			if (name.equals("SecretSummoningRoom")) summoningCases = k;
			ci++;
		}
		for (String name : BOSS) {
			Class<?> cls = Class.forName(PKG + "sewerboss." + name);
			Room probe = (Room) Reflection.newInstance(cls);
			int minW = probe.minWidth(), maxW = probe.maxWidth(), minH = probe.minHeight(), maxH = probe.maxHeight();
			int sizes = (maxW - minW + 1) * (maxH - minH + 1);
			// every size, with random doors under at least three seeds each and 48 cases in all
			int reps = Math.max(3, (48 + sizes - 1) / sizes);
			int k = 0;
			for (int w = minW; w <= maxW; w++) {
				for (int h = minH; h <= maxH; h++) {
					for (int r = 0; r < reps; r++) {
						long seed = 100000L * (ci + 1) + 1000L * r + 100L * w + 10L * h + 5;
						System.out.println(paintCase(cls, w, h, 4, seed, DEPTHS[k % DEPTHS.length], k, -1));
						k++;
					}
				}
			}
			ci++;
		}
		// SecretSummoningRoom again with a TrapMechanism of level 0-3 in the hero's backpack, so that
		// revealHiddenTrapChance() is 0.1f-0.4f and some traps are revealed: every size, one side each,
		// numbered on from the room's cases above; the layout prints as "<side>m<level>"
		Class<?> summoning = Class.forName(PKG + "secret.SecretSummoningRoom");
		Room probe = (Room) Reflection.newInstance(summoning);
		int k = summoningCases;
		for (int mech = 0; mech <= 3; mech++) {
			for (int w = probe.minWidth(); w <= probe.maxWidth(); w++) {
				for (int h = probe.minHeight(); h <= probe.maxHeight(); h++) {
					int s = (w + h + mech) % 4;
					long seed = 100000L * (ci + 1) + 1000L * mech + 100L * w + 10L * h + s + 1;
					System.out.println(paintCase(summoning, w, h, s, seed, DEPTHS[k % DEPTHS.length], k, mech));
					k++;
				}
			}
		}
	}

	// how many cases the SecretSummoningRoom loop above printed
	static int summoningCases = 0;

	static String paintCase(Class<?> cls, int w, int h, int layout, long seed, int depth, int k, int mech) {
		String head = cls.getSimpleName() + " " + w + " " + h + " " + layout + (mech >= 0 ? "m" + mech : "") + " "
				+ seed + " " + depth;
		Dungeon.depth = depth;
		// a fresh hero, as Dungeon.init makes one before any level: a thrown weapon's enchant() puts
		// an UpgradedSetTracker on him
		Dungeon.hero = new Hero();
		if (mech >= 0) {
			TrapMechanism t = new TrapMechanism();
			t.level(mech);
			Dungeon.hero.belongings.backpack.items.add(t);
		}
		Maze.allowDiagonals = true;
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
			level.customTerrain = new ArrayList<>();
			level.customWalls = new ArrayList<>();
			level.setSize(W, H);
			if (k % 2 == 1) {
				level.addItemToSpawn(new Gold(10 + k));
			}

			Room room = (Room) Reflection.newInstance(cls);
			if (!room.forceSize(w, h)) {
				return "N " + head + " size";
			}
			room.setPos(4, 4);
			String doors = layout < 4 ? door(room, layout) : doors(room);

			// a map size no room uses (level.setSize set the level's), so that SecretMazeRoom's
			// reset to the level's shows
			PathFinder.setMapSize(7, 7);
			room.paint(level);

			StringBuilder b = new StringBuilder("R ").append(head).append(' ');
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
			for (LevelTransition t : level.transitions) {
				trans.add(t.cell() + ":" + t.type.name() + ":" + t.left + "." + t.top + "." + t.right + "." + t.bottom);
			}
			b.append(' ').append(list(trans));
			b.append(' ').append(tiles(level));
			b.append(' ').append(blobs(level));
			List<String> spawn = new ArrayList<>();
			@SuppressWarnings("unchecked")
			ArrayList<Item> toSpawn = (ArrayList<Item>) field(Level.class, level, "itemsToSpawn");
			for (Item it : toSpawn) spawn.add(item(it));
			b.append(' ').append(list(spawn));
			b.append(' ').append("pf=").append(PathFinder.distance == null ? -1 : PathFinder.distance.length);
			b.append(":diag=").append(Maze.allowDiagonals ? 1 : 0);
			b.append(' ').append(Random.Int());
			// what the painters and builders ask of the painted room; nothing above draws after this
			b.append(' ').append(placements(room, level));
			b.append(' ').append(merging(room, cls, level));
			b.append(' ').append(merges(room, cls, level));
			b.append(' ').append(connects(room, cls));
			return b.toString();
		} catch (Exception e) {
			throw new RuntimeException(head, e);
		} finally {
			Random.popGenerator();
		}
	}

	// a door at p to an EmptyRoom set beside the edge; it is a neighbour as well
	static void link(Room room, Point p) {
		Room other = new EmptyRoom();
		if (p.x == room.left) other.set(p.x - 6, p.y - 3, p.x, p.y + 3);
		else if (p.y == room.top) other.set(p.x - 3, p.y - 6, p.x + 3, p.y);
		else if (p.x == room.right) other.set(p.x, p.y - 3, p.x + 6, p.y + 3);
		else other.set(p.x - 3, p.y, p.x + 3, p.y + 6);
		Room.Door door = new Room.Door(p);
		room.connected.put(other, door);
		other.connected.put(room, door);
		room.neigbours.add(other);
		other.neigbours.add(room);
	}

	static Point onSide(Room room, int side) {
		if (side == 0) return new Point(room.left, Random.IntRange(room.top + 1, room.bottom - 1));
		else if (side == 1) return new Point(Random.IntRange(room.left + 1, room.right - 1), room.top);
		else if (side == 2) return new Point(room.right, Random.IntRange(room.top + 1, room.bottom - 1));
		else return new Point(Random.IntRange(room.left + 1, room.right - 1), room.bottom);
	}

	static String doorList(Room room) {
		List<String> out = new ArrayList<>();
		for (Room r : room.connected.keySet()) {
			Room.Door d = room.connected.get(r);
			out.add(d.x + ":" + d.y + ":" + r.getClass().getSimpleName());
		}
		return list(out);
	}

	// one door on the side (0 left, 1 top, 2 right, 3 bottom), away from the corners, drawn again
	// while room.canConnect(p) refuses it
	static String door(Room room, int side) {
		Point p;
		do {
			p = onSide(room, side);
		} while (!room.canConnect(p));
		link(room, p);
		return doorList(room);
	}

	// 1-4 doors (at least the room's minimum, at most its maximum), each on an edge away from the
	// corners, not next to another door, where room.canConnect(p) allows one and the side has room
	// for one more (maxConnections); 100 tries. As #71's doors(), with an EmptyRoom behind each.
	static String doors(Room room) {
		int n = 1 + Random.Int(4);
		n = Math.max(n, room.minConnections(Room.ALL));
		n = Math.min(n, room.maxConnections(Room.ALL));
		int[] perSide = new int[4];
		List<Point> placed = new ArrayList<>();
		for (int t = 0; t < 100 && placed.size() < n; t++) {
			int side = Random.Int(4);
			Point p = onSide(room, side);
			if (!room.canConnect(p) || perSide[side] >= room.maxConnections(side + 1)) continue;
			boolean near = false;
			for (Point q : placed) {
				if (Math.abs(q.x - p.x) <= 1 && Math.abs(q.y - p.y) <= 1) near = true;
			}
			if (near) continue;
			link(room, p);
			perSide[side]++;
			placed.add(p);
		}
		return doorList(room);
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

	// room.merge() through the first door, as RegularPainter.mergeRooms calls it with a 3-cell rect
	// across the door, with the room's own class and then an EmptyRoom standing in for the door's
	// other room in `connected`, for EMPTY and CHASM. Each merge is undone before the next. A token is
	// the rect's three cells and the door's cell after the merge, dot separated, with "+n" when n
	// other cells changed.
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
		partners.add(new EmptyRoom());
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

	// connect() of a fresh room of the class, at the painted room's bounds, to an EmptyRoom, an
	// EntranceRoom, an ExitRoom and a SewerBossEntranceRoom (in that order) set beside its right
	// edge: 1 when it connects
	static String connects(Room room, Class<?> cls) {
		Room[] others = {new EmptyRoom(), new EntranceRoom(), new ExitRoom(), new SewerBossEntranceRoom()};
		StringBuilder b = new StringBuilder();
		for (Room o : others) {
			Room r = (Room) Reflection.newInstance(cls);
			r.set(room.left, room.top, room.right, room.bottom);
			o.set(room.right, room.top, room.right + 6, room.bottom);
			b.append(r.connect(o) ? 1 : 0);
		}
		return b.toString();
	}

	static String list(List<String> l) {
		return l.isEmpty() ? "-" : String.join(",", l);
	}

	static String map(Level l) {
		List<Integer> vs = new ArrayList<>();
		for (int i = 0; i < l.length(); i++) vs.add(l.map[i]);
		return rle(vs);
	}

	// class/quantity/level/cursed/cursedKnown/extra: a weapon's enchantment (e=), an armor's glyph
	// (g=), a wand's charges (c=cur.max), a key's depth (d=), else "-"
	static String item(Item it) {
		String extra = "-";
		if (it instanceof Weapon) {
			Weapon.Enchantment e = ((Weapon) it).enchantment;
			extra = "e=" + (e == null ? "-" : e.getClass().getSimpleName());
		} else if (it instanceof Armor) {
			Armor.Glyph g = ((Armor) it).glyph;
			extra = "g=" + (g == null ? "-" : g.getClass().getSimpleName());
		} else if (it instanceof Wand) {
			extra = "c=" + ((Wand) it).curCharges + "." + ((Wand) it).maxCharges;
		} else if (it instanceof Key) {
			extra = "d=" + ((Key) it).depth;
		}
		return it.getClass().getSimpleName() + "/" + it.quantity() + "/" + it.level() + "/" + (it.cursed ? 1 : 0)
				+ "/" + (it.cursedKnown ? 1 : 0) + "/" + extra;
	}

	// cell:type:haunted:autoExplored and the heap's items
	static String heaps(Level l) {
		List<String> out = new ArrayList<>();
		for (int cell : l.heaps.keyArray()) {
			Heap h = l.heaps.get(cell);
			StringBuilder b = new StringBuilder().append(cell).append(':').append(h.type.name());
			b.append(':').append(h.haunted ? 1 : 0).append(':').append(h.autoExplored ? 1 : 0);
			for (Item it : h.items) b.append(':').append(item(it));
			out.add(b.toString());
		}
		return list(out);
	}

	static Object field(Class<?> c, Object o, String name) {
		try {
			java.lang.reflect.Field f = c.getDeclaredField(name);
			f.setAccessible(true);
			return f.get(o);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	// a HashSet of mobs iterates in identity-hash order, so mobs are listed by cell:
	// Class@cell:state:HP/HT, then a bee's pot (pot=potPos.potHolderID)
	static String mobs(Level l) {
		List<Mob> ms = new ArrayList<>(l.mobs);
		ms.sort((a, b) -> a.pos - b.pos);
		List<String> out = new ArrayList<>();
		for (Mob m : ms) {
			StringBuilder b = new StringBuilder(m.getClass().getSimpleName()).append('@').append(m.pos);
			b.append(':').append(m.state == null ? "-" : m.state.getClass().getSimpleName());
			b.append(':').append(m.HP).append('/').append(m.HT);
			if (m instanceof Bee) {
				b.append(":pot=").append(((Bee) m).potPos()).append('.').append(((Bee) m).potHolderID());
			}
			out.add(b.toString());
		}
		return list(out);
	}

	// Class:tileX:tileY:tileW:tileH of the custom tiles, then "terrain." the custom terrain and
	// "wall." the custom walls
	static String tiles(Level level) {
		List<String> tiles = new ArrayList<>();
		for (CustomTilemap t : level.customTiles) {
			tiles.add(t.getClass().getSimpleName() + ":" + t.tileX + ":" + t.tileY + ":" + t.tileW + ":" + t.tileH);
		}
		for (CustomTilemap t : level.customTerrain) {
			tiles.add("terrain." + t.getClass().getSimpleName() + ":" + t.tileX + ":" + t.tileY + ":" + t.tileW + ":" + t.tileH);
		}
		for (CustomTilemap t : level.customWalls) {
			tiles.add("wall." + t.getClass().getSimpleName() + ":" + t.tileX + ":" + t.tileY + ":" + t.tileW + ":" + t.tileH);
		}
		return list(tiles);
	}

	// Class:volume:cells (cell=amount, ';' separated) for each blob, sorted
	static String blobs(Level l) {
		List<String> out = new ArrayList<>();
		for (Blob bl : l.blobs.values()) {
			StringBuilder b = new StringBuilder(bl.getClass().getSimpleName()).append(':').append(bl.volume).append(':');
			List<String> cells = new ArrayList<>();
			if (bl.cur != null) {
				for (int c = 0; c < bl.cur.length; c++) {
					if (bl.cur[c] != 0) cells.add(c + "=" + bl.cur[c]);
				}
			}
			b.append(cells.isEmpty() ? "-" : String.join(";", cells));
			out.add(b.toString());
		}
		Collections.sort(out);
		return list(out);
	}
}
