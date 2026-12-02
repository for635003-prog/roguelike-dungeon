import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.Rankings;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Gnoll;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Snake;
import com.shatteredpixel.shatteredpixeldungeon.items.EnergyCrystal;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.WarriorArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Brimstone;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.AlchemistsToolkit;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact;
import com.shatteredpixel.shatteredpixeldungeon.items.food.MysteryMeat;
import com.shatteredpixel.shatteredpixeldungeon.items.food.StewedMeat;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfStrength;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfShielding;
import com.shatteredpixel.shatteredpixeldungeon.items.remains.BrokenHilt;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLivingEarth;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blazing;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MagesStaff;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.journal.Bestiary;
import com.shatteredpixel.shatteredpixeldungeon.journal.Catalog;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.WornDartTrap;
import com.shatteredpixel.shatteredpixeldungeon.plants.Fadeleaf;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.scenes.AlchemyScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.GameScene;
import com.shatteredpixel.shatteredpixeldungeon.scenes.SurfaceScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.HeroSprite;
import com.shatteredpixel.shatteredpixeldungeon.ui.BadgesGrid;
import com.shatteredpixel.shatteredpixeldungeon.ui.BadgesList;
import com.shatteredpixel.shatteredpixeldungeon.ui.CustomNoteButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.IconButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.Icons;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.shatteredpixel.shatteredpixeldungeon.ui.changelist.WndChanges;
import com.shatteredpixel.shatteredpixeldungeon.ui.changelist.WndChangesTabbed;
import com.shatteredpixel.shatteredpixeldungeon.utils.Holiday;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndDailies;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndEnergizeItem;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoItem;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndJournal;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.ui.Component;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.time.ZoneOffset;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Map;
import java.util.TimeZone;

// The cases UiRestOracle prints (see its header), under each screen. Rebuilt in the same order by
// tests/spec/ui_rest.spec.luau. The world is WindowsACases.newGame(): a warrior's new game (seed 1)
// with items in the backpack and floor 1, then for each screen:
// - the change windows (WndChanges, WndChangesTabbed and its second tab);
// - the badge list and grid for this run and overall, from a profile with set badges;
// - WndJournal on each of its five tabs, the catalog on each of its four pages and the alchemy
//   guide on each of its nine pages (QuickRecipe's rows), with a few notes, found pages and, in
//   the catalogs and the bestiary, a small fixed set of entries in place of the original's lists
//   (both sides clear the lists and get the same few, which keeps the dumps short);
// - CustomNoteButton's windows (note type, depth, item type) and a CustomNoteWindow;
// - WndEnergizeItem for a stack and a single item; WndDailies with no, a latest and a replayed daily;
// - AlchemyScene empty, with three seeds put in, and with the split guide on wide screens;
// - SurfaceScene by day and by night (the default time zone set so the local hour is 12 or 23),
//   with a seeded generator, the night one with an earth guardian and a grave.
// Last on each screen, as a scene's create resets the cameras the windows use. After the last
// screen, the energy bookkeeping ("B" lines, with the alchemy scene's tree after each step): mystery
// meat cooked by AlchemyScene.combine (and craftItem) alone, again from its last ingredients, and
// with an Alchemist's Toolkit's energy spent first; then WndEnergizeItem.energizeOne and
// energizeAll on a stack of healing potions inside the alchemy scene and outside it.
public class UiRestCases {

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static void dump(String label, Gizmo g) {
		UiCoreOracle.dump(label, g);
	}

	static final int[][] SCREENS = {
			{360, 640, 1, 0},
			{640, 360, 1, 0},
			{1280, 720, 1, 0},
			{1920, 1080, 1, 0},
	};

	static final String WRAP = WindowsACases.WRAP;

