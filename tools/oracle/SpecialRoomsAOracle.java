import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.TimekeepersHourglass;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.Key;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfIdentify;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.painters.Painter;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SentryRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.ImpShopRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.watabou.noosa.Game;
import com.watabou.utils.Point;
import com.watabou.utils.Random;
import com.watabou.utils.Reflection;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

// Prints what the original's special rooms of pack A (ShopRoom, SentryRoom, CrystalPathRoom,
// MagicalFireRoom, ToxicGasRoom, TrapsRoom) and ImpShopRoom paint, for
// tests/spec/special_rooms_a.spec.luau:
//   bash tools/oracle/run-special-rooms-a.sh > tests/fixtures/special_rooms_a.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
//
// A case: Dungeon.depth set, Random.pushGenerator(seed), Generator.fullReset(),
// Dungeon.LimitedDrops.reset(), Actor.clear(), a new Hero (a Warrior) whose backpack and drops
// follow the case's variant (see hero()), a 32x32 SewerLevel of walls whose itemsToSpawn follow the
// variant (see level()), the room made by Reflection.newInstance and sized: forceSize(w, h) for the
// "S<side>" cases (every size from 5x5 to 10x10, a size the room refuses being an "N" line), or
// setSize() for the "R" cases. It is moved to (4, 4) and gets its doors: for "S<side>" one door on
// side 0 left, 1 top, 2 right, 3 bottom, at the first point from the middle of that side outward
// that room.canConnect(p) allows ("S4" is no door, for ImpShopRoom), for "R" 1-4 doors drawn as
// RoomPaintOracle draws them. Then room.paint(level); an ImpShopRoom, whose paint only decides its
// items, is then filled as a shop floor (walls, EMPTY_SP inside, a PEDESTAL in odd variants, a Gold
// heap inside it in variants 2 and 3) and its spawnShop(level) is called. Game.instance is an
// uninitialised ShatteredPixelDungeon, so ShatteredPixelDungeon.scene() is null (no scene, as during
// level generation) and placeShopkeeper puts the imp on level.mobs.
//
// Lines: "N<kind> <class> <w> <h> <seed> <depth> <variant> <why>" for a case the room refuses, and
// "<kind> <class> <w> <h> <seed> <depth> <variant> <l,t,r,b> <doors> <map> <doorTypes> <heaps>
//  <mobs> <traps> <plants> <transitions> <customTiles> <blobs> <flags> <itemsToSpawn> <next>
//  <placements> <merging> <merges>"
// with the map run-length coded (v or v*n, comma separated), "-" for an empty list, <next> the next
// Random.Int() of the case's generator, and the last three what the painters ask of the painted room
// as RoomPaintOracle prints them. For "R" cases <w> and <h> are "r".
public class SpecialRoomsAOracle {

	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.";
	static final int W = 32, H = 32;

	static final String[] CLASSES = {
		"special.ShopRoom", "special.SentryRoom", "special.CrystalPathRoom", "special.MagicalFireRoom",
		"special.ToxicGasRoom", "special.TrapsRoom", "standard.ImpShopRoom",
	};

	static int[] depths(String cls) {
		switch (cls) {
			case "special.ShopRoom": return new int[]{6, 11, 16, 20, 21, 2};
			case "standard.ImpShopRoom": return new int[]{20, 16, 11, 6};
			case "special.TrapsRoom": return new int[]{1, 2, 3, 4, 6, 8, 11, 13, 16, 18, 21, 23};
			default: return new int[]{1, 2, 3, 4, 7, 12, 17, 22};
		}
	}

