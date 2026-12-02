import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.SacrificialFire;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.ArmoredStatue;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mimic;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Statue;
import com.shatteredpixel.shatteredpixeldungeon.items.Generator;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.journal.DocumentPage;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.Key;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfStrength;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.EntranceRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.ExitRoom;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.watabou.noosa.Game;
import com.watabou.utils.Point;
import com.watabou.utils.Random;
import com.watabou.utils.Reflection;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

// Prints what the original's Wandmaker quest rooms (MassGraveRoom, RotGardenRoom, RitualSiteRoom)
// paint, for tests/spec/prison_rooms.spec.luau:
//   bash tools/oracle/run-prison-rooms.sh > tests/fixtures/prison_rooms.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
// A copy of the special rooms' oracle (#71's format) with the quest rooms and the prison's depths:
// RitualSiteRoom is a StandardRoom that only rolls the normal size category, so like the special
// rooms it has one size (10 x 10), as MassGraveRoom (11 x 10) and RotGardenRoom (10 x 10) do.
//
// A case: a size w x h the room allows and a side for its one door (a special room has at most one
// connection). Dungeon.depth set, a fresh Dungeon.hero, Random.pushGenerator(seed), Generator.fullReset(),
// Statistics.spawnersAlive = 0, the alchemy guide with its first f pages found (f by case: none, all
// but 5, all but 1) and the rest not found, a 32x32 SewerLevel of walls (not Dungeon.level, as in #71), itemsToSpawn
// by case (see spawns()), the room made by Reflection.newInstance, forceSize(w, h), moved to (4, 4),
// one door drawn on the side (away from the corners) to an EmptyRoom set beside the edge; then
// room.paint(level).
//
// Line: "R <class> <w> <h> <side> <seed> <depth> <l,t,r,b> <doors> <map> <doorTypes> <heaps> <mobs>
//  <plants> <customTiles, then customTerrain, then customWalls> <blobs> <itemsToSpawn> <fields> <next> <placements> <merging> <merges>
//  <connects>", or "N <class> <w> <h> <side> <seed> <depth> size" when forceSize refuses. The map
// is run-length coded (v or v*n, comma separated), "-" is an empty list, <next> the next
// Random.Int() of the case's generator; see item(), heaps(), mobs(), blobs() and connects().
public class PrisonRoomsOracle {

	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.";
	static final int W = 32, H = 32;

	static final String[] CLASSES = { "MassGraveRoom", "RotGardenRoom", "RitualSiteRoom" };

