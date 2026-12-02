import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Vertigo;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.*;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;
import com.watabou.utils.SparseArray;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;

// Runs the original's blobs and plants (compiled unchanged from ../spd-reference by
// tools/oracle/run-levelgen.sh) headless and prints one JSON object per line, for
// tests/spec/blobs.spec.luau:
//
//   bash tools/oracle/run-blobs.sh > tests/fixtures/blobs.txt
//
// Kinds of line:
// - "evolve": blobs seeded on a small level (map given), with test characters standing on it, then
//   acted turn by turn in a fixed order. Each step lists every blob's volume, area, cur and off,
//   the map, the solid and flamable flags, the plants and each character's HP, paralysed, rooted
//   and buffs (class:cooldown, in order). The level's hero stands walled in a pocket in the
//   bottom-right corner, so its field of view never reaches the blobs.
// - "plant": a seed planted with Level.plant and its plant triggered, on a character or on no one.
// - "rotberry": Rotberry.activate alone (its wither and BlandfruitBush drop an item and call the
//   heap's sprite, which only a scene makes: those cannot run headless).
// - "bundle": a blob's, plant's or plant buff's storeInBundle, as JSON.
// - "seed" and "plantinfo": every seed's and plant's fields, names, texts and prices.
// - "armor", "health", "bubble": the plant buffs' own methods.
// - "cells": Level.occupyCell, pressCell and beforeTransition run on webs, the sacrificial fire,
//   plants and test traps, with Swiftthistle's time bubble on the hero or not. After each step it
//   lists what "evolve" lists, plus the traps (pos:active:visible:times activated), the bubble's
//   delayed presses ("none" when the hero has no bubble) and how many actors there are.
// Floats are printed as Java's Float.toString text. Every case pushes a seeded generator and ends
// with the next Random.Int() it gives ("next"), which shows the same draws were made.
public class BlobsOracle {

	static final StringBuilder OUT = new StringBuilder();
	static final int W = 12, H = 10;

	public static class TestChar extends Char {
		public final String tag;

		public TestChar(String tag) {
			this.tag = tag;
			alignment = Alignment.ENEMY;
			HP = HT = 20;
		}

		@Override
		public String name() {
			return tag;
		}
	}

	static void emit(JSONObject o) {
		OUT.append(o.toString()).append('\n');
	}

	static Object get(Object o, Class<?> c, String field) throws Exception {
		Field f = c.getDeclaredField(field);
		f.setAccessible(true);
		return f.get(o);
	}

	static JSONArray ints(int[] a) {
		JSONArray r = new JSONArray();
		if (a != null) for (int v : a) r.put(v);
		return r;
	}

	static JSONArray bools(boolean[] a) {
		JSONArray r = new JSONArray();
		for (boolean v : a) r.put(v ? 1 : 0);
		return r;
	}

	// ---------------- the level ----------------

	static final int HERO_CELL = (W - 2) + (H - 2) * W;

	// a room with wall borders, the given cells set, and the hero's walled-in pocket
	static Level room(int[][] cells) {
		SewerLevel l = new SewerLevel();
		l.mobs = new HashSet<>();
		l.heaps = new SparseArray<>();
		l.blobs = new HashMap<>();
		l.plants = new SparseArray<>();
		l.traps = new SparseArray<>();
		l.transitions = new ArrayList<>();
		l.customTiles = new ArrayList<>();
		l.customTerrain = new ArrayList<>();
		l.customWalls = new ArrayList<>();
		l.setSize(W, H);
		for (int i = 0; i < l.length(); i++) {
			int x = i % W, y = i / W;
			l.map[i] = (x == 0 || y == 0 || x == W - 1 || y == H - 1) ? Terrain.WALL : Terrain.EMPTY;
		}
		l.map[HERO_CELL - 1] = Terrain.WALL;
		l.map[HERO_CELL - W] = Terrain.WALL;
		l.map[HERO_CELL - W - 1] = Terrain.WALL;
		for (int[] c : cells) l.map[c[0]] = c[1];
		l.buildFlagMaps();
		l.cleanWalls();
		Dungeon.level = l;
		Hero hero = new Hero();
		hero.pos = HERO_CELL;
		Dungeon.hero = hero;
		Actor.clear();
		return l;
	}

	static JSONArray mapOf(Level l) {
		return ints(l.map);
	}

	static JSONObject blobState(Blob b) throws Exception {
		JSONObject o = new JSONObject();
		o.put("class", b.getClass().getSimpleName());
		o.put("volume", b.volume);
		o.put("area", new JSONArray(List.of(b.area.left, b.area.top, b.area.right, b.area.bottom)));
		o.put("cur", ints(b.cur));
		o.put("off", ints((int[]) get(b, Blob.class, "off")));
		o.put("time", Float.toString((float) get(b, Actor.class, "time")));
		return o;
	}

