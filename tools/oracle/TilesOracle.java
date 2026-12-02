import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.badlogic.gdx.graphics.GL20;
import com.badlogic.gdx.graphics.Pixmap;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.tiles.CustomTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTerrainTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTileSheet;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonWallsTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.FogOfWar;
import com.shatteredpixel.shatteredpixeldungeon.tiles.GridTileMap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.RaisedTerrainTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.TerrainFeaturesTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.WallBlockingTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.WallOcclusionTilemap;
import com.watabou.gltextures.SmartTexture;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Image;
import com.watabou.noosa.Tilemap;
import com.watabou.utils.Bundle;
import com.watabou.utils.PathFinder;
import com.watabou.utils.PointF;
import com.watabou.utils.Rect;
import com.watabou.utils.RectF;
import com.watabou.utils.SparseArray;
import java.io.ByteArrayInputStream;
import java.io.PrintStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;

// Prints what the original's tilemaps and fog of war make of the original's own floors, for
// tests/spec/tiles.spec.luau:
//   bash tools/oracle/run-tiles.sh > tests/fixtures/tiles.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
// Each floor is rebuilt from a levelgen fixture (tests/fixtures/levels/seed-N.json, which the
// original printed): map, flags, traps, plants, custom tiles, depth and branch, and the tile variance
// is set up from the floor's seed as GameScene does. The spec builds the same floor from the same
// file and compares every line. The platform is libGDX's headless backend; it has no GL, so Gdx.gl
// is a GL20 that does nothing (FogOfWar binds its texture, nothing is drawn): the fog is read from
// its pixmap. updateTexture (private) and getTileVisual (protected) are called by reflection.
//
// Lines, per floor "F <file> <depth> <width> <height>":
//   V <tileVariance>                        D <tilemap> <data>  (every cell's tile)
//   FLAT <terrain> <terrain tile|E> <features tile|E>  (flat visuals at the entrance cell; E: throws)
//   TV/PV <cell> <frame l t r b>             (getTrapVisual, getPlantVisual)
//   W <cell> <tileToWorld> <tileCenterToWorld> <raisedTileCenterToWorld> <worldToTile>
//   ST <x> <y> <wallAssist> <cell>           (screenToTile through a camera)
//   SET <name> <digits>                      (per cell: 1 visible, 2 visited, 4 mapped)
//   B <name> <data> <updated rect>           (WallBlockingTilemap after the sets)
//   FOG <name> <palette> <pixels>            (the fog pixmap, 2 px per cell, as palette letters)
//   CH <kind> <cell> <old> <new>, then CD <tilemap> <updated rect> <5x5 window>  (one cell changed)
//   CT/CI/CN <list> <i> ...                  (custom tiles: create(), image, allowWater, name, desc)
public class TilesOracle {

	static PrintStream out;

	static final String PREFIX = "com.shatteredpixel.shatteredpixeldungeon.";

	@SuppressWarnings("unchecked")
	static <T> T nothing(Class<T> iface) {
		final int[] ids = { 0 };
		return (T) Proxy.newProxyInstance(iface.getClassLoader(), new Class<?>[] { iface }, (proxy, m, args) -> {
			Class<?> r = m.getReturnType();
			if (m.getName().startsWith("glGen")) return ++ids[0];
			if (r == boolean.class) return false;
			if (r == int.class) return 0;
			if (r == float.class) return 0f;
			if (r == long.class) return 0L;
			if (r == void.class) return null;
			return null;
		});
	}

	static Object get(Object o, Class<?> c, String name) throws Exception {
		Field f = c.getDeclaredField(name);
		f.setAccessible(true);
		return f.get(o);
	}

	static int visual(DungeonTilemap t, int pos, int tile, boolean flat) throws Exception {
		Method m = t.getClass().getDeclaredMethod("getTileVisual", int.class, int.class, boolean.class);
		m.setAccessible(true);
		return (Integer) m.invoke(t, pos, tile, flat);
	}

