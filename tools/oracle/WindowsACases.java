import com.badlogic.gdx.Input;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.PlateArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.Bag;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.VelvetPouch;
import com.shatteredpixel.shatteredpixeldungeon.items.journal.Guidebook;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.journal.Journal;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.ItemSpriteSheet;
import com.shatteredpixel.shatteredpixeldungeon.ui.Icons;
import com.shatteredpixel.shatteredpixeldungeon.ui.InventorySlot;
import com.shatteredpixel.shatteredpixeldungeon.ui.RedButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.shatteredpixel.shatteredpixeldungeon.windows.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Combo;
import com.shatteredpixel.shatteredpixeldungeon.journal.Document;
import com.shatteredpixel.shatteredpixeldungeon.ui.CheckBox;
import com.shatteredpixel.shatteredpixeldungeon.items.TengusMask;
import com.shatteredpixel.shatteredpixeldungeon.SPDAction;
import com.watabou.input.KeyBindings;
import com.shatteredpixel.shatteredpixeldungeon.ui.IconButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.ScrollingListPane;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob;
import com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ToxicGas;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.Trap;
import com.shatteredpixel.shatteredpixeldungeon.levels.traps.WornDartTrap;
import com.shatteredpixel.shatteredpixeldungeon.plants.Plant;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTerrainTilemap;
import com.shatteredpixel.shatteredpixeldungeon.tiles.DungeonTileSheet;
import com.shatteredpixel.shatteredpixeldungeon.tiles.TerrainFeaturesTilemap;
import com.watabou.input.GameAction;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;

import java.util.ArrayList;
import java.util.LinkedHashMap;