	static JSONArray buffs(Char ch) {
		JSONArray r = new JSONArray();
		for (Buff b : ch.buffs()) r.put(b.getClass().getSimpleName() + ":" + Float.toString(b.cooldown()));
		return r;
	}

	static JSONArray chars(List<TestChar> chars) {
		JSONArray r = new JSONArray();
		for (TestChar c : chars) {
			JSONObject o = new JSONObject();
			o.put("tag", c.tag);
			o.put("HP", c.HP);
			o.put("paralysed", c.paralysed);
			o.put("rooted", c.rooted);
			o.put("buffs", buffs(c));
			r.put(o);
		}
		return r;
	}

	static JSONArray plants(Level l) {
		JSONArray r = new JSONArray();
		for (Plant p : l.plants.valueList()) r.put(p.getClass().getSimpleName() + ":" + p.pos);
		return r;
	}

	static JSONArray blobs(Level l, List<Class<? extends Blob>> order) throws Exception {
		JSONArray r = new JSONArray();
		for (Class<? extends Blob> c : order) {
			Blob b = l.blobs.get(c);
			if (b != null) r.put(blobState(b));
		}
		return r;
	}

	// ---------------- evolve cases ----------------

	interface Setup {
		void run(Level l) throws Exception;
	}

	static void evolve(String name, long seed, int[][] cells, int[][] charsAt, List<Class<? extends Blob>> order,
			int turns, Setup setup) throws Exception {
		Random.pushGenerator(seed);
		Level l = room(cells);
		List<TestChar> chars = new ArrayList<>();
		JSONArray charsIn = new JSONArray();
		for (int i = 0; i < charsAt.length; i++) {
			TestChar c = new TestChar("C" + i);
			c.pos = charsAt[i][0];
			c.flying = charsAt[i][1] == 1;
			Actor.add(c);
			chars.add(c);
			charsIn.put(new JSONArray(List.of(c.pos, charsAt[i][1])));
		}
		JSONArray cellsIn = new JSONArray();
		for (int[] c : cells) cellsIn.put(new JSONArray(List.of(c[0], c[1])));
		setup.run(l);

		JSONObject o = new JSONObject();
		o.put("kind", "evolve");
		o.put("case", name);
		o.put("seed", seed);
		o.put("cells", cellsIn);
		o.put("chars", charsIn);
		JSONArray ord = new JSONArray();
		for (Class<?> c : order) ord.put(c.getSimpleName());
		o.put("order", ord);
		o.put("start", blobs(l, order));
		JSONArray steps = new JSONArray();
		for (int t = 0; t < turns; t++) {
			for (Class<? extends Blob> c : order) {
				Blob b = l.blobs.get(c);
				if (b != null) b.act();
			}
			JSONObject s = new JSONObject();
			s.put("blobs", blobs(l, order));
			s.put("map", mapOf(l));
			s.put("solid", bools(l.solid));
			s.put("flamable", bools(l.flamable));
			s.put("plants", plants(l));
			s.put("chars", chars(chars));
			steps.put(s);
		}
		o.put("steps", steps);
		o.put("next", Random.Int());
		Random.popGenerator();
		emit(o);
	}

	static int c(int x, int y) {
		return x + y * W;
	}

