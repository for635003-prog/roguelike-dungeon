import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.Builder;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.FigureEightBuilder;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.LoopBuilder;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.ConnectionRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.PitRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SpecialRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.EntranceRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.ExitRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.GooBossRoom;
import com.watabou.utils.Bundle;
import com.watabou.utils.Point;
import com.watabou.utils.PointF;
import com.watabou.utils.Random;
import com.watabou.utils.Rect;

import java.io.OutputStream;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;

// Prints what the original's rooms and builders give for fixed inputs and seeds, for
// tests/spec/rooms.spec.luau, the parts a floor's layout depends on, each over many more cases
// than the committed seeds' floors reach:
//
//   bash tools/oracle/run-rooms.sh > tests/fixtures/rooms.json
//
// - angles: Builder.angleBetweenPoints on float points (room centres and arbitrary floats);
// - targetAngles: LoopBuilder's and FigureEightBuilder's private targetAngle (Math.pow and the
//   float/double mix) over loop shapes and positions along the loop;
// - freeSpace: Builder.findFreeSpace from a start point among rooms, some empty;
// - placeRoom: Builder.placeRoom of a room of one class next to a room of another, among others,
//   at an angle, with the result, the placed rect, the connection and where the generator stands;
// - rooms: every ported room class made under a seed: its size category, size and connection rules
//   and a setSize();
// - tables: StandardRoom.createRoom with setSizeCat, EntranceRoom.createEntrance,
//   ExitRoom.createExit, ConnectionRoom.createRoom and GooBossRoom.randomGooRoom per depth;
// - runs: SpecialRoom.initForRun and SecretRoom.initForRun under a seed, then floors 1 to 10 of
//   initForFloor, special and secret createRoom and secretsForFloor, as RegularLevel.initRooms
//   calls them (the queues as they stand after floors 5 and 10).
//
// It runs against the whole original compiled headless by tools/oracle/run-levelgen.sh (nothing
// replaced). The inputs come from a java.util.Random seeded here and are printed with the results,
// so the spec replays them instead of making them again. Every case runs under
// Random.pushGenerator(seed) and ends with a probe, two Random.Int() draws, which tells where in
// the stream it left the generator.
public class RoomsOracle {

	static java.util.Random hr = new java.util.Random(20261201L);
	static StringBuilder out = new StringBuilder();

	static final String PREFIX = "com.shatteredpixel.shatteredpixeldungeon.";