	// comma-separated, a run of three or more equal values written "value*count"
	static String csv(int[] a) {
		StringBuilder b = new StringBuilder();
		int i = 0;
		while (i < a.length) {
			int j = i;
			while (j < a.length && a[j] == a[i]) j++;
			if (b.length() > 0) b.append(',');
			b.append(a[i]);
			if (j - i >= 3) {
				b.append('*').append(j - i);
			} else {
				for (int k = i + 1; k < j; k++) b.append(',').append(a[k]);
			}
			i = j;
		}
		return b.toString();
	}

	static String csv(byte[] a) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < a.length; i++) {
			if (i > 0) b.append(',');
			b.append(a[i]);
		}
		return b.toString();
	}

	static String f(float v) {
		return Float.toString(v);
	}

	static String rect(Rect r) {
		return r.left + " " + r.top + " " + r.right + " " + r.bottom;
	}

	static int[] data(Tilemap t) throws Exception {
		return (int[]) get(t, Tilemap.class, "data");
	}

	static Rect updated(Tilemap t) throws Exception {
		return (Rect) get(t, Tilemap.class, "updated");
	}

	static boolean[] bits(JSONArray rows, int w, int h) {
		boolean[] a = new boolean[w * h];
		for (int y = 0; y < h; y++) {
			String row = rows.getString(y);
			for (int x = 0; x < w; x++) a[x + y * w] = row.charAt(x) == '1';
		}
		return a;
	}

	public static void main(String[] args) {
		try {
			out = new PrintStream(System.out, true, "UTF-8");
			run(args);
		} catch (Throwable t) {
			// the headless application's thread would keep the JVM alive after a failure
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}

	static void run(String[] args) throws Exception {
		new HeadlessApplication(new ApplicationAdapter() {}, new HeadlessApplicationConfiguration());
		Gdx.gl = Gdx.gl20 = nothing(GL20.class);
		Game.version = "4.0.3";
		Game.versionCode = 932;
		Path profile = Files.createTempDirectory("tiles-profile");
		String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
		SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
		Messages.setup(Languages.ENGLISH);

		for (String file : args) {
			JSONObject root = new JSONObject(new String(Files.readAllBytes(Paths.get(file)), StandardCharsets.UTF_8));
			JSONArray floors = root.getJSONArray("floors");
			String name = Paths.get(file).getFileName().toString();
			for (int i = 0; i < floors.length(); i++) {
				floor(name, floors.getJSONObject(i));
			}
		}
		JSONObject first = new JSONObject(new String(Files.readAllBytes(Paths.get(args[0])), StandardCharsets.UTF_8));
		synthetic(first.getJSONArray("floors").getJSONObject(0));
	}

	// Every custom tile class of the sewers made by hand on floor 1 of the first file, through each
	// overload of pos, setRect and Carpet.overrideTile, and a Carpet saved and restored.
	static void synthetic(JSONObject fl) throws Exception {
		Level level = build(fl);
		int w = level.width();
		Dungeon.depth = 1;
		Dungeon.branch = 0;
		PathFinder.setMapSize(w, level.height());
		DungeonTileSheet.setupVariance(level.length(), Long.parseLong(fl.getString("levelSeed")));
		int e = fl.getInt("entrance");
		int ex = Math.max(2, Math.min(w - 3, e % w)), ey = Math.max(2, Math.min(level.height() - 3, e / w));
		out.println("F synthetic 1 " + w + " " + level.height());

		com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet carpet =
				new com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet();
		carpet.setRect((ey - 1) * w + ex - 1, (ey + 2) * w + ex + 2);
		carpet.overrideTile(0, 0, com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet.CITY_STATUE);
		carpet.overrideTile(level, carpet.tileX + 1, carpet.tileY + 1,
				com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet.CITY_PEDESTAL);
		carpet.overrideTile((ey + 1) * w + ex + 1, level, com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet.SKIP);
		custom("synthetic", 0, carpet);
		Dungeon.depth = 17;
		custom("synthetic", 1, carpet);
		Dungeon.depth = 1;
		Bundle b = new Bundle();
		carpet.storeInBundle(b);
		com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet back =
				new com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet();
		back.restoreFromBundle(b);
		custom("synthetic", 2, back);

		String rooms = PREFIX + "levels.rooms.";
		CustomTilemap nest = (CustomTilemap) Class.forName(rooms + "sewerboss.GooBossRoom$GooNest").getDeclaredConstructor()
				.newInstance();
		nest.setRect(ex - 2, ey - 2, 5, 4);
		custom("synthetic", 3, nest);
		nest.setRect(ex - 1, ey - 1, 4, 5);
		custom("synthetic", 4, nest);

		CustomTilemap floor = (CustomTilemap) Class.forName(rooms + "special.DemonSpawnerRoom$CustomFloor")
				.getDeclaredConstructor().newInstance();
		floor.setRect(ex - 2, ey - 2, 5, 5);
		custom("synthetic", 5, floor);

		CustomTilemap well = (CustomTilemap) Class.forName(rooms + "special.WeakFloorRoom$HiddenWell").getDeclaredConstructor()
				.newInstance();
		well.pos(ey * w + ex);
		custom("synthetic", 6, well);

		CustomTilemap exitVis = (CustomTilemap) Class.forName(rooms + "sewerboss.SewerBossExitRoom$SewerExit")
				.getDeclaredConstructor().newInstance();
		exitVis.pos(ey * w + ex - 1, level);
		custom("synthetic", 7, exitVis);
		CustomTilemap overhang = (CustomTilemap) Class.forName(rooms + "sewerboss.SewerBossExitRoom$SewerExitOverhang")
				.getDeclaredConstructor().newInstance();
		overhang.pos(ex - 1, ey - 2);
		custom("synthetic", 8, overhang);

		int i = 9;
		for (String n : new String[] { "RatKingRoomDeco", "RatKingStatues", "StatueOverhang" }) {
			CustomTilemap t = (CustomTilemap) Class.forName(rooms + "secret.RatKingRoom$" + n).getDeclaredConstructor()
					.newInstance();
			t.setRect(ex - 2, ey - 2, 5, 5);
			custom("synthetic", i++, t);
		}
		Dungeon.level = null;
	}

	// ---------- one floor ----------

	static void floor(String file, JSONObject fl) throws Exception {
		Level level = build(fl);
		int w = level.width(), h = level.height(), len = level.length();
		Dungeon.depth = fl.getInt("depth");
		Dungeon.branch = fl.getInt("branch");
		PathFinder.setMapSize(w, h);
		out.println("F " + file + " " + Dungeon.depth + " " + w + " " + h);

		DungeonTileSheet.setupVariance(len, Long.parseLong(fl.getString("levelSeed")));
		out.println("V " + csv(DungeonTileSheet.tileVariance));

		SPDSettings.visualGrid(0);
		DungeonTerrainTilemap terrain = new DungeonTerrainTilemap();
		DungeonWallsTilemap walls = new DungeonWallsTilemap();
		GridTileMap grid = new GridTileMap();
		WallOcclusionTilemap occlusion = new WallOcclusionTilemap();
		RaisedTerrainTilemap raised = new RaisedTerrainTilemap();
		TerrainFeaturesTilemap features = new TerrainFeaturesTilemap(level.plants, level.traps);
		WallBlockingTilemap blocking = new WallBlockingTilemap();
		printData("terrain", terrain);
		printData("walls", walls);
		printData("grid", grid);
		printData("occlusion", occlusion);
		printData("raised", raised);
		printData("features", features);
		printData("blocking", blocking);
		SPDSettings.visualGrid(2);
		printData("grid2", new GridTileMap());
		SPDSettings.visualGrid(0);

		int entrance = fl.getInt("entrance"), exit = fl.getInt("exit");
		for (int t = 0; t <= 40; t++) {
			String a, b;
			try {
				a = Integer.toString(visual(terrain, entrance, t, true));
			} catch (Exception e) {
				a = "E";
			}
			try {
				b = Integer.toString(visual(features, entrance, t, true));
			} catch (Exception e) {
				b = "E";
			}
			out.println("FLAT " + t + " " + a + " " + b);
		}
		JSONArray traps = fl.getJSONArray("traps");
		for (int i = 0; i < traps.length(); i++) {
			Trap trap = level.traps.get(traps.getJSONObject(i).getInt("cell"));
			Image img = TerrainFeaturesTilemap.getTrapVisual(trap);
			RectF r = img == null ? null : img.frame();
			out.println("TV " + trap.pos + " " + (r == null ? "null" : f(r.left) + " " + f(r.top) + " " + f(r.right) + " " + f(r.bottom)));
		}
		JSONArray plants = fl.getJSONArray("plants");
		for (int i = 0; i < plants.length(); i++) {
			Plant plant = level.plants.get(plants.getJSONObject(i).getInt("cell"));
			Image img = TerrainFeaturesTilemap.getPlantVisual(plant);
			RectF r = img == null ? null : img.frame();
			out.println("PV " + plant.pos + " " + (r == null ? "null" : f(r.left) + " " + f(r.top) + " " + f(r.right) + " " + f(r.bottom)));
		}
		for (int cell : new int[] { 0, entrance, exit, len - 1 }) {
			PointF a = DungeonTilemap.tileToWorld(cell);
			PointF b = DungeonTilemap.tileCenterToWorld(cell);
			PointF c = DungeonTilemap.raisedTileCenterToWorld(cell);
			int back = DungeonTilemap.worldToTile(c.x + 3.7f, c.y + 11.2f, w);
			out.println("W " + cell + " " + f(a.x) + " " + f(a.y) + " " + f(b.x) + " " + f(b.y) + " " + f(c.x) + " " + f(c.y) + " " + back);
		}
		Camera cam = new Camera(0, 0, 200, 150, 3f);
		cam.scroll.set(13.5f, 7.25f);
		terrain.camera = cam;
		for (int sx = 0; sx < 600; sx += 97) {
			for (int sy = 0; sy < 450; sy += 89) {
				out.println("ST " + sx + " " + sy + " 0 " + terrain.screenToTile(sx, sy));
				out.println("ST " + sx + " " + sy + " 1 " + terrain.screenToTile(sx, sy, true));
			}
		}

		// ---- the fog and the wall blockers, for three sets of seen cells ----
		java.util.Random r = new java.util.Random(Dungeon.depth * 7919L + w * 31L + h);
		int[] setA = new int[len];
		for (int i = 0; i < len; i++) setA[i] = r.nextInt(8);
		int[] setC = setA.clone();
		for (int i = 0; i < len; i++) {
			if (cheb(i, entrance, w) <= 2 || cheb(i, exit, w) <= 3 || (i % w >= 1 && i % w <= 5 && i / w >= 1 && i / w <= 4)) {
				setC[i] = r.nextInt(8);
			}
		}
		int[] setB = new int[len];
		for (int i = 0; i < len; i++) {
			int d = cheb(i, entrance, w);
			setB[i] = d <= 3 ? 3 : d <= 7 ? 2 : (r.nextInt(3) == 0 ? 4 : 0);
		}

		printSet("A", setA);
		apply(level, setA);
		blocking = new WallBlockingTilemap();
		out.println("B A " + csv(data(blocking)) + " " + rect(updated(blocking)));
		FogOfWar fog = new FogOfWar(w, h);
		updateTexture(fog, level);
		printFog("A", fog, w, h);

		printSet("C", setC);
		apply(level, setC);
		fog.updateFog(entrance, 2);
		fog.updateFog(exit, 3);
		fog.updateFogArea(1, 1, 4, 3);
		updateTexture(fog, level);
		printFog("C", fog, w, h);
		updated(blocking).setEmpty();
		blocking.updateArea(entrance, 2);
		blocking.updateArea(Math.max(0, exit % w - 1), Math.max(0, exit / w - 1), 3, 2);
		out.println("B C " + csv(data(blocking)) + " " + rect(updated(blocking)));

		printSet("B", setB);
		apply(level, setB);
		SPDSettings.brightness(1);
		fog.updateFog();
		updateTexture(fog, level);
		printFog("B", fog, w, h);
		SPDSettings.brightness(0);
		blocking = new WallBlockingTilemap();
		out.println("B B " + csv(data(blocking)) + " " + rect(updated(blocking)));

		// ---- one cell changed: a door opened, high grass trampled, a hidden trap found ----
		Tilemap[] maps = { terrain, walls, grid, occlusion, raised, features, blocking };
		String[] names = { "terrain", "walls", "grid", "occlusion", "raised", "features", "blocking" };
		String[] kinds = { "door", "grass", "trap" };
		int[] from = { Terrain.DOOR, Terrain.HIGH_GRASS, Terrain.SECRET_TRAP };
		for (int k = 0; k < kinds.length; k++) {
			int cell = first(level, from[k]);
			if (cell < 0) continue;
			int old = level.map[cell];
			if (k == 0) Level.set(cell, Terrain.OPEN_DOOR);
			else if (k == 1) Level.set(cell, Terrain.GRASS);
			else level.discover(cell);
			out.println("CH " + kinds[k] + " " + cell + " " + old + " " + level.map[cell]);
			for (Tilemap t : maps) updated(t).setEmpty();
			for (int m = 0; m < 6; m++) maps[m].updateMapCell(cell);
			blocking.updateArea(cell, 1);
			for (int m = 0; m < maps.length; m++) {
				int[] d = data(maps[m]);
				StringBuilder b = new StringBuilder();
				for (int dy = -2; dy <= 2; dy++) {
					for (int dx = -2; dx <= 2; dx++) {
						int x = cell % w + dx, y = cell / w + dy;
						if (b.length() > 0) b.append(',');
						b.append(x < 0 || y < 0 || x >= w || y >= h ? "x" : Integer.toString(d[x + y * w]));
					}
				}
				out.println("CD " + names[m] + " " + rect(updated(maps[m])) + " " + b);
			}
		}

		// ---- the custom tiles ----
		for (String list : new String[] { "customTiles", "customTerrain", "customWalls" }) {
			@SuppressWarnings("unchecked")
			ArrayList<CustomTilemap> tiles = (ArrayList<CustomTilemap>) Level.class.getField(list).get(level);
			for (int i = 0; i < tiles.size(); i++) {
				custom(list, i, tiles.get(i));
			}
		}
		Dungeon.level = null;
	}

	static void custom(String list, int i, CustomTilemap t) throws Exception {
		Tilemap v = t.create();
		String cls = t.getClass().getName().substring(PREFIX.length());
		out.println("CT " + list + " " + i + " " + cls + " " + t.tileX + " " + t.tileY + " " + t.tileW + " " + t.tileH + " "
				+ f(v.x) + " " + f(v.y) + " " + get(v, Tilemap.class, "mapWidth") + " " + csv(data(v)));
		for (int y = 0; y < t.tileH; y++) {
			for (int x = 0; x < t.tileW; x++) {
				out.println("CI " + list + " " + i + " " + x + " " + y + " " + (t.image(x, y) != null ? 1 : 0) + " "
						+ (t.allowWater(x, y) ? 1 : 0));
				out.println("CN " + list + " " + i + " " + x + " " + y + "|" + text(t.name(x, y)) + "|" + text(t.desc(x, y)));
			}
		}
	}

	static String text(String s) {
		return s == null ? "<null>" : s.replace("\n", "\\n");
	}

	// ---------- the floor, from the levelgen fixture ----------

	static Level build(JSONObject fl) throws Exception {
		Level level = (Level) Class.forName(PREFIX + fl.getString("level")).getDeclaredConstructor().newInstance();
		int w = fl.getInt("width"), h = fl.getInt("height");
		level.setSize(w, h);
		JSONArray rows = fl.getJSONArray("map");
		for (int y = 0; y < h; y++) {
			JSONArray row = rows.getJSONArray(y);
			for (int x = 0; x < w; x++) level.map[x + y * w] = row.getInt(x);
		}
		for (String flag : new String[] { "passable", "losBlocking", "flamable", "secret", "solid", "avoid", "water",
				"pit", "openSpace", "discoverable" }) {
			boolean[] src = bits(fl.getJSONArray(flag), w, h);
			Field fld = Level.class.getField(flag);
			fld.set(level, src);
		}
		level.plants = new SparseArray<>();
		level.traps = new SparseArray<>();
		level.customTiles = new ArrayList<>();
		level.customTerrain = new ArrayList<>();
		level.customWalls = new ArrayList<>();
		level.mobs = new java.util.HashSet<>();
		level.heaps = new SparseArray<>();
		level.blobs = new java.util.HashMap<>();
		level.transitions = new ArrayList<>();
		JSONArray traps = fl.getJSONArray("traps");
		for (int i = 0; i < traps.length(); i++) {
			JSONObject t = traps.getJSONObject(i);
			Trap trap = (Trap) Class.forName(PREFIX + t.getString("class")).getDeclaredConstructor().newInstance();
			trap.pos = t.getInt("cell");
			trap.visible = t.getBoolean("visible");
			trap.active = t.getBoolean("active");
			level.traps.put(trap.pos, trap);
		}
		JSONArray plants = fl.getJSONArray("plants");
		for (int i = 0; i < plants.length(); i++) {
			JSONObject p = plants.getJSONObject(i);
			Plant plant = (Plant) Class.forName(PREFIX + p.getString("class")).getDeclaredConstructor().newInstance();
			plant.pos = p.getInt("cell");
			level.plants.put(plant.pos, plant);
		}
		Dungeon.level = level;
		for (String list : new String[] { "customTiles", "customTerrain", "customWalls" }) {
			JSONArray a = fl.getJSONArray(list);
			@SuppressWarnings("unchecked")
			ArrayList<CustomTilemap> dst = (ArrayList<CustomTilemap>) Level.class.getField(list).get(level);
			for (int i = 0; i < a.length(); i++) {
				JSONObject c = a.getJSONObject(i);
				CustomTilemap t = (CustomTilemap) Class.forName(PREFIX + c.getString("class")).getDeclaredConstructor()
						.newInstance();
				Bundle b = Bundle.read(new ByteArrayInputStream(
						c.getJSONObject("bundle").toString().getBytes(StandardCharsets.UTF_8)));
				t.restoreFromBundle(b);
				dst.add(t);
			}
		}
		return level;
	}

	// per cell: 1 visible, 2 visited, 4 mapped
	static void apply(Level level, int[] set) {
		for (int i = 0; i < set.length; i++) {
			level.heroFOV[i] = (set[i] & 1) != 0;
			level.visited[i] = (set[i] & 2) != 0;
			level.mapped[i] = (set[i] & 4) != 0;
		}
	}

	static void printSet(String name, int[] set) {
		StringBuilder b = new StringBuilder();
		for (int v : set) b.append(v);
		out.println("SET " + name + " " + b);
	}

	static int cheb(int a, int b, int w) {
		return Math.max(Math.abs(a % w - b % w), Math.abs(a / w - b / w));
	}

	static void printFog(String name, FogOfWar fog, int w, int h) throws Exception {
		SmartTexture tx = (SmartTexture) get(fog, Image.class, "texture");
		Pixmap p = tx.bitmap;
		// row by row over the level's 2 px per cell; each run of one colour as its palette letter and
		// its length
		LinkedHashMap<Integer, Character> palette = new LinkedHashMap<>();
		StringBuilder px = new StringBuilder();
		char last = 0;
		int run = 0;
		for (int y = 0; y < h * 2; y++) {
			for (int x = 0; x < w * 2; x++) {
				int c = p.getPixel(x, y);
				Character ch = palette.get(c);
				if (ch == null) {
					ch = (char) ('a' + palette.size());
					palette.put(c, ch);
				}
				if (ch == last) {
					run++;
				} else {
					if (run > 0) px.append(last).append(run);
					last = ch;
					run = 1;
				}
			}
		}
		px.append(last).append(run);
		StringBuilder pal = new StringBuilder();
		for (int c : palette.keySet()) {
			if (pal.length() > 0) pal.append(',');
			pal.append(String.format("%08x", c));
		}
		out.println("FOG " + name + " " + pal + " " + px);
	}

	static void printData(String name, Tilemap t) throws Exception {
		out.println("D " + name + " " + csv(data(t)));
	}

	static void updateTexture(FogOfWar fog, Level level) throws Exception {
		Method m = FogOfWar.class.getDeclaredMethod("updateTexture", boolean[].class, boolean[].class, boolean[].class);
		m.setAccessible(true);
		m.invoke(fog, level.heroFOV, level.visited, level.mapped);
	}

	static int first(Level level, int terrain) {
		for (int i = 0; i < level.length(); i++) {
			if (level.map[i] == terrain && (terrain != Terrain.SECRET_TRAP || level.traps.get(i) != null)) return i;
		}
		return -1;
	}
}
