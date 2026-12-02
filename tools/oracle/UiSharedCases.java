import com.shatteredpixel.shatteredpixeldungeon.Badges;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.Statistics;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Adrenaline;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroSubClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Talent;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.*;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;

import java.util.ArrayList;
import java.util.LinkedHashMap;

// The shared ui/ components the windows and HUD packages build on (ItemButton, BuffIcon,
// ScrollingListPane, ItemJournalButton, TalentButton, TalentsPane), printed under every screen of
// UiCoreCases. Rebuilt in the same order by tests/spec/ui_core.spec.luau.
public class UiSharedCases {

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static void run() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		Dungeon.hero = null;

		// ItemButton: margins 2 from 24 up, 1 below; its slot's click reaches the button
		ItemButton ib = new ItemButton() {
			@Override
			protected void onClick() {
				p("E itembutton click " + (item() != null));
			}
		};
		ib.camera = PixelScene.uiCamera;
		ib.item(new Dagger());
		ib.setRect(4, 6, 30, 26);
		UiCoreOracle.dump("itembutton", ib);
		UiCoreOracle.tapCenter(ib);
		ib.setRect(0, 0, 20, 20);
		UiCoreOracle.dump("itembutton small", ib);
		ib.clear();
		UiCoreOracle.dump("itembutton cleared", ib);
		PointerEvent.clearListeners();

		// BuffIcon from an icon number, small and large, and from a buff that tints it
		UiCoreOracle.dump("bufficon small", new BuffIcon(BuffIndicator.MIND_VISION, false));
		UiCoreOracle.dump("bufficon large", new BuffIcon(BuffIndicator.FIRE, true));
		UiCoreOracle.dump("bufficon buff", new BuffIcon(new Adrenaline(), true));

		// ScrollingListPane: a title, items with and without an icon, and a click passed on
		ScrollingListPane list = new ScrollingListPane();
		list.camera = PixelScene.uiCamera;
		list.setRect(0, 0, 100, 60);
		list.addTitle("A list title");
		list.addItem(Icons.get(Icons.INFO), "3", "An item whose label is long enough to wrap");
		list.addItem(null, null, "No icon here");
		list.addItem(new ScrollingListPane.ListItem(Icons.get(Icons.TALENT), "Two arguments") {
			@Override
			public boolean onClick(float x, float y) {
				p("E listitem click " + UiCoreOracle.f(x) + " " + UiCoreOracle.f(y));
				return true;
			}
		});
		UiCoreOracle.dump("scrollinglist", list);
		list.onClick(5, 50);
		list.clear();
		UiCoreOracle.dump("scrollinglist cleared", list);
		list.destroy();

		// ItemJournalButton: the IconButton with the journal icon (a click opens windows, which
		// need a GameScene headless)
		ItemJournalButton jb = new ItemJournalButton(new Dagger(), null);
		jb.setRect(2, 2, 16, 16);
		UiCoreOracle.dump("journalbutton", jb);

		// a warrior's talents
		Hero hero = new Hero();
		hero.heroClass = HeroClass.WARRIOR;
		Talent.initClassTalents(hero);
		Dungeon.hero = hero;
		Statistics.qualifiedForRandomVictoryBadge = false;

		TalentButton tb = new TalentButton(1, Talent.HEARTY_MEAL, 1, TalentButton.Mode.INFO);
		tb.setPos(3, 4);
		UiCoreOracle.dump("talentbutton", tb);
		tb.enable(false);
		tb = new TalentButton(2, Talent.IRON_WILL, 0, TalentButton.Mode.UPGRADE);
		tb.setPos(0, 0);
		UiCoreOracle.dump("talentbutton upgrade", tb);

		// INFO with no badges: one tier and the tier 2 blocker. FileUtils has no files headless, so
		// the profile is set as loadGlobal leaves it when there is no badges file: an empty set.
		try {
			java.lang.reflect.Field global = Badges.class.getDeclaredField("global");
			global.setAccessible(true);
			global.set(null, new java.util.HashSet<>());
		} catch (ReflectiveOperationException e) {
			throw new RuntimeException(e);
		}
		TalentsPane tp = new TalentsPane(TalentButton.Mode.INFO);
		tp.camera = PixelScene.uiCamera;
		tp.setRect(0, 0, 120, 100);
		UiCoreOracle.dump("talentspane info", tp);
		tp.destroy();

		// UPGRADE at level 8: two tiers, stars and the random button, then one talent upgraded
		hero.lvl = 8;
		tp = new TalentsPane(TalentButton.Mode.UPGRADE);
		tp.camera = PixelScene.uiCamera;
		tp.setRect(0, 0, 120, 100);
		UiCoreOracle.dump("talentspane upgrade", tp);
		TalentsPane.TalentTierPane tier1 = (TalentsPane.TalentTierPane) ((ArrayList<?>) UiCoreOracle.get(tp, "panes")).get(0);
		@SuppressWarnings("unchecked")
		ArrayList<TalentButton> buttons = (ArrayList<TalentButton>) UiCoreOracle.get(tier1, "buttons");
		buttons.get(2).upgradeTalent();
		UiCoreOracle.dump("talentspane upgraded", tp);
		p("P " + hero.pointsInTalent(Talent.PROVOKED_ANGER) + " " + hero.talentPointsAvailable(1));
		tp.destroy();

		// the same hero with a subclass at level 14, from an explicit list holding an empty tier
		hero.lvl = 14;
		hero.subClass = HeroSubClass.BERSERKER;
		ArrayList<LinkedHashMap<Talent, Integer>> some = new ArrayList<>();
		some.add(hero.talents.get(0));
		some.add(new LinkedHashMap<>());
		some.add(hero.talents.get(2));
		tp = new TalentsPane(TalentButton.Mode.UPGRADE, some);
		tp.camera = PixelScene.uiCamera;
		tp.setRect(0, 0, 90, 40);
		UiCoreOracle.dump("talentspane list", tp);
		tp.destroy();

		Dungeon.hero = null;
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}
}
