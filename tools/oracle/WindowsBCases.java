import com.badlogic.gdx.Input;
import com.shatteredpixel.shatteredpixeldungeon.Challenges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.Rankings;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MonkEnergy;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Blacksmith;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Imp;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Wandmaker;
import com.shatteredpixel.shatteredpixeldungeon.items.Ankh;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.MasterThievesArmband;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.VelvetPouch;
import com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHealing;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.CorpseDust;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.DwarfToken;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.Embers;
import com.shatteredpixel.shatteredpixeldungeon.items.quest.Pickaxe;
import com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy;
import com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfUpgrade;
import com.shatteredpixel.shatteredpixeldungeon.items.trinkets.RatSkull;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfFrost;
import com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfMagicMissile;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Shortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingKnife;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.plants.Rotberry;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.CurrencyIndicator;
import com.shatteredpixel.shatteredpixeldungeon.ui.IconButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.Icons;
import com.shatteredpixel.shatteredpixeldungeon.ui.ItemButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.RedButton;
import com.shatteredpixel.shatteredpixeldungeon.ui.Window;
import com.shatteredpixel.shatteredpixeldungeon.windows.*;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.Group;
import com.watabou.noosa.ui.Component;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;

// The cases WindowsBOracle prints (see its header), under each screen. Rebuilt in the same order by
// tests/spec/windows_b.spec.luau. The world is WindowsACases.newGame(): a warrior's new game (seed 1)
// with items in the backpack and floor 1. The quest NPCs' statics (Ghost.Quest, Wandmaker.Quest,
// Imp.Quest, Blacksmith.Quest) are set by each case, as the quests set them. Labels starting
// "scene " are inputs that switch to a scene of a later package (the spec runs them once it is
// ported).
public class WindowsBCases {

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
			quest();
			condensed();
			monk();
			support();
			victory();
			score();
			resurrect();
			sadGhost();
			wandmaker();
			impOld();
			trade();
			blacksmith();
			ranking();
			clear();
		}
	}

	// ---------------- helpers ----------------

	static void clear() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	static void close(Window w) {
		if (w.parent != null) w.hide();
	}

	static Group scene() {
		return WindowsAOracle.scene;
	}

	static Group gameScene() {
		return WindowsAOracle.gameScene;
	}

	static <T> ArrayList<T> ofClass(Group g, Class<T> c) {
		ArrayList<T> out = new ArrayList<>();
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (c.isInstance(m)) out.add(c.cast(m));
		}
		return out;
	}

	// the newest window a scene holds
	static Window last(Group g) {
		Window w = null;
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof Window) w = (Window) m;
		}
		return w;
	}

	static void setStatic(Class<?> k, String name, Object v) throws Exception {
		Field fl = k.getDeclaredField(name);
		fl.setAccessible(true);
		fl.set(null, v);
	}

	static void setField(Class<?> k, Object o, String name, Object v) throws Exception {
		Field fl = k.getDeclaredField(name);
		fl.setAccessible(true);
		fl.set(o, v);
	}

	// a button's onClick, as its click calls it
	static void click(com.shatteredpixel.shatteredpixeldungeon.ui.Button b) throws Exception {
		Method m = com.shatteredpixel.shatteredpixeldungeon.ui.Button.class.getDeclaredMethod("onClick");
		m.setAccessible(true);
		m.invoke(b);
	}

	// only one WndInfoItem can be up: forget the last one a dump made, so the next does not hide it
	static void forgetInfo() throws Exception {
		setStatic(WndInfoItem.class, "INSTANCE", null);
	}

	// fresh items that tell the item selectors' conditions apart: unidentified, +0, +1, +2, cursed and
	// hardened weapons, plain, hardened and cursed armor, a potion, a wand, an ankh and a bag
	static Item[] probes() {
		Weapon cursed = (Weapon) new Dagger().identify();
		cursed.cursed = true;
		Weapon hardened = (Weapon) new Dagger().identify();
		hardened.enchantHardened = true;
		Armor armorHardened = (Armor) new LeatherArmor().identify();
		armorHardened.glyphHardened = true;
		Armor armorCursed = (Armor) new LeatherArmor().identify();
		armorCursed.cursed = true;
		return new Item[]{new Dagger(), new Dagger().identify(), new Dagger().identify().upgrade(),
				new Dagger().identify().upgrade(2), cursed, hardened, new LeatherArmor().identify(), armorHardened,
				armorCursed, new PotionOfHealing(), new WandOfMagicMissile().identify(), new Ankh(), new VelvetPouch()};
	}

	// an item selector's prompt and which probes it can select
	static void selector(String label, WndBag.ItemSelector sel) {
		StringBuilder sb = new StringBuilder("E " + label + " selector " + sel.textPrompt() + " |");
		for (Item i : probes()) sb.append(sel.itemSelectable(i) ? " 1" : " 0");
		p(sb.toString());
	}

	// the window a tap opened on GameScene: its tree, and for a bag its selector on the probes
	static void opened(String label) {
		Window o = last(gameScene());
		if (o == null) {
			p("E " + label + " none");
			return;
		}
		dump(label, o);
		if (o instanceof WndBag) selector(label, ((WndBag) o).getSelector());
	}

	// ---------------- the cases ----------------

	static void quest() {
		dump("quest", new WndQuest(new Ghost(), WRAP));
		clear();
	}

	static void condensed() {
		WndOptionsCondensed w = new WndOptionsCondensed("A title", WRAP, "Yes", "No", "A much longer option here",
				"Short", "Another one", "X", "Last") {
			@Override
			protected boolean enabled(int index) {
				return index != 1;
			}

			@Override
			protected void onSelect(int index) {
				p("E onSelect " + index);
			}
		};
		dump("condensed", w);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(2));
		WindowsAOracle.after("condensed tap", w);
		clear();
		dump("condensed icon", new WndOptionsCondensed(Icons.get(Icons.WARNING), "Warning", "Short message.",
				"A", "B", "C"));
		clear();
		dump("condensed long", new WndOptionsCondensed((String) null, "Only a message, no title.",
				"Option one", "Option two", "Option three", "Option four", "Option five", "Option six"));
		clear();
	}

	static void monk() {
		Hero hero = Dungeon.hero;
		MonkEnergy energy = Buff.affect(hero, MonkEnergy.class);
		energy.energy = 3;
		dump("monk", new WndMonkAbilities(energy));
		clear();
		energy.detach();
	}

	static void support() {
		WndSupportPrompt w = new WndSupportPrompt();
		dump("support", w);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		WindowsAOracle.after("support back", w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(1));
		p("E nagged " + SPDSettings.supportNagged());
		WindowsAOracle.after("support close", w);
		SPDSettings.supportNagged(false);
		clear();
	}

	static void victory() {
		WndVictoryCongrats w = new WndVictoryCongrats();
		dump("victory", w);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		WindowsAOracle.after("victory back", w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(0));
		WindowsAOracle.after("scene victory support", w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(1));
		WindowsAOracle.after("victory close", w);
		clear();
	}

	static void score() {
		int version = Dungeon.initialVersion;
		Statistics.progressScore = 54321;
		Statistics.treasureScore = 12345;
		Statistics.exploreScore = 20000;
		Statistics.totalBossScore = 3000;
		Statistics.totalQuestScore = 0;
		Statistics.winMultiplier = 1.5f;
		Statistics.chalMultiplier = 1.25f;
		Statistics.totalScore = 1234567;
		dump("score", new WndScoreBreakdown());
		clear();
		Dungeon.initialVersion = 600;
		Statistics.progressScore = 80000;
		Statistics.winMultiplier = 1f;
		Statistics.chalMultiplier = 1f;
		dump("score old", new WndScoreBreakdown());
		clear();
		Dungeon.initialVersion = version;
		Statistics.progressScore = Statistics.treasureScore = Statistics.exploreScore = 0;
		Statistics.totalBossScore = Statistics.totalScore = 0;
		Statistics.winMultiplier = Statistics.chalMultiplier = 1f;
	}

	static void resurrect() throws Exception {
		Hero hero = Dungeon.hero;
		WndResurrect w = new WndResurrect(new Ankh());
		dump("resurrect", w);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		WindowsAOracle.after("resurrect back", w);
		ItemButton btnItem1 = (ItemButton) UiCoreOracle.get(w, "btnItem1");
		UiCoreOracle.tapCenter(btnItem1);
		opened("resurrect item1 opened");
		WindowsAOracle.after("resurrect item1", w);
		// the item picked in the bag: the armor, which the second button holds, so it is cleared
		WndBag.ItemSelector sel = (WndBag.ItemSelector) UiCoreOracle.get(w, "itemSelector");
		sel.onSelect(hero.belongings.armor);
		dump("resurrect selected", w);
		UiCoreOracle.tapCenter((RedButton) UiCoreOracle.get(w, "btnContinue"));
		WindowsAOracle.after("resurrect continue", w);
		close(w);
		p("E resurrect instance " + (WndResurrect.instance == null ? "null" : "set"));
		clear();
	}

	static void sadGhost() throws Exception {
		Ghost.Quest.weapon = (Weapon) new Shortsword().identify();
		Ghost.Quest.armor = (Armor) new LeatherArmor().identify();
		Ghost ghost = new Ghost();
		for (int t = 1; t <= 4; t++) {
			dump("sadghost " + t, new WndSadGhost(ghost, t));
			clear();
		}
		WndSadGhost w = new WndSadGhost(ghost, 2);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, ItemButton.class).get(1));
		Window reward = last(gameScene());
		dump("sadghost reward", reward);
		// the cancel button's click (a tap would reach the window below once this one is gone, see
		// the spec's header)
		click(ofClass(reward, RedButton.class).get(1));
		p("E sadghost reward shown " + (reward.parent != null ? 1 : 0));
		WindowsAOracle.after("sadghost armor", w);
		close(w);
		forgetInfo();
		Ghost.Quest.weapon = null;
		Ghost.Quest.armor = null;
		clear();
	}

	static void wandmaker() throws Exception {
		Hero hero = Dungeon.hero;
		Wandmaker.Quest.wand1 = new WandOfMagicMissile();
		Wandmaker.Quest.wand2 = new WandOfFrost();
		Wandmaker wm = new Wandmaker();
		CorpseDust dust = new CorpseDust();
		for (Item i : new Item[]{dust, new Embers(), new Rotberry.Seed(), new Dagger()}) {
			dump("wandmaker " + i.getClass().getSimpleName(), new WndWandmaker(wm, i));
			clear();
		}
		// without the quest item the buttons close the window
		WndWandmaker w = new WndWandmaker(wm, dust);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, ItemButton.class).get(0));
		WindowsAOracle.after("wandmaker no item", w);
		clear();
		// with it, a reward window
		hero.belongings.backpack.items.add(dust);
		w = new WndWandmaker(wm, dust);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, ItemButton.class).get(1));
		Window reward = last(gameScene());
		dump("wandmaker reward", reward);
		WindowsAOracle.after("wandmaker wand2", w);
		close(w);
		forgetInfo();
		hero.belongings.backpack.items.remove(dust);
		Wandmaker.Quest.wand1 = null;
		Wandmaker.Quest.wand2 = null;
		clear();
	}

	static void impOld() {
		Imp.Quest.reward = null;
		DwarfToken tokens = new DwarfToken();
		tokens.quantity(5);
		WndImpOld w = new WndImpOld(new Imp(), tokens);
		dump("impold", w);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(0));
		WindowsAOracle.after("impold reward", w);
		clear();
	}

	static void trade() throws Exception {
		Hero hero = Dungeon.hero;
		Item dagger = hero.belongings.getItem(Dagger.class);
		Item potions = hero.belongings.getItem(PotionOfHealing.class);
		ThrowingKnife knives = hero.belongings.getItem(ThrowingKnife.class);
		dump("trade sell dagger", new WndTradeItem(dagger, null));
		forgetInfo();
		dump("trade sell potions", new WndTradeItem(potions, null));
		forgetInfo();
		dump("trade sell knives", new WndTradeItem(knives, null));
		forgetInfo();
		knives.extraThrownLeft = true;
		dump("trade sell knives left", new WndTradeItem(knives, null));
		forgetInfo();
		knives.extraThrownLeft = false;
		clear();
		// closing a sale opens the shopkeeper's sell selector again
		WndTradeItem w = new WndTradeItem(dagger, null);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		WindowsAOracle.after("trade sell back", w);
		forgetInfo();
		clear();

		Heap heap = new Heap();
		heap.type = Heap.Type.FOR_SALE;
		heap.pos = hero.pos;
		heap.drop(new PotionOfHealing());
		dump("trade buy poor", new WndTradeItem(heap));
		p("E trade showgold " + CurrencyIndicator.showGold);
		forgetInfo();
		Dungeon.gold = 1000;
		w = new WndTradeItem(heap);
		dump("trade buy", w);
		scene().addToFront(w);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		p("E trade showgold " + CurrencyIndicator.showGold);
		WindowsAOracle.after("trade buy back", w);
		forgetInfo();
		clear();

		// the thieves' armband's steal button and its warning
		MasterThievesArmband armband = new MasterThievesArmband();
		setField(Artifact.class, armband, "charge", 2);
		armband.activate(hero);
		w = new WndTradeItem(heap);
		dump("trade buy steal", w);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(1));
		opened("trade steal opened");
		WindowsAOracle.after("trade steal", w);
		close(w);
		forgetInfo();
		hero.buff(MasterThievesArmband.Thievery.class).detach();
		Dungeon.gold = 57;
		CurrencyIndicator.showGold = false;
		clear();
	}

	static void blacksmith() throws Exception {
		Hero hero = Dungeon.hero;
		Blacksmith troll = new Blacksmith();
		Blacksmith.Quest.favor = 0;
		Blacksmith.Quest.pickaxe = null;
		Blacksmith.Quest.freePickaxe = false;
		Blacksmith.Quest.reforges = Blacksmith.Quest.hardens = Blacksmith.Quest.upgrades = 0;
		Blacksmith.Quest.smiths = 0;
		dump("blacksmith none", new WndBlacksmith(troll, hero));
		clear();

		Blacksmith.Quest.favor = 3000;
		Blacksmith.Quest.pickaxe = new Pickaxe();
		Blacksmith.Quest.freePickaxe = true;
		Blacksmith.Quest.reforges = 1;
		WndBlacksmith w = new WndBlacksmith(troll, hero);
		dump("blacksmith rich", w);
		scene().addToFront(w);
		ArrayList<RedButton> b = ofClass(w, RedButton.class);
		String[] names = {"pickaxe", "reforge", "harden", "upgrade", "smith", "cashout"};
		for (int i = 0; i < names.length; i++) {
			UiCoreOracle.tapCenter(b.get(i));
			if (i == 1) {
				// the reforge window: two items of one class make its button work
				Window r = last(gameScene());
				dump("blacksmith reforge", r);
				selector("blacksmith reforge",
						(WndBag.ItemSelector) UiCoreOracle.get(r, "itemSelector"));
				ArrayList<ItemButton> slots = ofClass(r, ItemButton.class);
				WndBag.ItemSelector sel = (WndBag.ItemSelector) UiCoreOracle.get(r, "itemSelector");
				setField(r.getClass(), r, "btnPressed", slots.get(0));
				sel.onSelect(hero.belongings.getItem(Dagger.class));
				setField(r.getClass(), r, "btnPressed", slots.get(1));
				sel.onSelect(new Dagger().identify());
				dump("blacksmith reforge ready", r);
				sel.onSelect(new Shortsword().identify());
				p("E blacksmith reforge mixed " + ((RedButton) UiCoreOracle.get(r, "btnReforge")).active);
			} else {
				opened("blacksmith " + names[i] + " opened");
			}
			WindowsAOracle.after("blacksmith " + names[i], w);
		}
		close(w);
		clear();

		// a pickaxe that costs favor: its question without the free note
		Blacksmith.Quest.freePickaxe = false;
		w = new WndBlacksmith(troll, hero);
		scene().addToFront(w);
		UiCoreOracle.tapCenter(ofClass(w, RedButton.class).get(0));
		opened("blacksmith paid pickaxe opened");
		WindowsAOracle.after("blacksmith paid pickaxe", w);
		close(w);
		clear();

		ArrayList<Item> rewards = new ArrayList<>();
		rewards.add(new Shortsword().identify());
		rewards.add(new LeatherArmor().identify());
		rewards.add(new Dagger().identify());
		Blacksmith.Quest.smithRewards = rewards;
		WndBlacksmith.WndSmith s = new WndBlacksmith.WndSmith(troll, hero);
		dump("blacksmith smith", s);
		scene().addToFront(s);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		WindowsAOracle.after("blacksmith smith back", s);
		UiCoreOracle.tapCenter(ofClass(s, ItemButton.class).get(2));
		Window reward = last(gameScene());
		dump("blacksmith smith reward", reward);
		WindowsAOracle.after("blacksmith smith tap", s);
		close(s);
		forgetInfo();
		Blacksmith.Quest.smithRewards = null;
		Blacksmith.Quest.favor = 0;
		Blacksmith.Quest.pickaxe = null;
		Blacksmith.Quest.freePickaxe = false;
		Blacksmith.Quest.reforges = 0;
		clear();
	}

	// a record without a stored game: the original's loadGameData clears the game and returns, the
	// port's (without Rankings) throws inside the same try; both then show the record's score alone.
	// The case then puts the game back and lays out the tabs a loaded game gets (createControls).
	static WndRanking ranking(String label, Hero hero, Level level) throws Exception {
		return ranking(label, hero, level, false);
	}

	// full: every quick slot holds an item
	static WndRanking ranking(String label, Hero hero, Level level, boolean full) throws Exception {
		Rankings.Record rec = new Rankings.Record();
		rec.heroClass = HeroClass.WARRIOR;
		rec.armorTier = 2;
		rec.herolevel = 7;
		rec.date = "2026-12-01";
		rec.version = "v4.0.3";
		rec.score = 12345;
		rec.gameID = "test";
		WndRanking w = new WndRanking(rec);
		dump(label + " nodata", w);
		Dungeon.hero = hero;
		Dungeon.level = level;
		Dungeon.quickslot.setSlot(0, hero.belongings.getItem(PotionOfHealing.class));
		Dungeon.quickslot.setSlot(2, hero.belongings.getItem(ThrowingKnife.class));
		if (full) {
			Dungeon.quickslot.setSlot(1, hero.belongings.getItem(ScrollOfUpgrade.class));
			Dungeon.quickslot.setSlot(3, hero.belongings.getItem(WandOfMagicMissile.class));
			Dungeon.quickslot.setSlot(4, hero.belongings.getItem(RingOfAccuracy.class));
			Dungeon.quickslot.setSlot(5, hero.belongings.getItem(Dagger.class));
		}
		Method m = WndRanking.class.getDeclaredMethod("createControls");
		m.setAccessible(true);
		m.invoke(w);
		return w;
	}

	static void ranking() throws Exception {
		Hero hero = Dungeon.hero;
		Level level = Dungeon.level;
		Statistics.totalScore = 4321;
		Statistics.duration = 1234.5f;
		Statistics.deepestFloor = 3;
		Statistics.enemiesSlain = 17;
		Statistics.goldCollected = 1234;
		Statistics.foodEaten = 2;
		Statistics.itemsCrafted = 1;
		Dungeon.challenges = Challenges.NO_FOOD | Challenges.DARKNESS;

		WndRanking w = ranking("ranking", hero, level);
		dump("ranking", w);
		scene().addToFront(w);
		w.select(4);
		dump("ranking challenges", w);
		UiCoreOracle.tapCenter(ofClass(page(w, "ChallengesTab"), IconButton.class).get(0));
		WindowsAOracle.after("ranking challenge info", w);
		close(w);
		clear();

		Dungeon.challenges = 0;
		Dungeon.customSeedText = "custom";
		Statistics.highestAscent = 2;
		w = ranking("ranking custom", hero, level);
		dump("ranking custom", w);
		scene().addToFront(w);
		// the stats page's score button, the items page's first item
		UiCoreOracle.tapCenter(ofClass(page(w, "StatsTab"), IconButton.class).get(0));
		WindowsAOracle.after("ranking score info", w);
		w.select(2);
		UiCoreOracle.tapCenter((Component) UiCoreOracle.members(page(w, "ItemsTab")).get(0));
		WindowsAOracle.after("ranking item", w);
		forgetInfo();
		close(w);
		Dungeon.customSeedText = "";
		Statistics.highestAscent = 0;
		clear();

		// six quick slots and a trinket: the items page's slots narrower than 28 (109 / 7 wide)
		RatSkull skull = new RatSkull();
		hero.belongings.backpack.items.add(skull);
		w = ranking("ranking slots", hero, level, true);
		scene().addToFront(w);
		w.select(2);
		dump("ranking slots", page(w, "ItemsTab"));
		close(w);
		hero.belongings.backpack.items.remove(skull);
		clear();
	}

	// the last member of a window whose class has this simple name
	static Group page(Window w, String name) {
		Group out = null;
		for (Gizmo m : UiCoreOracle.members(w)) {
			if (m != null && m.getClass().getSimpleName().equals(name)) out = (Group) m;
		}
		return out;
	}
}