	// the room classes a sewer floor can hold, for the rooms and placeRoom cases
	static final String[] ROOMS = {
			"levels.rooms.standard.EmptyRoom",
			"levels.rooms.standard.SewerPipeRoom",
			"levels.rooms.standard.RingRoom",
			"levels.rooms.standard.WaterBridgeRoom",
			"levels.rooms.standard.RegionDecoPatchRoom",
			"levels.rooms.standard.CircleBasinRoom",
			"levels.rooms.standard.PlantsRoom",
			"levels.rooms.standard.AquariumRoom",
			"levels.rooms.standard.PlatformRoom",
			"levels.rooms.standard.BurnedRoom",
			"levels.rooms.standard.FissureRoom",
			"levels.rooms.standard.GrassyGraveRoom",
			"levels.rooms.standard.StripedRoom",
			"levels.rooms.standard.StudyRoom",
			"levels.rooms.standard.SuspiciousChestRoom",
			"levels.rooms.standard.MinefieldRoom",
			"levels.rooms.standard.entrance.EntranceRoom",
			"levels.rooms.standard.entrance.WaterBridgeEntranceRoom",
			"levels.rooms.standard.entrance.RegionDecoPatchEntranceRoom",
			"levels.rooms.standard.entrance.RingEntranceRoom",
			"levels.rooms.standard.entrance.CircleBasinEntranceRoom",
			"levels.rooms.standard.exit.ExitRoom",
			"levels.rooms.standard.exit.WaterBridgeExitRoom",
			"levels.rooms.standard.exit.RegionDecoPatchExitRoom",
			"levels.rooms.standard.exit.RingExitRoom",
			"levels.rooms.standard.exit.CircleBasinExitRoom",
			"levels.rooms.connection.TunnelRoom",
			"levels.rooms.connection.BridgeRoom",
			"levels.rooms.connection.PerimeterRoom",
			"levels.rooms.connection.WalkwayRoom",
			"levels.rooms.connection.RingTunnelRoom",
			"levels.rooms.connection.RingBridgeRoom",
			"levels.rooms.connection.MazeConnectionRoom",
			"levels.rooms.special.WeakFloorRoom",
			"levels.rooms.special.CryptRoom",
			"levels.rooms.special.PoolRoom",
			"levels.rooms.special.ArmoryRoom",
			"levels.rooms.special.SentryRoom",
			"levels.rooms.special.StatueRoom",
			"levels.rooms.special.CrystalVaultRoom",
			"levels.rooms.special.CrystalChoiceRoom",
			"levels.rooms.special.SacrificeRoom",
			"levels.rooms.special.RunestoneRoom",
			"levels.rooms.special.GardenRoom",
			"levels.rooms.special.LibraryRoom",
			"levels.rooms.special.StorageRoom",
			"levels.rooms.special.TreasuryRoom",
			"levels.rooms.special.MagicWellRoom",
			"levels.rooms.special.ToxicGasRoom",
			"levels.rooms.special.MagicalFireRoom",
			"levels.rooms.special.TrapsRoom",
			"levels.rooms.special.CrystalPathRoom",
			"levels.rooms.special.PitRoom",
			"levels.rooms.special.LaboratoryRoom",
			"levels.rooms.secret.SecretGardenRoom",
			"levels.rooms.secret.SecretLaboratoryRoom",
			"levels.rooms.secret.SecretLibraryRoom",
			"levels.rooms.secret.SecretLarderRoom",
			"levels.rooms.secret.SecretWellRoom",
			"levels.rooms.secret.SecretRunestoneRoom",
			"levels.rooms.secret.SecretArtilleryRoom",
			"levels.rooms.secret.SecretChestChasmRoom",
			"levels.rooms.secret.SecretHoneypotRoom",
			"levels.rooms.secret.SecretHoardRoom",
			"levels.rooms.secret.SecretMazeRoom",
			"levels.rooms.secret.SecretSummoningRoom",
			"levels.rooms.secret.RatKingRoom",
			"levels.rooms.sewerboss.DiamondGooRoom",
			"levels.rooms.sewerboss.WalledGooRoom",
			"levels.rooms.sewerboss.ThinPillarsGooRoom",
			"levels.rooms.sewerboss.ThickPillarsGooRoom",
			"levels.rooms.sewerboss.SewerBossEntranceRoom",
			"levels.rooms.sewerboss.SewerBossExitRoom",
	};

	static Method angleBetweenPoints, findFreeSpace, placeRoom;

	public static void main(String[] args) throws Exception {
		angleBetweenPoints = Builder.class.getDeclaredMethod("angleBetweenPoints", PointF.class, PointF.class);
		findFreeSpace = Builder.class.getDeclaredMethod("findFreeSpace", Point.class, ArrayList.class, int.class);
		placeRoom = Builder.class.getDeclaredMethod("placeRoom", ArrayList.class, Room.class, Room.class, float.class);
		angleBetweenPoints.setAccessible(true);
		findFreeSpace.setAccessible(true);
		placeRoom.setAccessible(true);

		out.append("{\n\"format\": \"rooms-1\",\n\"original\": \"Shattered Pixel Dungeon 4.0.3\",\n");
		out.append("\"jdk\": \"").append(System.getProperty("java.version")).append("\",\n");
		angles();
		targetAngles();
		freeSpace();
		placeRooms();
		rooms();
		tables();
		runs();
		out.append("\"end\": true\n}\n");

		OutputStream o = System.out;
		o.write(out.toString().getBytes(StandardCharsets.UTF_8));
		o.flush();
	}

	// ---------- printing ----------

