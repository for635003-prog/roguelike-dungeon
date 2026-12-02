import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.HeadlessPreferences;
import com.shatteredpixel.shatteredpixeldungeon.Dungeon;
import com.shatteredpixel.shatteredpixeldungeon.SPDSettings;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero;
import com.shatteredpixel.shatteredpixeldungeon.actors.hero.HeroClass;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.artifacts.*;
import com.shatteredpixel.shatteredpixeldungeon.items.food.Food;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Sword;
import com.shatteredpixel.shatteredpixeldungeon.items.armor.MailArmor;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;
import com.shatteredpixel.shatteredpixeldungeon.plants.Rotberry;
import com.shatteredpixel.shatteredpixeldungeon.plants.Sungrass;
import com.shatteredpixel.shatteredpixeldungeon.sprites.CharSprite;
import com.shatteredpixel.shatteredpixeldungeon.utils.GLog;
import com.watabou.noosa.Game;
import com.watabou.utils.Bundle;
import com.watabou.utils.FileUtils;
import com.watabou.utils.Random;
import com.watabou.utils.Signal;

import java.io.OutputStream;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.*;

// Prints what the original gives for the artifacts, for tests/spec/artifacts.spec.luau. The original
// is the build of tools/oracle/levelgen (../spd-reference compiled unchanged, run headless on JDK 17):
//   bash tools/oracle/run-artifacts.sh > tests/fixtures/artifacts.txt
// Lines are tab-separated; text has its backslashes, tabs and newlines escaped; floats are
// Float.toString. A Warrior with nothing on him is Dungeon.hero; the sad ghost's quest is restored as
// completed (DriedRose's description asks Game for the scene otherwise, and there is no Game
// headless). Every artifact is made under a pushed generator: UnstableSpellbook's constructor draws.
//   S   per artifact and level 0..levelCap (reached by upgrade()): the fields, value, status, name,
//       desc, info, actions; then identified; then cursed and known; then worn
//   B   the save at each level, and the save restored under a seed and saved again
//   R   Artifact.random() under seeds, with the generator's next int
//   C   charge(hero, amount) and the passive buff's act() turn by turn on the hero, plain and cursed,
//       at +0, +3, +8 and +10 (or the artifact's cap below that)
//   X   the effects that run headless: Thorns.proc, the gainExp/gainCharge hooks, the toolkit's
//       warm-up and energy, the armband's steal, the sandals' seeds, the spellbook's scroll index,
//       the hourglass' time freeze, the key's exp, the rose's ghost, the chalice's heal (the hero
//       below full HP, with a RecSprite that records the status text), the cloak's stealth turn by
//       turn and the tome's spendCharge from set hero levels
// Left out because they need a scene, a sprite or a window: every use that animates the hero's
// sprite (prick, eat, chains, beacon, steal, scry, unlock, root, summon) and the windows.
public class ArtifactsOracle {

	static final StringBuilder OUT = new StringBuilder();

	static String esc(Object o) {
		if (o == null) return "null";
		if (o instanceof Float) return Float.toString((Float) o);
		return o.toString().replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t");
	}

	static void line(Object... parts) {
		for (int i = 0; i < parts.length; i++) {
			if (i > 0) OUT.append('\t');
			OUT.append(esc(parts[i]));
		}
		OUT.append('\n');
	}

	static String simple(Object o) {
		if (o == null) return "null";
		Class<?> c = o instanceof Class ? (Class<?>) o : o.getClass();
		return c.getName().replaceAll(".*[.$]", "");
	}

