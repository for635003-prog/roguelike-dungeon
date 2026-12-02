import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.levels.DeadEndLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.BranchesBuilder;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.Builder;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.GridBuilder;
import com.shatteredpixel.shatteredpixeldungeon.levels.builders.LineBuilder;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.LibraryRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.MagicWellRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.CircleWallRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.EmptyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.PlantsRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StripedRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StudyRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.StandardRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.entrance.EntranceRoom;
import com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.exit.ExitRoom;
import com.watabou.utils.Random;

import java.lang.reflect.Method;
import java.util.ArrayList;

// Prints what the original's LineBuilder, BranchesBuilder and GridBuilder build and what a
// DeadEndLevel holds, for tests/spec/builders.spec.luau:
//   bash tools/oracle/run-builders.sh > tests/fixtures/builders.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
//
// Lines:
// - "B <kind> <seed> <tries> <next> <rooms>" for a builder run as RegularLevel.build runs one: under
//   the seed, the rooms are made, shuffled (Random.shuffle) and built again until the builder gives
//   rooms (at most 50 tries, "null" after that); <rooms> is "|"-separated
//   "class,left,top,right,bottom,connected,neigbours" with the indices of connected (in the map's
//   order) and neighbouring rooms joined by ";", <next> the next Random.Int() of the generator.
//   line and branches get an EntranceRoom, an ExitRoom, EmptyRooms, a MagicWellRoom and a
//   LibraryRoom (no ShopRoom: its items need a hero); grid gets an EntranceRoom, an ExitRoom and EmptyRooms,
//   all of the LARGE size category (the only standard rooms that can be 11 by 11), the standard
//   rooms of five classes in turn (EmptyRoom, PlantsRoom, StudyRoom, StripedRoom, CircleWallRoom).
// - "D <branch> <depth> <width> <height> <map> <transitions> <respawn>" for DeadEndLevel.build();
//   createItems is not run (Bones reads the player's files), and it is the original's line by line.
public class BuildersOracle {

	static String rooms(ArrayList<Room> rooms) {
		if (rooms == null) return "null";
		StringBuilder b = new StringBuilder();
		for (Room r : rooms) {
			if (b.length() > 0) b.append('|');
			b.append(r.getClass().getSimpleName()).append(',').append(r.left).append(',').append(r.top).append(',')
					.append(r.right).append(',').append(r.bottom).append(',');
			StringBuilder c = new StringBuilder();
			for (Room o : r.connected.keySet()) {
				if (c.length() > 0) c.append(';');
				c.append(rooms.indexOf(o));
			}
			b.append(c.length() == 0 ? "-" : c).append(',');
			StringBuilder n = new StringBuilder();
			for (Room o : r.neigbours) {
				if (n.length() > 0) n.append(';');
				n.append(rooms.indexOf(o));
			}
			b.append(n.length() == 0 ? "-" : n);
		}
		return b.toString();
	}

	// grid rooms of one class cannot share a side, so the grid gets several
	static StandardRoom standard(int i) {
		switch (i % 5) {
			case 0: return new EmptyRoom();
			case 1: return new PlantsRoom();
			case 2: return new StudyRoom();
			case 3: return new StripedRoom();
			default: return new CircleWallRoom();
		}
	}

	static Builder builder(String kind) {
		switch (kind) {
			case "line": return new LineBuilder();
			case "branches": return new BranchesBuilder();
			default: return new GridBuilder();
		}
	}

	static void build(String kind, long seed) {
		Random.pushGenerator(seed);
		ArrayList<Room> init = new ArrayList<>();
		boolean grid = kind.equals("grid");
		int standards = grid ? 6 + (int) (seed % 7) : 3 + (int) (seed % 5);
		StandardRoom e = new EntranceRoom();
		StandardRoom x = new ExitRoom();
		init.add(e);
		init.add(x);
		for (int i = 0; i < standards; i++) init.add(grid ? standard(i) : new EmptyRoom());
		if (grid) {
			for (Room r : init) ((StandardRoom) r).sizeCat = StandardRoom.SizeCategory.LARGE;
		} else {
			init.add(new MagicWellRoom());
			init.add(new LibraryRoom());
		}
		Random.shuffle(init);
		Builder b = builder(kind);
		ArrayList<Room> rooms;
		int tries = 0;
		do {
			tries++;
			for (Room r : init) {
				r.neigbours.clear();
				r.connected.clear();
			}
			rooms = b.build((ArrayList<Room>) init.clone());
		} while (rooms == null && tries < 50);
		System.out.println("B " + kind + " " + seed + " " + tries + " " + Random.Int() + " " + rooms(rooms));
		Random.popGenerator();
	}

	static void deadEnd(int branch, int depth) throws Exception {
		Dungeon.branch = branch;
		Dungeon.depth = depth;
		DeadEndLevel l = new DeadEndLevel();
		// what Level.create resets before build()
		l.transitions = new ArrayList<>();
		Method m = DeadEndLevel.class.getDeclaredMethod("build");
		m.setAccessible(true);
		m.invoke(l);
		StringBuilder map = new StringBuilder();
		for (int i = 0; i < l.length(); i++) {
			if (i > 0) map.append(',');
			map.append(l.map[i]);
		}
		StringBuilder t = new StringBuilder();
		for (LevelTransition lt : l.transitions) {
			if (t.length() > 0) t.append('|');
			t.append(lt.cell()).append(',').append(lt.type.name()).append(',').append(lt.destDepth).append(',')
					.append(lt.destBranch).append(',').append(lt.destType == null ? "null" : lt.destType.name());
		}
		System.out.println("D " + branch + " " + depth + " " + l.width() + " " + l.height() + " " + map + " " + t + " "
				+ l.randomRespawnCell(null) + " " + l.color1 + " " + l.color2 + " " + l.tilesTex() + " " + l.waterTex());
	}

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
		new HeadlessApplication(new ApplicationAdapter() {});
		// what Game.create would have set; Document's static block reads it
		com.watabou.noosa.Game.version = "4.0.3";
		com.watabou.noosa.Game.versionCode = 932;
		Dungeon.depth = 7;

		long[] seeds = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 42, 777, 123456, 5429503678975L};
		for (String kind : new String[]{"line", "branches", "grid"}) {
			for (long s : seeds) build(kind, s);
		}
		deadEnd(0, 27);
		deadEnd(1, 12);
		deadEnd(2, 3);
	}
}