	static void evolveCases() throws Exception {
		// a gas spreading round an interior wall
		evolve("smoke", 11, new int[][] { { c(5, 3), Terrain.WALL }, { c(5, 4), Terrain.WALL }, { c(5, 5), Terrain.WALL } },
				new int[0][], List.of(SmokeScreen.class), 7, l -> Blob.seed(c(3, 4), 40, SmokeScreen.class, l));
		evolve("confusion", 12, new int[0][], new int[][] { { c(4, 4), 0 }, { c(6, 4), 0 } }, List.of(ConfusionGas.class), 5,
				l -> Blob.seed(c(4, 4), 30, ConfusionGas.class, l));
		evolve("toxic", 13, new int[][] { { c(3, 2), Terrain.WALL } }, new int[][] { { c(3, 3), 0 }, { c(7, 6), 0 } },
				List.of(ToxicGas.class), 6, l -> Blob.seed(c(3, 3), 60, ToxicGas.class, l));
		evolve("paralytic", 14, new int[0][], new int[][] { { c(5, 5), 0 } }, List.of(ParalyticGas.class), 4,
				l -> Blob.seed(c(4, 5), 25, ParalyticGas.class, l));
		evolve("stench", 15, new int[0][], new int[][] { { c(5, 5), 0 } }, List.of(StenchGas.class), 4,
				l -> Blob.seed(c(5, 5), 20, StenchGas.class, l));
		evolve("corrosive", 16, new int[0][], new int[][] { { c(2, 2), 0 } }, List.of(CorrosiveGas.class), 4,
				l -> ((CorrosiveGas) Blob.seed(c(3, 2), 30, CorrosiveGas.class, l)).setStrength(3, ToxicGas.class));

		// fire through grass and high grass, past a plant and a character standing in it
		int[][] grass = new int[][] {
			{ c(2, 2), Terrain.GRASS }, { c(3, 2), Terrain.GRASS }, { c(4, 2), Terrain.HIGH_GRASS }, { c(5, 2), Terrain.GRASS },
			{ c(2, 3), Terrain.HIGH_GRASS }, { c(3, 3), Terrain.GRASS }, { c(4, 3), Terrain.GRASS }, { c(5, 3), Terrain.HIGH_GRASS },
			{ c(6, 3), Terrain.GRASS }, { c(7, 3), Terrain.GRASS }, { c(3, 4), Terrain.WATER }, { c(4, 4), Terrain.GRASS },
			{ c(5, 4), Terrain.GRASS }, { c(6, 4), Terrain.EMBERS }, { c(7, 4), Terrain.GRASS }, { c(8, 4), Terrain.GRASS },
			{ c(4, 5), Terrain.GRASS }, { c(8, 5), Terrain.HIGH_GRASS }, { c(8, 6), Terrain.GRASS },
		};
		evolve("fire", 17, grass, new int[][] { { c(5, 3), 0 } }, List.of(Fire.class), 9, l -> {
			l.plant(new Sungrass.Seed(), c(7, 4));
			Blob.seed(c(2, 2), 4, Fire.class, l);
		});
		evolve("fire_freezing", 18, grass, new int[][] { { c(4, 3), 0 } }, List.of(Fire.class, Freezing.class), 6, l -> {
			Blob.seed(c(2, 2), 4, Fire.class, l);
			for (int dx = -1; dx <= 1; dx++)
				for (int dy = -1; dy <= 1; dy++) Blob.seed(c(4 + dx, 3 + dy), 4, Freezing.class, l);
		});
		evolve("freezing", 19, new int[][] { { c(6, 5), Terrain.WATER } }, new int[][] { { c(5, 5), 0 }, { c(6, 5), 0 } },
				List.of(Freezing.class), 6, l -> {
					for (int dx = -1; dx <= 2; dx++)
						for (int dy = -1; dy <= 1; dy++) Blob.seed(c(5 + dx, 5 + dy), 8, Freezing.class, l);
				});
		int[][] pool = new int[][] {
			{ c(2, 2), Terrain.WATER }, { c(3, 2), Terrain.WATER }, { c(4, 2), Terrain.WATER }, { c(4, 3), Terrain.WATER },
			{ c(4, 4), Terrain.WATER }, { c(5, 4), Terrain.WATER }, { c(6, 4), Terrain.WATER }, { c(6, 5), Terrain.WATER },
			{ c(2, 6), Terrain.WATER }, { c(3, 6), Terrain.WATER },
		};
		evolve("electricity", 20, pool, new int[0][], List.of(Electricity.class), 7, l -> {
			Blob.seed(c(2, 2), 5, Electricity.class, l);
			Blob.seed(c(3, 6), 3, Electricity.class, l);
		});
		evolve("web", 21, new int[0][], new int[0][], List.of(Web.class), 6, l -> {
			Blob.seed(c(3, 3), 3, Web.class, l);
			Blob.seed(c(4, 3), 5, Web.class, l);
			Blob.seed(c(5, 6), 2, Web.class, l);
		});
		int[][] mixed = new int[][] {
			{ c(3, 3), Terrain.EMBERS }, { c(4, 3), Terrain.GRASS }, { c(5, 3), Terrain.EMPTY_DECO }, { c(3, 4), Terrain.FURROWED_GRASS },
			{ c(4, 4), Terrain.HIGH_GRASS }, { c(5, 4), Terrain.WATER }, { c(6, 4), Terrain.EMBERS },
		};
		evolve("regrowth", 22, mixed, new int[][] { { c(4, 3), 0 }, { c(5, 3), 1 } }, List.of(Regrowth.class), 5,
				l -> Blob.seed(c(4, 4), 60, Regrowth.class, l));
		evolve("foliage", 23, mixed, new int[0][], List.of(Fire.class, Foliage.class), 4, l -> {
			for (int x = 3; x <= 6; x++)
				for (int y = 3; y <= 4; y++) Blob.seed(c(x, y), 1, Foliage.class, l);
			Blob.seed(c(6, 5), 3, Fire.class, l);
		});
		evolve("stormcloud", 24, mixed, new int[][] { { c(4, 4), 0 } }, List.of(Fire.class, StormCloud.class), 4, l -> {
			Blob.seed(c(4, 4), 30, StormCloud.class, l);
			Blob.seed(c(3, 3), 2, Fire.class, l);
		});
		evolve("inferno_blizzard", 25, grass, new int[0][], List.of(Fire.class, Inferno.class, Blizzard.class, Freezing.class), 5,
				l -> {
					Blob.seed(c(3, 3), 20, Inferno.class, l);
					Blob.seed(c(7, 4), 20, Blizzard.class, l);
				});
		evolve("goowarn", 26, new int[0][], new int[0][], List.of(GooWarn.class), 4, l -> {
			Blob.seed(c(4, 4), 3, GooWarn.class, l);
			Blob.seed(c(4, 4), 5, GooWarn.class, l);
			Blob.seed(c(4, 4), 2, GooWarn.class, l);
			Blob.seed(c(5, 4), 2, GooWarn.class, l);
		});
		evolve("still", 27, new int[0][], new int[0][], List.of(Alchemy.class, WaterOfHealth.class, WaterOfAwareness.class), 3,
				l -> {
					Blob.seed(c(2, 2), 1, Alchemy.class, l);
					Blob.seed(c(5, 5), 3, WaterOfHealth.class, l);
					Blob.seed(c(1, 1), 2, WaterOfAwareness.class, l);
					Blob.seed(c(8, 6), 2, WaterOfAwareness.class, l);
				});
		evolve("vaultflametraps", 28, new int[0][], new int[0][], List.of(VaultFlameTraps.class), 8, l -> {
			VaultFlameTraps v = Blob.seed(c(3, 3), 2, VaultFlameTraps.class, l);
			v.afterTriggerCooldowns[c(3, 3)] = 3;
			v.triggersAfterCooldown[c(3, 3)] = 2;
			v.afterTriggerCooldowns[c(6, 6)] = 2;
			v.triggersAfterCooldown[c(6, 6)] = 1;
		});
	}