	static Object field(Object o, String name) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field f = k.getDeclaredField(name);
				f.setAccessible(true);
				return f.get(o);
			} catch (NoSuchFieldException e) {
				// up to the superclass
			}
		}
		throw new NoSuchFieldException(name);
	}

	static void setField(Object o, String name, Object v) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Field f = k.getDeclaredField(name);
				f.setAccessible(true);
				f.set(o, v);
				return;
			} catch (NoSuchFieldException e) {
				// up to the superclass
			}
		}
		throw new NoSuchFieldException(name);
	}

	static Object call(Object o, String name, Class<?>[] types, Object... args) throws Exception {
		for (Class<?> k = o.getClass(); k != null; k = k.getSuperclass()) {
			try {
				Method m = k.getDeclaredMethod(name, types);
				m.setAccessible(true);
				return m.invoke(o, args);
			} catch (NoSuchMethodException e) {
				// up to the superclass
			}
		}
		throw new NoSuchMethodException(name);
	}

	static final Class<?>[] ALL = { AlchemistsToolkit.class, CapeOfThorns.class, ChaliceOfBlood.class,
			CloakOfShadows.class, DriedRose.class, EtherealChains.class, HolyTome.class, HornOfPlenty.class,
			LloydsBeacon.class, MasterThievesArmband.class, SandalsOfNature.class, SkeletonKey.class,
			TalismanOfForesight.class, TimekeepersHourglass.class, UnstableSpellbook.class };

	static Artifact make(Class<?> c, long seed) throws Exception {
		Random.pushGenerator(seed);
		Artifact a = (Artifact) c.getDeclaredConstructor().newInstance();
		Random.popGenerator();
		return a;
	}

	static Hero newHero() {
		Actor.clear();
		Hero h = new Hero();
		h.heroClass = HeroClass.WARRIOR;
		Dungeon.hero = h;
		return h;
	}

	// the fields every artifact has: level, levelCap, charge, partialCharge, chargeCap, exp, cooldown
	static String state(Artifact a) throws Exception {
		return a.level() + "," + field(a, "levelCap") + "," + field(a, "charge") + ","
				+ Float.toString((Float) field(a, "partialCharge")) + "," + field(a, "chargeCap") + ","
				+ field(a, "exp") + "," + field(a, "cooldown");
	}

	static String save(Item a) {
		Bundle b = new Bundle();
		b.put("item", a);
		return b.toString();
	}

	public static void main(String[] args) throws Exception {
		Path profile = java.nio.file.Files.createTempDirectory("artifacts-oracle-profile");
		// GLog also prints each line to standard output: only the fixture goes there
		java.io.PrintStream real = System.out;
		System.setOut(new java.io.PrintStream(OutputStream.nullOutputStream()));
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
			com.shatteredpixel.shatteredpixeldungeon.journal.Notes.reset();
			Dungeon.challenges = 0;
			Dungeon.depth = 3;
			Dungeon.gold = 50;
			Bundle quest = new Bundle();
			Bundle node = new Bundle();
			node.put("spawned", true);
			node.put("type", 1);
			node.put("given", true);
			node.put("processed", true);
			node.put("depth", 2);
			quest.put("sadGhost", node);
			Ghost.Quest.restoreFromBundle(quest);

			stats();
			draws();
			charges();
			extras();

			OutputStream o = real;
			o.write(OUT.toString().getBytes(StandardCharsets.UTF_8));
			o.flush();
		} catch (Throwable t) {
			t.printStackTrace();
			code = 1;
		}
		System.exit(code);
	}

	// ---------- S, B: stats, texts and saves ----------

	static void stats() throws Exception {
		for (Class<?> c : ALL) {
			Hero h = newHero();
			int cap = (Integer) field(make(c, 1), "levelCap");
			for (int lvl = 0; lvl <= cap; lvl++) {
				Artifact a = make(c, lvl * 31L + 7);
				for (int i = 0; i < lvl; i++) a.upgrade();
				line("S", simple(c), lvl, state(a), a.value(), a.status(), a.name(), a.desc(), a.info(),
						a.isIdentified(), a.visiblyUpgraded(), a.actions(h).size());
				a.identify();
				line("SI", simple(c), lvl, state(a), a.value(), a.status(), a.name(), a.info(), a.visiblyUpgraded());
				a.cursed = true;
				a.cursedKnown = true;
				line("SC", simple(c), lvl, a.value(), a.status(), a.info());
				a.cursed = false;
				h.belongings.artifact = a;
				line("SW", simple(c), lvl, a.isEquipped(h), a.desc(), a.status(), a.actions(h).size());
				h.belongings.artifact = null;

				setField(a, "partialCharge", 0.375f);
				setField(a, "exp", lvl * 3);
				a.cursed = lvl == 1;
				line("B", simple(c), lvl, state(a), save(a));
				Bundle b = new Bundle();
				b.put("item", a);
				Random.pushGenerator(lvl * 101L + 7);
				Artifact r = (Artifact) b.get("item");
				line("BR", simple(c), lvl, state(r), r.cursed, save(r), Random.Int());
				Random.popGenerator();
			}
		}
		Dungeon.hero = null;
	}

	// ---------- R: Artifact.random() ----------

	static void draws() throws Exception {
		newHero();
		for (int seed = 1; seed <= 90; seed++) {
			Class<?> c = ALL[seed % ALL.length];
			Artifact a = make(c, 7);
			Random.pushGenerator(seed);
			a.random();
			line("R", seed, simple(c), a.cursed, a.level(), Random.Int());
			Random.popGenerator();
		}
		Dungeon.hero = null;
	}

	// ---------- C: charge(hero, amount) and the passive buff ----------

	static void charges() throws Exception {
		for (int idx = 0; idx < ALL.length; idx++) {
			Class<?> c = ALL[idx];
			for (int lvl : new int[] { 0, 3, 8, 10 }) {
				for (int cursed = 0; cursed <= 1; cursed++) {
					//a cursed rose may raise a wraith, which needs a level
					if (cursed == 1 && c == DriedRose.class) continue;
					Hero h = newHero();
					Dungeon.gold = 50;
					Artifact a = make(c, 900 + lvl);
					//up to the level asked for, or the artifact's cap below it
					for (int i = 0; i < lvl && a.level() < (Integer) field(a, "levelCap"); i++) a.upgrade();
					a.cursed = cursed == 1;
					setField(a, "charge", 0);
					setField(a, "partialCharge", 0f);
					if (c == AlchemistsToolkit.class) setField(a, "warmUpDelay", 101f);
					h.belongings.artifact = a;
					a.activate(h);
					Buff pb = (Buff) field(a, "passiveBuff");
					Random.pushGenerator(5000L + idx * 100 + lvl * 3 + cursed);
					StringBuilder s = new StringBuilder();
					for (int step = 0; step < 40; step++) {
						if (step % 4 == 0) a.charge(h, 1.37f);
						else pb.act();
						s.append(step > 0 ? ";" : "").append(state(a));
						if (c == AlchemistsToolkit.class) s.append(',').append(Float.toString((Float) field(a, "warmUpDelay")));
					}
					line("C", simple(c), lvl, cursed, s, a.status(), Dungeon.gold, Float.toString(h.cooldown()),
							h.buff(com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Cripple.class) != null, Random.Int());
					Random.popGenerator();
				}
			}
		}
		Dungeon.hero = null;
	}

	// ---------- X: the effects that run headless ----------

	static final StringBuilder LOG = new StringBuilder();

	static String takeLog() {
		String s = LOG.toString();
		LOG.setLength(0);
		return s;
	}

	static Artifact worn(Hero h, Class<?> c, int lvl) throws Exception {
		Artifact a = make(c, 77);
		for (int i = 0; i < lvl; i++) a.upgrade();
		h.belongings.artifact = a;
		a.activate(h);
		return a;
	}

	static void extras() throws Exception {
		GLog.update.add(new Signal.Listener<String>() {
			@Override
			public boolean onSignal(String text) {
				if (LOG.length() > 0) LOG.append('|');
				LOG.append(text);
				return false;
			}
		});

		// Thorns.proc with no attacker
		for (int seed = 1; seed <= 6; seed++) {
			Hero h = newHero();
			CapeOfThorns cape = (CapeOfThorns) worn(h, CapeOfThorns.class, seed % 4);
			CapeOfThorns.Thorns t = h.buff(CapeOfThorns.Thorns.class);
			setField(cape, "charge", 60 + seed * 5);
			Random.pushGenerator(seed * 13L);
			takeLog();
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 12; i++) {
				int d = t.proc(3 + seed + i, null, null);
				s.append(i > 0 ? ";" : "").append(d).append(',').append(state(cape));
				if (i % 3 == 2) t.act();
			}
			line("XT", seed, s, cape.status(), t.desc(), takeLog(), Random.Int());
			Random.popGenerator();
		}

		// the hero-level hooks
		{
			Hero h = newHero();
			EtherealChains chains = (EtherealChains) worn(h, EtherealChains.class, 1);
			EtherealChains.chainsRecharge cr = h.buff(EtherealChains.chainsRecharge.class);
			setField(chains, "charge", 9);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 14; i++) {
				cr.gainExp(0.37f + i * 0.05f);
				s.append(i > 0 ? ";" : "").append(state(chains));
			}
			line("XC", s, takeLog());
		}
		{
			Hero h = newHero();
			HornOfPlenty horn = (HornOfPlenty) worn(h, HornOfPlenty.class, 2);
			HornOfPlenty.hornRecharge hr = h.buff(HornOfPlenty.hornRecharge.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 12; i++) {
				hr.gainCharge(0.29f);
				s.append(i > 0 ? ";" : "").append(state(horn));
			}
			for (int i = 0; i < 6; i++) {
				horn.gainFoodValue(new Food());
				s.append(";").append(state(horn)).append(',').append(field(horn, "storedFoodEnergy"));
			}
			line("XH", s, takeLog(), save(horn));
		}
		{
			Hero h = newHero();
			AlchemistsToolkit kit = (AlchemistsToolkit) worn(h, AlchemistsToolkit.class, 3);
			AlchemistsToolkit.kitEnergy ke = h.buff(AlchemistsToolkit.kitEnergy.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 8; i++) {
				ke.gainCharge(0.45f);
				s.append(i > 0 ? ";" : "").append(state(kit));
			}
			int used = kit.consumeEnergy(3);
			int over = kit.consumeEnergy(20);
			line("XK", s, used, over, kit.availableEnergy(), state(kit), takeLog());
		}
		{
			Hero h = newHero();
			MasterThievesArmband band = (MasterThievesArmband) worn(h, MasterThievesArmband.class, 4);
			MasterThievesArmband.Thievery tv = h.buff(MasterThievesArmband.Thievery.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 8; i++) {
				tv.gainCharge(0.6f);
				s.append(i > 0 ? ";" : "").append(state(band));
			}
			line("XA", s, takeLog());
			Item[] items = { new Food(), new Food().quantity(3), new Sword(), new Sword().upgrade(2), new MailArmor() };
			for (int seed = 1; seed <= 10; seed++) {
				setField(band, "charge", 2 + seed % 5);
				Item it = items[seed % items.length];
				Random.pushGenerator(seed * 7L);
				int cu = tv.chargesToUse(it);
				float sc = tv.stealChance(it);
				boolean ok = tv.steal(it);
				line("XS", seed, simple(it), it.value(), cu, Float.toString(sc), ok, state(band), takeLog(), Random.Int());
				Random.popGenerator();
			}
		}
		{
			Hero h = newHero();
			TalismanOfForesight tal = (TalismanOfForesight) worn(h, TalismanOfForesight.class, 2);
			TalismanOfForesight.Foresight fs = h.buff(TalismanOfForesight.Foresight.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 20; i++) {
				if (i % 5 == 0) fs.charge(7);
				else fs.act();
				s.append(i > 0 ? ";" : "").append(state(tal));
			}
			line("XF", s, fs.icon(), takeLog());
		}
		extras2();
		extras3();
	}

	static void extras2() throws Exception {
		// the sandals: seeds, Naturalism.charge(), the save with seeds
		{
			Hero h = newHero();
			SandalsOfNature sandals = (SandalsOfNature) worn(h, SandalsOfNature.class, 1);
			SandalsOfNature.Naturalism nat = h.buff(SandalsOfNature.Naturalism.class);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 9; i++) {
				nat.charge();
				s.append(i > 0 ? ";" : "").append(state(sandals));
			}
			boolean before = sandals.canUseSeed(new Rotberry.Seed());
			sandals.seeds.add(Rotberry.Seed.class);
			sandals.curSeedEffect = Sungrass.Seed.class;
			boolean after = sandals.canUseSeed(new Rotberry.Seed());
			boolean other = sandals.canUseSeed(new Sungrass.Seed());
			boolean food = sandals.canUseSeed(new Food());
			sandals.identify();
			line("XN", s, before, after, other, food, sandals.desc(), sandals.actions(h).size(), save(sandals));
			Bundle b = new Bundle();
			b.put("item", sandals);
			SandalsOfNature r = (SandalsOfNature) b.get("item");
			line("XNR", r.seeds.size(), simple(r.curSeedEffect), save(r));
		}

		// the spellbook: the scroll index by seed, and how upgrades trim it
		for (int seed = 1; seed <= 6; seed++) {
			newHero();
			UnstableSpellbook book = (UnstableSpellbook) make(UnstableSpellbook.class, seed * 1000L);
			@SuppressWarnings("unchecked")
			ArrayList<Class<?>> scrolls = (ArrayList<Class<?>>) field(book, "scrolls");
			StringBuilder s = new StringBuilder();
			for (Class<?> k : scrolls) s.append(s.length() > 0 ? "," : "").append(simple(k));
			StringBuilder u = new StringBuilder();
			for (int i = 0; i < 10; i++) {
				book.upgrade();
				u.append(i > 0 ? ";" : "").append(scrolls.size()).append(':').append(field(book, "chargeCap"));
			}
			line("XU", seed, s, u, save(book));
		}

		// the hourglass: a time freeze spending charge
		for (int variant = 0; variant <= 2; variant++) {
			Hero h = newHero();
			TimekeepersHourglass glass = (TimekeepersHourglass) worn(h, TimekeepersHourglass.class, variant);
			setField(glass, "charge", 2 + variant);
			TimekeepersHourglass.timeFreeze tf = glass.new timeFreeze();
			setField(glass, "activeBuff", tf);
			tf.attachTo(h);
			tf.setDelayedPress(40 + variant);
			tf.setDelayedPress(41);
			tf.setDelayedPress(40 + variant);
			Bundle saved = new Bundle();
			saved.put("buff", tf);
			StringBuilder s = new StringBuilder();
			float[] times = { 0f, 0.5f, 1f, 0.25f, 1.5f, 2f, 1f, 3f };
			for (float t : times) {
				if (h.buff(TimekeepersHourglass.timeFreeze.class) == null) break;
				tf.processTime(t);
				s.append(s.length() > 0 ? ";" : "").append(Float.toString((Float) field(tf, "turnsToCost")))
						.append(',').append(field(glass, "charge")).append(',')
						.append(h.buff(TimekeepersHourglass.timeFreeze.class) != null).append(',')
						.append(field(glass, "activeBuff") != null);
			}
			line("XG", variant, s, saved.toString(), tf.desc(), tf.iconTextDisplay(),
					Float.toString(tf.iconFadePercent()), takeLog());
			Bundle gb = new Bundle();
			setField(glass, "activeBuff", glass.new timeFreeze());
			gb.put("item", glass);
			TimekeepersHourglass gr = (TimekeepersHourglass) gb.get("item");
			line("XGR", variant, simple(field(gr, "activeBuff")), save(gr));
		}

		// the key: exp, and the tracker of keys a floor needs
		{
			Hero h = newHero();
			SkeletonKey key = (SkeletonKey) worn(h, SkeletonKey.class, 0);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 30; i++) {
				key.gainExp(1 + i % 7);
				s.append(i > 0 ? ";" : "").append(state(key));
			}
			SkeletonKey.KeyReplacementTracker kt = new SkeletonKey.KeyReplacementTracker();
			kt.ironKeysNeeded[3] = 2;
			kt.goldenKeysNeeded[4] = 0;
			kt.crystalKeysNeeded[7] = 1;
			Bundle b = new Bundle();
			b.put("t", kt);
			line("XY", s, takeLog(), b.toString());
		}

		// the rose: its ghost
		for (int lvl = 0; lvl <= 10; lvl += 5) {
			Hero h = newHero();
			h.lvl = 3 + lvl;
			DriedRose rose = (DriedRose) worn(h, DriedRose.class, lvl);
			DriedRose.GhostHero g = new DriedRose.GhostHero(rose);
			Random.pushGenerator(lvl * 3L + 1);
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < 5; i++) s.append(i > 0 ? "," : "").append(g.damageRoll());
			s.append(';');
			for (int i = 0; i < 5; i++) s.append(i > 0 ? "," : "").append(g.drRoll());
			Sword sw = new Sword();
			sw.identify();
			MailArmor ma = new MailArmor();
			ma.identify();
			setField(rose, "weapon", sw);
			setField(rose, "armor", ma);
			s.append(';');
			for (int i = 0; i < 5; i++) s.append(i > 0 ? "," : "").append(g.damageRoll());
			s.append(';');
			for (int i = 0; i < 5; i++) s.append(i > 0 ? "," : "").append(g.drRoll());
			s.append(';').append(g.attackSkill(null)).append(',').append(Float.toString(g.attackDelay()))
					.append(',').append(Float.toString(g.speed()));
			g.HP = 3;
			setField(rose, "ghost", g);
			String st1 = rose.status();
			rose.charge(h, 2.5f);
			String st2 = rose.status();
			g.sayBoss();
			g.sayDefeated();
			g.sayHeroKilled();
			g.sayAnhk();
			rose.identify();
			line("XR", lvl, g.HT, g.HP, field(g, "defenseSkill"), rose.ghostStrength(), s, st1, st2, rose.desc(),
					rose.value(), takeLog(), save(rose), Random.Int());
			Random.popGenerator();
		}
		Dungeon.hero = null;
	}

	// the hero's sprite where an effect shows a status text over him: it records the text
	public static class RecSprite extends CharSprite {
		public RecSprite() {
			super();
			visible = false;
		}

		@Override
		public void showStatusWithIcon(int color, String text, int icon, Object... args) {
			if (args.length > 0) text = Messages.format(text, args);
			if (LOG.length() > 0) LOG.append('|');
			LOG.append("status ").append(text);
		}
	}

	static void extras3() throws Exception {
		// the chalice's heal: charge() with the hero below full HP
		float[] amounts = { 1f, 1.37f, 0.5f, 2f, 0.25f, 3f, 1f, 0.8f, 1.5f, 4f, 0.1f, 2.5f };
		for (int lvl : new int[] { 0, 1, 3, 6, 8, 9, 10 }) {
			Hero h = newHero();
			h.HT = 60;
			h.HP = 7;
			h.resting = true;
			h.sprite = new RecSprite();
			ChaliceOfBlood chalice = (ChaliceOfBlood) worn(h, ChaliceOfBlood.class, lvl);
			Random.pushGenerator(lvl * 17L + 3);
			takeLog();
			StringBuilder s = new StringBuilder();
			for (int i = 0; i < amounts.length; i++) {
				if (i == 9) h.HP = h.HT - 2;
				chalice.charge(h, amounts[i]);
				s.append(i > 0 ? ";" : "").append(h.HP).append(',').append(h.resting);
			}
			line("XB", lvl, s, takeLog(), Random.Int());
			Random.popGenerator();
		}

		// the cloak's stealth turn by turn: the exp it gives from the hero's level and its level-ups,
		// down to no charge left (running out interrupts the hero, which asks GameScene for its
		// cell selector: not reached headless)
		for (int clvl : new int[] { 0, 2, 5, 7, 8, 10 }) {
			for (int hlvl : new int[] { 1, 4, 9, 16, 30 }) {
				Hero h = newHero();
				h.lvl = hlvl;
				CloakOfShadows cloak = (CloakOfShadows) worn(h, CloakOfShadows.class, clvl);
				setField(cloak, "charge", 6);
				setField(cloak, "exp", clvl * 4);
				CloakOfShadows.cloakStealth st = cloak.new cloakStealth();
				setField(cloak, "activeBuff", st);
				st.attachTo(h);
				takeLog();
				StringBuilder s = new StringBuilder();
				int invisible = h.invisible;
				for (int i = 0; i < 24; i++) {
					st.act();
					s.append(i > 0 ? ";" : "").append(state(cloak)).append(',').append(field(st, "turnsToCost"));
				}
				line("XO", clvl, hlvl, invisible, s, h.invisible, st.desc(), takeLog());
			}
		}

		// the tome's spendCharge from set hero levels
		float[] spent = { 1f, 0.5f, 1.37f, 2f, 0.25f, 3f, 1f, 0.75f, 2.5f, 1.1f, 0.33f, 4f };
		for (int tlvl : new int[] { 0, 2, 5, 7, 8, 9, 10 }) {
			for (int hlvl : new int[] { 1, 6, 14, 22, 30 }) {
				Hero h = newHero();
				h.lvl = hlvl;
				HolyTome tome = (HolyTome) worn(h, HolyTome.class, tlvl);
				setField(tome, "charge", 30);
				setField(tome, "partialCharge", 0.2f);
				takeLog();
				StringBuilder s = new StringBuilder();
				for (int i = 0; i < spent.length; i++) {
					tome.spendCharge(spent[i]);
					s.append(i > 0 ? ";" : "").append(state(tome));
				}
				line("XL", tlvl, hlvl, s, takeLog());
			}
		}
		Dungeon.hero = null;
	}
}