	static void run() throws Exception {
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			clear();
			Dungeon.challenges = 0;
			WindowsAOracle.noScenes();
			WindowsACases.newGame();
			PixelScene scene = new PixelScene();
			scene.create();
			WindowsAOracle.scenes(scene);
			p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + PixelScene.defaultZoom + " "
					+ PixelScene.landscape());
			changes();
			badges();
			journal();
			notes();
			energize();
			dailies();
			alchemy(s[0]);
			surface();
			clear();
			if (s[0] == 1920) {
				bookkeeping(scene);
				itemWindows(scene);
				guessWindow(scene);
			}
		}
	}

	// ---------------- helpers ----------------

	static void clear() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	static void setStatic(Class<?> k, String name, Object v) throws Exception {
		Field f = k.getDeclaredField(name);
		f.setAccessible(true);
		f.set(null, v);
	}

	static Object call(Object o, String name, Class<?>[] types, Object... args) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Method m = k.getDeclaredMethod(name, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				// up
			}
		}
		throw new RuntimeException("no method " + name);
	}

	// the newest window a group holds, taken out of it
	static Window popLast(Group g) {
		Window w = null;
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof Window) w = (Window) m;
		}
		if (w != null) g.remove(w);
		return w;
	}

	// a component in a window of its size (a ScrollPane lays out through its parent's camera)
	static void dumpComponent(String label, Component c, int w, int h) {
		Window wnd = new Window();
		wnd.resize(w, h);
		wnd.add(c);
		c.setRect(0, 0, w, h);
		dump(label, wnd);
		wnd.destroy();
	}

	// ---------------- the change windows ----------------

	static void changes() {
		Window w = new WndChanges(Icons.get(Icons.INFO), "A change", WRAP);
		dump("changes", w);
		w.destroy();
		clear();
		WndChangesTabbed t = new WndChangesTabbed(Icons.get(Icons.INFO), "Tabbed changes", WRAP, "Short.",
				WRAP + " " + WRAP + " " + WRAP);
		dump("changes tabbed", t);
		t.select(1);
		dump("changes tabbed 2", t);
		t.destroy();
		clear();
	}

	// ---------------- badges ----------------

	static final String[] LOCAL_BADGES = {"MONSTERS_SLAIN_1", "MONSTERS_SLAIN_2", "GOLD_COLLECTED_1",
			"ITEM_LEVEL_1", "LEVEL_REACHED_1", "FOOD_EATEN_1"};
	static final String[] GLOBAL_BADGES = {"MONSTERS_SLAIN_1", "MONSTERS_SLAIN_2", "GOLD_COLLECTED_1",
			"ITEM_LEVEL_1", "LEVEL_REACHED_1", "FOOD_EATEN_1", "STRENGTH_ATTAINED_1", "BOSS_SLAIN_1",
			"DEATH_FROM_FIRE", "GAMES_PLAYED_1", "CATALOG_ONE_EQUIPMENT", "RESEARCHER_1"};

	static void badges() throws Exception {
		Bundle global = new Bundle();
		global.put("badges", GLOBAL_BADGES);
		FileUtils.bundleToFile(Badges.BADGES_FILE, global);
		Badges.unload();
		Badges.loadGlobal();
		Bundle local = new Bundle();
		local.put("badges", LOCAL_BADGES);
		Badges.loadLocal(local);

		dumpComponent("badges list local", new BadgesList(false), 115, 144);
		dumpComponent("badges list global", new BadgesList(true), 126, 180);
		dumpComponent("badges grid local", new BadgesGrid(false), 115, 144);
		dumpComponent("badges grid global", new BadgesGrid(true), 126, 180);
		clear();
	}

	// ---------------- the journal ----------------

	@SuppressWarnings("unchecked")
	static void emptyCatalogs() {
		for (Catalog c : Catalog.values()) {
			((Map<Class<?>, ?>) UiCoreOracle.get(c, "seen")).clear();
			((Map<Class<?>, ?>) UiCoreOracle.get(c, "useCount")).clear();
		}
		for (Bestiary b : Bestiary.values()) {
			((Map<Class<?>, ?>) UiCoreOracle.get(b, "seen")).clear();
			((Map<Class<?>, ?>) UiCoreOracle.get(b, "encounterCount")).clear();
		}
	}

	static void addItems(Catalog c, Class<?>... items) throws Exception {
		call(c, "addItems", new Class<?>[]{Class[].class}, (Object) items);
	}

	static void addEntities(Bestiary b, Class<?>... classes) throws Exception {
		call(b, "addEntities", new Class<?>[]{Class[].class}, (Object) classes);
	}

	static void journalWorld() throws Exception {
		emptyCatalogs();
		addItems(Catalog.MELEE_WEAPONS, Dagger.class, WornShortsword.class, MagesStaff.class);
		addItems(Catalog.ARMOR, LeatherArmor.class, WarriorArmor.class);
		addItems(Catalog.ENCHANTMENTS, Blazing.class);
		addItems(Catalog.GLYPHS, Brimstone.class);
		addItems(Catalog.RINGS, RingOfAccuracy.class);
		addItems(Catalog.POTIONS, PotionOfHealing.class, PotionOfStrength.class);
		addItems(Catalog.EXOTIC_POTIONS, PotionOfShielding.class);
		addItems(Catalog.SCROLLS, ScrollOfUpgrade.class);
		addItems(Catalog.MISC_CONSUMABLES, Gold.class, EnergyCrystal.class);
		for (Class<?> c : new Class<?>[]{Dagger.class, MagesStaff.class, LeatherArmor.class, WarriorArmor.class,
				Blazing.class, PotionOfHealing.class, RingOfAccuracy.class, Gold.class}) {
			Catalog.setSeen(c);
		}
		Catalog.countUses(Dagger.class, 3);
		Catalog.countUses(PotionOfHealing.class, 2);
		Catalog.countUses(Gold.class, 57);

		addEntities(Bestiary.REGIONAL, Rat.class, Snake.class, Gnoll.class);
		addEntities(Bestiary.TRAP, WornDartTrap.class);
		addEntities(Bestiary.PLANT, Sungrass.class);
		Bestiary.setSeen(Rat.class);
		Bestiary.countEncounter(Rat.class);
		Bestiary.countEncounter(Rat.class);
		Bestiary.countEncounter(Rat.class);
		Bestiary.setSeen(WornDartTrap.class);
		Bestiary.setSeen(Sungrass.class);
		Bestiary.countEncounter(Sungrass.class);
		Bestiary.countEncounter(Sungrass.class);

		for (int i = 0; i < 3; i++) Document.ADVENTURERS_GUIDE.findPage(i);
		Document.ADVENTURERS_GUIDE.readPage(0);
		for (int i = 0; i < 9; i++) Document.ALCHEMY_GUIDE.findPage(i);
		Document.SEWERS_GUARD.findPage(0);

		Notes.add(new Notes.CustomRecord("A custom note", "Its text."));
		Notes.add(new Notes.CustomRecord(2, "On floor two", ""));
		Notes.add(Notes.Landmark.ALCHEMY, 1);
		Statistics.deepestFloor = 3;
	}

	static void journal(String label) throws Exception {
		// Pasty's look (the food guide page) follows the holiday of the day: none, as the port's
		// spec runner pins the day (a scene's create may clear the cache)
		setStatic(Holiday.class, "cached", Holiday.NONE);
		setStatic(WndJournal.class, "INSTANCE", null);
		WndJournal w = new WndJournal();
		dump(label, w);
		w.destroy();
		setStatic(WndJournal.class, "INSTANCE", null);
		clear();
	}

	static void journal() throws Exception {
		journalWorld();
		for (int i = 0; i < 5; i++) {
			WndJournal.last_index = i;
			journal("journal " + i);
		}
		WndJournal.last_index = 3;
		for (int k = 0; k < 4; k++) {
			WndJournal.CatalogTab.currentItemIdx = k;
			journal("journal catalog " + k);
		}
		WndJournal.CatalogTab.currentItemIdx = 0;
		WndJournal.last_index = 2;
		for (int k = 0; k < 9; k++) {
			WndJournal.AlchemyTab.currentPageIdx = k;
			journal("journal alchemy " + k);
		}
		WndJournal.AlchemyTab.currentPageIdx = 0;
		WndJournal.last_index = 4;
		WndJournal.BadgesTab.global = true;
		journal("journal badges global");
		WndJournal.BadgesTab.global = false;
		WndJournal.last_index = 0;
	}

	// ---------------- custom notes ----------------

	static void notes() throws Exception {
		Group gs = WindowsAOracle.gameScene;
		CustomNoteButton btn = new CustomNoteButton();
		call(btn, "onClick", new Class<?>[]{});
		Window select = popLast(gs);
		dump("note select", select);
		call(select, "onSelect", new Class<?>[]{int.class}, 1);
		Window depth = popLast(gs);
		dump("note depth", depth);
		depth.destroy();
		call(select, "onSelect", new Class<?>[]{int.class}, 3);
		Window type = popLast(gs);
		dump("note type", type);
		type.destroy();
		select.onBackPressed();
		select.destroy();
		btn.destroy();
		Notes.CustomRecord rec = Notes.getRecords(Notes.CustomRecord.class).get(0);
		Window cw = new CustomNoteButton.CustomNoteWindow(rec, null);
		dump("note window", cw);
		cw.destroy();
		clear();
	}

	// ---------------- energizing ----------------

	static void energize() throws Exception {
		setStatic(WndInfoItem.class, "INSTANCE", null);
		Window w = new WndEnergizeItem(new PotionOfHealing().quantity(3), null);
		dump("energize stack", w);
		w.destroy();
		setStatic(WndInfoItem.class, "INSTANCE", null);
		w = new WndEnergizeItem(new Dagger(), null);
		dump("energize one", w);
		w.destroy();
		setStatic(WndInfoItem.class, "INSTANCE", null);
		clear();
	}

	// ---------------- dailies ----------------

	static void dailies() {
		Rankings r = Rankings.INSTANCE;
		r.dailyScoreHistory.clear();
		r.dailyScoreHistory.put(1764460800000L, 12345);
		r.dailyScoreHistory.put(1764547200000L, 678);
		r.dailyScoreHistory.put(1764547200000L - 5429503678976L, 9);
		r.latestDaily = null;
		r.latestDailyReplay = null;
		Window w = new WndDailies();
		dump("dailies", w);
		w.destroy();
		r.latestDaily = new Rankings.Record();
		w = new WndDailies();
		dump("dailies latest", w);
		w.destroy();
		r.latestDailyReplay = r.latestDaily;
		w = new WndDailies();
		dump("dailies replay", w);
		w.destroy();
		r.latestDaily = null;
		r.latestDailyReplay = null;
		r.dailyScoreHistory.clear();
		clear();
	}

	// ---------------- the alchemy scene ----------------

	static void alchemy(int width) throws Exception {
		setStatic(AlchemyScene.class, "splitAlchGuide", false);
		Dungeon.hero.belongings.backpack.items.add(new Fadeleaf.Seed());
		AlchemyScene a = new AlchemyScene();
		a.create();
		dump("alchemy", a);
		ArrayList<Item> seeds = new ArrayList<>(Arrays.asList(new Sungrass.Seed().quantity(2), new Fadeleaf.Seed()));
		a.populate(seeds, Dungeon.hero.belongings);
		dump("alchemy seeds", a);
		a.destroy();
		clear();
		if (width >= 1280) {
			setStatic(AlchemyScene.class, "splitAlchGuide", true);
			a = new AlchemyScene();
			a.create();
			dump("alchemy split", a);
			a.destroy();
			setStatic(AlchemyScene.class, "splitAlchGuide", false);
			clear();
		}
	}

	// ---------------- the surface ----------------

	static void surface() throws Exception {
		TimeZone orig = TimeZone.getDefault();
		Class<?> cloud = Class.forName("com.shatteredpixel.shatteredpixeldungeon.scenes.SurfaceScene$Cloud");
		for (int hour : new int[]{12, 23}) {
			int off = hour - ZonedDateTime.now(ZoneOffset.UTC).getHour();
			if (off > 14) off -= 24;
			if (off < -12) off += 24;
			TimeZone.setDefault(TimeZone.getTimeZone(ZoneOffset.ofHours(off)));
			Item earth = null, hilt = null;
			if (hour == 23) {
				earth = new WandOfLivingEarth().upgrade(3);
				hilt = new BrokenHilt();
				Dungeon.hero.belongings.backpack.items.add(earth);
				Dungeon.hero.belongings.backpack.items.add(hilt);
			}
			setStatic(cloud, "lastIndex", -1);
			Random.pushGenerator(7);
			SurfaceScene s = new SurfaceScene();
			s.create();
			dump("surface " + hour, s);
			s.destroy();
			Random.popGenerator();
			if (earth != null) {
				Dungeon.hero.belongings.backpack.items.remove(earth);
				Dungeon.hero.belongings.backpack.items.remove(hilt);
			}
			clear();
		}
		TimeZone.setDefault(orig);
	}

	// ---------------- the energy bookkeeping ----------------

	static Object getStatic(Class<?> k, String name) throws Exception {
		Field f = k.getDeclaredField(name);
		f.setAccessible(true);
		return f.get(null);
	}

	static Item healing = null;

	static int qty(Class<? extends Item> c) {
		Item i = Dungeon.hero.belongings.getItem(c);
		return i == null ? 0 : i.quantity();
	}

	@SuppressWarnings("unchecked")
	static void bk(String label, AlchemyScene a) throws Exception {
		AlchemistsToolkit toolkit = (AlchemistsToolkit) getStatic(AlchemyScene.class, "toolkit");
		StringBuilder last = new StringBuilder();
		for (Item i : (ArrayList<Item>) getStatic(AlchemyScene.class, "lastIngredients")) {
			last.append(i.name().replace(' ', '_')).append('*').append(i.quantity()).append(',');
		}
		Hero hero = Dungeon.hero;
		p("B " + label + " energy " + Dungeon.energy + " uses " + Catalog.useCount(EnergyCrystal.class)
				+ " crafted " + Statistics.itemsCrafted
				+ " charge " + (toolkit == null ? -1 : toolkit.availableEnergy())
				+ " repeat " + (a == null ? "-" : ((IconButton) UiCoreOracle.get(a, "repeat")).active)
				+ " cancel " + (a == null ? "-" : ((IconButton) UiCoreOracle.get(a, "cancel")).active)
				+ " last " + (last.length() == 0 ? "-" : last)
				+ " meat " + qty(MysteryMeat.class) + " stewed " + qty(StewedMeat.class)
				+ " healing " + (healing == null ? "-" : String.valueOf(healing.quantity()))
				+ " cooldown " + hero.cooldown());
	}

	// AlchemyScene.combine and craftItem (cooking mystery meat, alone and with the toolkit's energy)
	// and WndEnergizeItem.energizeOne and energizeAll inside the alchemy scene and outside it
	static void bookkeeping(PixelScene scene) throws Exception {
		Hero hero = Dungeon.hero;
		ArrayList<Item> pack = hero.belongings.backpack.items;
		setStatic(AlchemyScene.class, "splitAlchGuide", false);
		Dungeon.energy = 3;
		pack.add(new MysteryMeat().quantity(2));
		AlchemyScene a = new AlchemyScene();
		a.create();
		WindowsAOracle.set(Game.class, Game.instance, "scene", a);
		bk("start", a);
		a.populate(new ArrayList<>(Arrays.asList(new MysteryMeat())), hero.belongings);
		call(a, "combine", new Class<?>[]{int.class}, 0);
		bk("one meat", a);
		dump("bookkeeping one meat", a);
		a.populate((ArrayList<Item>) new ArrayList<>((ArrayList<Item>) getStatic(AlchemyScene.class, "lastIngredients")),
				hero.belongings);
		call(a, "combine", new Class<?>[]{int.class}, 0);
		bk("again", a);
		call(a, "combine", new Class<?>[]{int.class}, 0);
		bk("empty", a);
		a.destroy();
		clear();

		AlchemistsToolkit toolkit = new AlchemistsToolkit();
		WindowsAOracle.set(Artifact.class, toolkit, "charge", 1);
		AlchemyScene.assignToolkit(toolkit);
		Dungeon.energy = 1;
		pack.add(new MysteryMeat().quantity(2));
		a = new AlchemyScene();
		a.create();
		WindowsAOracle.set(Game.class, Game.instance, "scene", a);
		a.populate(new ArrayList<>(Arrays.asList(new MysteryMeat().quantity(2))), hero.belongings);
		bk("toolkit start", a);
		// the third item crafted earns the first crafting badge, whose banner PixelScene.showBadge
		// posts to the render thread: it runs at once here (Gdx.app.postRunnable), so the banner is
		// in the dumps whenever the headless loop would have got to it
		final com.badlogic.gdx.Application app = com.badlogic.gdx.Gdx.app;
		com.badlogic.gdx.Gdx.app = (com.badlogic.gdx.Application) java.lang.reflect.Proxy.newProxyInstance(
				com.badlogic.gdx.Application.class.getClassLoader(), new Class<?>[]{com.badlogic.gdx.Application.class},
				(proxy, m, args) -> {
					if (m.getName().equals("postRunnable")) {
						((Runnable) args[0]).run();
						return null;
					}
					return m.invoke(app, args);
				});
		try {
			call(a, "combine", new Class<?>[]{int.class}, 0);
		} finally {
			com.badlogic.gdx.Gdx.app = app;
		}
		bk("toolkit", a);
		dump("bookkeeping toolkit", a);
		AlchemyScene.clearToolkit();

		healing = new PotionOfHealing().quantity(3);
		pack.add(healing);
		WndEnergizeItem.energizeOne(healing);
		bk("energize one", a);
		WndEnergizeItem.energizeAll(healing);
		bk("energize all", a);
		dump("bookkeeping energized", a);
		a.destroy();
		clear();

		// outside the alchemy scene: no GameScene (its toolbar would take the crystal), and the
		// hero's sprite hidden (its floating text needs a GameScene too)
		WindowsAOracle.set(Game.class, Game.instance, "scene", scene);
		WindowsAOracle.noScenes();
		hero.sprite = new HeroSprite();
		hero.sprite.visible = false;
		healing = new PotionOfHealing().quantity(3);
		pack.add(healing);
		bk("outside start", null);
		WndEnergizeItem.energizeOne(healing);
		bk("outside one", null);
		p("B outside identified " + healing.isIdentified());
		WndEnergizeItem.energizeAll(healing);
		bk("outside all", null);
		hero.sprite = null;
		healing = null;
		WindowsAOracle.set(GameScene.class, null, "scene", WindowsAOracle.gameScene);
		clear();
	}

	// ---------------- the items' own windows ----------------

	static String packNames() {
		StringBuilder b = new StringBuilder();
		for (Item i : Dungeon.hero.belongings.backpack.items) {
			if (b.length() > 0) b.append(',');
			b.append(i.getClass().getSimpleName()).append('*').append(i.quantity());
		}
		return b.toString();
	}

	static com.shatteredpixel.shatteredpixeldungeon.ui.RedButton redButton(Group g, int n) {
		int k = 0;
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof com.shatteredpixel.shatteredpixeldungeon.ui.RedButton) {
				if (k == n) return (com.shatteredpixel.shatteredpixeldungeon.ui.RedButton) m;
				k++;
			}
		}
		throw new RuntimeException("no button " + n);
	}

	static com.shatteredpixel.shatteredpixeldungeon.ui.ItemButton itemButton(Group g, int n) {
		int k = 0;
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof com.shatteredpixel.shatteredpixeldungeon.ui.ItemButton) {
				if (k == n) return (com.shatteredpixel.shatteredpixeldungeon.ui.ItemButton) m;
				k++;
			}
		}
		throw new RuntimeException("no item button " + n);
	}

	// TrinketCatalyst.WndTrinket and its RewardWindow, StoneOfAugmentation.WndAugment and
	// DriedRose.WndGhostHero ("X" lines and their trees): what each shows, what it rolls, and what a
	// confirm and a slot click do to the hero's pack. An augment is not picked: ScrollOfUpgrade's
	// effect asks GameScene for an emitter, and there is no GameScene here
	static void itemWindows(PixelScene scene) throws Exception {
		Hero hero = Dungeon.hero;
		ArrayList<Item> pack = hero.belongings.backpack.items;
		setStatic(Item.class, "curUser", hero);
		// no GameScene, as after the bookkeeping: GameScene.pickUp does nothing without one
		WindowsAOracle.noScenes();
		hero.sprite = new HeroSprite();
		hero.sprite.visible = false;
		scene.add(hero.sprite);

		// the catalyst's window: four trinkets rolled under a seed, the reward window of the third
		com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst cata =
				new com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst();
		pack.add(cata);
		Statistics.itemsCrafted = 0;
		com.watabou.utils.Random.pushGenerator(31);
		com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst.WndTrinket wt =
				new com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst.WndTrinket(cata);
		int next = com.watabou.utils.Random.Int();
		com.watabou.utils.Random.popGenerator();
		scene.addToFront(wt);
		dump("trinket window", wt);
		StringBuilder rolled = new StringBuilder();
		for (Object t : (ArrayList<?>) UiCoreOracle.get(cata, "rolledTrinkets")) {
			rolled.append(' ').append(t.getClass().getSimpleName());
		}
		p("X trinkets" + rolled + " next " + next);
		call(itemButton(wt, 2), "onClick", new Class<?>[]{});
		Window rw = popLast(scene);
		dump("trinket reward", rw);
		scene.addToFront(rw);
		call(redButton(rw, 0), "onClick", new Class<?>[]{});
		p("X trinket confirm pack " + packNames() + " crafted " + Statistics.itemsCrafted + " shown "
				+ (wt.parent != null) + " " + (rw.parent != null));
		clear();

		// the augmentation window for a weapon with the speed augment, then the damage one picked
		com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation stone =
				new com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation();
		pack.add(stone);
		setStatic(Item.class, "curItem", stone);
		com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword sword =
				new com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword();
		sword.augment = com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon.Augment.SPEED;
		com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation.WndAugment wa = stone.new WndAugment(sword);
		scene.addToFront(wa);
		dump("augment weapon", wa);
		wa.hide();
		com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor leather =
				new com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor();
		com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfAugmentation.WndAugment wb = stone.new WndAugment(leather);
		scene.addToFront(wb);
		dump("augment armor", wb);
		wb.hide();
		clear();

		// the ghost's equipment: empty, then with a weapon and an armor; a click takes the weapon back
		com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose rose =
				new com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose();
		Class<?> ghostWnd = Class.forName("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose$WndGhostHero");
		java.lang.reflect.Constructor<?> make = ghostWnd.getDeclaredConstructor(
				com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose.class);
		make.setAccessible(true);
		Window wg = (Window) make.newInstance(rose);
		scene.addToFront(wg);
		dump("ghost empty", wg);
		wg.hide();
		WindowsAOracle.set(com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose.class, rose, "weapon",
				new com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Quarterstaff());
		WindowsAOracle.set(com.shatteredpixel.shatteredpixeldungeon.items.artifacts.DriedRose.class, rose, "armor",
				new com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor());
		Window wh = (Window) make.newInstance(rose);
		scene.addToFront(wh);
		dump("ghost equipped", wh);
		call(itemButton(wh, 0), "onClick", new Class<?>[]{});
		p("X ghost weapon " + (UiCoreOracle.get(rose, "weapon") == null) + " pack " + packNames());
		dump("ghost taken back", wh);
		wh.hide();
		clear();
	}

	// StoneOfIntuition.WndGuess for a ring when every other ring is known: its one class button, a
	// pick that shows the guess button, and the guess
	static void guessWindow(PixelScene scene) throws Exception {
		Hero hero = Dungeon.hero;
		setStatic(Item.class, "curUser", hero);
		com.watabou.utils.Random.pushGenerator(5);
		com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring.initGems();
		com.watabou.utils.Random.popGenerator();
		for (Class<?> c : com.shatteredpixel.shatteredpixeldungeon.items.Generator.Category.RING.classes) {
			if (c != com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfMight.class) {
				((com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring) c.getDeclaredConstructor().newInstance()).setKnown();
			}
		}
		com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition stone =
				new com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition();
		hero.belongings.backpack.items.add(stone);
		setStatic(Item.class, "curItem", stone);
		com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfMight ring =
				new com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfMight();
		com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition.WndGuess wg = stone.new WndGuess(ring);
		scene.addToFront(wg);
		dump("guess ring", wg);
		for (Gizmo m : UiCoreOracle.members(wg)) {
			if (m instanceof com.shatteredpixel.shatteredpixeldungeon.ui.IconButton
					&& !(m instanceof com.shatteredpixel.shatteredpixeldungeon.ui.RedButton)) {
				call(m, "onClick", new Class<?>[]{});
				break;
			}
		}
		dump("guess picked", wg);
		call(redButton(wg, 0), "onClick", new Class<?>[]{});
		p("X guess known " + ring.isKnown() + " tracker "
				+ (hero.buff(com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition.IntuitionUseTracker.class) != null)
				+ " pack " + packNames() + " shown " + (wg.parent != null));
		com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring.clearGems();
		clear();
	}
}
