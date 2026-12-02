import com.shatteredpixel.shatteredpixeldungeon.Assets;
import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.GamesInProgress;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndGameInProgress;
import com.shatteredpixel.shatteredpixeldungeon.scenes.*;
import com.shatteredpixel.shatteredpixeldungeon.ui.*;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Gizmo;
import com.watabou.noosa.ui.Component;
import com.watabou.utils.Random;

// The cases MenuScenesOracle prints (see its header). Every case is rebuilt in the same order by
// tests/spec/scenes_menu.spec.luau.
//
// Each screen: 360x640 and 640x360 (mobile portrait and landscape), 1280x720 and 1920x1080 at
// density 1 with the mobile interface, and 1920x1080 with the full one. Random is seeded around
// each scene, so TitleBackground draws the same layers on both sides; its static layers carry over
// from one scene to the next, as they do in the game.
public class MenuScenesCases {

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static String f(float v) {
		return UiCoreOracle.f(v);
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

	static void run() throws Exception {
		SPDSettings.intro(true);
		SPDSettings.news(true);
		SPDSettings.updates(true);
		SPDSettings.victoryNagged(false);
		SPDSettings.challenges(0);
		SPDSettings.customSeed("");
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			String screen = s[0] + "x" + s[1] + "i" + s[3];
			Random.pushGenerator(4242);
			title(screen);
			welcome(screen);
			about(screen);
			supporter(screen);
			start(screen);
			heroSelect(screen);
			amulet(screen);
			rankings(screen);
			news(screen);
			changes(screen);
			journal(screen);
			p("R " + Random.Int(1000000));
			Random.popGenerator();
		}
		scores();
		extras();
		if (MenuScenesOracle.current != null) MenuScenesOracle.current.destroy();
	}

	static void zoom(String screen) {
		p("Z " + screen + " " + PixelScene.defaultZoom + " " + Camera.main.width + " " + Camera.main.height);
	}

	static void tap(String label, Object button) {
		MenuScenesOracle.input(label, () -> UiCoreOracle.tapCenter((Component) button));
	}

	// a few frames of a scene, Game.elapsed seconds each
	static void frames(Gizmo scene, int n, float elapsed) {
		for (int i = 0; i < n; i++) {
			Game.elapsed = elapsed;
			scene.update();
		}
		Game.elapsed = 0;
	}

	// ---------------- TitleScene ----------------

	static void title(String screen) {
		MenuScenesOracle.musicPlaying(new String[]{Assets.Music.THEME_1, Assets.Music.THEME_2}, new float[]{1, 1});
		TitleScene ts = (TitleScene) MenuScenesOracle.show(new TitleScene());
		zoom(screen);
		dump("title " + screen, ts);
		// the background after it scrolled: layers moved off the top come back at the bottom
		frames(ts, 12, 1.5f);
		dump("title background " + screen, UiCoreOracle.members(ts).get(0));
		for (String b : new String[]{"btnPlay", "btnSupport", "btnRankings", "btnJournal", "btnNews",
				"btnChanges", "btnSettings", "btnAbout"}) {
			tap("title " + b, MenuScenesOracle.get(ts, b));
		}
		// the chevron fades the buttons out; a tap anywhere fades them back in
		tap("title btnFade", MenuScenesOracle.get(ts, "btnFade"));
		frames(ts, 3, 0.2f);
		p("S title faded " + MenuScenesOracle.get(ts, "uiAlpha") + " "
				+ ((Component) MenuScenesOracle.get(ts, "btnPlay")).active);
		UiCoreOracle.tap(Camera.main, 2, 2);
		frames(ts, 3, 0.2f);
		p("S title unfaded " + MenuScenesOracle.get(ts, "uiAlpha") + " "
				+ ((Component) MenuScenesOracle.get(ts, "btnPlay")).active);
		dump("title faded back " + screen, (Gizmo) MenuScenesOracle.get(ts, "btnPlay"));
	}

	// ---------------- WelcomeScene ----------------