	static final int[] DEPTHS = {7, 8, 9, 6};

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
		String base = java.nio.file.Files.createTempDirectory("prisonrooms").toAbsolutePath().toString().replace('\\', '/') + "/";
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
			Class<?> cls = Class.forName(PKG + "quest." + CLASSES[ci]);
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
							int depth = DEPTHS[k % DEPTHS.length];
							System.out.println(paintCase(cls, w, h, s, seed, depth, k));
							k++;
						}
					}
				}
			}
		}
	}

	// itemsToSpawn by case: nothing; a Gold; a TrinketCatalyst and a PotionOfStrength; a
	// ScrollOfUpgrade, a StoneOfIntuition, a PotionOfStrength and a Gold
	static void spawns(Level level, int k) {
		switch (k % 4) {
			case 1:
				level.addItemToSpawn(new Gold(10 + k));
				break;
			case 2:
				level.addItemToSpawn(new TrinketCatalyst());
				level.addItemToSpawn(new PotionOfStrength());
				break;
			case 3:
				level.addItemToSpawn(new ScrollOfUpgrade());
				level.addItemToSpawn(new StoneOfIntuition());
				level.addItemToSpawn(new PotionOfStrength());
				level.addItemToSpawn(new Gold(5));
				break;
			default:
		}
	}

	// the alchemy guide: the first `found` pages found, the others not
	static void alchemyPages(int k) {
		List<String> pages = new ArrayList<>(Document.ALCHEMY_GUIDE.pageNames());
		int[] counts = {0, pages.size() - 5, pages.size() - 1};
		int found = counts[k % 3];
		for (int i = 0; i < pages.size(); i++) {
			Document.ALCHEMY_GUIDE.deletePage(pages.get(i));
			if (i < found) Document.ALCHEMY_GUIDE.findPage(pages.get(i));
		}
	}

	static String paintCase(Class<?> cls, int w, int h, int side, long seed, int depth, int k) {
		String head = cls.getSimpleName() + " " + w + " " + h + " " + side + " " + seed + " " + depth;
		Dungeon.depth = depth;
		// a fresh hero, as Dungeon.init makes one before any level: a thrown weapon's enchant() puts
		// an UpgradedSetTracker on him
		Dungeon.hero = new Hero();
		Random.pushGenerator(seed);
		try {
			Generator.fullReset();
			Statistics.spawnersAlive = 0;
			alchemyPages(k);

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
			spawns(level, k);

			Room room = (Room) Reflection.newInstance(cls);
			if (!room.forceSize(w, h)) {
				return "N " + head + " size";
			}
			room.setPos(4, 4);
			String doors = door(room, side);

			room.paint(level);

			StringBuilder b = new StringBuilder("R ").append(head).append(' ');
			b.append(room.left).append(',').append(room.top).append(',').append(room.right).append(',').append(room.bottom);
			b.append(' ').append(doors).append(' ').append(map(level));
			List<String> types = new ArrayList<>();
			for (Room.Door d : room.connected.values()) types.add(d.type.name());
			b.append(' ').append(list(types));
			b.append(' ').append(heaps(level));
			b.append(' ').append(mobs(level));
			List<String> plants = new ArrayList<>();
			for (int cell : level.plants.keyArray()) {
				plants.add(cell + ":" + level.plants.get(cell).getClass().getSimpleName());
			}
			b.append(' ').append(list(plants));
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
			b.append(' ').append(list(tiles));
			b.append(' ').append(blobs(level));
			List<String> spawn = new ArrayList<>();
			@SuppressWarnings("unchecked")
			ArrayList<Item> toSpawn = (ArrayList<Item>) field(Level.class, level, "itemsToSpawn");
			for (Item it : toSpawn) spawn.add(item(it));
			b.append(' ').append(list(spawn));
			b.append(' ').append("spawnersAlive=").append(Statistics.spawnersAlive);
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

	// one door on the side (0 left, 1 top, 2 right, 3 bottom), away from the corners, to an
	// EmptyRoom set beside the edge; it is a neighbour as well
	static String door(Room room, int side) {
		Point p;
		if (side == 0) p = new Point(room.left, Random.IntRange(room.top + 1, room.bottom - 1));
		else if (side == 1) p = new Point(Random.IntRange(room.left + 1, room.right - 1), room.top);
		else if (side == 2) p = new Point(room.right, Random.IntRange(room.top + 1, room.bottom - 1));
		else p = new Point(Random.IntRange(room.left + 1, room.right - 1), room.bottom);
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
		return p.x + ":" + p.y + ":" + other.getClass().getSimpleName();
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

	// room.merge() through the door, as RegularPainter.mergeRooms calls it with a 3-cell rect across
	// the door, with the room's own class and then an EmptyRoom standing in for the door's other room
	// in `connected`, for EMPTY and CHASM. Each merge is undone before the next. A token is the
	// rect's three cells and the door's cell after the merge, dot separated, with "+n" when n other
	// cells changed.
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
	// EntranceRoom and an ExitRoom (in that order) set beside its right edge: 1 when it connects
	static String connects(Room room, Class<?> cls) {
		Room[] others = {new EmptyRoom(), new EntranceRoom(), new ExitRoom()};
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
	// (g=), a wand's charges (c=cur.max), a key's depth (d=), a document page's page (p=), else "-"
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
		} else if (it instanceof DocumentPage) {
			extra = "p=" + ((DocumentPage) it).page();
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
	// Class@cell:state:HP/HT, then a mimic's items, a statue's weapon (w=) and an armored statue's
	// armor (a=)
	static String mobs(Level l) {
		List<Mob> ms = new ArrayList<>(l.mobs);
		ms.sort((a, b) -> a.pos - b.pos);
		List<String> out = new ArrayList<>();
		for (Mob m : ms) {
			StringBuilder b = new StringBuilder(m.getClass().getSimpleName()).append('@').append(m.pos);
			b.append(':').append(m.state == null ? "-" : m.state.getClass().getSimpleName());
			b.append(':').append(m.HP).append('/').append(m.HT);
			if (m instanceof Mimic) {
				for (Item it : ((Mimic) m).items) b.append(':').append(item(it));
			}
			if (m instanceof Statue) {
				b.append(":w=").append(item(((Statue) m).weapon()));
			}
			if (m instanceof ArmoredStatue) {
				b.append(":a=").append(item(((ArmoredStatue) m).armor()));
			}
			out.add(b.toString());
		}
		return list(out);
	}

	// Class:volume:cells (cell=amount, ';' separated) for each blob, sorted; a SacrificialFire adds
	// its prize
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
			if (bl instanceof SacrificialFire) {
				Item prize = (Item) field(SacrificialFire.class, bl, "prize");
				b.append(':').append(prize == null ? "-" : item(prize));
			}
			out.add(b.toString());
		}
		Collections.sort(out);
		return list(out);
	}
}
