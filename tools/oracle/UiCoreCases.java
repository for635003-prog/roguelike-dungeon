import com.badlogic.gdx.Input;
import com.shatteredpixel.shatteredpixeldungeon.Chrome;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.items.Gold;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.LeatherArmor;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Dagger;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.ThrowingStone;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.scenes.PixelScene;
import com.shatteredpixel.shatteredpixeldungeon.ui.*;
import com.shatteredpixel.shatteredpixeldungeon.windows.IconTitle;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndMessage;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions;
import com.watabou.input.KeyEvent;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.BitmapText;
import com.watabou.noosa.Camera;
import com.watabou.noosa.Game;
import com.watabou.noosa.Image;
import com.watabou.noosa.Visual;
import com.watabou.noosa.ui.Component;
import com.watabou.utils.RectF;

// The cases UiCoreOracle prints (see its header). Every case is rebuilt in the same order by
// tests/spec/ui_core.spec.luau.
public class UiCoreCases {

	static void p(String s) {
		UiCoreOracle.p(s);
	}

	static String f(float v) {
		return UiCoreOracle.f(v);
	}

	static final int[][] SCREENS = {
			{360, 640, 1, 0},
			{640, 360, 1, 0},
			{1280, 720, 1, 0},
			{1920, 1080, 1, 0},
			{1920, 1080, 1, 2},
			{1080, 2400, 3, 0},
	};

	static final String WRAP = "The quick brown fox jumps over the lazy dog. _Highlighted words_ and "
			+ "**bold ones** (in parentheses) end here.";

	static void run() {
		for (int[] s : SCREENS) {
			Game.width = s[0];
			Game.height = s[1];
			Game.density = s[2];
			SPDSettings.interfaceSize(s[3]);
			SPDSettings.scale(0);
			PointerEvent.clearListeners();
			KeyEvent.clearListeners();
			Dungeon.hero = null;
			PixelScene scene = new PixelScene();
			scene.create();
			Camera ui = PixelScene.uiCamera;
			Camera main = Camera.main;
			p("Z " + s[0] + " " + s[1] + " " + s[2] + " " + s[3] + " " + PixelScene.defaultZoom + " "
					+ PixelScene.maxDefaultZoom + " " + f(PixelScene.minZoom) + " " + f(PixelScene.maxZoom) + " "
					+ ui.x + " " + ui.y + " " + ui.width + " " + ui.height + " " + f(ui.zoom) + " "
					+ main.x + " " + main.y + " " + main.width + " " + main.height + " " + f(main.zoom) + " "
					+ PixelScene.landscape());
			texts();
			buttons();
			icons();
			windows();
			slots();
			events();
			extras();
			UiSharedCases.run();
		}
	}

	static RenderedTextBlock block(String text, int size, int maxWidth) {
		RenderedTextBlock b = PixelScene.renderTextBlock(size);
		b.text(text, maxWidth);
		return b;
	}

	static void texts() {
		RenderedTextBlock b = PixelScene.renderTextBlock("Hello, world!", 9);
		b.setPos(3.3f, 5.7f);
		UiCoreOracle.dump("rtb plain", b);

		b = block(WRAP, 6, 60);
		UiCoreOracle.dump("rtb wrap", b);
		p("N " + b.nLines + " " + b.maxWidth());

		b = PixelScene.renderTextBlock("Line one\nLine two is longer\n\nLast (end)", 7);
		b.setPos(1, 1);
		UiCoreOracle.dump("rtb newline", b);

		b = block(WRAP, 7, 80);
		b.align(RenderedTextBlock.CENTER_ALIGN);
		UiCoreOracle.dump("rtb center", b);

		b = block(WRAP, 8, 90);
		b.align(RenderedTextBlock.RIGHT_ALIGN);
		b.setPos(2, 3);
		UiCoreOracle.dump("rtb right", b);

		b = block("Keep _these_ marks", 6, 100);
		b.hardlight(0x44FF44);
		b.setHightlighting(false);
		UiCoreOracle.dump("rtb nohighlight", b);

		b = block(Messages.get(Dagger.class, "desc"), 6, 110);
		b.maxWidth(70);
		UiCoreOracle.dump("rtb maxwidth", b);
		p("N " + b.nLines + " " + b.maxWidth());

		b = PixelScene.renderTextBlock("Colours", 12);
		b.setHightlighting(true, 0x3399FF);
		b.invert();
		b.alpha(0.5f);
		UiCoreOracle.dump("rtb invert", b);
	}