	// ---------------- plants ----------------

	static Plant.Seed seedOf(String name) throws Exception {
		return (Plant.Seed) Class.forName("com.shatteredpixel.shatteredpixeldungeon.plants." + name + "$Seed").getDeclaredConstructor()
				.newInstance();
	}

	static final String[] PLANTS = { "Blindweed", "Earthroot", "Fadeleaf", "Firebloom", "Icecap", "Mageroyal", "Sorrowmoss", "Starflower",
			"Stormvine", "Sungrass", "Swiftthistle" };

	static void plantCases() throws Exception {
		long seed = 100;
		for (String name : PLANTS) {
			for (int onChar = 0; onChar <= 1; onChar++) {
				for (int water = 0; water <= 1; water++) {
					seed++;
					Random.pushGenerator(seed);
					int p = c(4, 4);
					int[][] cells = water == 1 ? new int[][] { { p, Terrain.WATER }, { c(5, 4), Terrain.HIGH_GRASS } }
							: new int[][] { { p, Terrain.HIGH_GRASS }, { c(3, 4), Terrain.WATER } };
					Level l = room(cells);
					List<TestChar> chars = new ArrayList<>();
					if (onChar == 1) {
						TestChar ch = new TestChar("C0");
						ch.pos = p;
						Actor.add(ch);
						chars.add(ch);
						// a buff Mageroyal cures
						Buff.affect(ch, Vertigo.class, 3f);
					}
					TestChar near = new TestChar("C1");
					near.pos = c(5, 4);
					Actor.add(near);
					chars.add(near);
					Plant plant = l.plant(seedOf(name), p);
					JSONObject o = new JSONObject();
					o.put("kind", "plant");
					o.put("plant", name);
					o.put("seed", seed);
					o.put("onChar", onChar == 1);
					o.put("water", water == 1);
					o.put("planted", plant.getClass().getSimpleName() + ":" + plant.pos);
					o.put("mapPlanted", mapOf(l));
					plant.trigger();
					o.put("map", mapOf(l));
					o.put("plants", plants(l));
					o.put("chars", chars(chars));
					JSONArray order = new JSONArray();
					List<Class<? extends Blob>> classes = new ArrayList<>(l.blobs.keySet());
					classes.sort((a, b) -> a.getSimpleName().compareTo(b.getSimpleName()));
					o.put("blobs", blobs(l, classes));
					o.put("actors", Actor.all().size());
					JSONObject extra = new JSONObject();
					for (TestChar ch : chars) {
						Earthroot.Armor a = ch.buff(Earthroot.Armor.class);
						if (a != null) extra.put(ch.tag + ".armor", get(a, Earthroot.Armor.class, "level") + ":" + get(a, Earthroot.Armor.class, "pos"));
						Sungrass.Health h = ch.buff(Sungrass.Health.class);
						if (h != null) extra.put(ch.tag + ".health", get(h, Sungrass.Health.class, "level") + ":" + get(h, Sungrass.Health.class, "pos"));
						Swiftthistle.TimeBubble t = ch.buff(Swiftthistle.TimeBubble.class);
						if (t != null) extra.put(ch.tag + ".bubble", Float.toString((float) get(t, Swiftthistle.TimeBubble.class, "left")));
					}
					o.put("extra", extra);
					o.put("next", Random.Int());
					Random.popGenerator();
					emit(o);
				}
			}
		}

		// Rotberry.activate alone
		for (int onChar = 0; onChar <= 1; onChar++) {
			Random.pushGenerator(200 + onChar);
			Level l = room(new int[0][]);
			if (onChar == 1) {
				TestChar ch = new TestChar("C0");
				ch.pos = c(4, 4);
				Actor.add(ch);
			}
			Rotberry r = new Rotberry();
			r.pos = c(4, 4);
			r.activate(Actor.findChar(r.pos));
			JSONObject o = new JSONObject();
			o.put("kind", "rotberry");
			o.put("onChar", onChar == 1);
			o.put("blobs", blobs(l, List.of(ToxicGas.class)));
			o.put("actors", Actor.all().size());
			o.put("next", Random.Int());
			Random.popGenerator();
			emit(o);
		}
	}

