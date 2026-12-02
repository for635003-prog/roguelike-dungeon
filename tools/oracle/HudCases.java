import com.badlogic.gdx.Input;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.*;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroAction;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.effects.BannerSprites;
import com.shatteredpixel.shatteredpixeldungeon.items.Heap;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.bags.VelvetPouch;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.CrystalKey;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.GoldenKey;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.IronKey;
import com.shatteredpixel.shatteredpixeldungeon.items.keys.WornKey;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.journal.Notes;
import com.shatteredpixel.shatteredpixeldungeon.levels.Level;
import com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel;
import com.shatteredpixel.shatteredpixeldungeon.levels.Terrain;
import com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.sprites.RatSprite;
import com.shatteredpixel.shatteredpixeldungeon.ui.*;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Image;
import com.watabou.noosa.ui.Component;
import com.watabou.utils.Random;

import java.nio.FloatBuffer;
import java.util.ArrayList;

// The cases HudOracle prints (see its header). Every case is rebuilt in the same order by
// tests/spec/hud.spec.luau.
//
// The world: a 9x9 SewerLevel at depth 3 (walls around an empty floor, an exit at EXIT that is
// mapped), a Warrior at HERO with a worn shortsword and cloth armour, food, three throwing stones,
// a dagger and a velvet pouch in the backpack, food and stones quickslotted, 57 gold; a Rat at RAT
// (5 of 8 HP) with twelve flavour buffs and a poison, linked to a RatSprite; the hero sees the rat
// (its visible enemies set directly). Random is seeded (4242) around each screen, so the rat's
// sprite and the attack tag draw the same numbers on both sides.
public class HudCases {

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static String f(float v) {
		return UiCoreOracle.f(v);
	}

	static void dump(String label, com.watabou.noosa.Gizmo g) {
		UiCoreOracle.dump(label, g);
	}

	static final int[][] SCREENS = {
			{360, 640, 1, 0},
			{640, 360, 1, 0},
			{1280, 720, 1, 0},
			{1920, 1080, 1, 0},
			{1920, 1080, 1, 2},
			{1280, 720, 1, 1},
			// a phone at density 3: zoom 8 and a 135 wide interface, where the toolbar shows 3
			// quickslots and the swap button
			{1080, 1920, 3, 0},
	};

	static final int W = 9, H = 9;
	static final int HERO = 40, RAT = 41, EXIT = 11;

	static SewerLevel level;
	static Hero hero;
	static Rat rat;
	static Food food;
	static ThrowingStone stones;
	static Dagger dagger;
	static VelvetPouch pouch;