	static String num(float f) {
		if (Float.isNaN(f)) return "\"NaN\"";
		if (Float.isInfinite(f)) return f > 0 ? "\"Infinity\"" : "\"-Infinity\"";
		return Double.toString((double) f);
	}

	static String name(Class<?> c) {
		return c.getName().replace(PREFIX, "");
	}

	static String rect(Rect r) {
		return "[" + r.left + "," + r.top + "," + r.right + "," + r.bottom + "]";
	}

	static String probe() {
		return "[" + Random.Int() + "," + Random.Int() + "]";
	}

	static void list(String key, ArrayList<String> items) {
		out.append("\"").append(key).append("\": [\n");
		for (int i = 0; i < items.size(); i++) {
			out.append(items.get(i)).append(i + 1 < items.size() ? ",\n" : "\n");
		}
		out.append("],\n");
	}

	// a float the way the cases use them: a room centre (a whole or half number) or any float
	static float coord() {
		if (hr.nextInt(3) > 0) {
			return (hr.nextInt(81) - 40) / 2f;
		}
		return (hr.nextFloat() * 80f) - 40f;
	}

	static Room make(String cls) throws Exception {
		return (Room) Class.forName(PREFIX + cls).getDeclaredConstructor().newInstance();
	}

	// ---------- the cases ----------