	// ---------------- bundles ----------------

	static void bundle(String name, com.watabou.utils.Bundlable b) {
		Bundle bundle = new Bundle();
		b.storeInBundle(bundle);
		JSONObject o = new JSONObject();
		o.put("kind", "bundle");
		o.put("case", name);
		o.put("json", bundle.toString());
		emit(o);
	}

	static final Class<?>[] BLOBS = { Alchemy.class, Blizzard.class, ConfusionGas.class, CorrosiveGas.class, Electricity.class,
			Fire.class, Foliage.class, Freezing.class, GooWarn.class, Inferno.class, ParalyticGas.class, Regrowth.class,
			SacrificialFire.class, SmokeScreen.class, StenchGas.class, StormCloud.class, ToxicGas.class, VaultFlameTraps.class,
			WaterOfAwareness.class, WaterOfHealth.class, Web.class };

	@SuppressWarnings("unchecked")
	static void bundleCases() throws Exception {
		Random.pushGenerator(300);
		for (Class<?> cls : BLOBS) {
			Level l = room(new int[0][]);
			Class<? extends Blob> bc = (Class<? extends Blob>) cls;
			Blob empty = bc.getDeclaredConstructor().newInstance();
			bundle(cls.getSimpleName() + ":empty", empty);
			Blob b = Blob.seed(c(3, 4), 9, bc, l);
			Blob.seed(c(6, 5), 4, bc, l);
			bundle(cls.getSimpleName() + ":seeded", b);
			// SacrificialFire.evolve pours from the emitter a scene gives it: not headless
			if (cls != SacrificialFire.class) {
				b.act();
				bundle(cls.getSimpleName() + ":acted", b);
			}
		}
		Level l = room(new int[0][]);
		CorrosiveGas g = Blob.seed(c(3, 3), 5, CorrosiveGas.class, l);
		g.setStrength(4, Electricity.class);
		g.setStrength(2);
		bundle("CorrosiveGas:strength", g);
		g.setStrength(6);
		bundle("CorrosiveGas:nosource", g);
		VaultFlameTraps v = Blob.seed(c(3, 3), 2, VaultFlameTraps.class, l);
		v.afterTriggerCooldowns[c(3, 3)] = 4;
		v.curCooldowns[c(3, 3)] = 1;
		v.triggersAfterCooldown[c(3, 3)] = 3;
		bundle("VaultFlameTraps:cooldowns", v);
		SacrificialFire s = Blob.seed(c(4, 4), 14, SacrificialFire.class, l);
		bundle("SacrificialFire:noprize", s);

		for (String name : PLANTS) {
			Plant p = seedOf(name).couch(c(5, 6), l);
			bundle(name, p);
		}
		Plant rot = new Rotberry.Seed().couch(c(2, 3), l);
		bundle("Rotberry", rot);
		Plant bush = new BlandfruitBush.Seed().couch(c(3, 3), l);
		bundle("BlandfruitBush", bush);

		// actor ids are in the buffs' bundles: count them from 1 here
		Actor.resetNextID();
		TestChar ch = new TestChar("C0");
		ch.pos = c(4, 4);
		Actor.add(ch);
		Buff.affect(ch, Earthroot.Armor.class).level(17);
		bundle("Earthroot$Armor", ch.buff(Earthroot.Armor.class));
		Buff.affect(ch, Sungrass.Health.class).boost(20);
		ch.buff(Sungrass.Health.class).act();
		bundle("Sungrass$Health", ch.buff(Sungrass.Health.class));
		Swiftthistle.TimeBubble t = Buff.affect(ch, Swiftthistle.TimeBubble.class);
		t.reset();
		t.setDelayedPress(c(2, 2));
		t.setDelayedPress(c(3, 2));
		t.setDelayedPress(c(2, 2));
		t.processTime(1.5f);
		bundle("Swiftthistle$TimeBubble", t);
		JSONObject o = new JSONObject();
		o.put("kind", "bundlenext");
		o.put("next", Random.Int());
		emit(o);
		Random.popGenerator();
	}