	static void buttons() {
		RedButton r = new RedButton("Continue");
		r.setRect(1, 2, 60, 18);
		UiCoreOracle.dump("red", r);
		p("Q " + f(r.reqWidth()) + " " + f(r.reqHeight()));

		r = new RedButton("A long label that has to wrap inside", 6);
		r.multiline = true;
		r.setRect(0, 0, 50, 30);
		UiCoreOracle.dump("red multiline", r);

		r = new RedButton("Info");
		r.icon(Icons.get(Icons.INFO));
		r.setRect(0, 0, 70, 20);
		UiCoreOracle.dump("red icon", r);
		p("Q " + f(r.reqWidth()) + " " + f(r.reqHeight()));

		r = new RedButton("Left");
		r.leftJustify = true;
		r.icon(Icons.get(Icons.TARGET));
		r.setRect(0, 0, 80, 16);
		r.enable(false);
		UiCoreOracle.dump("red left", r);

		StyledButton st = new StyledButton(Chrome.Type.GREY_BUTTON_TR, "Grey", 8);
		st.setRect(4, 4, 40, 14);
		st.textColor(0xFFFF44);
		st.alpha(0.7f);
		UiCoreOracle.dump("styled", st);

		IconButton ib = new IconButton(Icons.get(Icons.CLOSE));
		ib.setRect(5, 5, 20, 20);
		ib.enable(false);
		UiCoreOracle.dump("iconbutton", ib);

		CheckBox cb = new CheckBox("Show the turn counter on screen");
		cb.setRect(0, 0, 100, 18);
		cb.checked(true);
		UiCoreOracle.dump("checkbox", cb);

		OptionSlider os = new OptionSlider("Music Volume", "0", "10", 0, 10) {
			@Override
			protected void onChange() {
			}
		};
		os.setRect(0, 0, 120, 25);
		os.setSelectedValue(7);
		UiCoreOracle.dump("slider", os);

		os = new OptionSlider("A slider title far too long for it", "min", "max", 1, 4) {
			@Override
			protected void onChange() {
			}
		};
		os.setRect(3, 3, 80, 25);
		os.enable(false);
		UiCoreOracle.dump("slider narrow", os);

		ExitButton eb = new ExitButton();
		eb.setPos(10, 0);
		UiCoreOracle.dump("exit", eb);

		Tag tag = new Tag(0xCC4444);
		tag.setRect(0, 0, 24, 24);
		tag.flash();
		Game.elapsed = 0.1f;
		tag.update();
		UiCoreOracle.dump("tag", tag);
		tag.flip(true);
		tag.setColor(0x185898);
		UiCoreOracle.dump("tag flipped", tag);

		Toast t = new Toast("Choose a cell to throw at");
		t.setPos(0, 0);
		UiCoreOracle.dump("toast", t);

		Archs a = new Archs();
		a.setSize(160, 90);
		UiCoreOracle.dump("archs", a);

		BusyIndicator bi = new BusyIndicator();
		UiCoreOracle.dump("busy", bi);

		RedButton host = new RedButton("Host");
		host.setRect(10, 30, 40, 16);
		Tooltip tip = new Tooltip(host, "Tooltip _text_ for a button, long enough to wrap", 80);
		UiCoreOracle.dump("tooltip", tip);
	}

	static void icons() {
		for (Icons i : Icons.values()) {
			Image im = Icons.get(i);
			RectF fr = im.frame();
			p("I " + i.name() + " " + f(fr.left) + " " + f(fr.top) + " " + f(fr.right) + " " + f(fr.bottom) + " "
					+ f(im.width()) + " " + f(im.height()) + " " + f(im.scale.x));
		}
	}