	// a first start (the intro), an update from before v4.0.0, a patch since v4.0.0, a version
	// newer than this one, and the same version, which goes straight to the title
	static void welcome(String screen) {
		int[] previous = {0, 850, 911, 999, 932};
		boolean[] intro = {true, false, false, false, false};
		for (int i = 0; i < previous.length; i++) {
			SPDSettings.version(previous[i]);
			SPDSettings.intro(intro[i]);
			MenuScenesOracle.musicPlaying(new String[]{Assets.Music.THEME_1, Assets.Music.THEME_2}, new float[]{1, 1});
			WelcomeScene ws = (WelcomeScene) MenuScenesOracle.show(new WelcomeScene());
			MenuScenesOracle.did("welcome made " + previous[i] + " " + screen);
			dump("welcome " + previous[i] + " " + screen, ws);
			for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(ws))) {
				if (g instanceof StyledButton) {
					tap("welcome " + previous[i] + " " + ((StyledButton) g).text(), g);
					p("S welcome version " + SPDSettings.version() + " " + SPDSettings.intro());
					SPDSettings.version(previous[i]);
					SPDSettings.intro(intro[i]);
				}
			}
		}
		SPDSettings.intro(true);
	}

	static void back(String label) {
		MenuScenesOracle.input(label, () -> UiCoreOracle.key(com.badlogic.gdx.Input.Keys.ESCAPE));
	}

	static ExitButton exitButton(Gizmo scene) {
		for (Gizmo g : UiCoreOracle.members((com.watabou.noosa.Group) scene)) {
			if (g instanceof ExitButton) return (ExitButton) g;
		}
		return null;
	}

	// ---------------- AboutScene, SupporterScene ----------------

	static void about(String screen) {
		AboutScene as = (AboutScene) MenuScenesOracle.show(new AboutScene());
		dump("about " + screen, as);
		tap("about exit", exitButton(as));
		back("about back");
	}

	static void supporter(String screen) {
		SupporterScene ss = (SupporterScene) MenuScenesOracle.show(new SupporterScene());
		dump("supporter " + screen, ss);
		tap("supporter exit", exitButton(ss));
		back("supporter back");
	}

	// ---------------- StartScene, WndGameInProgress ----------------

	static final long NOW = 1_000_000_000_000L;

	// a game in a slot, as GamesInProgress.set records it from the dungeon and its hero
	static void game(int slot, HeroClass cl, HeroSubClass sub, int lvl, int depth, int challenges, long ago,
			String customSeed, boolean daily, boolean replay, boolean armor) {
		Hero hero = new Hero();
		hero.heroClass = cl;
		hero.subClass = sub;
		hero.lvl = lvl;
		hero.exp = lvl * 2;
		hero.HT = 20 + 5 * lvl;
		hero.HP = hero.HT - 3;
		if (armor) hero.belongings.armor = new LeatherArmor();
		Dungeon.hero = hero;
		Dungeon.lastPlayed = NOW - ago;
		Dungeon.depth = depth;
		Dungeon.challenges = challenges;
		Dungeon.seed = 123456789L * slot;
		Dungeon.customSeedText = customSeed;
		Dungeon.daily = daily;
		Dungeon.dailyReplay = replay;
		Statistics.goldCollected = 100 * slot + 7;
		Statistics.deepestFloor = depth + 1;
		GamesInProgress.set(slot);
		Dungeon.hero = null;
		Dungeon.challenges = 0;
		Dungeon.daily = Dungeon.dailyReplay = false;
	}

	static java.util.ArrayList<RedButton> redButtons(com.watabou.noosa.Group g) {
		java.util.ArrayList<RedButton> out = new java.util.ArrayList<>();
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof RedButton) out.add((RedButton) m);
		}
		return out;
	}

	static void clearGames() {
		for (int i = 1; i <= GamesInProgress.MAX_SLOTS; i++) GamesInProgress.delete(i);
	}

	static void startScene(String label) {
		StartScene st = (StartScene) MenuScenesOracle.show(new StartScene());
		dump("start " + label, st);
		p("S start curSlot " + GamesInProgress.curSlot);
	}

	static void start(String screen) {
		Game.realTime = NOW;
		SPDSettings.gamesInProgressSort("level");
		clearGames();
		startScene("none " + screen);
		for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(MenuScenesOracle.current))) {
			if (g.getClass().getSimpleName().equals("SaveSlotButton")) tap("start new slot", g);
		}
		p("S start curSlot " + GamesInProgress.curSlot);
		back("start back");

		game(1, HeroClass.WARRIOR, HeroSubClass.NONE, 3, 2, 0, 90_000L, "", false, false, false);
		game(2, HeroClass.MAGE, HeroSubClass.BATTLEMAGE, 12, 9, 3, 5L * 60 * 60_000, "2026-12-01", true, false, true);
		startScene("two " + screen);

		game(3, HeroClass.ROGUE, HeroSubClass.NONE, 7, 5, 0, 3L * 24 * 60 * 60_000, "ABC-DEF-GHI", false, false, false);
		game(4, HeroClass.HUNTRESS, HeroSubClass.SNIPER, 20, 17, 1, 4L * 30 * 24 * 60 * 60_000, "2026-11-30", true, true, true);
		game(5, HeroClass.DUELIST, HeroSubClass.NONE, 1, 1, 0, 30_000L, "", false, false, false);
		startScene("five " + screen);
		for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(MenuScenesOracle.current))) {
			if (g instanceof StyledButton) {
				tap("start sort", g);
				p("S start sort " + SPDSettings.gamesInProgressSort());
			}
		}
		startScene("five recent " + screen);
		for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(MenuScenesOracle.current))) {
			if (g.getClass().getSimpleName().equals("SaveSlotButton")) tap("start slot", g);
		}

		game(6, HeroClass.CLERIC, HeroSubClass.NONE, 2, 1, 0, 100L * 30 * 24 * 60 * 60_000, "", false, false, false);
		startScene("six " + screen);
		SPDSettings.gamesInProgressSort("level");

		// each slot's window, and what its buttons do; the erase is confirmed on the last
		for (int slot = 1; slot <= 6; slot++) {
			WndGameInProgress wnd = new WndGameInProgress(slot);
			MenuScenesOracle.current.add(wnd);
			dump("wndgame " + slot + " " + screen, wnd);
			int buttons = redButtons(wnd).size();
			wnd.destroy();
			MenuScenesOracle.current.erase(wnd);
			// each button on a window of its own: what a tap does is printed and the window closed
			for (int i = 0; i < buttons; i++) {
				WndGameInProgress w = new WndGameInProgress(slot);
				MenuScenesOracle.current.add(w);
				RedButton b = redButtons(w).get(i);
				tap("wndgame " + slot + " " + b.text(), b);
				p("S wndgame curSlot " + GamesInProgress.curSlot);
			}
		}
		com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions confirm = null;
		WndGameInProgress last = new WndGameInProgress(6);
		MenuScenesOracle.current.add(last);
		for (Gizmo g : UiCoreOracle.members(last)) {
			if (g instanceof RedButton && ((RedButton) g).text().equals(
					com.shatteredpixel.shatteredpixeldungeon.messages.Messages.get(WndGameInProgress.class, "erase"))) {
				UiCoreOracle.tapCenter((Component) g);
			}
		}
		for (Gizmo g : UiCoreOracle.members(MenuScenesOracle.current)) {
			if (g instanceof com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions) {
				confirm = (com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions) g;
			}
		}
		dump("wndgame erase confirm " + screen, confirm);
		final com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions c = confirm;
		MenuScenesOracle.input("wndgame erase yes", () -> MenuScenesOracle.call1(c, "onSelect", 0));
		p("S wndgame erased " + (GamesInProgress.check(6) == null));
		clearGames();
		Dungeon.customSeedText = "";
	}

	// ---------------- HeroSelectScene ----------------

	static HeroSelectScene heroScene(String label) {
		HeroSelectScene hs = (HeroSelectScene) MenuScenesOracle.show(new HeroSelectScene());
		MenuScenesOracle.did("hero made " + label);
		dump("hero " + label, hs);
		return hs;
	}

	@SuppressWarnings("unchecked")
	static java.util.ArrayList<StyledButton> heroBtns(HeroSelectScene hs) {
		return (java.util.ArrayList<StyledButton>) MenuScenesOracle.get(hs, "heroBtns");
	}

	static void heroSelect(String screen) {
		Game.realTime = NOW;
		SPDSettings.lastDaily(0);
		SPDSettings.victoryNagged(true);
		GamesInProgress.selectedClass = null;

		// a first run: the intro hides the options and the exit; only the warrior is unlocked
		SPDSettings.intro(true);
		HeroSelectScene hs = heroScene("intro " + screen);
		java.util.ArrayList<StyledButton> btns = heroBtns(hs);
		tap("hero mage locked", btns.get(1));
		tap("hero warrior", btns.get(0));
		p("S hero selected " + GamesInProgress.selectedClass);
		frames(hs, 1, 0.1f);
		dump("hero warrior " + screen, hs);
		tap("hero warrior again", btns.get(0));
		tap("hero info", MenuScenesOracle.get(hs, "infoButton"));
		// in portrait the interface fades after 4 seconds, and a tap brings it back
		frames(hs, 6, 1f);
		p("S hero fade " + MenuScenesOracle.get(hs, "uiAlpha"));
		dump("hero faded " + screen, (Gizmo) MenuScenesOracle.get(hs, "startBtn"));
		UiCoreOracle.tap(Camera.main, 2, 2);
		frames(hs, 2, 0.3f);
		p("S hero unfade " + MenuScenesOracle.get(hs, "uiAlpha"));
		if (PixelScene.landscape()) {
			tap("hero chevron", MenuScenesOracle.get(hs, "btnFade"));
			frames(hs, 3, 0.25f);
			p("S hero chevron " + MenuScenesOracle.get(hs, "uiAlpha"));
			UiCoreOracle.tap(Camera.main, 2, 2);
			frames(hs, 3, 0.25f);
			p("S hero chevron back " + MenuScenesOracle.get(hs, "uiAlpha"));
		}
		tap("hero start", MenuScenesOracle.get(hs, "startBtn"));
		p("S hero seed " + Dungeon.seed + " " + Dungeon.daily);
		back("hero back intro");

		// not the first run, two classes unlocked and a victory: the options pane and its buttons
		SPDSettings.intro(false);
		Badges.unlock(Badges.Badge.UNLOCK_MAGE);
		Badges.unlock(Badges.Badge.VICTORY);
		SPDSettings.customSeed("ABC-DEF-GHI");
		SPDSettings.challenges(5);
		GamesInProgress.selectedClass = HeroClass.MAGE;
		hs = heroScene("options " + screen);
		tap("hero options", MenuScenesOracle.get(hs, "btnOptions"));
		Gizmo pane = (Gizmo) MenuScenesOracle.get(hs, "optionsPane");
		frames(hs, 1, 0.1f);
		dump("hero options pane " + screen, pane);
		@SuppressWarnings("unchecked")
		java.util.ArrayList<StyledButton> opts = (java.util.ArrayList<StyledButton>) MenuScenesOracle.get(pane, "buttons");
		for (int i = 0; i < opts.size() - 1; i++) {
			tap("hero option " + i, opts.get(i));
		}
		// the daily window: start one
		SPDSettings.lastDaily(0);
		tapKeep(opts.get(1));
		com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions daily = null;
		for (Gizmo g : UiCoreOracle.members(hs)) {
			if (g instanceof com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions) {
				daily = (com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions) g;
			}
		}
		dump("hero daily " + screen, daily);
		final com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions dw = daily;
		MenuScenesOracle.input("hero daily yes", () -> MenuScenesOracle.call1(dw, "onSelect", 0));
		p("S hero daily " + Dungeon.daily + " " + Dungeon.dailyReplay + " " + SPDSettings.lastDaily() + " " + Dungeon.seed);
		frames(hs, 1, 0.1f);
		dump("hero daily button " + screen, opts.get(1));
		// the randomize window: confirm with the challenges randomized too
		tapKeep(opts.get(opts.size() - 1));
		Gizmo rnd = null;
		for (Gizmo g : UiCoreOracle.members(hs)) {
			if (g.getClass().getSimpleName().equals("WndRandomize")) rnd = g;
		}
		dump("hero randomize " + screen, rnd);
		java.util.ArrayList<Gizmo> checks = new java.util.ArrayList<>();
		for (Gizmo g : UiCoreOracle.members((com.watabou.noosa.Group) rnd)) {
			if (g instanceof CheckBox) checks.add(g);
		}
		Object chkChals = checks.get(1);
		UiCoreOracle.tapCenter((Component) chkChals);
		dump("hero randomize chals " + screen, rnd);
		Object confirm = null;
		for (Gizmo g : UiCoreOracle.members((com.watabou.noosa.Group) rnd)) {
			if (g instanceof RedButton) confirm = g;
		}
		tap("hero randomize confirm", confirm);
		p("S hero randomized " + GamesInProgress.selectedClass + " " + GamesInProgress.randomizedClass + " "
				+ SPDSettings.challenges());
		dump("hero randomized " + screen, hs);
		back("hero back");

		Badges.disown(Badges.Badge.UNLOCK_MAGE);
		Badges.disown(Badges.Badge.VICTORY);
		SPDSettings.customSeed("");
		SPDSettings.challenges(0);
		SPDSettings.intro(true);
		GamesInProgress.selectedClass = null;
		Dungeon.daily = Dungeon.dailyReplay = false;
	}

	// a tap whose window stays open
	static void tapKeep(Object button) {
		UiCoreOracle.tapCenter((Component) button);
		MenuScenesOracle.clearSwitch();
	}

	// ---------------- AmuletScene ----------------

	// with its text and without; the stars it sparkles over a few seconds; staying. Leaving is a
	// win (Dungeon.win with a hero and the rankings), which needs a finished run: not printed.
	static void amulet(String screen) {
		AmuletScene.noText = false;
		AmuletScene as = (AmuletScene) MenuScenesOracle.show(new AmuletScene());
		dump("amulet " + screen, as);
		frames(as, 8, 0.75f);
		dump("amulet stars " + screen, as);
		tap("amulet stay", MenuScenesOracle.get(as, "btnStay"));
		AmuletScene.noText = true;
		as = (AmuletScene) MenuScenesOracle.show(new AmuletScene());
		dump("amulet notext " + screen, as);
		back("amulet back");
		AmuletScene.noText = false;
	}

	// ---------------- Rankings, RankingsScene ----------------

	static com.shatteredpixel.shatteredpixeldungeon.Rankings.Record record(HeroClass cl, boolean win, boolean ascending,
			int depth, int level, Class<?> cause, String seed, boolean daily, int score, String id) {
		com.shatteredpixel.shatteredpixeldungeon.Rankings.Record r = new com.shatteredpixel.shatteredpixeldungeon.Rankings.Record();
		r.heroClass = cl;
		r.win = win;
		r.ascending = ascending;
		r.depth = depth;
		r.herolevel = level;
		r.cause = cause;
		r.customSeed = seed;
		r.daily = daily;
		r.score = score;
		r.armorTier = 1;
		r.gameID = id;
		r.date = "2026-12-01";
		r.version = "v4.0.3";
		return r;
	}

	static void rankingsState(int count, int total, int won, int last, boolean daily) {
		com.shatteredpixel.shatteredpixeldungeon.Rankings R = com.shatteredpixel.shatteredpixeldungeon.Rankings.INSTANCE;
		HeroClass[] classes = HeroClass.values();
		Class<?>[] causes = {com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat.class,
				com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hunger.class, null,
				com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Snake.class};
		R.records = new java.util.ArrayList<>();
		for (int i = 0; i < count; i++) {
			R.records.add(record(classes[i % classes.length], i % 5 == 0, i % 10 == 5, i == 3 ? 0 : 1 + i * 2,
					i == 4 ? 0 : 3 + i, causes[i % causes.length], i % 7 == 2 ? "ABC-DEF-GHI" : "",
					i % 6 == 1, 5000 - i * 300, "id" + i));
		}
		R.totalNumber = total;
		R.wonNumber = won;
		R.lastRecord = last;
		R.latestDaily = daily ? record(HeroClass.MAGE, false, false, 3, 4,
				com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat.class, "2026-12-01", true, 900, "daily") : null;
	}

	static void rankingsScene(String label) {
		MenuScenesOracle.musicPlaying(new String[]{Assets.Music.THEME_1, Assets.Music.THEME_2}, new float[]{1, 1});
		RankingsScene rs = (RankingsScene) MenuScenesOracle.show(new RankingsScene());
		MenuScenesOracle.did("rankings made " + label);
		dump("rankings " + label, rs);
	}

	static void rankings(String screen) {
		com.shatteredpixel.shatteredpixeldungeon.Rankings R = com.shatteredpixel.shatteredpixeldungeon.Rankings.INSTANCE;
		rankingsState(0, 0, 0, 0, false);
		rankingsScene("none " + screen);
		back("rankings back");

		rankingsState(4, 4, 1, 2, false);
		rankingsScene("four " + screen);
		rankingsState(11, 23, 5, 7, true);
		rankingsScene("full " + screen);
		// WndRanking loads the record's game (Generator.fullReset draws from the generator): the
		// windows of another package are opened under a generator of their own, so the scene's
		// draws stay comparable whatever the window does
		Random.pushGenerator(77);
		boolean row = false;
		for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(MenuScenesOracle.current))) {
			if (g instanceof IconButton && !(g instanceof ExitButton)) tap("rankings dailies", g);
			if (g instanceof RankingsScene.Record && !row) {
				tap("rankings row", g);
				row = true;
			}
		}
		Random.popGenerator();
		// the scene clears the daily flag when it is left, so a daily opens WndDailies only on arrival
		Dungeon.daily = true;
		rankingsScene("daily " + screen);
		p("S rankings daily after " + Dungeon.daily);

		// the table saved and read back
		R.save();
		R.unload();
		p("S rankings unloaded " + (R.records == null) + " " + R.totalNumber);
		R.load();
		StringBuilder sb = new StringBuilder("S rankings loaded " + R.records.size() + " " + R.lastRecord + " "
				+ R.totalNumber + " " + R.wonNumber + " " + (R.latestDaily != null));
		for (com.shatteredpixel.shatteredpixeldungeon.Rankings.Record r : R.records) {
			sb.append(" | ").append(r.heroClass).append(' ').append(r.win).append(' ').append(r.depth).append(' ')
					.append(r.herolevel).append(' ').append(r.score).append(' ').append(r.customSeed).append(' ')
					.append(r.daily).append(' ').append(r.desc());
		}
		p(sb.toString());
		R.unload();
		R.dailyScoreHistory.clear();
	}

	// Rankings.calculateScore for a run of this version and one from before v1.3.0
	static void scores() {
		Statistics.reset();
		Hero hero = new Hero();
		hero.lvl = 6;
		Dungeon.hero = hero;
		Statistics.deepestFloor = 5;
		Statistics.goldCollected = 420;
		Statistics.floorsExplored.put(1, 0.75f);
		Statistics.floorsExplored.put(2, 1f);
		Statistics.floorsExplored.put(3, 0.333f);
		Statistics.bossScores[0] = 1000;
		Statistics.questScores[1] = 500;
		Dungeon.challenges = 3;
		int[] versions = {932, 600};
		boolean[] won = {false, true};
		for (int v : versions) {
			for (boolean w : won) {
				Dungeon.initialVersion = v;
				Statistics.gameWon = w;
				Statistics.ascended = w;
				Statistics.heldItemValue = 0;
				int s = com.shatteredpixel.shatteredpixeldungeon.Rankings.INSTANCE.calculateScore();
				p("S score " + v + " " + w + " " + s + " " + Statistics.progressScore + " " + Statistics.treasureScore
						+ " " + Statistics.exploreScore + " " + Statistics.totalBossScore + " "
						+ Statistics.totalQuestScore + " " + f(Statistics.winMultiplier) + " "
						+ f(Statistics.chalMultiplier));
			}
		}
		Dungeon.hero = null;
		Dungeon.challenges = 0;
		Statistics.reset();
	}

	// ---------------- NewsScene ----------------

	static final long DAY_MS = 24L * 60 * 60_000;

	static com.shatteredpixel.shatteredpixeldungeon.services.news.NewsArticle article(int i, String icon) {
		com.shatteredpixel.shatteredpixeldungeon.services.news.NewsArticle a =
				new com.shatteredpixel.shatteredpixeldungeon.services.news.NewsArticle();
		a.title = "Article number " + i + (i % 2 == 0 ? " with a longer title" : "");
		a.summary = "The summary of article " + i + ".";
		a.URL = "https://example.com/" + i;
		// noon UTC, the same day in any time zone near it
		a.date = new java.util.Date(20500L * DAY_MS + 12 * 60 * 60_000L - i * 3 * DAY_MS);
		a.icon = icon;
		return a;
	}

	// a news service that finds its articles at once
	static void newsService(int count) {
		final java.util.ArrayList<com.shatteredpixel.shatteredpixeldungeon.services.news.NewsArticle> list =
				new java.util.ArrayList<>();
		String[] icons = {"ICON: NEWS", "ITEM: 12", "interfaces/icons.png, 0, 0, 16, 16", null, "ICON: BOGUS"};
		for (int i = 0; i < count; i++) list.add(article(i, icons[i % icons.length]));
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.service =
				new com.shatteredpixel.shatteredpixeldungeon.services.news.NewsService() {
					@Override
					public void checkForArticles(boolean useMetered, boolean forceHTTPS, NewsResultCallback callback) {
						callback.onArticlesFound(new java.util.ArrayList<>(list));
					}
				};
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.clearArticles();
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.checkForNews();
	}

	static NewsScene newsScene(String label) {
		NewsScene ns = (NewsScene) MenuScenesOracle.show(new NewsScene());
		dump("news " + label, ns);
		return ns;
	}

	static void news(String screen) {
		SPDSettings.WiFi(false);
		SPDSettings.news(true);
		newsScene("offline " + screen);
		back("news back");
		SPDSettings.news(false);
		NewsScene ns = newsScene("disabled " + screen);
		for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(ns))) {
			if (g.getClass().getSimpleName().equals("NewsInfo")) {
				for (Gizmo m : UiCoreOracle.members((com.watabou.noosa.Group) g)) {
					if (m instanceof RedButton) tap("news enable", m);
				}
			}
		}
		p("S news " + SPDSettings.news());

		for (int count : new int[]{3, 9}) {
			newsService(count);
			SPDSettings.newsLastRead(20500L * DAY_MS - 4 * DAY_MS);
			ns = newsScene("articles " + count + " " + screen);
			for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(ns))) {
				if (g.getClass().getSimpleName().equals("ArticleButton")) {
					tap("news article", g);
					p("S news read " + SPDSettings.newsLastRead());
				}
			}
		}
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.service = null;
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.clearArticles();
		SPDSettings.newsLastRead(0);
		SPDSettings.news(true);
	}

	// ---------------- ChangesScene ----------------

	static void changes(String screen) {
		boolean all = Game.width == 640 || Game.width == 1280;
		for (int sel = 0; sel <= 8; sel++) {
			if (sel > 0 && !all) break;
			ChangesScene.changesSelected = sel;
			MenuScenesOracle.musicPlaying(new String[]{Assets.Music.THEME_1, Assets.Music.THEME_2}, new float[]{1, 1});
			ChangesScene cs = (ChangesScene) MenuScenesOracle.show(new ChangesScene());
			dump("changes " + sel + " " + screen, cs);
			if (sel == 0 || sel == 8) {
				// a change with one message and one with several, as a tap on the list reaches them
				com.shatteredpixel.shatteredpixeldungeon.ui.ScrollPane list = null;
				for (Gizmo g : UiCoreOracle.members(cs)) {
					if (g instanceof com.shatteredpixel.shatteredpixeldungeon.ui.ScrollPane
							&& MenuScenesOracle.get(cs, "rightScroll") != g) list = (com.shatteredpixel.shatteredpixeldungeon.ui.ScrollPane) g;
				}
				int clicked = 0;
				for (Gizmo info : UiCoreOracle.members(list.content())) {
					if (!(info instanceof com.shatteredpixel.shatteredpixeldungeon.ui.changelist.ChangeInfo)) continue;
					for (Gizmo b : UiCoreOracle.members((com.watabou.noosa.Group) info)) {
						if (b instanceof com.shatteredpixel.shatteredpixeldungeon.ui.changelist.ChangeButton && clicked < 2) {
							Component c = (Component) b;
							final com.shatteredpixel.shatteredpixeldungeon.ui.ScrollPane l = list;
							MenuScenesOracle.input("changes click " + clicked, () -> l.onClick(c.centerX(), c.centerY()));
							clicked++;
							Object right = MenuScenesOracle.get(cs, "rightScroll");
							if (right != null) dump("changes right " + clicked + " " + screen, (Gizmo) right);
						}
					}
				}
			}
			for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(cs))) {
				if (g instanceof StyledButton) {
					tap("changes select " + ((StyledButton) g).text(), g);
					p("S changes " + ChangesScene.changesSelected);
					ChangesScene.changesSelected = sel;
				}
			}
		}
		back("changes back");
		ChangesScene.changesSelected = 0;
	}

	// ---------------- JournalScene ----------------

	// The tab in the panel is WndJournal's (the windows package): it is taken out of the scene
	// before the dump and printed by its class.
	static JournalScene journalScene(String label) {
		MenuScenesOracle.musicPlaying(new String[]{Assets.Music.THEME_1, Assets.Music.THEME_2}, new float[]{1, 1});
		JournalScene js = (JournalScene) MenuScenesOracle.show(new JournalScene());
		for (Gizmo g : new java.util.ArrayList<>(UiCoreOracle.members(js))) {
			if (g.getClass().getName().contains("WndJournal$")) {
				p("S journal tab " + g.getClass().getSimpleName());
				js.remove(g);
				g.destroy();
			}
		}
		dump("journal " + label, js);
		return js;
	}

	// under a generator of its own: WndJournal's tabs (another package's) draw from it
	static void journal(String screen) {
		Random.pushGenerator(78);
		JournalScene js = journalScene("0 " + screen);
		for (int i = 1; i <= 4; i++) {
			int idx = i % 4;
			java.util.ArrayList<StyledButton> tabs = new java.util.ArrayList<>();
			for (Gizmo g : UiCoreOracle.members(js)) {
				if (g instanceof StyledButton) tabs.add((StyledButton) g);
			}
			// addToBack: the last tab button made is first
			tap("journal tab " + idx, tabs.get(3 - idx));
			js = journalScene(idx + " " + screen);
		}
		back("journal back");
		Random.popGenerator();
	}

	// ---------------- services, clocks and the rankings' order ----------------

	// What the screens above never reach: the title's news and update buttons with a service that
	// answers, the daily button under a clock of 2026 (its countdown and every window it opens), and
	// the rankings' order and table trim as Rankings.submit makes them. One screen (360x640), under
	// a generator of its own.
	static void extras() {
		Game.width = 360;
		Game.height = 640;
		Game.density = 1;
		SPDSettings.interfaceSize(0);
		SPDSettings.scale(0);
		Random.pushGenerator(4343);
		titleNews();
		titleUpdate();
		daily();
		order();
		submits();
		p("R " + Random.Int(1000000));
		Random.popGenerator();
	}

	static final long HOUR_MS = 60L * 60_000;

	static com.shatteredpixel.shatteredpixeldungeon.ui.Window lastWindow(com.watabou.noosa.Group g) {
		com.shatteredpixel.shatteredpixeldungeon.ui.Window w = null;
		for (Gizmo m : UiCoreOracle.members(g)) {
			if (m instanceof com.shatteredpixel.shatteredpixeldungeon.ui.Window) {
				w = (com.shatteredpixel.shatteredpixeldungeon.ui.Window) m;
			}
		}
		return w;
	}

	// a title screen after one frame, its buttons' colour taken at timeTotal 0.3
	static TitleScene titleScene() {
		MenuScenesOracle.musicPlaying(new String[]{Assets.Music.THEME_1, Assets.Music.THEME_2}, new float[]{1, 1});
		TitleScene ts = (TitleScene) MenuScenesOracle.show(new TitleScene());
		Game.timeTotal = 0.3f;
		frames(ts, 1, 0.1f);
		return ts;
	}

	// NewsButton: the newest article's date taken as read on a first start; the unread articles
	// (Date.after, strict) counted, at most 9, and the button's pulsing colour
	static void titleNews() {
		newsService(12);
		SPDSettings.newsLastRead(0);
		TitleScene ts = titleScene();
		p("S title news read " + SPDSettings.newsLastRead());
		dump("title news first", (Gizmo) MenuScenesOracle.get(ts, "btnNews"));
		frames(ts, 1, 0.1f);
		dump("title news none", (Gizmo) MenuScenesOracle.get(ts, "btnNews"));
		SPDSettings.newsLastRead(article(2, null).date.getTime());
		ts = titleScene();
		dump("title news two", (Gizmo) MenuScenesOracle.get(ts, "btnNews"));
		SPDSettings.newsLastRead(20500L * DAY_MS - 40 * DAY_MS);
		ts = titleScene();
		dump("title news nine", (Gizmo) MenuScenesOracle.get(ts, "btnNews"));
		tap("title news unread", MenuScenesOracle.get(ts, "btnNews"));
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.service = null;
		com.shatteredpixel.shatteredpixeldungeon.services.news.News.clearArticles();
		SPDSettings.newsLastRead(0);
	}

	// an update service that finds this update at once
	static void updateService(String version, String desc) {
		final com.shatteredpixel.shatteredpixeldungeon.services.updates.AvailableUpdateData d =
				new com.shatteredpixel.shatteredpixeldungeon.services.updates.AvailableUpdateData();
		d.versionName = version;
		d.versionCode = 940;
		d.desc = desc;
		d.URL = "https://example.com/update";
		com.shatteredpixel.shatteredpixeldungeon.services.updates.Updates.service =
				new com.shatteredpixel.shatteredpixeldungeon.services.updates.UpdateService() {
					public boolean supportsUpdatePrompts() {
						return true;
					}

					public boolean supportsBetaChannel() {
						return false;
					}

					public void checkForUpdate(boolean useMetered, boolean includeBetas, UpdateResultCallback callback) {
						p("S update check " + useMetered + " " + includeBetas);
						callback.onUpdateAvailable(d);
					}

					public void initializeUpdate(com.shatteredpixel.shatteredpixeldungeon.services.updates.AvailableUpdateData u) {
						p("S update launch " + u.versionName + " " + u.URL);
					}

					public boolean supportsReviews() {
						return false;
					}

					public void initializeReview(ReviewResultCallback callback) {
					}

					public void openReviewURI() {
					}
				};
		com.shatteredpixel.shatteredpixeldungeon.services.updates.Updates.clearUpdate();
	}

	// ChangesButton: "Update" and its pulsing colour, and the window's two choices, for an update
	// with a version and a description and one with neither
	static void titleUpdate() {
		String[][] variants = {{"v4.1.0", "Fixes and a new boss."}, {null, null}};
		for (int v = 0; v < variants.length; v++) {
			updateService(variants[v][0], variants[v][1]);
			for (int choice = 0; choice < 2; choice++) {
				TitleScene ts = titleScene();
				Object btn = MenuScenesOracle.get(ts, "btnChanges");
				if (choice == 0) dump("title update " + v, (Gizmo) btn);
				tapKeep(btn);
				final com.shatteredpixel.shatteredpixeldungeon.ui.Window w = lastWindow(ts);
				if (choice == 0) dump("title update window " + v, w);
				ChangesScene.changesSelected = 3;
				final int c = choice;
				MenuScenesOracle.input("title update " + v + " choice " + c, () -> MenuScenesOracle.call1(w, "onSelect", c));
				p("S title update changes " + ChangesScene.changesSelected);
			}
		}
		com.shatteredpixel.shatteredpixeldungeon.services.updates.Updates.service = null;
		com.shatteredpixel.shatteredpixeldungeon.services.updates.Updates.clearUpdate();
		ChangesScene.changesSelected = 0;
	}

	// 2026-05-27 05:00 UTC: after the earliest daily of v4.0 (Apr 01 2026, day 20,544)
	static final long T = 20600L * DAY_MS + 5 * HOUR_MS;

	// the daily button under T with this last daily: its text (and again half a second and two and
	// a half seconds on, as its update runs once a second), the window a tap opens and its "yes"
	@SuppressWarnings("unchecked")
	static void dailyCase(String label, long lastDaily) {
		Game.realTime = T;
		SPDSettings.lastDaily(lastDaily);
		HeroSelectScene hs = (HeroSelectScene) MenuScenesOracle.show(new HeroSelectScene());
		MenuScenesOracle.did("daily made " + label);
		tapKeep(MenuScenesOracle.get(hs, "btnOptions"));
		frames(hs, 1, 0.1f);
		Object pane = MenuScenesOracle.get(hs, "optionsPane");
		StyledButton db = ((java.util.ArrayList<StyledButton>) MenuScenesOracle.get(pane, "buttons")).get(1);
		dump("daily button " + label, db);
		Game.realTime = T + 500;
		frames(hs, 1, 0.1f);
		p("S daily text " + label + " " + db.text());
		Game.realTime = T + 2500;
		frames(hs, 1, 0.1f);
		p("S daily text " + label + " " + db.text());
		tapKeep(db);
		final com.shatteredpixel.shatteredpixeldungeon.ui.Window w = lastWindow(hs);
		dump("daily window " + label, w);
		if (w instanceof com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions) {
			MenuScenesOracle.input("daily yes " + label, () -> MenuScenesOracle.call1(w, "onSelect", 0));
		} else {
			MenuScenesOracle.did("daily tap " + label);
		}
		p("S daily " + label + " " + Dungeon.daily + " " + Dungeon.dailyReplay + " " + SPDSettings.lastDaily() + " "
				+ Dungeon.seed);
		Dungeon.daily = Dungeon.dailyReplay = false;
	}

	// never played; played today (19 hours left); a last daily 6 hours on (25 hours left, which
	// HH:mm:ss shows as 01:00:00); two days on (more than 30 hours); a daily in progress
	static void daily() {
		// the last screen's daily set the seed text to its date, and Badges.unlock skips seeded runs
		Dungeon.customSeedText = "";
		SPDSettings.intro(false);
		SPDSettings.victoryNagged(true);
		Badges.unlock(Badges.Badge.VICTORY);
		GamesInProgress.selectedClass = HeroClass.WARRIOR;
		clearGames();
		dailyCase("fresh", 0);
		dailyCase("played", 20600L * DAY_MS);
		dailyCase("tomorrow", 20600L * DAY_MS + 6 * HOUR_MS);
		dailyCase("later", 20602L * DAY_MS);
		game(1, HeroClass.WARRIOR, HeroSubClass.NONE, 3, 2, 0, 90_000L, "", true, false, false);
		dailyCase("existing", 0);
		clearGames();
		Badges.disown(Badges.Badge.VICTORY);
		SPDSettings.intro(true);
		SPDSettings.lastDaily(0);
		GamesInProgress.selectedClass = null;
		Game.realTime = NOW;
	}

	// Rankings.scoreComparator: custom seeds after the rest, higher scores first, equal scores by
	// the ids' String.hashCode (an int subtraction that overflows: "polygenelubricants" hashes to
	// Integer.MIN_VALUE). Every pair compared, and the list sorted.
	static void order() {
		String[] ids = {"0f8fad5b-d9cb-469f-a165-70867728950e", "7c9e6679-7425-40de-944b-e07fc1f90ae7",
				"f47ac10b-58cc-4372-a567-0e02b2c3d479", "polygenelubricants", "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
				"e02fa0e4-01ad-090a-c130-0d05a0008ba0", "zz"};
		int[] scores = {500, 500, 900, 500, 100, 700, 100};
		String[] seeds = {"", "", "SEED", "", "SEED", "", "OTHER"};
		java.util.ArrayList<com.shatteredpixel.shatteredpixeldungeon.Rankings.Record> list = new java.util.ArrayList<>();
		for (int i = 0; i < ids.length; i++) {
			list.add(record(HeroClass.WARRIOR, false, false, 1, 1, null, seeds[i], false, scores[i], ids[i]));
		}
		StringBuilder sb = new StringBuilder("S rankings compare");
		for (com.shatteredpixel.shatteredpixeldungeon.Rankings.Record a : list) {
			for (com.shatteredpixel.shatteredpixeldungeon.Rankings.Record b : list) {
				sb.append(' ').append(com.shatteredpixel.shatteredpixeldungeon.Rankings.scoreComparator.compare(a, b));
			}
		}
		p(sb.toString());
		java.util.Collections.sort(list, com.shatteredpixel.shatteredpixeldungeon.Rankings.scoreComparator);
		sb = new StringBuilder("S rankings sorted");
		for (com.shatteredpixel.shatteredpixeldungeon.Rankings.Record r : list) sb.append(' ').append(r.gameID);
		p(sb.toString());
	}

	// one Rankings.submit of a lost run over this table: the table's scores are the run's score plus
	// these offsets, with a custom seed where given. The run's record (its id is a random UUID) is
	// printed as "new", with its date.
	static void submitCase(String label, int base, int[] offsets, String[] tableSeeds, String seed) {
		com.shatteredpixel.shatteredpixeldungeon.Rankings R = com.shatteredpixel.shatteredpixeldungeon.Rankings.INSTANCE;
		HeroClass[] classes = HeroClass.values();
		R.records = new java.util.ArrayList<>();
		for (int i = 0; i < offsets.length; i++) {
			R.records.add(record(classes[i % classes.length], false, false, 2, 3,
					com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat.class, tableSeeds[i], false,
					base + offsets[i], "id" + i));
		}
		R.totalNumber = 3;
		R.wonNumber = 0;
		R.lastRecord = 0;
		Dungeon.customSeedText = seed;
		R.submit(false, com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat.class);
		StringBuilder sb = new StringBuilder("S submit " + label + " " + R.lastRecord + " " + R.records.size() + " "
				+ R.totalNumber + " " + R.wonNumber);
		for (com.shatteredpixel.shatteredpixeldungeon.Rankings.Record r : R.records) {
			sb.append(" | ");
			if (r.gameID.startsWith("id")) {
				sb.append(r.gameID).append(' ').append(r.score).append(' ').append(r.customSeed);
			} else {
				sb.append("new ").append(r.score).append(' ').append(r.customSeed).append(' ').append(r.date).append(' ')
						.append(r.version).append(' ').append(r.win).append(' ').append(r.heroClass).append(' ')
						.append(r.depth).append(' ').append(r.herolevel).append(' ').append(r.cause.getSimpleName());
			}
		}
		p(sb.toString());
		Dungeon.customSeedText = "";
	}

	// Rankings.submit's sort and trim to TABLE_SIZE (11): a run that ranks last on a full table
	// (the one above it goes), one in the middle (the last goes, here a custom-seeded run sorted
	// after the rest), a custom-seeded run (after every other, not counted), and a short table.
	// The game's data is saved with the record, so the item handlers and the hero's talents are made
	// first.
	static void submits() {
		Statistics.reset();
		com.shatteredpixel.shatteredpixeldungeon.items.potions.Potion.initColors();
		com.shatteredpixel.shatteredpixeldungeon.items.scrolls.Scroll.initLabels();
		com.shatteredpixel.shatteredpixeldungeon.items.rings.Ring.initGems();
		Hero hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent.initClassTalents(hero);
		hero.lvl = 4;
		Dungeon.hero = hero;
		Dungeon.depth = 3;
		Dungeon.challenges = 0;
		Dungeon.initialVersion = 932;
		Dungeon.daily = Dungeon.dailyReplay = false;
		Statistics.deepestFloor = 3;
		Statistics.goldCollected = 250;
		// noon UTC, the same date in any time zone near it
		Game.realTime = 20600L * DAY_MS + 12 * HOUR_MS;
		int base = com.shatteredpixel.shatteredpixeldungeon.Rankings.INSTANCE.calculateScore();
		p("S submit base " + base);
		String[] none = new String[11];
		java.util.Arrays.fill(none, "");
		int[] above = new int[11];
		int[] middle = new int[11];
		int[] below = new int[11];
		for (int i = 0; i < 11; i++) {
			above[i] = 100 * (11 - i);
			middle[i] = 550 - 100 * i;
			below[i] = -100 * (i + 1);
		}
		String[] oneSeeded = none.clone();
		oneSeeded[3] = "ABC";
		submitCase("last", base, above, none, "");
		submitCase("middle", base, middle, oneSeeded, "");
		submitCase("seeded", base, below, none, "XYZ");
		submitCase("short", base, new int[]{200, -200, -300}, new String[]{"", "", ""}, "");
		com.shatteredpixel.shatteredpixeldungeon.Rankings.INSTANCE.unload();
		Dungeon.hero = null;
		Statistics.reset();
		Game.realTime = NOW;
	}
}