// The cases WindowsAOracle prints (see its header), under each screen. Rebuilt in the same order by
// tests/spec/windows_a.spec.luau.
public class WindowsACases {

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
			{1920, 1080, 1, 2},
	};

	static final String WRAP = "The quick brown fox jumps over the lazy dog. _Highlighted words_ and "
			+ "**bold ones** (in parentheses) end here.";

	static final long SEED = 1;

	// an item whose actions print what a button sent
	public static class TestItem extends Item {
		{
			image = ItemSpriteSheet.DAGGER;
			defaultAction = "EXTRA";
		}

		@Override
		public ArrayList<String> actions(Hero hero) {
			ArrayList<String> a = super.actions(hero);
			a.add("EXTRA");
			return a;
		}

		@Override
		public String actionName(String action, Hero hero) {
			return action.equals("EXTRA") ? "An extra action" : super.actionName(action, hero);
		}

		@Override
		public void execute(Hero hero, String action) {
			p("E execute " + action);
		}

		@Override
		public String name() {
			return "Test item";
		}

		@Override
		public String desc() {
			return "A test item. " + WRAP;
		}
	}

	public static class TestSelector extends WndBag.ItemSelector {
		Class<? extends Bag> bag;

		TestSelector(Class<? extends Bag> bag) {
			this.bag = bag;
		}

		@Override
		public String textPrompt() {
			return "Choose a weapon";
		}

		@Override
		public Class<? extends Bag> preferredBag() {
			return bag;
		}

		@Override
		public boolean itemSelectable(Item item) {
			return item instanceof Weapon || item instanceof TestItem;
		}

		@Override
		public void onSelect(Item item) {
			p("E onSelect " + (item == null ? "null" : item.getClass().getSimpleName()));
		}
	}

	// a new game for a warrior, as HeroOracle starts one, with some items added to the backpack
	static Hero newGame() {
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		GamesInProgress.randomizedClass = false;
		GamesInProgress.curSlot = 1;
		Badges.loadGlobal();
		Journal.loadGlobal();
		Dungeon.hero = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Dungeon.customSeedText = "";
		Dungeon.seed = SEED;
		Actor.fixTime();
		Mob.clearHeldAllies();
		Dungeon.init();
		Hero hero = Dungeon.hero;
		Bag pack = hero.belongings.backpack;
		pack.items.add(new Dagger().identify().upgrade(2));
		pack.items.add(new PotionOfHealing().quantity(2));
		pack.items.add(new ScrollOfUpgrade().quantity(2));
		pack.items.add(new WandOfMagicMissile());
		pack.items.add(new RingOfAccuracy());
		LeatherArmor cursed = new LeatherArmor();
		cursed.cursed = cursed.cursedKnown = true;
		pack.items.add(cursed);
		pack.items.add(new ThrowingKnife().quantity(3));
		pack.items.add(new TestItem());
		VelvetPouch pouch = hero.belongings.getItem(VelvetPouch.class);
		pouch.items.add(new Sungrass.Seed().quantity(2));
		Dungeon.gold = 57;
		Dungeon.energy = 0;

		// floor 1 of the seed, with the tilemaps WndInfoCell, WndInfoTrap and WndInfoPlant draw from
		Dungeon.level = Dungeon.newLevel();
		DungeonTileSheet.setupVariance(Dungeon.level.map.length, Dungeon.seedCurDepth());
		new DungeonTerrainTilemap();
		new TerrainFeaturesTilemap(Dungeon.level.plants, Dungeon.level.traps);
		return hero;
	}

	static void run() throws Exception {
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			PointerEvent.clearListeners();
			KeyEvent.clearListeners();
			Dungeon.challenges = 0;
			WindowsAOracle.noScenes();
			newGame();
			PixelScene scene = new PixelScene();
			scene.create();
			WindowsAOracle.scenes(scene);
			p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + PixelScene.defaultZoom + " "
					+ PixelScene.landscape());
			messages();
			infoItem();
			useItem();
			bag();
			quickBag();
			game();
			story();
			tabbed();
			upgrade();
			infoCell();
			infoTrapPlant();
			infoTalent();
			infoSubclass();
			heroWindow();
			more();
			settings();
			choose();
			hud();
			PointerEvent.clearListeners();
			KeyEvent.clearListeners();
		}
	}

	static void close(Window w) {
		if (w.parent != null) w.hide();
	}

	static void clear() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	// the RedButtons among a window's members, in member order
	static ArrayList<RedButton> buttons(Group g) {
		ArrayList<RedButton> out = new ArrayList<>();
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof RedButton) out.add((RedButton) m);
		}
		return out;
	}

	static ArrayList<InventorySlot> slots(Group g) {
		ArrayList<InventorySlot> out = new ArrayList<>();
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof InventorySlot) out.add((InventorySlot) m);
		}
		return out;
	}

	static void messages() {
		dump("titled", new WndTitledMessage(Icons.get(Icons.INFO), "A title", WRAP));
		clear();
		dump("titled long", new WndTitledMessage(Icons.get(Icons.WARNING), "A long title for a long message",
				WRAP + "\n\n" + WRAP + " " + WRAP + "\n" + WRAP + " " + WRAP + " " + WRAP + "\n\n" + WRAP));
		clear();
		dump("titled bar", new WndTitledMessage(new IconTitle(new Dagger()), Messages.get(Dagger.class, "desc")));
		clear();
		dump("error", new WndError("Something failed. " + WRAP));
		clear();
	}

	static void infoItem() {
		Hero hero = Dungeon.hero;
		for (Item i : new Item[]{hero.belongings.weapon, hero.belongings.armor, new Dagger(),
				new Dagger().identify().upgrade(2), new LeatherArmor().identify().degrade(), new PotionOfHealing(),
				new WandOfMagicMissile(), new Gold(30), new PlateArmor()}) {
			WndInfoItem w = new WndInfoItem(i);
			dump("infoitem " + i.getClass().getSimpleName(), w);
		}
		clear();
		WndInfoItem first = new WndInfoItem(new Dagger());
		scene().addToFront(first);
		new WndInfoItem(new Gold(1));
		p("E infoitem replaced " + (first.parent != null ? 1 : 0));
		clear();

		Heap heap = new Heap();
		heap.drop(new Dagger());
		heap.drop(new Gold(30));
		dump("infoitem heap", new WndInfoItem(heap));
		Heap chest = new Heap();
		chest.type = Heap.Type.CHEST;
		chest.drop(new Dagger());
		dump("infoitem chest", new WndInfoItem(chest));
		clear();
	}

	static Group scene() {
		return WindowsAOracle.scene;
	}

	static void useItem() {
		Hero hero = Dungeon.hero;
		dump("useitem weapon", new WndUseItem(null, hero.belongings.weapon));
		clear();
		Item potion = hero.belongings.getItem(PotionOfHealing.class);
		dump("useitem potion", new WndUseItem(null, potion));
		clear();
		dump("useitem outside", new WndUseItem(null, new Dagger()));
		clear();
		Item test = hero.belongings.getItem(TestItem.class);
		WndUseItem w = new WndUseItem(null, test);
		dump("useitem test", w);
		int n = buttons(w).size();
		clear();
		for (int b = 0; b < n; b++) {
			WndBag owner = new WndBag(hero.belongings.backpack);
			scene().addToFront(owner);
			w = new WndUseItem(b == 0 ? null : owner, test);
			scene().addToFront(w);
			UiCoreOracle.tapCenter(buttons(w).get(b));
			p("E owner " + (owner.parent != null ? 1 : 0));
			WindowsAOracle.after("useitem button " + b, w);
			clear();
		}
	}

	static void bag() {
		Hero hero = Dungeon.hero;
		WndBag w = new WndBag(hero.belongings.backpack);
		dump("bag", w);
		clear();
		w = new WndBag(hero.belongings.getItem(VelvetPouch.class));
		dump("bag pouch", w);
		clear();
		Dungeon.energy = 5;
		Dungeon.gold = 1234;
		w = new WndBag(hero.belongings.backpack, new TestSelector(null));
		dump("bag selector", w);
		clear();
		Dungeon.energy = 0;
		Dungeon.gold = 57;

		p("E getbag " + WndBag.getBag(new TestSelector(VelvetPouch.class)).getSelector().preferredBag().getSimpleName());
		clear();
		WndBag g = WndBag.getBag(new TestSelector(com.shatteredpixel.shatteredpixeldungeon.actors.hero.Belongings.Backpack.class));
		p("E getbag backpack " + UiCoreOracle.members(g).size());
		clear();
		g = WndBag.getBag(new TestSelector(null));
		p("E getbag last " + UiCoreOracle.members(g).size());
		clear();

		// a slot with a selector: onSelect and the window hidden
		w = new WndBag(hero.belongings.backpack, new TestSelector(null));
		scene().addToFront(w);
		UiCoreOracle.tapCenter(slots(w).get(0));
		WindowsAOracle.after("bag select", w);
		clear();
		// a disabled slot does nothing
		w = new WndBag(hero.belongings.backpack, new TestSelector(null));
		scene().addToFront(w);
		UiCoreOracle.tapCenter(slots(w).get(1));
		WindowsAOracle.after("bag disabled", w);
		close(w);
		clear();
		// no selector: the item's window opens on the scene
		w = new WndBag(hero.belongings.backpack);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(slots(w).get(7));
		WindowsAOracle.after("bag use", w);
		close(w);
		clear();
		// the pouch's tab: a new bag window on the scene
		w = new WndBag(hero.belongings.backpack);
		scene().addToFront(w);
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) UiCoreOracle.get(w, "selected"));
		WindowsAOracle.after("bag tab same", w);
		ArrayList<?> tabs = (ArrayList<?>) UiCoreOracle.get(w, "tabs");
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(1));
		WindowsAOracle.after("bag tab", w);
		clear();
		// the back key with a selector: onSelect(null)
		w = new WndBag(hero.belongings.backpack, new TestSelector(null));
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		WindowsAOracle.after("bag back", w);
		clear();
		// the inventory key closes it, the cycle key moves to the next tab
		w = new WndBag(hero.belongings.backpack);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.I);
		WindowsAOracle.after("bag inventory key", w);
		clear();
		w = new WndBag(hero.belongings.backpack);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.TAB);
		WindowsAOracle.after("bag cycle key", w);
		clear();
		// a long click with a selector: the item's info
		w = new WndBag(hero.belongings.backpack, new TestSelector(null));
		scene().addToFront(w);
		InventorySlot slot = slots(w).get(0);
		com.watabou.utils.Point sp = slot.camera().cameraToScreen(slot.centerX(), slot.centerY());
		PointerEvent.addPointerEvent(new PointerEvent(sp.x, sp.y, 0, PointerEvent.Type.DOWN, PointerEvent.LEFT));
		PointerEvent.processPointerEvents();
		Game.elapsed = 0.6f;
		slot.update();
		Game.elapsed = 0;
		PointerEvent.addPointerEvent(new PointerEvent(sp.x, sp.y, 0, PointerEvent.Type.UP, PointerEvent.LEFT));
		PointerEvent.processPointerEvents();
		WindowsAOracle.after("bag long click", w);
		close(w);
		clear();
	}

	static void quickBag() {
		Hero hero = Dungeon.hero;
		WndQuickBag q = new WndQuickBag(null);
		dump("quickbag", q);
		clear();
		q = new WndQuickBag(hero.belongings.getItem(VelvetPouch.class));
		dump("quickbag pouch", q);
		clear();
		q = new WndQuickBag(null);
		scene().addToFront(q);
		ArrayList<InventorySlot> s = slots(q);
		InventorySlot test = null;
		for (InventorySlot is : s) {
			if (is.item() instanceof TestItem) test = is;
		}
		UiCoreOracle.tapCenter(test);
		WindowsAOracle.after("quickbag use", q);
		clear();
	}

	static void game() {
		Hero hero = Dungeon.hero;
		dump("game", new WndGame());
		clear();
		Dungeon.challenges = 4;
		dump("game challenges", new WndGame());
		clear();
		Dungeon.challenges = 0;
		hero.HP = 0;
		WndGame w = new WndGame();
		dump("game dead", w);
		clear();
		for (int b = 1; b < 4; b++) {
			w = new WndGame();
			scene().addToFront(w);
			UiCoreOracle.tapCenter(buttons(w).get(b));
			p("E game slot " + GamesInProgress.curSlot + " " + GamesInProgress.selectedClass);
			WindowsAOracle.after("game button " + b, w);
			close(w);
			clear();
		}
		hero.HP = hero.HT;
		SPDSettings.intro(true);
		dump("game intro", new WndGame());
		SPDSettings.intro(false);
		clear();
	}

	static void story() {
		dump("story", new WndStory(Messages.get(Guidebook.class, "desc")));
		clear();
		WndStory w = new WndStory(Icons.get(Icons.STAIRS), "A story title", WRAP + "\n\n" + WRAP);
		dump("story icon", w);
		clear();
		w = new WndStory(Icons.get(Icons.STAIRS), "A story title", WRAP);
		w.setDelays(0.5f, 0.2f);
		scene().addToFront(w);
		dump("story delayed", w);
		float[] steps = {0.3f, 0.3f, 0.1f, 0.3f};
		for (float st : steps) {
			Game.elapsed = st;
			w.update();
			Game.elapsed = 0;
			int shown = UiCoreOracle.members(w).get(3).visible ? 1 : 0;
			UiCoreOracle.tap(PixelScene.uiCamera, 1, 1);
			p("E story step " + (w.parent != null ? 1 : 0) + " " + shown);
		}
		clear();
	}

	static class TestTabbed extends WndTabbed {
		TestTabbed() {
			super();
			resize(110, 60);
			add(new LabeledTab("First"));
			add(new LabeledTab("Second tab"));
			add(new IconTab(Icons.get(Icons.BACKPACK)));
			add(new IconTab(Icons.get(Icons.TALENT)));
			layoutTabs();
			select(1);
		}

		@Override
		protected void onClick(Tab tab) {
			p("E tab " + tabs.indexOf(tab));
			super.onClick(tab);
		}
	}

	static void tabbed() {
		TestTabbed w = new TestTabbed();
		dump("tabbed", w);
		scene().addToFront(w);
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) ((ArrayList<?>) UiCoreOracle.get(w, "tabs")).get(3));
		UiCoreOracle.key(Input.Keys.TAB);
		dump("tabbed clicked", w);
		w.resize(140, 30);
		dump("tabbed resized", w);
		close(w);
		clear();
	}

	static void upgrade() {
		Hero hero = Dungeon.hero;
		Item scroll = hero.belongings.getItem(ScrollOfUpgrade.class);
		Item[] items = {hero.belongings.weapon, hero.belongings.armor,
				hero.belongings.getItem(Dagger.class), hero.belongings.getItem(RingOfAccuracy.class),
				hero.belongings.getItem(WandOfMagicMissile.class), hero.belongings.getItem(ThrowingKnife.class),
				hero.belongings.getItem(LeatherArmor.class), new PlateArmor().identify().upgrade(5)};
		for (Item i : items) {
			dump("upgrade " + i.getClass().getSimpleName(), new WndUpgrade(scroll, i, false));
			clear();
		}
		dump("upgrade forced", new WndUpgrade(new ScrollOfUpgrade(), hero.belongings.weapon, true));
		clear();
	}

	// the first cell of each terrain type that floor 1 has
	static final int[] TERRAINS = {Terrain.EMPTY, Terrain.WALL, Terrain.DOOR, Terrain.WATER, Terrain.GRASS,
			Terrain.HIGH_GRASS, Terrain.ENTRANCE, Terrain.EXIT, Terrain.EMPTY_DECO, Terrain.WALL_DECO,
			Terrain.EMPTY_SP, Terrain.CHASM, Terrain.BOOKSHELF, Terrain.STATUE, Terrain.BARRICADE};

	static int firstCell(int terrain) {
		Level level = Dungeon.level;
		for (int c = 0; c < level.length(); c++) {
			if (level.map[c] == terrain) return c;
		}
		return -1;
	}

	static void infoCell() {
		for (int t : TERRAINS) {
			int c = firstCell(t);
			if (c < 0) continue;
			dump("infocell " + t + " " + c, new WndInfoCell(c));
			clear();
		}
		// a gas the hero sees, described under the tile
		int c = firstCell(Terrain.EMPTY);
		Blob.seed(c, 50, ToxicGas.class);
		Dungeon.level.heroFOV[c] = true;
		dump("infocell gas", new WndInfoCell(c));
		Dungeon.level.heroFOV[c] = false;
		dump("infocell gas unseen", new WndInfoCell(c));
		clear();
	}

	static void infoTrapPlant() {
		Level level = Dungeon.level;
		for (Trap t : level.traps.valueList()) {
			dump("infotrap " + t.pos, new WndInfoTrap(t));
			clear();
		}
		int c = firstCell(Terrain.EMPTY);
		// visible as reveal() makes it; reveal() itself redraws GameScene's map, which the stand-in has not
		Trap trap = new WornDartTrap();
		trap.visible = true;
		trap.pos = c;
		level.traps.put(c, trap);
		level.map[c] = Terrain.TRAP;
		dump("infotrap placed", new WndInfoTrap(trap));
		clear();
		int g = firstCell(Terrain.GRASS);
		if (g < 0) g = firstCell(Terrain.EMPTY);
		Plant plant = new Sungrass();
		plant.pos = g;
		level.plants.put(g, plant);
		dump("infoplant", new WndInfoPlant(plant));
		clear();
	}

	static void infoTalent() {
		dump("infotalent", new WndInfoTalent(Talent.HEARTY_MEAL, 0, null));
		clear();
		dump("infotalent points", new WndInfoTalent(Talent.IRON_WILL, 2, null));
		clear();
		WndInfoTalent.TalentButtonCallback cb = new WndInfoTalent.TalentButtonCallback() {
			@Override
			public String prompt() {
				return "Upgrade this talent";
			}

			@Override
			public void call() {
				p("E talent callback");
			}
		};
		WndInfoTalent w = new WndInfoTalent(Talent.PROVOKED_ANGER, 1, cb);
		dump("infotalent button", w);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(buttons(w).get(0));
		WindowsAOracle.after("infotalent button", w);
		clear();
	}

	static void infoSubclass() {
		dump("infosubclass berserker", new WndInfoSubclass(HeroClass.WARRIOR, HeroSubClass.BERSERKER));
		clear();
		dump("infosubclass gladiator", new WndInfoSubclass(HeroClass.WARRIOR, HeroSubClass.GLADIATOR));
		clear();
	}

	static void heroWindow() {
		WndHero.lastIdx = 0;
		WndHero w = new WndHero();
		dump("hero", w);
		scene().addToFront(w);
		ArrayList<?> tabs = (ArrayList<?>) UiCoreOracle.get(w, "tabs");
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(1));
		dump("hero talents", w);
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(2));
		dump("hero buffs", w);
		p("E hero lastIdx " + WndHero.lastIdx);
		w.offset(5, -3);
		dump("hero offset", w);
		UiCoreOracle.key(Input.Keys.H);
		WindowsAOracle.after("hero key", w);
		clear();
		// the window opens on the tab last shown
		w = new WndHero();
		dump("hero last tab", w);
		clear();
		WndHero.lastIdx = 0;
		Dungeon.hero.STR = 12;
		Dungeon.hero.exp = 3;
		Dungeon.customSeedText = "AAA-BBB-CCC";
		dump("hero stats", new WndHero());
		Dungeon.customSeedText = "";
		Dungeon.hero.STR = 10;
		Dungeon.hero.exp = 0;
		clear();
	}

	// the cases that need the HUD package's HealthBar and BuffIndicator (their labels start "hud")
	static void hud() {
		Rat rat = new Rat();
		dump("hud infomob rat", new WndInfoMob(rat));
		clear();
		Buff.affect(rat, Bless.class, 10f);
		Buff.affect(rat, Poison.class).set(5);
		dump("hud infomob rat buffs", new WndInfoMob(rat));
		clear();
		Hero hero = Dungeon.hero;
		Bless bless = Buff.affect(hero, Bless.class, 10f);
		Poison poison = Buff.affect(hero, Poison.class);
		poison.set(5);
		dump("hud infobuff bless", new WndInfoBuff(bless));
		clear();
		dump("hud infobuff poison", new WndInfoBuff(poison));
		clear();
		WndHero.lastIdx = 2;
		WndHero w = new WndHero();
		dump("hud hero buffs", w);
		scene().addToFront(w);
		ArrayList<?> slots = (ArrayList<?>) UiCoreOracle.get(UiCoreOracle.get(w, "buffs"), "slots");
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) slots.get(1));
		WindowsAOracle.after("hud hero buff click", w);
		close(w);
		WndHero.lastIdx = 0;
		bless.detach();
		poison.detach();
		clear();
	}

	static <T> ArrayList<T> ofClass(Group g, Class<T> c) {
		ArrayList<T> out = new ArrayList<>();
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (c.isInstance(m)) out.add(c.cast(m));
		}
		return out;
	}

	static void more() throws Exception {
		Hero hero = Dungeon.hero;

		// WndChallenges: editable, a box toggled, the back key saving the mask; the info button
		WndChallenges ch = new WndChallenges(5, true);
		dump("challenges", ch);
		scene().addToFront(ch);
		UiCoreOracle.tapCenter(ofClass(ch, CheckBox.class).get(1));
		UiCoreOracle.tapCenter(ofClass(ch, IconButton.class).get(2));
		WindowsAOracle.after("challenges info", ch);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		p("E challenges saved " + SPDSettings.challenges());
		WindowsAOracle.after("challenges back", ch);
		SPDSettings.challenges(0);
		clear();
		dump("challenges fixed", new WndChallenges(12, false));
		clear();

		dump("list", new WndList(new String[]{"one", "two", WRAP}));
		clear();

		WndJournalItem ji = new WndJournalItem(Icons.get(Icons.INFO), "A journal title", WRAP);
		dump("journalitem", ji);
		scene().addToFront(ji);
		UiCoreOracle.tap(PixelScene.uiCamera, 1, 1);
		WindowsAOracle.after("journalitem tap", ji);
		clear();

		// WndDocument over the guide: two pages found, one of them read
		Document doc = Document.ADVENTURERS_GUIDE;
		String[] pages = doc.pageNames().toArray(new String[0]);
		doc.findPage(pages[0]);
		doc.findPage(pages[1]);
		doc.readPage(pages[0]);
		WndDocument wd = new WndDocument(doc);
		dump("document", wd);
		scene().addToFront(wd);
		ScrollingListPane list = (ScrollingListPane) UiCoreOracle.get(wd, "list");
		ArrayList<ScrollingListPane.ListItem> items = ofClass(list.content(), ScrollingListPane.ListItem.class);
		UiCoreOracle.tapCenter(items.get(1));
		p("E document read " + doc.isPageRead(pages[1]));
		WindowsAOracle.after("document page", wd);
		UiCoreOracle.tapCenter(items.get(2));
		WindowsAOracle.after("document missing", wd);
		close(wd);
		doc.deletePage(pages[0]);
		doc.deletePage(pages[1]);
		clear();

		// WndHardNotification: the button counts down, the back key waits for it
		WndHardNotification hn = new WndHardNotification(Icons.get(Icons.WARNING), "A notice", WRAP, "Okay", 3);
		dump("hardnotification", hn);
		scene().addToFront(hn);
		for (int k = 0; k < 4; k++) {
			Game.elapsed = 1f;
			hn.update();
			Game.elapsed = 0;
			// not after the third second: the window would close before the button is enabled
			if (k != 2) UiCoreOracle.key(Input.Keys.ESCAPE);
			p("E hardnotification " + k + " " + (hn.parent != null ? 1 : 0) + " " + ((RedButton) UiCoreOracle.get(hn, "btnOkay")).text());
		}
		clear();

		// WndCombo with a count of 5
		Combo combo = Buff.affect(hero, Combo.class);
		java.lang.reflect.Field cf = Combo.class.getDeclaredField("count");
		cf.setAccessible(true);
		cf.setInt(combo, 5);
		dump("combo", new WndCombo(combo));
		combo.detach();
		clear();

		// WndHeroInfo, then with the subclasses tab (BOSS_SLAIN_2 unlocked) and its info button
		dump("heroinfo", new WndHeroInfo(HeroClass.WARRIOR));
		clear();
		Badges.unlock(Badges.Badge.BOSS_SLAIN_2);
		WndHeroInfo hi = new WndHeroInfo(HeroClass.WARRIOR);
		dump("heroinfo subclasses", hi);
		scene().addToFront(hi);
		ArrayList<?> tabs = (ArrayList<?>) UiCoreOracle.get(hi, "tabs");
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(2));
		dump("heroinfo subclass tab", hi);
		Object sub = UiCoreOracle.get(hi, "subclassInfo");
		IconButton[] infos = (IconButton[]) UiCoreOracle.get(sub, "subClsInfos");
		UiCoreOracle.tapCenter(infos[1]);
		WindowsAOracle.after("heroinfo subclass info", hi);
		hi.offset(4, 6);
		dump("heroinfo offset", hi);
		close(hi);
		Badges.disown(Badges.Badge.BOSS_SLAIN_2);
		clear();
	}

	// the newest window on the scene, dumped
	static void dumpFront(String label) {
		ArrayList<Gizmo> ms = UiCoreOracle.members(scene());
		for (int k = ms.size() - 1; k >= 0; k--) {
			if (ms.get(k) instanceof Window) {
				dump(label, ms.get(k));
				return;
			}
		}
		p("T " + label + " none");
	}

	static void settings() {
		// WndGame's settings and challenges buttons
		Dungeon.challenges = 4;
		WndGame g = new WndGame();
		scene().addToFront(g);
		UiCoreOracle.tapCenter(buttons(g).get(0));
		WindowsAOracle.after("game settings", g);
		g = new WndGame();
		scene().addToFront(g);
		UiCoreOracle.tapCenter(buttons(g).get(1));
		WindowsAOracle.after("game challenges", g);
		Dungeon.challenges = 0;
		clear();

		WndSettings.last_index = 0;
		WndSettings w = new WndSettings();
		dump("settings", w);
		scene().addToFront(w);
		ArrayList<?> tabs = (ArrayList<?>) UiCoreOracle.get(w, "tabs");
		for (int t = 1; t < tabs.size(); t++) {
			UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(t));
			p("E settings tab " + t + " " + WndSettings.last_index);
		}
		// the audio tab: mute the music
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(tabs.size() - 2));
		Object audio = UiCoreOracle.get(w, "audio");
		UiCoreOracle.tapCenter((CheckBox) UiCoreOracle.get(audio, "chkMusicMute"));
		p("E settings music " + SPDSettings.music());
		SPDSettings.music(true);
		// the display tab: the screen shake slider
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(0));
		// the UI tab: the toolbar settings window (mobile interface) or the flipped indicators
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(1));
		Object ui = UiCoreOracle.get(w, "ui");
		Object toolbar = UiCoreOracle.get(ui, "btnToolbarSettings");
		if (toolbar != null) {
			UiCoreOracle.tapCenter((RedButton) toolbar);
			dumpFront("settings toolbar");
		}
		// (the flipped indicators box of the full interface lays out GameScene's tags, which the
		// stand-in scene has not: it is not clicked)
		WindowsAOracle.after("settings ui", w);
		// the input tab and its key bindings, when there is a hardware keyboard (headless has none)
		Object input = UiCoreOracle.get(w, "input");
		if (UiCoreOracle.get(input, "btnKeyBindings") != null) {
			UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(2));
			UiCoreOracle.tapCenter((RedButton) UiCoreOracle.get(input, "btnKeyBindings"));
			dumpFront("settings keybindings");
			WindowsAOracle.after("settings input", w);
		}
		// the input tab, laid out though not shown
		dump("settings input tab", (com.watabou.noosa.Gizmo) input);
		// the languages tab
		UiCoreOracle.tapCenter((com.watabou.noosa.ui.Component) tabs.get(tabs.size() - 1));
		p("E settings last " + WndSettings.last_index);
		close(w);
		WindowsAOracle.after("settings closed", null);
		WndSettings.last_index = 0;
		clear();

		// WndKeyBindings: P bound as the first key of the second action, then confirmed
		WndKeyBindings kb = new WndKeyBindings(false);
		scene().addToFront(kb);
		@SuppressWarnings("unchecked")
		ArrayList<com.watabou.noosa.ui.Component> items = (ArrayList<com.watabou.noosa.ui.Component>) UiCoreOracle.get(kb, "listItems");
		com.watabou.noosa.ui.Component item = items.get(1);
		UiCoreOracle.tap(item.camera(), item.left() + item.width() * 0.45f, item.centerY());
		dumpFront("keybindings change");
		UiCoreOracle.key(Input.Keys.P);
		dumpFront("keybindings changed");
		ArrayList<Gizmo> ms = UiCoreOracle.members(scene());
		Window change = (Window) ms.get(ms.size() - 1);
		UiCoreOracle.tapCenter((RedButton) UiCoreOracle.get(change, "btnConfirm"));
		WindowsAOracle.after("keybindings confirm change", kb);
		dump("keybindings item", item);
		UiCoreOracle.tapCenter(buttons(kb).get(1));
		p("E keybindings P " + KeyBindings.getActionForKey(new KeyEvent(Input.Keys.P, true)).name());
		WindowsAOracle.after("keybindings confirm", kb);
		KeyBindings.setAllBindings(SPDAction.getDefaults());
		clear();
		keyDefaults(false);
		keyDefaults(true);
		kb = new WndKeyBindings(false);
		kb.offset(3, -2);
		dump("keybindings offset", kb);
		clear();
	}

	// WndKeyBindings' Default button: the window opens on bindings that differ from the defaults
	// (two of N's keys moved, a key on an action that has none by default), Default reloads the
	// keyboard or controller defaults into every item (CHANGED and UNBOUND_CHANGED colours), and
	// Confirm saves them: the bindings after it, in their order.
	static void keyDefaults(boolean controller) {
		String tag = controller ? "controller" : "keyboard";
		LinkedHashMap<Integer, GameAction> custom = controller ? SPDAction.getControllerDefaults() : SPDAction.getDefaults();
		if (controller) {
			custom.remove(Input.Keys.BUTTON_A);
			custom.put(Input.Keys.BUTTON_C, SPDAction.TAG_ATTACK);
			custom.put(Input.Keys.BUTTON_Z, SPDAction.HERO_INFO);
			KeyBindings.setAllControllerBindings(custom);
		} else {
			custom.remove(Input.Keys.W);
			custom.remove(Input.Keys.UP);
			custom.put(Input.Keys.K, SPDAction.N);
			custom.put(Input.Keys.P, SPDAction.QUICKSLOT_SELECTOR);
			KeyBindings.setAllBindings(custom);
		}
		WndKeyBindings kb = new WndKeyBindings(controller);
		scene().addToFront(kb);
		dump("keybindings " + tag + " custom", kb);
		UiCoreOracle.tapCenter(buttons(kb).get(0));
		dump("keybindings " + tag + " default", kb);
		UiCoreOracle.tapCenter(buttons(kb).get(1));
		WindowsAOracle.after("keybindings " + tag + " default confirm", kb);
		LinkedHashMap<Integer, GameAction> saved = controller ? KeyBindings.getAllControllerBindings() : KeyBindings.getAllBindings();
		StringBuilder sb = new StringBuilder("E keybindings " + tag + " saved");
		for (Integer k : saved.keySet()) sb.append(' ').append(k).append('=').append(saved.get(k).name());
		p(sb.toString());
		KeyBindings.setAllBindings(SPDAction.getDefaults());
		KeyBindings.setAllControllerBindings(SPDAction.getControllerDefaults());
		clear();
	}

	// WndChooseSubclass: its layout, and the windows its buttons show (choosing itself needs the
	// hero's sprite). WndChooseAbility lists the armor abilities, which the port has not yet.
	static void choose() {
		Hero hero = Dungeon.hero;
		WndChooseSubclass w = new WndChooseSubclass(new TengusMask(), hero);
		dump("choosesubclass", w);
		scene().addToFront(w);
		ArrayList<RedButton> bs = buttons(w);
		UiCoreOracle.tapCenter(bs.get(0));
		WindowsAOracle.after("choosesubclass first", w);
		ArrayList<IconButton> ibs = ofClass(w, IconButton.class);
		UiCoreOracle.tapCenter(ibs.get(0));
		WindowsAOracle.after("choosesubclass random", w);
		UiCoreOracle.tapCenter(ibs.get(2));
		WindowsAOracle.after("choosesubclass info", w);
		UiCoreOracle.tapCenter(bs.get(bs.size() - 1));
		WindowsAOracle.after("choosesubclass cancel", w);
		clear();
	}
}