	static void windows() {
		IconTitle it = new IconTitle(Icons.get(Icons.WARNING), "A window title long enough to wrap twice");
		it.setRect(0, 0, 100, 0);
		UiCoreOracle.dump("icontitle", it);
		p("Q " + f(it.reqWidth()));

		it = new IconTitle(new Dagger());
		it.setRect(0, 0, 120, 0);
		UiCoreOracle.dump("icontitle item", it);

		UiCoreOracle.dump("wndmessage", new WndMessage(Messages.get(Dagger.class, "desc")));
		UiCoreOracle.dump("wndmessage long", new WndMessage(WRAP + "\n\n" + WRAP + " " + WRAP + "\n" + WRAP + " " + WRAP));
		UiCoreOracle.dump("wndoptions", new WndOptions("Title", "A message for the options window.", "Yes", "No", "Cancel"));
		UiCoreOracle.dump("wndoptions notitle", new WndOptions((String) null, "Only a message.", "One"));
		UiCoreOracle.dump("wndoptions icon", new WndOptions(Icons.get(Icons.WARNING), "Warning title",
				Messages.get(Dagger.class, "desc"), "Accept the warning", "Decline"));
		UiCoreOracle.dump("wndoptions hooks", new WndOptions("Hooks", "Info, icons and disabled options.",
				"First option", "Second option with a longer label", "Third") {
			@Override
			protected boolean hasInfo(int index) {
				return index != 1;
			}

			@Override
			protected boolean hasIcon(int index) {
				return index == 1;
			}

			@Override
			protected Image getIcon(int index) {
				return Icons.get(Icons.TALENT);
			}

			@Override
			protected boolean enabled(int index) {
				return index != 2;
			}
		});

		Component content = new Component();
		content.setSize(100, 300);
		ScrollPane sp = new ScrollPane(content);
		sp.camera = PixelScene.uiCamera;
		sp.setRect(5, 10, 100, 50);
		UiCoreOracle.dump("scrollpane", sp);
		Camera cc = content.camera;
		p("S " + cc.x + " " + cc.y + " " + cc.width + " " + cc.height + " " + f(cc.zoom) + " " + f(cc.scroll.x) + " " + f(cc.scroll.y));
		sp.scrollTo(0, 120);
		p("S " + f(cc.scroll.x) + " " + f(cc.scroll.y) + " " + f(((Visual) UiCoreOracle.get(sp, "thumb")).y));
		sp.scrollTo(0, 400);
		p("S " + f(cc.scroll.x) + " " + f(cc.scroll.y) + " " + f(((Visual) UiCoreOracle.get(sp, "thumb")).y));
	}

	static void slots() {
		Dungeon.hero = null;
		ItemSlot slot = new ItemSlot();
		slot.setRect(0, 0, 20, 20);
		UiCoreOracle.dump("slot empty", slot);

		Item dagger = new Dagger();
		slot = new ItemSlot(dagger);
		slot.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("slot dagger", slot);

		Item known = new Dagger().identify().upgrade(2);
		slot = new ItemSlot(known);
		slot.setRect(2, 2, 24, 24);
		UiCoreOracle.dump("slot dagger+2", slot);
		slot.setMargins(2, 3, 2, 1);
		UiCoreOracle.dump("slot margins", slot);

		Item armor = new LeatherArmor().identify().degrade();
		slot = new ItemSlot(armor);
		slot.setRect(0, 0, 18, 18);
		UiCoreOracle.dump("slot armor-1", slot);

		slot = new ItemSlot(new Gold(57));
		slot.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("slot gold", slot);

		slot = new ItemSlot(new ThrowingStone().quantity(3));
		slot.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("slot stones", slot);

		slot = new ItemSlot(ItemSlot.CHEST);
		slot.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("slot chest", slot);
		slot.clear();
		UiCoreOracle.dump("slot cleared", slot);

		Hero hero = new Hero();
		Dungeon.hero = hero;
		Dagger wep = new Dagger();
		hero.belongings.weapon = wep;
		InventorySlot is = new InventorySlot(wep);
		is.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("invslot equipped", is);

		LeatherArmor cursed = new LeatherArmor();
		cursed.cursed = cursed.cursedKnown = true;
		is = new InventorySlot(cursed);
		is.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("invslot cursed", is);

		is = new InventorySlot(new LeatherArmor());
		is.setRect(0, 0, 28, 28);
		is.alpha(0.5f);
		UiCoreOracle.dump("invslot unknown", is);

		is = new InventorySlot(new Gold(3));
		is.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("invslot gold", is);

		hero.ready = true;
		ActionIndicator.action = null;
		ActionIndicator ai = new ActionIndicator();
		ai.camera = PixelScene.uiCamera;
		ai.setPos(30, 40);
		ActionIndicator.setAction(new ActionIndicator.Action() {
			@Override
			public String actionName() {
				return "Combo";
			}

			@Override
			public int actionIcon() {
				return HeroIcon.COMBO;
			}

			@Override
			public Visual secondaryVisual() {
				BitmapText txt = new BitmapText(PixelScene.pixelFont);
				txt.text("x3");
				txt.measure();
				return txt;
			}

			@Override
			public int indicatorColor() {
				return 0xAA3311;
			}

			@Override
			public void doAction() {
				p("E action doAction");
			}
		});
		Game.elapsed = 0;
		ai.update();
		UiCoreOracle.dump("actionindicator", ai);
		ai.flip(true);
		UiCoreOracle.dump("actionindicator flipped", ai);
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		ai.destroy();
		ActionIndicator.action = null;
	}