	// ---------------- fields, names, texts, prices ----------------

	static void infoCases() throws Exception {
		Dungeon.hero = null;
		List<String> all = new ArrayList<>(List.of(PLANTS));
		all.add("Rotberry");
		all.add("BlandfruitBush");
		for (String name : all) {
			Plant.Seed s = seedOf(name);
			JSONObject o = new JSONObject();
			o.put("kind", "seed");
			o.put("plant", name);
			o.put("name", s.name());
			o.put("image", s.image());
			o.put("plantClass", ((Class<?>) get(s, Plant.Seed.class, "plantClass")).getSimpleName());
			o.put("stackable", s.stackable);
			o.put("unique", s.unique);
			o.put("bones", s.bones);
			o.put("upgradable", s.isUpgradable());
			o.put("identified", s.isIdentified());
			o.put("defaultAction", s.defaultAction());
			o.put("value1", s.value());
			o.put("energy1", s.energyVal());
			s.quantity(3);
			o.put("value3", s.value());
			o.put("energy3", s.energyVal());
			o.put("title3", s.title());
			o.put("desc", s.desc());
			o.put("info", s.info());
			emit(o);

			Plant p = (Plant) Class.forName("com.shatteredpixel.shatteredpixeldungeon.plants." + name).getDeclaredConstructor().newInstance();
			JSONObject q = new JSONObject();
			q.put("kind", "plantinfo");
			q.put("plant", name);
			q.put("image", p.image);
			Class<?> sc = (Class<?>) get(p, Plant.class, "seedClass");
			q.put("seedClass", sc == null ? "null" : sc.getName().replaceAll("^.*\\.", ""));
			q.put("name", p.name());
			q.put("desc", p.desc());
			emit(q);
		}
		Plant.Seed.PlaceHolder h = new Plant.Seed.PlaceHolder();
		JSONObject o = new JSONObject();
		o.put("kind", "placeholder");
		o.put("image", h.image());
		o.put("info", h.info());
		o.put("similar", h.isSimilar(new Sungrass.Seed()));
		o.put("similarSelf", h.isSimilar(new Plant.Seed.PlaceHolder()));
		emit(o);

		// blob texts
		for (Class<?> cls : BLOBS) {
			Blob b = (Blob) cls.getDeclaredConstructor().newInstance();
			JSONObject t = new JSONObject();
			t.put("kind", "blobinfo");
			t.put("class", cls.getSimpleName());
			t.put("tileDesc", b.tileDesc() == null ? "null" : b.tileDesc());
			t.put("landmark", b.landmark() == null ? "null" : b.landmark().name());
			t.put("priority", b.actPriority());
			t.put("alwaysVisible", b.alwaysVisible);
			emit(t);
		}
	}

	// ---------------- the plant buffs ----------------