	static void angles() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		for (int i = 0; i < 4000; i++) {
			PointF from = new PointF(coord(), coord());
			PointF to = new PointF(coord(), coord());
			if (i % 20 == 0) to.x = from.x; //vertical
			if (i % 20 == 1) to.y = from.y; //horizontal
			if (i % 50 == 2) to.set(from); //the same point
			float a = (float) angleBetweenPoints.invoke(null, from, to);
			items.add("[" + num(from.x) + "," + num(from.y) + "," + num(to.x) + "," + num(to.y) + "," + num(a) + "]");
		}
		list("angles", items);
	}

	static void targetAngles() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		Method loop = LoopBuilder.class.getDeclaredMethod("targetAngle", float.class);
		Method eight = FigureEightBuilder.class.getDeclaredMethod("targetAngle", float.class);
		loop.setAccessible(true);
		eight.setAccessible(true);
		for (int i = 0; i < 600; i++) {
			boolean isLoop = i % 2 == 0;
			int exponent = i % 7 == 0 ? hr.nextInt(4) : 2;
			float intensity = hr.nextFloat() * (hr.nextBoolean() ? 0.65f : 1.2f);
			float offset = isLoop ? hr.nextFloat() * 0.6f : 0f;
			Object b = isLoop
					? new LoopBuilder().setLoopShape(exponent, intensity, offset)
					: new FigureEightBuilder().setLoopShape(exponent, intensity, offset);
			int n = 3 + hr.nextInt(14);
			StringBuilder s = new StringBuilder("[" + (isLoop ? "\"loop\"" : "\"eight\"") + "," + exponent + ","
					+ num(intensity) + "," + num(offset) + "," + n + ",[");
			for (int k = 1; k < n; k++) {
				float a = (float) (isLoop ? loop : eight).invoke(b, k / (float) n);
				s.append(num(a)).append(k + 1 < n ? "," : "");
			}
			items.add(s.append("]]").toString());
		}
		list("targetAngles", items);
	}

	// k rooms of size 3 to 12 around the origin, some of them empty
	static ArrayList<Room> scatter(int k, ArrayList<String> rects) throws Exception {
		ArrayList<Room> rooms = new ArrayList<>();
		for (int j = 0; j < k; j++) {
			Room r = new EmptyRoom();
			if (hr.nextInt(6) == 0) {
				r.setEmpty();
			} else {
				int left = hr.nextInt(41) - 20, top = hr.nextInt(41) - 20;
				r.set(left, top, left + 2 + hr.nextInt(10), top + 2 + hr.nextInt(10));
			}
			rects.add(rect(r));
			rooms.add(r);
		}
		return rooms;
	}

	static void freeSpace() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		for (int i = 0; i < 1500; i++) {
			long seed = hr.nextInt(1 << 30);
			Random.pushGenerator(seed);
			ArrayList<String> rects = new ArrayList<>();
			ArrayList<Room> rooms = scatter(hr.nextInt(8), rects);
			Point start = new Point(hr.nextInt(41) - 20, hr.nextInt(41) - 20);
			int maxSize = 3 + hr.nextInt(16);
			Rect space = (Rect) findFreeSpace.invoke(null, start, rooms, maxSize);
			items.add("[" + seed + ",[" + String.join(",", rects) + "]," + start.x + ","
					+ start.y + "," + maxSize + "," + rect(space) + "," + probe() + "]");
			Random.popGenerator();
		}
		list("freeSpace", items);
	}

	static void placeRooms() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		for (int i = 0; i < 2500; i++) {
			long seed = hr.nextInt(1 << 30);
			String prevClass = ROOMS[hr.nextInt(ROOMS.length)];
			String nextClass = ROOMS[hr.nextInt(ROOMS.length)];
			Random.pushGenerator(seed);
			Room prev = make(prevClass);
			int left = hr.nextInt(21) - 10, top = hr.nextInt(21) - 10;
			prev.set(left, top, left + 2 + hr.nextInt(12), top + 2 + hr.nextInt(12));
			ArrayList<String> rects = new ArrayList<>();
			ArrayList<Room> collision = scatter(hr.nextInt(6), rects);
			collision.add(hr.nextInt(collision.size() + 1), prev);
			int prevAt = collision.indexOf(prev);
			Room next = make(nextClass);
			float angle = hr.nextFloat() * 720f - 360f;
			if (i % 10 == 0) angle = 90f * hr.nextInt(5);
			float result = (float) placeRoom.invoke(null, collision, prev, next, angle);
			items.add("[" + seed + ",\"" + prevClass + "\"," + rect(prev) + ",["
					+ String.join(",", rects) + "]," + prevAt + ",\"" + nextClass + "\"," + num(angle) + ","
					+ num(result) + "," + rect(next) + "," + next.connected.size() + ","
					+ (prev.connected.containsKey(next) ? 1 : 0) + "," + next.neigbours.size() + ","
					+ prev.neigbours.size() + "," + probe() + "]");
			Random.popGenerator();
		}
		list("placeRoom", items);
	}

	static void rooms() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		for (String cls : ROOMS) {
			for (int k = 0; k < 6; k++) {
				long seed = hr.nextInt(1 << 30);
				Random.pushGenerator(seed);
				Room r = make(cls);
				String sizeCat = r instanceof StandardRoom ? "\"" + ((StandardRoom) r).sizeCat.name() + "\"" : "null";
				String head = "[\"" + cls + "\"," + seed + "," + sizeCat + "," + r.minWidth() + "," + r.maxWidth()
						+ "," + r.minHeight() + "," + r.maxHeight() + "," + r.minConnections(Room.ALL) + ","
						+ r.maxConnections(Room.ALL) + "," + r.maxConnections(Room.LEFT) + ","
						+ (r.isEntrance() ? 1 : 0) + "," + (r.isExit() ? 1 : 0);
				boolean sized = r.setSize();
				String extra = "";
				if (r instanceof StandardRoom) {
					StandardRoom s = (StandardRoom) r;
					extra = "," + s.sizeFactor() + "," + s.connectionWeight() + "," + s.mobSpawnWeight();
				}
				items.add(head + "," + (sized ? 1 : 0) + "," + rect(r) + extra + "," + probe() + "]");
				Random.popGenerator();
			}
		}
		list("rooms", items);
	}

	static void tables() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		for (int depth = 1; depth <= 26; depth++) {
			long seed = hr.nextInt(1 << 30);
			Dungeon.depth = depth;
			Random.pushGenerator(seed);
			ArrayList<String> got = new ArrayList<>();
			if (depth <= 5) {
				for (int k = 0; k < 30; k++) {
					StandardRoom s = StandardRoom.createRoom();
					int max = 1 + hr.nextInt(3);
					boolean set = s.setSizeCat(max);
					got.add("\"" + name(s.getClass()) + "\"," + max + "," + (set ? 1 : 0) + ",\"" + s.sizeCat.name() + "\"");
				}
				for (int k = 0; k < 15; k++) {
					StandardRoom e = EntranceRoom.createEntrance();
					got.add("\"" + name(e.getClass()) + "\",\"" + e.sizeCat.name() + "\"");
					StandardRoom x = ExitRoom.createExit();
					got.add("\"" + name(x.getClass()) + "\",\"" + x.sizeCat.name() + "\"");
				}
				for (int k = 0; k < 6; k++) {
					GooBossRoom g = GooBossRoom.randomGooRoom();
					got.add("\"" + name(g.getClass()) + "\",\"" + g.sizeCat.name() + "\"");
				}
			}
			for (int k = 0; k < 15; k++) {
				got.add("\"" + name(ConnectionRoom.createRoom().getClass()) + "\"");
			}
			items.add("[" + depth + "," + seed + ",[[" + String.join("],[", got) + "]]," + probe() + "]");
			Random.popGenerator();
		}
		list("tables", items);
	}

	static String classes(Bundle b, String key) {
		ArrayList<String> names = new ArrayList<>();
		for (Class<?> c : b.getClassArray(key)) names.add("\"" + name(c) + "\"");
		return "[" + String.join(",", names) + "]";
	}

	static void runs() throws Exception {
		ArrayList<String> items = new ArrayList<>();
		for (int i = 0; i < 40; i++) {
			long seed = hr.nextInt(1 << 30);
			Random.pushGenerator(seed);
			SpecialRoom.initForRun();
			SecretRoom.initForRun();
			Bundle b = new Bundle();
			SpecialRoom.storeRoomsInBundle(b);
			SecretRoom.storeRoomsInBundle(b);
			StringBuilder s = new StringBuilder("{\"seed\":" + seed + ",\"specials\":" + classes(b, "special_rooms")
					+ ",\"secrets\":" + classes(b, "secret_rooms") + ",\"regions\":"
					+ java.util.Arrays.toString(b.getIntArray("region_secrets")).replace(" ", "") + ",\"probe\":"
					+ probe() + ",\"floors\":[");
			Dungeon.LimitedDrops.LAB_ROOM.count = 0;
			for (int depth = 1; depth <= 10; depth++) {
				Dungeon.depth = depth;
				int asked = 1 + hr.nextInt(3);
				int specials = asked;
				ArrayList<String> made = new ArrayList<>();
				SpecialRoom.initForFloor();
				for (int k = 0; k < specials; k++) {
					SpecialRoom r = SpecialRoom.createRoom();
					if (r instanceof PitRoom) specials++;
					made.add("\"" + name(r.getClass()) + "\"");
				}
				int secrets = SecretRoom.secretsForFloor(depth);
				for (int k = 0; k < secrets; k++) {
					made.add("\"" + name(SecretRoom.createRoom().getClass()) + "\"");
				}
				Bundle f = new Bundle();
				SpecialRoom.storeRoomsInBundle(f);
				SecretRoom.storeRoomsInBundle(f);
				s.append(depth > 1 ? "," : "").append("{\"depth\":").append(depth).append(",\"specials\":")
						.append(asked).append(",\"secrets\":").append(secrets)
						.append(",\"made\":[").append(String.join(",", made)).append("],\"lab\":")
						.append(Dungeon.LimitedDrops.LAB_ROOM.count).append(",\"pit\":").append(f.getInt("pit_needed"))
						.append(",\"queue\":").append(depth % 5 == 0 ? classes(f, "special_rooms") : "null")
						.append(",\"secretQueue\":").append(depth % 5 == 0 ? classes(f, "secret_rooms") : "null")
						.append(",\"probe\":").append(probe()).append("}");
			}
			items.add(s.append("]}").toString());
			Random.popGenerator();
		}
		list("runs", items);
	}
}