	static class Choice extends WndOptions {
		Choice() {
			super("Choose", "Pick one of these.", "Alpha", "Beta", "Gamma (off)");
		}

		@Override
		protected boolean enabled(int index) {
			return index != 2;
		}

		@Override
		protected void onSelect(int index) {
			p("E select " + index);
		}
	}

	static void hidden(String what, WndOptions w) {
		p("E " + what + " hidden " + (UiCoreOracle.members(w) == null));
	}

	static void events() {
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		Choice w = new Choice();
		Component b1 = (Component) UiCoreOracle.members(w).get(6);
		tapIn(w, b1);
		hidden("tap beta", w);

		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		w = new Choice();
		Component b2 = (Component) UiCoreOracle.members(w).get(7);
		tapIn(w, b2);
		hidden("tap disabled", w);
		UiCoreOracle.tap(PixelScene.uiCamera, 2, 2);
		hidden("tap outside, no parent", w);
		// the blocker hides only a window that is in a group (a scene)
		new com.watabou.noosa.Group().add(w);
		UiCoreOracle.tap(PixelScene.uiCamera, 2, 2);
		hidden("tap outside", w);

		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		w = new Choice();
		UiCoreOracle.key(Input.Keys.ESCAPE);
		hidden("escape", w);

		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		CheckBox cb = new CheckBox("Toggle");
		cb.camera = PixelScene.uiCamera;
		cb.setRect(10, 10, 60, 18);
		UiCoreOracle.tapCenter(cb);
		p("E checkbox " + cb.checked());
		UiCoreOracle.tapCenter(cb);
		p("E checkbox " + cb.checked());

		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		final OptionSlider[] holder = new OptionSlider[1];
		OptionSlider os = new OptionSlider("Slide", "lo", "hi", 0, 8) {
			@Override
			protected void onChange() {
				p("E slider " + holder[0].getSelectedValue());
			}
		};
		holder[0] = os;
		os.camera = PixelScene.uiCamera;
		os.setRect(10, 10, 100, 25);
		os.setSelectedValue(1);
		UiCoreOracle.tap(os.camera(), 10 + 2 + 63.3f, 30);
		UiCoreOracle.tap(os.camera(), 10 + 2 + 7.1f, 30);

		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		Toast t = new Toast("Closable") {
			@Override
			protected void onClose() {
				p("E toast close");
			}
		};
		t.camera = PixelScene.uiCamera;
		t.setPos(20, 20);
		IconButton close = (IconButton) UiCoreOracle.get(t, "close");
		UiCoreOracle.tapCenter(close);
		UiCoreOracle.key(Input.Keys.ESCAPE);
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	// review cases: tokens given an array, slots made over a null item, windows saved and restored
	static void extras() {
		// WndSettings' language credits pass a String[] to the varargs
		RenderedTextBlock b = PixelScene.renderTextBlock(7);
		b.tokens(new String[]{"Alice", "\n", "Bob"});
		b.setPos(2, 2);
		UiCoreOracle.dump("rtb tokens", b);

		// WndBag's empty cells: new InventorySlot(null) runs item(null)
		Dungeon.hero = null;
		ItemSlot slot = new ItemSlot((Item) null);
		slot.setRect(0, 0, 20, 20);
		UiCoreOracle.dump("slot null", slot);
		InventorySlot is = new InventorySlot(null);
		is.setRect(0, 0, 28, 28);
		UiCoreOracle.dump("invslot null", is);

		// only windows with a public zero-arg constructor come back after a resize
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
		PixelScene scene = new PixelScene();
		scene.add(new WndMessage("Some message text"));
		scene.add(new WndOptions("Title", "Message", "a", "b"));
		scene.add(new WndOptions("Anon", "Message", "a") {
			@Override
			protected void onSelect(int index) {
			}
		});
		scene.add(new Window());
		scene.add(new Window() {
			@Override
			public void onBackPressed() {
			}
		});
		scene.saveWindows();
		PixelScene next = new PixelScene();
		next.restoreWindows();
		int n = 0;
		for (com.watabou.noosa.Gizmo g : UiCoreOracle.members(next)) {
			if (g instanceof Window) {
				n++;
				UiCoreOracle.dump("restored", g);
			}
		}
		p("R " + n);
		PointerEvent.clearListeners();
		KeyEvent.clearListeners();
	}

	// a tap on a window's member, in the window's camera
	static void tapIn(WndOptions w, Component c) {
		UiCoreOracle.tap(w.camera(), c.centerX(), c.centerY());
	}
}