	static void buffCases() throws Exception {
		for (int depth : new int[] { 1, 4, 9 }) {
			Random.pushGenerator(400 + depth);
			Dungeon.depth = depth;
			room(new int[0][]);
			TestChar ch = new TestChar("C0");
			ch.pos = c(4, 4);
			Actor.add(ch);
			Earthroot.Armor a = Buff.affect(ch, Earthroot.Armor.class);
			a.level(ch.HT);
			a.level(5);
			JSONArray seq = new JSONArray();
			for (int dmg : new int[] { 1, 3, 7, 2, 9, 4, 6 }) {
				int left = a.absorb(dmg);
				seq.put(dmg + ">" + left + ":" + get(a, Earthroot.Armor.class, "level") + ":" + (ch.buff(Earthroot.Armor.class) != null));
			}
			JSONObject o = new JSONObject();
			o.put("kind", "armor");
			o.put("depth", depth);
			o.put("seq", seq);
			Earthroot.Armor b = Buff.affect(ch, Earthroot.Armor.class);
			b.level(10);
			o.put("desc", b.desc());
			o.put("fade", Float.toString(b.iconFadePercent()));
			o.put("text", b.iconTextDisplay());
			ch.pos = c(5, 4);
			o.put("moved", b.absorb(4));
			o.put("movedAttached", ch.buff(Earthroot.Armor.class) != null);

			Sungrass.Health h = Buff.affect(ch, Sungrass.Health.class);
			h.boost(ch.HT + depth);
			JSONArray hs = new JSONArray();
			for (int i = 0; i < 30 && ch.buff(Sungrass.Health.class) != null; i++) {
				h.act();
				hs.put(Float.toString((float) get(h, Sungrass.Health.class, "partialHeal")) + ":" + get(h, Sungrass.Health.class, "level") + ":"
						+ Float.toString(h.cooldown()));
			}
			o.put("health", hs);
			Sungrass.Health h2 = Buff.affect(ch, Sungrass.Health.class);
			h2.boost(7);
			o.put("healthDesc", h2.desc());
			o.put("healthFade", Float.toString(h2.iconFadePercent()));

			Swiftthistle.TimeBubble t = Buff.affect(ch, Swiftthistle.TimeBubble.class);
			t.reset(depth);
			JSONArray ts = new JSONArray();
			for (float step : new float[] { 0.5f, 1f, 1.25f, 2f, 3f }) {
				t.processTime(step);
				ts.put(Float.toString((float) get(t, Swiftthistle.TimeBubble.class, "left")) + ":" + t.iconTextDisplay() + ":"
						+ Float.toString(t.iconFadePercent()) + ":" + (ch.buff(Swiftthistle.TimeBubble.class) != null) + ":" + t.desc());
			}
			o.put("bubble", ts);
			o.put("next", Random.Int());
			Random.popGenerator();
			emit(o);
		}
		Dungeon.depth = 3;
	}

	// ---------------- cells occupied and pressed ----------------

	public static class TestTrap extends Trap {
		public int fired;

		@Override
		public void activate() {
			fired++;
		}
	}

	interface Snap {
		void take(String label) throws Exception;
	}

	interface Steps {
		void run(Level l, List<TestChar> chars, Snap snap) throws Exception;
	}

	static JSONArray traps(Level l) {
		JSONArray r = new JSONArray();
		for (Trap t : l.traps.valueList()) r.put(t.pos + ":" + t.active + ":" + t.visible + ":" + ((TestTrap) t).fired);
		return r;
	}

	static Object presses() throws Exception {
		Swiftthistle.TimeBubble b = Dungeon.hero.buff(Swiftthistle.TimeBubble.class);
		if (b == null) return "none";
		return new JSONArray((List<?>) get(b, Swiftthistle.TimeBubble.class, "presses"));
	}

	static void cellsCase(String name, long seed, int[][] cells, int[][] charsAt, List<Class<? extends Blob>> order, Steps steps)
			throws Exception {
		Random.pushGenerator(seed);
		Level l = room(cells);
		List<TestChar> chars = new ArrayList<>();
		JSONArray charsIn = new JSONArray();
		for (int i = 0; i < charsAt.length; i++) {
			TestChar ch = new TestChar("C" + i);
			ch.pos = charsAt[i][0];
			ch.flying = charsAt[i][1] == 1;
			Actor.add(ch);
			chars.add(ch);
			charsIn.put(new JSONArray(List.of(ch.pos, charsAt[i][1])));
		}
		JSONArray cellsIn = new JSONArray();
		for (int[] c : cells) cellsIn.put(new JSONArray(List.of(c[0], c[1])));
		JSONArray snaps = new JSONArray();
		steps.run(l, chars, label -> {
			JSONObject s = new JSONObject();
			s.put("label", label);
			s.put("blobs", blobs(l, order));
			s.put("map", mapOf(l));
			s.put("solid", bools(l.solid));
			s.put("flamable", bools(l.flamable));
			s.put("plants", plants(l));
			s.put("traps", traps(l));
			s.put("chars", chars(chars));
			s.put("presses", presses());
			s.put("actors", Actor.all().size());
			snaps.put(s);
		});
		JSONObject o = new JSONObject();
		o.put("kind", "cells");
		o.put("case", name);
		o.put("seed", seed);
		o.put("cells", cellsIn);
		o.put("chars", charsIn);
		JSONArray ord = new JSONArray();
		for (Class<?> c : order) ord.put(c.getSimpleName());
		o.put("order", ord);
		o.put("snaps", snaps);
		o.put("next", Random.Int());
		Random.popGenerator();
		emit(o);
	}