	static final int SEEDS = 2;
	static final int RANDOM_CASES = 12;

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
		// a Game with no scene: ShatteredPixelDungeon.scene() is null, as before the first scene
		java.lang.reflect.Field uf = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
		uf.setAccessible(true);
		Game.instance = (Game) ((sun.misc.Unsafe) uf.get(null)).allocateInstance(
				com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon.class);
		String base = java.nio.file.Files.createTempDirectory("specialroomsa").toAbsolutePath().toString().replace('\\', '/') + "/";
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
			Class<?> cls = Class.forName(PKG + CLASSES[ci]);
			int[] ds = depths(CLASSES[ci]);
			boolean imp = cls == ImpShopRoom.class;
			int n = 0;
			for (int w = 5; w <= 10; w++) {
				for (int h = 5; h <= 10; h++) {
					for (int side = 0; side < (imp ? 5 : 4); side++) {
						for (int k = 0; k < SEEDS; k++) {
							long seed = 100000L * (ci + 1) + n + 1;
							int depth = ds[n % ds.length];
							int variant = n % 4;
							n++;
							System.out.println(paintCase(cls, w, h, side, seed, depth, variant));
						}
					}
				}
			}
			for (int k = 0; k < RANDOM_CASES; k++) {
				long seed = 100000L * (ci + 1) + 50000 + k + 1;
				int depth = ds[k % ds.length];
				System.out.println(paintCase(cls, -1, -1, -1, seed, depth, k % 4));
			}
		}
	}

	// the hero of variant v: 0 an empty backpack; 1 three potions of healing (the bandolier saves the
	// most); 2 the velvet pouch already dropped, two scrolls of identify and an identified hourglass
	// (the scroll holder saves the most); 3 every bag dropped and an identified hourglass with two
	// sand bags
	static void hero(int v) {
		Actor.clear();
		Hero h = new Hero();
		h.heroClass = HeroClass.WARRIOR;
		Dungeon.hero = h;
		if (v == 1) {
			for (int i = 0; i < 3; i++) h.belongings.backpack.items.add(new PotionOfHealing());
		} else if (v == 2) {
			Dungeon.LimitedDrops.VELVET_POUCH.drop();
			for (int i = 0; i < 2; i++) h.belongings.backpack.items.add(new ScrollOfIdentify());
			TimekeepersHourglass g = new TimekeepersHourglass();
			g.identify(false);
			h.belongings.backpack.items.add(g);
		} else if (v == 3) {
			Dungeon.LimitedDrops.VELVET_POUCH.drop();
			Dungeon.LimitedDrops.SCROLL_HOLDER.drop();
			Dungeon.LimitedDrops.POTION_BANDOLIER.drop();
			Dungeon.LimitedDrops.MAGICAL_HOLSTER.drop();
			TimekeepersHourglass g = new TimekeepersHourglass();
			g.identify(false);
			g.sandBags = 2;
			h.belongings.backpack.items.add(g);
		}
	}

	// a 32x32 SewerLevel of walls, as Level.create resets it before each build; itemsToSpawn holds a
	// Gold in variant 1, a TrinketCatalyst and a Gold in variant 2, nothing otherwise
	static SewerLevel level(int v) {
		SewerLevel level = new SewerLevel();
		level.transitions = new ArrayList<>();
		level.mobs = new java.util.HashSet<>();
		level.heaps = new com.watabou.utils.SparseArray<>();
		level.blobs = new java.util.HashMap<>();
		level.plants = new com.watabou.utils.SparseArray<>();
		level.traps = new com.watabou.utils.SparseArray<>();
		level.customTiles = new ArrayList<>();
		level.customWalls = new ArrayList<>();
		level.setSize(W, H);
		if (v == 1) {
			level.addItemToSpawn(new Gold(17));
		} else if (v == 2) {
			level.addItemToSpawn(new TrinketCatalyst());
			level.addItemToSpawn(new Gold(23));
		}
		return level;
	}

	static String paintCase(Class<?> cls, int w, int h, int side, long seed, int depth, int variant) throws Exception {
		String name = cls.getSimpleName();
		String kind = side < 0 ? "R" : "S" + side;
		String head = name + " " + (side < 0 ? "r" : "" + w) + " " + (side < 0 ? "r" : "" + h) + " " + seed + " "
				+ depth + " " + variant;
		Dungeon.depth = depth;
		Random.pushGenerator(seed);
		try {
			Generator.fullReset();
			Dungeon.LimitedDrops.reset();
			hero(variant);
			SewerLevel level = level(variant);

			Room room = (Room) Reflection.newInstance(cls);
			if (side < 0) {
				if (!room.setSize()) return "N" + kind + " " + head + " size";
			} else if (!room.forceSize(w, h)) {
				return "N" + kind + " " + head + " size";
			}
			room.setPos(4, 4);
			String doors = side < 0 ? RoomDoors.doors(room, cls) : sideDoor(room, side);
			if (room.connected.isEmpty() && side != 4) {
				return "N" + kind + " " + head + " doors";
			}

			room.paint(level);
			if (room instanceof ImpShopRoom) {
				Painter.fill(level, room, Terrain.WALL);
				Painter.fill(level, room, 1, Terrain.EMPTY_SP);
				if (variant % 2 == 1) Painter.set(level, room.left + 3, room.top + 5, Terrain.PEDESTAL);
				if (variant >= 2) level.drop(new Gold(5), level.pointToCell(new Point(room.left + 2, room.top + 2)));
				((ImpShopRoom) room).spawnShop(level);
			}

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
			b.append(' ').append(blobs(level));
			b.append(' ').append(flags(level));
			List<String> spawn = new ArrayList<>();
			for (Object it : (List<?>) field(level, Level.class, "itemsToSpawn")) spawn.add(item((Item) it));
			b.append(' ').append(list(spawn));
			b.append(' ').append(Random.Int());
			// what the painters ask of the painted room; nothing above draws after this point
			b.append(' ').append(RoomDoors.placements(room, level));
			b.append(' ').append(RoomDoors.merging(room, cls, level));
			b.append(' ').append(RoomDoors.merges(room, cls, level));
			return b.toString();
		} finally {
			Random.popGenerator();
			Dungeon.hero = null;
		}
	}

	// one door on the side (0 left, 1 top, 2 right, 3 bottom) at the first point from the middle of
	// that side outward, corners left out, that room.canConnect(p) allows, to an EmptyRoom set beside
	// the edge as RoomPaintOracle's doors() sets it; side 4 is no door
	static String sideDoor(Room room, int side) {
		if (side < 4) {
			boolean vertical = side == 0 || side == 2;
			int lo = vertical ? room.top + 1 : room.left + 1;
			int hi = vertical ? room.bottom - 1 : room.right - 1;
			int mid = (lo + hi) / 2;
			for (int d = 0; d <= hi - lo + 1; d++) {
				Point p = null;
				for (int s = 0; s < 2 && p == null; s++) {
					int at = s == 0 ? mid + d : mid - d;
					if ((s == 1 && d == 0) || at < lo || at > hi) continue;
					Point q;
					if (side == 0) q = new Point(room.left, at);
					else if (side == 1) q = new Point(at, room.top);
					else if (side == 2) q = new Point(room.right, at);
					else q = new Point(at, room.bottom);
					if (room.canConnect(q)) p = q;
				}
				if (p == null) continue;
				Room other = new EmptyRoom();
				if (side == 0) other.set(p.x - 6, p.y - 3, p.x, p.y + 3);
				else if (side == 1) other.set(p.x - 3, p.y - 6, p.x + 3, p.y);
				else if (side == 2) other.set(p.x, p.y - 3, p.x + 6, p.y + 3);
				else other.set(p.x - 3, p.y, p.x + 3, p.y + 6);
				Room.Door door = new Room.Door(p);
				room.connected.put(other, door);
				other.connected.put(room, door);
				room.neigbours.add(other);
				other.neigbours.add(room);
				break;
			}
		}
		List<String> out = new ArrayList<>();
		for (Room r : room.connected.keySet()) {
			Room.Door d = room.connected.get(r);
			out.add(d.x + ":" + d.y + ":" + r.getClass().getSimpleName());
		}
		return list(out);
	}

	// RoomPaintOracle's doors(), placements(), merging() and merges(), unchanged
	static class RoomDoors {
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
	}

	static String list(List<String> l) {
		return l.isEmpty() ? "-" : String.join(",", l);
	}

	static String map(Level l) {
		List<Integer> vs = new ArrayList<>();
		for (int i = 0; i < l.length(); i++) vs.add(l.map[i]);
		return RoomDoors.rle(vs);
	}

	// per cell: passable 1, losBlocking 2, flamable 4, secret 8, solid 16, avoid 32, water 64, pit 128
	static String flags(Level l) {
		List<Integer> vs = new ArrayList<>();
		for (int i = 0; i < l.length(); i++) {
			int v = (l.passable[i] ? 1 : 0) | (l.losBlocking[i] ? 2 : 0) | (l.flamable[i] ? 4 : 0)
					| (l.secret[i] ? 8 : 0) | (l.solid[i] ? 16 : 0) | (l.avoid[i] ? 32 : 0)
					| (l.water[i] ? 64 : 0) | (l.pit[i] ? 128 : 0);
			vs.add(v);
		}
		return RoomDoors.rle(vs);
	}

	// class/quantity/level/cursed/cursedKnown/levelKnown/extra: a weapon's enchantment and augment, an
	// armor's glyph and augment, a wand's charges, a key's depth, "-" otherwise
	static String item(Item it) {
		String extra = "-";
		if (it instanceof Weapon) {
			Weapon w = (Weapon) it;
			extra = (w.enchantment == null ? "none" : w.enchantment.getClass().getSimpleName()) + "." + w.augment.name();
		} else if (it instanceof Armor) {
			Armor a = (Armor) it;
			extra = (a.glyph == null ? "none" : a.glyph.getClass().getSimpleName()) + "." + a.augment.name();
		} else if (it instanceof Wand) {
			extra = "" + ((Wand) it).curCharges;
		} else if (it instanceof Key) {
			extra = "" + ((Key) it).depth;
		}
		return it.getClass().getSimpleName() + "/" + it.quantity() + "/" + it.level() + "/" + (it.cursed ? 1 : 0)
				+ "/" + (it.cursedKnown ? 1 : 0) + "/" + (it.levelKnown ? 1 : 0) + "/" + extra;
	}

	// cell:type:haunted:autoExplored then the items
	static String heaps(Level l) {
		List<String> out = new ArrayList<>();
		for (int cell : l.heaps.keyArray()) {
			Heap h = l.heaps.get(cell);
			StringBuilder b = new StringBuilder().append(cell).append(':').append(h.type.name())
					.append(':').append(h.haunted ? 1 : 0).append(':').append(h.autoExplored ? 1 : 0);
			for (Item it : h.items) b.append(':').append(item(it));
			out.add(b.toString());
		}
		return list(out);
	}

	static Object field(Object o, Class<?> c, String name) {
		try {
			java.lang.reflect.Field f = c.getDeclaredField(name);
			f.setAccessible(true);
			return f.get(o);
		} catch (Exception e) {
			throw new RuntimeException(e);
		}
	}

	// a HashSet of mobs iterates in identity-hash order, so mobs are listed by cell: class@cell:state,
	// and a sentry's initialChargeDelay, curChargeDelay and room bounds
	static String mobs(Level l) {
		List<Mob> ms = new ArrayList<>(l.mobs);
		ms.sort((a, b) -> a.pos - b.pos);
		List<String> out = new ArrayList<>();
		for (Mob m : ms) {
			StringBuilder b = new StringBuilder(m.getClass().getSimpleName()).append('@').append(m.pos)
					.append(':').append(m.state == null ? "null" : m.state.getClass().getSimpleName());
			if (m instanceof SentryRoom.Sentry) {
				Class<?> c = SentryRoom.Sentry.class;
				EmptyRoom r = (EmptyRoom) field(m, c, "room");
				b.append(':').append(Float.toString((Float) field(m, c, "initialChargeDelay")));
				b.append(':').append(Float.toString((Float) field(m, c, "curChargeDelay")));
				b.append(':').append(r.left).append('.').append(r.top).append('.').append(r.right).append('.').append(r.bottom);
			}
			out.add(b.toString());
		}
		return list(out);
	}

	// class:volume:area l.t.r.b:cell=amount;... for the cells holding some, sorted by class
	static String blobs(Level l) {
		List<String> out = new ArrayList<>();
		for (Blob bl : l.blobs.values()) {
			StringBuilder b = new StringBuilder(bl.getClass().getSimpleName()).append(':').append(bl.volume)
					.append(':').append(bl.area.left).append('.').append(bl.area.top).append('.')
					.append(bl.area.right).append('.').append(bl.area.bottom).append(':');
			boolean first = true;
			if (bl.cur != null) {
				for (int c = 0; c < bl.cur.length; c++) {
					if (bl.cur[c] == 0) continue;
					if (!first) b.append(';');
					b.append(c).append('=').append(bl.cur[c]);
					first = false;
				}
			}
			if (first) b.append('-');
			out.add(b.toString());
		}
		Collections.sort(out);
		return list(out);
	}
}