	static void clearListeners() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	static void run() throws Exception {
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			clearListeners();
			world();
			PixelScene scene = new PixelScene();
			scene.create();
			SPDSettings.toolbarMode(PixelScene.landscape() ? "GROUP" : "SPLIT");
			SPDSettings.flipToolbar(false);
			SPDSettings.quickSwapper(true);
			Camera ui = PixelScene.uiCamera;
			p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + SPDSettings.interfaceSize() + " "
					+ PixelScene.defaultZoom + " " + ui.width + " " + ui.height);
			Random.pushGenerator(4242);
			statusPane();
			menuPane();
			buffRows();
			toolbar();
			gameLog();
			tags();
			bars();
			misc();
			styledButtons();
			inventoryPane();
			menus();
			p("R " + Random.Int(1000000));
			Random.popGenerator();
			events();
			clearListeners();
		}
	}

	// ---------------- the world ----------------

	static void world() throws Exception {
		Actor.clear();
		Dungeon.depth = 3;
		Dungeon.branch = 0;
		Dungeon.gold = 57;
		Dungeon.energy = 0;
		Dungeon.challenges = 0;
		Statistics.amuletObtained = false;
		Statistics.duration = 0;
		Notes.reset();
		Dungeon.quickslot.reset();
		QuickSlotButton.reset();
		GLog.update.removeAll();

		level = new SewerLevel();
		level.mobs = new java.util.HashSet<>();
		level.heaps = new com.watabou.utils.SparseArray<>();
		level.blobs = new java.util.HashMap<>();
		level.plants = new com.watabou.utils.SparseArray<>();
		level.traps = new com.watabou.utils.SparseArray<>();
		level.transitions = new ArrayList<>();
		level.setSize(W, H);
		for (int i = 0; i < level.length(); i++) {
			int x = i % W, y = i / W;
			level.map[i] = x == 0 || y == 0 || x == W - 1 || y == H - 1 ? Terrain.WALL : Terrain.EMPTY;
		}
		level.buildFlagMaps();
		level.transitions.add(new LevelTransition(level, EXIT, LevelTransition.Type.REGULAR_EXIT));
		level.mapped[EXIT] = true;
		Dungeon.level = level;

		hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		hero.pos = HERO;
		hero.HP = hero.HT = 20;
		hero.lvl = 3;
		hero.exp = 4;
		hero.ready = true;
		Dungeon.hero = hero;
		hero.belongings.weapon = (WornShortsword) new WornShortsword().identify();
		hero.belongings.armor = (ClothArmor) new ClothArmor().identify();
		food = new Food();
		stones = new ThrowingStone();
		stones.quantity(3);
		dagger = new Dagger();
		pouch = new VelvetPouch();
		hero.belongings.backpack.items.add(food);
		hero.belongings.backpack.items.add(stones);
		hero.belongings.backpack.items.add(dagger);
		hero.belongings.backpack.items.add(pouch);
		Dungeon.quickslot.setSlot(0, food);
		Dungeon.quickslot.setSlot(1, stones);
		Buff.affect(hero, Bless.class, 10f);
		Buff.affect(hero, Haste.class, 5f);

		rat = new Rat();
		rat.pos = RAT;
		rat.HP = 5;
		level.mobs.add(rat);
		Class<?>[] flavours = {Bless.class, Haste.class, Recharging.class, Stamina.class, Hex.class,
				Vulnerable.class, Weakness.class, Cripple.class, Slow.class, Daze.class, Adrenaline.class,
				Roots.class};
		float d = 3f;
		for (Class<?> c : flavours) {
			@SuppressWarnings("unchecked")
			Class<? extends FlavourBuff> fc = (Class<? extends FlavourBuff>) c;
			Buff.affect(rat, fc, d);
			d += 2.5f;
		}
		Buff.affect(rat, Poison.class).set(6f);
		java.lang.reflect.Field ve = Hero.class.getDeclaredField("visibleEnemies");
		ve.setAccessible(true);
		ArrayList<Mob> seen = new ArrayList<>();
		seen.add(rat);
		ve.set(hero, seen);
	}

	static void linkRat() {
		RatSprite rs = new RatSprite();
		rs.link(rat);
	}

	// ---------------- the panes ----------------

	static void statusPane() {
		Camera ui = PixelScene.uiCamera;
		boolean large = SPDSettings.interfaceSize() != 0;
		StatusPane sp = new StatusPane(large);
		sp.camera = ui;
		sp.setRect(0, large ? ui.height - 39 : 0, ui.width, 0);
		Game.elapsed = 0;
		sp.update();
		dump("statuspane", sp);

		// hurt, shielded and poisoned, a level up and a talent to spend
		hero.HP = 5;
		Buff.affect(hero, Barrier.class).setShield(4);
		Buff.affect(hero, Poison.class).set(3f);
		hero.lvl = 4;
		hero.exp = 7;
		StatusPane.talentBlink = 10;
		Game.elapsed = 0.1f;
		sp.update();
		dump("statuspane hurt", sp);
		p("S warning " + f((Float) HudOracle.get(sp, "warning")) + " " + f(StatusPane.talentBlink));

		// healed: the talent blink shows
		hero.HP = 20;
		Buff.detach(hero, Barrier.class);
		Buff.detach(hero, Poison.class);
		sp.update();
		dump("statuspane blink", sp);
		sp.alpha(0.5f);
		dump("statuspane alpha", sp);
		StatusPane.talentBlink = 0;
		hero.lvl = 3;
		hero.exp = 4;
		sp.destroy();
		clearListeners();
	}

	static void keys(String label, KeyDisplay kd) {
		HudOracle.call(kd, "updateVertices");
		FloatBuffer q = (FloatBuffer) HudOracle.get(kd, "quads");
		StringBuilder sb = new StringBuilder("K " + label + " " + kd.keyCount());
		for (int i = 0; i < q.position(); i++) {
			sb.append(' ').append(f(q.get(i)));
		}
		p(sb.toString());
	}

	static void menuPane() {
		Camera ui = PixelScene.uiCamera;
		Notes.add(new IronKey(3));
		Notes.add(new IronKey(3));
		Notes.add(new GoldenKey(3));
		Notes.add(new IronKey(2));
		MenuPane mp = new MenuPane();
		mp.camera = ui;
		mp.setPos(ui.width - MenuPane.WIDTH, SPDSettings.interfaceSize() > 0 ? 0 : 1);
		Game.elapsed = 0;
		mp.update();
		dump("menupane", mp);
		Object journal = HudOracle.get(mp, "btnJournal");
		keys("menupane", (KeyDisplay) HudOracle.get(journal, "keyIcon"));
		mp.destroy();
		clearListeners();

		// a level feeling and two challenges, many keys
		level.feeling = Level.Feeling.WATER;
		Dungeon.challenges = 3;
		for (int i = 0; i < 7; i++) Notes.add(new IronKey(3));
		mp = new MenuPane();
		mp.camera = ui;
		mp.setPos(ui.width - MenuPane.WIDTH, 0);
		mp.update();
		dump("menupane feeling", mp);
		journal = HudOracle.get(mp, "btnJournal");
		keys("menupane many", (KeyDisplay) HudOracle.get(journal, "keyIcon"));
		mp.destroy();
		clearListeners();
		level.feeling = Level.Feeling.NONE;
		Dungeon.challenges = 0;

		// more keys than fit, with ties: as many worn keys as iron keys (nine), two crystal keys
		for (int i = 0; i < 9; i++) Notes.add(new WornKey(3));
		Notes.add(new CrystalKey(3));
		Notes.add(new CrystalKey(3));
		for (int[] size : new int[][]{{11, 9}, {15, 4}, {7, 14}, {3, 4}}) {
			KeyDisplay kd = new KeyDisplay();
			kd.width = size[0];
			kd.height = size[1];
			kd.updateKeys();
			keys("keys ties " + size[0] + "x" + size[1], kd);
		}
	}

	static void buffRows() {
		Camera ui = PixelScene.uiCamera;
		for (boolean large : new boolean[]{false, true}) {
			BuffIndicator bi = new BuffIndicator(rat, large);
			bi.camera = ui;
			bi.setRect(0, 0, large ? 142 : 55, 16);
			dump("buffs " + large, bi);
			bi.setRect(3, 4, large ? 60 : 30, large ? 16 : 24);
			dump("buffs narrow " + large, bi);
			p("S hidden " + !bi.allBuffsVisible());
			bi.maxBuffs = 9;
			bi.setRect(0, 0, large ? 142 : 55, 16);
			dump("buffs max " + large, bi);
			bi.destroy();
		}
		BuffIndicator bi = new BuffIndicator(rat, false);
		bi.camera = ui;
		bi.setRect(0, 0, 55, 16);
		Buff.detach(rat, Hex.class);
		Buff.detach(rat, Daze.class);
		BuffIndicator.refreshHero();
		bi.setRect(0, 0, 55, 16);
		Game.elapsed = 0.3f;
		bi.update();
		dump("buffs removed", bi);
		bi.destroy();
		Buff.affect(rat, Hex.class, 3f);
		Buff.affect(rat, Daze.class, 3f);

		// icons partly faded: the grey overlay rounds up to a device pixel below half faded, down
		// above (0.25, 0.35, 0.4, 0.45 and 0.55 of the icon)
		Rat faded = new Rat();
		Buff.affect(faded, Bless.class, 18f);
		Buff.affect(faded, Haste.class, 13f);
		Buff.affect(faded, Weakness.class, 12f);
		Buff.affect(faded, Cripple.class, 5.5f);
		Buff.affect(faded, Slow.class, 7.5f);
		Buff.affect(faded, Vulnerable.class, 9f);
		for (boolean large : new boolean[]{false, true}) {
			bi = new BuffIndicator(faded, large);
			bi.camera = ui;
			bi.setRect(0, 0, large ? 142 : 55, 16);
			dump("buffs fade " + large, bi);
			bi.destroy();
		}
		clearListeners();
	}

	static void toolbar() {
		Camera ui = PixelScene.uiCamera;
		Toolbar tb = new Toolbar();
		tb.camera = ui;
		tb.setRect(0, ui.height - tb.height(), ui.width, tb.height());
		Game.elapsed = 0;
		tb.update();
		dump("toolbar", tb);
		Toolbar.SlotSwapTool swap = (Toolbar.SlotSwapTool) HudOracle.get(tb, "btnSwap");
		if (swap.visible) {
			// the quickswapper: items in the hidden slots show on the swap button, then swap twice
			Dungeon.quickslot.setSlot(3, dagger);
			Dungeon.quickslot.setSlot(5, stones);
			QuickSlotButton.refresh();
			Toolbar.updateLayout();
			dump("toolbar swapper", tb);
			HudOracle.call(swap, "onClick");
			dump("toolbar swapped", tb);
			p("S swapped " + Toolbar.swappedQuickslots);
			HudOracle.call(swap, "onClick");
			dump("toolbar unswapped", tb);
			Dungeon.quickslot.clearSlot(3);
			Dungeon.quickslot.setSlot(1, stones);
			QuickSlotButton.refresh();
			Toolbar.updateLayout();
		}
		if (SPDSettings.interfaceSize() == 0) {
			for (String mode : new String[]{"SPLIT", "GROUP", "CENTER", "NONSENSE"}) {
				SPDSettings.toolbarMode(mode);
				Toolbar.updateLayout();
				dump("toolbar " + mode, tb);
			}
			SPDSettings.toolbarMode(PixelScene.landscape() ? "GROUP" : "SPLIT");
			SPDSettings.flipToolbar(true);
			Toolbar.updateLayout();
			dump("toolbar flip", tb);
			SPDSettings.flipToolbar(false);
			SPDSettings.quickSwapper(false);
			Toolbar.updateLayout();
			dump("toolbar noswap", tb);
			SPDSettings.quickSwapper(true);
			Toolbar.updateLayout();
		}
		hero.ready = false;
		tb.update();
		dump("toolbar busy", tb);
		hero.ready = true;
		tb.destroy();
		clearListeners();
	}

	static void gameLog() {
		Camera ui = PixelScene.uiCamera;
		GameLog.wipe();
		GameLog gl = new GameLog();
		gl.camera = ui;
		gl.setRect(0, ui.height - 40, ui.width - 30, 0);
		GLog.i("You descend to the third floor.");
		GLog.i("A second plain line joins the first.");
		GLog.p("You feel better.");
		GLog.n("The rat bites you!");
		GLog.w("You are hungry.");
		GLog.h("A highlighted line.");
		GLog.newLine();
		GLog.h("A new highlighted entry after a new line.");
		gl.update();
		dump("gamelog", gl);
		for (int i = 0; i < 6; i++) {
			GLog.i("Filler line number " + i + " that is long enough to wrap around the log.");
		}
		gl.update();
		dump("gamelog full", gl);
		// a new log over the kept entries
		gl.destroy();
		gl = new GameLog();
		gl.camera = ui;
		gl.setRect(0, ui.height - 40, 100, 0);
		dump("gamelog recreated", gl);
		gl.destroy();
		GameLog.wipe();
		GLog.update.removeAll();
		clearListeners();
	}

	static void tags() {
		Camera ui = PixelScene.uiCamera;
		linkRat();
		TargetHealthIndicator thi = new TargetHealthIndicator();
		AttackIndicator ai = new AttackIndicator();
		ai.camera = ui;
		ai.setPos(ui.width - 24, 100);
		AttackIndicator.updateState();
		Game.elapsed = 0.1f;
		ai.update();
		dump("attack", ai);
		ai.flip(true);
		dump("attack flipped", ai);

		DangerIndicator di = new DangerIndicator();
		di.camera = ui;
		di.setPos(ui.width - 24, 50);
		di.update();
		dump("danger", di);

		Heap heap = new Heap();
		heap.pos = HERO;
		heap.drop(new ThrowingStone().quantity(2));
		level.heaps.put(HERO, heap);
		LootIndicator li = new LootIndicator();
		li.camera = ui;
		li.setPos(ui.width - 24, 130);
		li.update();
		dump("loot", li);
		heap.type = Heap.Type.CHEST;
		li.flip(true);
		li.update();
		dump("loot chest", li);
		level.heaps.remove(HERO);
		li.update();
		dump("loot gone", li);

		ResumeIndicator ri = new ResumeIndicator();
		ri.camera = ui;
		ri.setPos(ui.width - 24, 160);
		ri.update();
		dump("resume idle", ri);
		hero.lastAction = new HeroAction.Move(30);
		ri.update();
		dump("resume", ri);
		hero.lastAction = null;

		thi.target(rat);
		thi.update();
		dump("target health", thi);
		CharHealthIndicator chi = new CharHealthIndicator(rat);
		chi.update();
		dump("char health", chi);

		HealthBar hb = new HealthBar();
		hb.camera = ui;
		hb.setRect(2, 3, 40, hb.height());
		hb.level(0.6f, 0.8f, 0.1f);
		dump("healthbar", hb);
		hb.level(rat);
		dump("healthbar rat", hb);
		hb.level(0.3f);
		dump("healthbar plain", hb);

		ai.destroy();
		di.destroy();
		li.destroy();
		ri.destroy();
		clearListeners();
	}

	static void bars() {
		Camera ui = PixelScene.uiCamera;
		BossHealthBar.assignBoss(rat);
		BossHealthBar.bleed(true);
		BossHealthBar bb = new BossHealthBar();
		bb.camera = ui;
		bb.setPos((ui.width - bb.width()) / 2, 20);
		Game.elapsed = 0;
		bb.update();
		dump("boss", bb);
		p("S boss " + BossHealthBar.isAssigned() + " " + BossHealthBar.isBleeding());
		bb.destroy();
		BossHealthBar.assignBoss(null);
		bb = new BossHealthBar();
		bb.camera = ui;
		bb.setPos(0, 0);
		dump("boss none", bb);
		bb.destroy();
		clearListeners();
	}

	// StyledButton's layout in float arithmetic: an icon and a label centred together (the half
	// pixels align() rounds), and left-justified
	static void styledButtons() {
		Icons[] icons = {Icons.ENTER, Icons.CHANGES, Icons.PREFS, Icons.CHEVRON, Icons.CLOSE, Icons.SNAKE};
		String[] labels = {"Go", "Rest", "Search", "Inventory"};
		for (Icons ic : icons) {
			for (String l : labels) {
				for (int w = 20; w <= 100; w += 4) {
					RedButton b = new RedButton(l);
					b.icon(Icons.get(ic));
					b.setRect(0, 0, w, 20);
					styled("B " + ic.name() + " " + l + " " + w, b);
					if (w == 60) {
						b.leftJustify = true;
						b.setRect(0, 0, w, 20);
						styled("B left " + ic.name() + " " + l + " " + w, b);
					}
					b.destroy();
				}
			}
		}
		clearListeners();
	}

	static void styled(String label, RedButton b) {
		RenderedTextBlock t = (RenderedTextBlock) HudOracle.get(b, "text");
		Image im = b.icon();
		p(label + " " + f(t.left()) + " " + f(t.top()) + " " + f(im.x) + " " + f(im.y));
	}

	static void misc() {
		Banner b = new Banner(BannerSprites.get(BannerSprites.Type.GAME_OVER));
		b.show(0xFF0000, 0.5f, 1f);
		dump("banner", b);
		for (float e : new float[]{0.2f, 0.4f, 0.5f, 0.6f, 0.3f, 0.3f}) {
			Game.elapsed = e;
			b.update();
			dump("banner " + f(e), b);
		}
		b = new Banner(Assets_BANNERS());
		b.show(0xFFFFFF, 0.3f);
		Game.elapsed = 0.1f;
		b.update();
		dump("banner texture", b);

		Camera.main.scroll.set(10, 20);
		Compass c = new Compass(EXIT);
		c.update();
		dump("compass", c);
		Camera.main.scroll.set(-30, 50);
		c.update();
		dump("compass moved", c);
		Compass hidden = new Compass(RAT);
		hidden.update();
		dump("compass hidden", hidden);
		Camera.main.scroll.set(0, 0);

		CurrencyIndicator ci = new CurrencyIndicator();
		ci.setRect(0, 0, 24, 26);
		Game.elapsed = 0;
		ci.update();
		dump("currency", ci);
		Dungeon.energy = 3;
		Game.elapsed = 1.5f;
		ci.update();
		dump("currency energy", ci);
		Game.elapsed = 1f;
		ci.update();
		dump("currency fading", ci);
		Dungeon.energy = 0;
	}

	static String Assets_BANNERS() {
		return com.shatteredpixel.shatteredpixeldungeon.Assets.Interfaces.BANNERS;
	}

	static void inventoryPane() {
		Camera ui = PixelScene.uiCamera;
		InventoryPane.lastBag = null;
		InventoryPane ip = new InventoryPane();
		ip.camera = ui;
		ip.setPos(ui.width - InventoryPane.WIDTH, ui.height - InventoryPane.HEIGHT);
		dump("inventorypane", ip);
		Dungeon.energy = 12;
		InventoryPane.lastBag = pouch;
		hero.belongings.armor = null;
		InventoryPane.refresh();
		hero.ready = false;
		ip.update();
		dump("inventorypane pouch", ip);
		hero.ready = true;
		hero.belongings.armor = (ClothArmor) new ClothArmor().identify();
		Dungeon.energy = 0;
		InventoryPane.lastBag = null;
		ip.destroy();
		clearListeners();
	}

	static void menus() {
		Camera ui = PixelScene.uiCamera;
		RightClickMenu r = new RightClickMenu(food);
		r.camera = ui;
		r.setPos(10, 20);
		dump("rightclick", r);
		r.setPos(ui.width - 5, ui.height - 5);
		dump("rightclick corner", r);
		r.destroy();

		r = new RightClickMenu(Icons.get(Icons.INFO), "A menu title long enough to wrap", "First", "Second option");
		r.camera = ui;
		r.setPos(0, 0);
		dump("rightclick plain", r);
		r.destroy();

		RadialMenu m = new RadialMenu("Prompt", "Some description text for the menu.", new String[]{"One", "Two", "Three"},
				new Image[]{Icons.get(Icons.INFO), Icons.get(Icons.TALENT), Icons.get(Icons.BACKPACK)});
		dump("radial", m);
		m.destroy();
		clearListeners();
	}

	// ---------------- what the buttons do ----------------

	static void hover(String label, Object button) {
		p("H " + label + " " + HudOracle.call(button, "hoverText"));
	}

	static void events() throws Exception {
		Camera ui = PixelScene.uiCamera;
		HudOracle.sceneUp();
		hero.sprite = new CharSprite();
		Random.pushGenerator(99);

		clearListeners();
		boolean large = SPDSettings.interfaceSize() != 0;
		StatusPane sp = new StatusPane(large);
		sp.camera = ui;
		sp.setRect(0, large ? ui.height - 39 : 0, ui.width, 0);
		hover("hero", HudOracle.get(sp, "heroInfo"));
		HudOracle.input("hero", () -> UiCoreOracle.tapCenter((Component) HudOracle.get(sp, "heroInfo")));
		sp.destroy();

		clearListeners();
		MenuPane mp = new MenuPane();
		mp.camera = ui;
		mp.setPos(ui.width - MenuPane.WIDTH, 0);
		hover("menu", HudOracle.get(mp, "btnMenu"));
		hover("journal", HudOracle.get(mp, "btnJournal"));
		hover("depth", HudOracle.get(mp, "depthButton"));
		HudOracle.input("menu", () -> UiCoreOracle.tapCenter((Component) HudOracle.get(mp, "btnMenu")));
		HudOracle.input("journal", () -> UiCoreOracle.tapCenter((Component) HudOracle.get(mp, "btnJournal")));
		HudOracle.input("depth", () -> UiCoreOracle.tapCenter((Component) HudOracle.get(mp, "depthButton")));
		level.feeling = Level.Feeling.WATER;
		hover("depth feeling", HudOracle.get(mp, "depthButton"));
		HudOracle.input("depth feeling", () -> UiCoreOracle.tapCenter((Component) HudOracle.get(mp, "depthButton")));
		level.feeling = Level.Feeling.NONE;
		HudOracle.input("escape", () -> UiCoreOracle.key(Input.Keys.ESCAPE));
		mp.destroy();

		clearListeners();
		Toolbar tb = new Toolbar();
		tb.camera = ui;
		tb.setRect(0, ui.height - tb.height(), ui.width, tb.height());
		Object inv = HudOracle.get(tb, "btnInventory");
		Object search = HudOracle.get(tb, "btnSearch");
		hover("inventory", inv);
		hover("search", search);
		hover("wait", HudOracle.get(tb, "btnWait"));
		HudOracle.input("inventory", () -> UiCoreOracle.tapCenter((Component) inv));
		HudOracle.input("search", () -> UiCoreOracle.tapCenter((Component) search));
		p("S examining " + tb.examining);
		Object[] quick = (Object[]) HudOracle.get(tb, "btnQuick");
		Object slot2 = HudOracle.get(quick[2], "slot");
		hover("quickslot 0", HudOracle.get(quick[0], "slot"));
		hover("quickslot 2", slot2);
		HudOracle.input("quickslot empty", () -> UiCoreOracle.tapCenter((Component) slot2));
		hero.curAction = new HeroAction.Move(30);
		HudOracle.input("inventory busy", () -> UiCoreOracle.tapCenter((Component) inv));
		p("S curAction " + (hero.curAction != null));
		tb.destroy();

		clearListeners();
		BuffIndicator bi = new BuffIndicator(rat, true);
		bi.camera = ui;
		bi.setRect(0, 0, 142, 16);
		Object first = ((java.util.LinkedHashMap<?, ?>) HudOracle.get(bi, "buffButtons")).values().iterator().next();
		hover("buff", first);
		HudOracle.input("buff", () -> UiCoreOracle.tapCenter((Component) first));
		bi.destroy();

		clearListeners();
		BossHealthBar.assignBoss(rat);
		BossHealthBar bb = new BossHealthBar();
		bb.camera = ui;
		bb.setPos(0, 30);
		hover("boss", HudOracle.get(bb, "bossInfo"));
		HudOracle.input("boss", () -> UiCoreOracle.tapCenter((Component) HudOracle.get(bb, "bossInfo")));
		// the skull's corner, clear of the buff icons
		HudOracle.input("boss skull", () -> UiCoreOracle.tap(ui, bb.left() + 2, bb.top() + 2));
		bb.destroy();
		BossHealthBar.assignBoss(null);

		clearListeners();
		TargetHealthIndicator thi = new TargetHealthIndicator();
		QuickSlotButton.lastTarget = null;
		DangerIndicator di = new DangerIndicator();
		di.camera = ui;
		di.setPos(ui.width - 24, 50);
		di.update();
		hover("danger", di);
		HudOracle.input("danger", () -> UiCoreOracle.tapCenter(di));
		p("S danger " + (QuickSlotButton.lastTarget == rat) + " " + (thi.target() == rat) + " "
				+ HudOracle.get(di, "enemyIndex"));
		di.destroy();

		clearListeners();
		ResumeIndicator ri = new ResumeIndicator();
		ri.camera = ui;
		ri.setPos(ui.width - 24, 160);
		hero.lastAction = new HeroAction.Move(30);
		hero.curAction = null;
		ri.update();
		hover("resume", ri);
		HudOracle.input("resume", () -> UiCoreOracle.tapCenter(ri));
		p("S resume " + (hero.curAction instanceof HeroAction.Move) + " " + (hero.lastAction == null));
		hero.curAction = null;
		ri.destroy();

		clearListeners();
		InventoryPane.lastBag = null;
		InventoryPane ip = new InventoryPane();
		ip.camera = ui;
		ip.setPos(0, 0);
		@SuppressWarnings("unchecked")
		ArrayList<InventorySlot> bagItems = (ArrayList<InventorySlot>) HudOracle.get(ip, "bagItems");
		hover("pane food", bagItems.get(0));
		HudOracle.input("pane food", () -> UiCoreOracle.tapCenter(bagItems.get(0)));
		@SuppressWarnings("unchecked")
		ArrayList<Component> bags = (ArrayList<Component>) HudOracle.get(ip, "bags");
		hover("pane bag", bags.get(1));
		HudOracle.input("pane bag", () -> UiCoreOracle.tapCenter(bags.get(1)));
		p("S lastBag " + (InventoryPane.lastBag == pouch));
		InventoryPane.lastBag = null;
		ip.destroy();

		Random.popGenerator();
		hero.sprite = null;
		HudOracle.sceneDown();
	}
}