	static void cellsCases() throws Exception {
		// fire burning along webs: Level.destroy clears each web it burns, and Web.clear updates the cell's flags
		evolve("web_fire", 29, new int[0][], new int[0][], List.of(Fire.class, Web.class), 8, l -> {
			Blob.seed(c(3, 3), 20, Web.class, l);
			Blob.seed(c(4, 3), 20, Web.class, l);
			Blob.seed(c(5, 3), 20, Web.class, l);
			Blob.seed(c(2, 3), 3, Fire.class, l);
		});

		// characters stepping on webs and on the sacrificial fire, a web pressed hard, cleared and fully cleared
		cellsCase("occupy", 31, new int[0][], new int[][] { { c(3, 3), 0 }, { c(4, 3), 1 }, { c(5, 5), 0 }, { c(2, 6), 0 } },
				List.of(Web.class, SacrificialFire.class), (l, chars, snap) -> {
					Blob.seed(c(3, 3), 5, Web.class, l);
					Blob.seed(c(4, 3), 5, Web.class, l);
					Blob.seed(c(6, 6), 4, Web.class, l);
					Blob.seed(c(5, 5), 10, SacrificialFire.class, l);
					snap.take("seeded");
					l.occupyCell(chars.get(0));
					snap.take("C0 onto a web");
					l.occupyCell(chars.get(1));
					snap.take("C1 flying onto a web");
					l.occupyCell(chars.get(2));
					snap.take("C2 onto the sacrificial fire");
					l.occupyCell(chars.get(2));
					snap.take("C2 again");
					l.occupyCell(chars.get(3));
					snap.take("C3 onto nothing");
					l.pressCell(c(6, 6));
					snap.take("web pressed hard");
					Blob.seed(c(7, 3), 3, Web.class, l);
					snap.take("web seeded again");
					l.blobs.get(Web.class).clear(c(7, 3));
					snap.take("web cleared");
					Blob.seed(c(7, 4), 3, Web.class, l);
					l.blobs.get(Web.class).fullyClear();
					snap.take("web fully cleared");
				});

		// Swiftthistle's time bubble on the hero holds the presses of plants and traps; it lets them go when it runs
		// out, and uproots and disarms them when the hero leaves the floor (Level.beforeTransition)
		int[][] trapCells = new int[][] { { c(3, 6), Terrain.TRAP }, { c(5, 6), Terrain.TRAP } };
		for (int k = 0; k <= 1; k++) {
			boolean leave = k == 1;
			cellsCase(leave ? "bubble_leave" : "bubble_expire", 32 + k, trapCells, new int[][] { { c(3, 3), 0 } }, List.of(Fire.class),
					(l, chars, snap) -> {
						l.plant(new Sungrass.Seed(), c(3, 3));
						l.plant(new Firebloom.Seed(), c(5, 3));
						l.plant(new Icecap.Seed(), c(7, 5));
						// Rotberry's wither drops an item through the heap's sprite: only where it is not triggered
						if (leave) l.plant(new Rotberry.Seed(), c(7, 3));
						l.setTrap(new TestTrap(), c(3, 6));
						TestTrap stays = new TestTrap();
						stays.disarmedByActivation = false;
						l.setTrap(stays, c(5, 6));
						Buff.affect(Dungeon.hero, Swiftthistle.TimeBubble.class).reset();
						snap.take("planted");
						l.occupyCell(chars.get(0));
						l.pressCell(c(5, 3));
						if (leave) l.pressCell(c(7, 3));
						l.pressCell(c(3, 6));
						l.pressCell(c(5, 6));
						l.pressCell(c(3, 3));
						snap.take("pressed");
						if (leave) {
							Level.beforeTransition();
							snap.take("left the floor");
						} else {
							Dungeon.hero.buff(Swiftthistle.TimeBubble.class).processTime(8f);
							snap.take("ran out");
							// the actor triggerPresses adds, acted as the actor loop would
							Method act = Actor.class.getDeclaredMethod("act");
							act.setAccessible(true);
							for (Actor a : Actor.all().toArray(new Actor[0])) {
								if (a.getClass().isAnonymousClass()) act.invoke(a);
							}
							snap.take("presses triggered");
						}
					});
		}
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("blobs-profile");
		int code = 0;
		try {
			new HeadlessApplication(new ApplicationAdapter() {
			}, new HeadlessApplicationConfiguration());
			Game.version = "4.0.3";
			Game.versionCode = 932;
			String base = profile.toAbsolutePath().toString().replace('\\', '/') + "/";
			SPDSettings.set(new HeadlessPreferences(Gdx.files.absolute(base + SPDSettings.DEFAULT_PREFS_FILE)));
			FileUtils.setDefaultFileProperties(Files.FileType.Absolute, base);
			SPDSettings.language(Languages.ENGLISH);
			Messages.setup(Languages.ENGLISH);
			Dungeon.depth = 3;

			evolveCases();
			plantCases();
			bundleCases();
			infoCases();
			buffCases();
			cellsCases();

			OutputStream out = System.out;
			out.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			out.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}
}
