import com.badlogic.gdx.Files;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.files.FileHandle;
import com.badlogic.gdx.utils.I18NBundle;
import com.badlogic.gdx.utils.ObjectMap;
import com.badlogic.gdx.utils.PropertiesUtils;
import com.shatteredpixel.shatteredpixeldungeon.Assets;
import com.shatteredpixel.shatteredpixeldungeon.ShatteredPixelDungeon;
import com.shatteredpixel.shatteredpixeldungeon.actors.Actor;
import com.shatteredpixel.shatteredpixeldungeon.actors.Char;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Buff;
import com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ChampionEnemy;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Albino;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob;
import com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Rat;
import com.shatteredpixel.shatteredpixeldungeon.items.Item;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MeleeWeapon;
import com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.WornShortsword;
import com.shatteredpixel.shatteredpixeldungeon.messages.Languages;
import com.shatteredpixel.shatteredpixeldungeon.messages.Messages;

import java.io.File;
import java.io.FileDescriptor;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.io.Reader;
import java.nio.charset.StandardCharsets;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

// Prints what the original's Messages, Languages and Assets give (compiled from ../spd-reference
// unchanged, reading the original's bundles through libGDX 1.14.2) for tests/spec/messages.spec.luau:
//   tools/oracle/run-messages.sh text > tests/fixtures/messages_text.txt
// and likewise get, format, case, decimal, assets and languages; "props <file>" prints a
// .properties file as libGDX's PropertiesUtils.load reads it (tests/fixtures/messages_edge.txt).
// Fields are tab-separated; text is escaped (\\ \t \n \r, and other control characters as a
// backslash, "u" and four hex digits) so each record stays on one line.
public class MessagesOracle {

	static PrintStream out;

	static void line(Object... fields) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < fields.length; i++) {
			if (i > 0) b.append('\t');
			b.append(fields[i]);
		}
		b.append('\n');
		out.print(b);
	}

	static String esc(String s) {
		if (s == null) return "\\N";
		StringBuilder b = new StringBuilder();
		for (char c : s.toCharArray()) {
			switch (c) {
				case '\\': b.append("\\\\"); break;
				case '\t': b.append("\\t"); break;
				case '\n': b.append("\\n"); break;
				case '\r': b.append("\\r"); break;
				default:
					if (c < 0x20) b.append(String.format("\\u%04x", (int) c));
					else b.append(c);
			}
		}
		return b.toString();
	}

	// The original reads its bundles through Gdx.files.internal; these handles read the reference's
	// asset folder directly.
	static class AssetFiles implements Files {
		final File root;
		AssetFiles(File root) { this.root = root; }
		public FileHandle getFileHandle(String path, FileType type) { return internal(path); }
		public FileHandle classpath(String path) { throw new UnsupportedOperationException(); }
		public FileHandle internal(String path) { return new FileHandle(new File(root, path)); }
		public FileHandle external(String path) { throw new UnsupportedOperationException(); }
		public FileHandle absolute(String path) { return new FileHandle(new File(path)); }
		public FileHandle local(String path) { throw new UnsupportedOperationException(); }
		public String getExternalStoragePath() { return null; }
		public boolean isExternalStorageAvailable() { return false; }
		public String getLocalStoragePath() { return null; }
		public boolean isLocalStorageAvailable() { return false; }
	}

	@SuppressWarnings("unchecked")
	static ArrayList<I18NBundle> bundles() throws Exception {
		Field f = Messages.class.getDeclaredField("bundles");
		f.setAccessible(true);
		return (ArrayList<I18NBundle>) f.get(null);
	}

	public static void main(String[] args) throws Exception {
		out = new PrintStream(new FileOutputStream(FileDescriptor.out), true, "UTF-8");
		Gdx.files = new AssetFiles(new File(args[1]));
		switch (args[0]) {
			case "text": text(); break;
			case "get": get(); break;
			case "format": format(); break;
			case "case": caseRules(); break;
			case "decimal": decimal(); break;
			case "assets": assets(); break;
			case "languages": languages(); break;
			case "translations": translations(); break;
			case "props": props(new File(args[2])); break;
			default: throw new IllegalArgumentException(args[0]);
		}
		out.flush();
	}

	// P key value: a .properties file through PropertiesUtils.load, which I18NBundle.load calls.
	static void props(File file) throws Exception {
		ObjectMap<String, String> map = new ObjectMap<>();
		try (Reader r = new InputStreamReader(new FileInputStream(file), StandardCharsets.UTF_8)) {
			PropertiesUtils.load(map, r);
		}
		TreeSet<String> keys = new TreeSet<>();
		for (String k : map.keys()) keys.add(k);
		for (String k : keys) line("P", esc(k), esc(map.get(k)));
	}

	// K bundle key value: every key of every bundle, as I18NBundle loaded it.
	// R key value: what Messages.get(key) resolves to, for keys that more than one bundle has.
	static void text() throws Exception {
		ArrayList<I18NBundle> bundles = bundles();
		TreeSet<String> seen = new TreeSet<>(), repeated = new TreeSet<>();
		for (int i = 0; i < bundles.size(); i++) {
			for (String key : new TreeSet<>(bundles.get(i).keys())) {
				line("K", i + 1, esc(key), esc(bundles.get(i).get(key)));
				if (!seen.add(key)) repeated.add(key);
			}
		}
		for (String key : repeated) line("R", esc(key), esc(Messages.get(key)));
	}

	// G class key args result: Messages.get through a class (and its superclasses), an object, or a
	// bare key ("-" as the class).
	static void get() {
		Object[][] cases = {
				{ Albino.class, "name" }, { Albino.class, "desc" }, { Albino.class, "discover_hint" },
				{ Albino.class, "died" }, { Albino.class, "rage" }, { Albino.class, "kill", "the albino" },
				{ Albino.class, "rankings_desc", "the albino" }, { Albino.class, "nope" },
				{ Albino.class, "NAME" }, { Albino.class, "Def_Verb" }, { Rat.class, "discover_hint" },
				{ Rat.class, "name" }, { Mob.class, "name" }, { Mob.class, "rankings_desc", 7 },
				{ Char.class, "def_verb" }, { Char.class, "defeat", "a rat", "extra" }, { Actor.class, "name" },
				{ ChampionEnemy.Blazing.class, "name" }, { ChampionEnemy.Blazing.class, "warn" },
				{ ChampionEnemy.Blazing.class, "heromsg" }, { ChampionEnemy.class, "heromsg" },
				{ ChampionEnemy.class, "name" }, { Buff.class, "heromsg" }, { Buff.class, "warn" },
				{ WornShortsword.class, "name" }, { WornShortsword.class, "discover_hint" },
				{ WornShortsword.class, "ac_ability" }, { WornShortsword.class, "excess_str", 3 },
				{ WornShortsword.class, "rankings_desc", "a sword" }, { WornShortsword.class, "custom_note", "hi" },
				{ WornShortsword.class, "stats_known", 1, 2, 5, 10 }, { WornShortsword.class, "missing", 5 },
				{ MeleeWeapon.class, "name" }, { Item.class, "ac_drop" }, { Item.class, "curse" },
				{ null, "actors.char.kill" }, { null, "actors.char.kill", "a rat" }, { null, "ACTORS.Char.KILL" },
				{ null, "no.such.key" }, { null, "" }, { null, "actors.mobs.mob.rage" },
				{ null, "items.item.ac_throw", 1, 2 },
		};
		for (Object[] c : cases) {
			Class<?> cls = (Class<?>) c[0];
			String key = (String) c[1];
			Object[] rest = Arrays.copyOfRange(c, 2, c.length);
			String result = cls == null ? Messages.get(key, rest) : Messages.get(cls, key, rest);
			line("G", cls == null ? "-" : cls.getName(), esc(key), args(rest), esc(result));
		}
		// through an object: o.getClass()
		line("O", Albino.class.getName(), "name", "", esc(Messages.get(new Albino(), "name")));
		line("O", Albino.class.getName(), "died", "", esc(Messages.get(new Albino(), "died")));
		line("O", ChampionEnemy.Blazing.class.getName(), "warn", "",
				esc(Messages.get(new ChampionEnemy.Blazing(), "warn")));
		line("O", WornShortsword.class.getName(), "custom_note", args(new Object[]{ "x" }),
				esc(Messages.get(new WornShortsword(), "custom_note", "x")));
	}

	// i:int, f:float bits, s:text, n: for null; "|" between them
	static String args(Object[] a) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < a.length; i++) {
			if (i > 0) b.append('|');
			Object o = a[i];
			if (o == null) b.append("n:");
			else if (o instanceof Integer) b.append("i:").append(o);
			else if (o instanceof Float) b.append("f:").append(Float.floatToRawIntBits((Float) o));
			else b.append("s:").append(o);
		}
		return b.toString();
	}

	// java.util.Formatter's own pattern for a format specifier
	static final Pattern SPEC = Pattern.compile("%(\\d+\\$)?([-#+ 0,(\\<]*)?(\\d+)?(\\.\\d+)?([tT])?([a-zA-Z%])");

	static final int[] INTS = { 3, 25, 1234567, -42, 0, 99, 7, 12, 100, 5, 31, 8 };
	static final float[] FLOATS = { 2.345f, 0.5f, 1.005f, 12.25f, 0.125f, 1234.5678f, -3.75f, 0f, 99.995f, 1e-4f, 7.5f, 0.1f };

	// F bundle key scheme args result threw ambiguous: Messages.format on every string of the original that
	// has a %, with arguments of the type each specifier asks for (scheme "typed": d o x X c take an
	// int, e f g a a float, the rest a string), then all ints, all floats and all strings, then the
	// typed arguments one short of what the specifiers use ("fewer") and one past it ("more").
	// W format args result threw: written strings for what the original's text does not ask (written()).
	static void format() throws Exception {
		ArrayList<I18NBundle> bundles = bundles();
		for (int i = 0; i < bundles.size(); i++) {
			I18NBundle b = bundles.get(i);
			for (String key : new TreeSet<>(b.keys())) {
				String value = b.get(key);
				if (!value.contains("%")) continue;
				// the arguments the specifiers ask for: count, and the conversions that take each
				List<Character> conv = new ArrayList<>();
				List<String> uses = new ArrayList<>();
				Matcher m = SPEC.matcher(value);
				int ordinary = 0, last = 0;
				while (m.find()) {
					char c = m.group(6).charAt(0);
					if (c == '%' || c == 'n') continue;
					int index;
					if (m.group(1) != null) index = Integer.parseInt(m.group(1).substring(0, m.group(1).length() - 1));
					else if (m.group(2) != null && m.group(2).contains("<")) index = last;
					else index = ++ordinary;
					if (index <= 0) continue;
					last = index;
					while (conv.size() < index) { conv.add(null); uses.add(""); }
					char kind = m.group(5) != null ? 't' : c;
					if (conv.get(index - 1) == null) conv.set(index - 1, kind);
					uses.set(index - 1, uses.get(index - 1) + kind);
				}
				int n = Math.max(conv.size(), 1);
				for (String scheme : new String[]{ "typed", "ints", "floats", "strings", "fewer", "more" }) {
					boolean typed = scheme.equals("typed") || scheme.equals("fewer") || scheme.equals("more");
					int count = scheme.equals("fewer") ? Math.max(conv.size() - 1, 0)
							: scheme.equals("more") ? conv.size() + 1 : n;
					Object[] a = new Object[count];
					for (int k = 0; k < count; k++) {
						Character c = k < conv.size() ? conv.get(k) : null;
						String kind = scheme;
						if (typed) {
							if (c != null && "doxXc".indexOf(c) >= 0) kind = "ints";
							else if (c != null && "efgaEGA".indexOf(c) >= 0) kind = "floats";
							else kind = "strings";
						}
						if (kind.equals("ints")) a[k] = INTS[k % INTS.length];
						else if (kind.equals("floats")) a[k] = FLOATS[k % FLOATS.length];
						else a[k] = "a" + (k + 1);
					}
					// "?" where a Luau number cannot say what Java sees: an int for a float conversion, or
					// a whole float for an integer or character one
					boolean ambiguous = false;
					for (int k = 0; k < Math.min(conv.size(), count); k++) {
						String u = uses.get(k);
						if (a[k] instanceof Integer && u.matches(".*[efgaEGA].*")) ambiguous = true;
						if (a[k] instanceof Float && (Float) a[k] == Math.floor((Float) a[k]) && u.matches(".*[doxXcC].*")) ambiguous = true;
					}
					ShatteredPixelDungeon.reported = null;
					String result = Messages.format(value, a);
					// the typed results in full, the others as String.hashCode and length; "=" for the
					// string unchanged
					String shown = result.equals(value) ? "=" : scheme.equals("typed") ? esc(result) : digest(result);
					line("F", i + 1, esc(key), scheme, args(a), shown, ShatteredPixelDungeon.reported != null ? "E" : "-",
							ambiguous ? "?" : "-");
				}
			}
		}
		written();
	}

	// W: missing arguments, '<' and explicit indexes, duplicate flags, null arguments and date
	// conversions, which the original's strings with the schemes above do not reach.
	static void written() {
		Object[][] cases = {
				// too few arguments, too many, and the three ways to index one
				{ "%s %s", "a" }, { "%s" }, { "%3$s", "a", "b" }, { "%<s", "a" }, { "%s %<s", "a" },
				{ "%2$s %<s %s", "a", "b" }, { "%2$s %s %s", "a", "b" }, { "%2$s %s %s %s", "a", "b" },
				{ "%s %s", "a", "b", "c" }, { "%2$d %1$s", "a", 7 }, { "%1$s %<s %<s", "a" }, { "%d%%", 5 },
				{ "%-5s|", "ab" },
				// duplicate flags
				{ "%  d", 5 }, { "%--5d", 5 }, { "%,,d", 5 }, { "%<<s", "a" }, { "%##x", 5 },
				// null, for every conversion
				{ "[%s]", null }, { "[%S]", null }, { "[%.2s]", null }, { "[%-6s]", null }, { "[%h]", null },
				{ "[%H]", null }, { "[%b]", null }, { "[%B]", null }, { "[%.2b]", null }, { "[%c]", null },
				{ "[%C]", null }, { "[%d]", null }, { "[%5d]", null }, { "[%-6d]", null }, { "[%05d]", null },
				{ "[%,d]", null }, { "[%+d]", null }, { "[%(d]", null }, { "[%o]", null }, { "[%x]", null },
				{ "[%X]", null }, { "[%+x]", null }, { "[%#x]", null }, { "[%f]", null }, { "[%.2f]", null },
				{ "[%10.3f]", null }, { "[%e]", null }, { "[%E]", null }, { "[%g]", null }, { "[%G]", null },
				{ "[%a]", null }, { "[%A]", null }, { "%s and %d", null, 5 }, { "%d and %s", 5, null },
				{ "%2$s %1$d", null, "x" }, { "%s %<d", (Object) null }, { "%1$s %1$x", (Object) null },
				// '#' with %s is refused before the argument is looked at
				{ "[%#s]", null }, { "[%#s]", "a" },
				// dates: null prints, anything else is refused; the specifier itself is checked first
				{ "[%tH]", null }, { "[%TH]", null }, { "[%5tH]", null }, { "[%tH]", 5 }, { "[%tH]", "a" },
				{ "[%tq]", null }, { "[%.2tH]", null }, { "[%-tH]", null }, { "[%+tH]", null }, { "[%t%]", null },
		};
		for (Object[] c : cases) {
			String f = (String) c[0];
			Object[] a = Arrays.copyOfRange(c, 1, c.length);
			ShatteredPixelDungeon.reported = null;
			String result = Messages.format(f, a);
			line("W", esc(f), args(a), result.equals(f) ? "=" : esc(result), ShatteredPixelDungeon.reported != null ? "E" : "-");
		}
	}

	// C key titleCase capitalize upperCase lowerCase: on every one-line string of the original up to
	// 60 characters ("=" where the result is the string itself; the upper and lower case as
	// String.hashCode and length); X: the same in full on written inputs.
	static void caseRules() throws Exception {
		ArrayList<I18NBundle> bundles = bundles();
		TreeSet<String> done = new TreeSet<>();
		for (I18NBundle b : bundles) {
			for (String key : new TreeSet<>(b.keys())) {
				String v = b.get(key);
				if (v.length() > 60 || v.contains("\n") || !done.add(key)) continue;
				String upper = Messages.upperCase(v), lower = Messages.lowerCase(v);
				line("C", esc(key), same(v, Messages.titleCase(v)), same(v, Messages.capitalize(v)),
						upper.equals(v) ? "=" : digest(upper), lower.equals(v) ? "=" : digest(lower));
			}
		}
		String[] inputs = { "", " ", "a", "x", "of", "THE", "the ring of might", "  double  space ", "ring of x",
				"scroll of 2:upgrade", "a:b c:d", "1st place", "tab\tseparated words", "potion of healing",
				"the wide　space", "’tis the season", "x2 for 3", "AND OF BY", "and:", "the  " };
		for (String v : inputs) {
			line("X", esc(v), esc(Messages.titleCase(v)), esc(Messages.capitalize(v)), esc(Messages.upperCase(v)),
					esc(Messages.lowerCase(v)));
		}
	}

	static String same(String in, String result) {
		return result.equals(in) ? "=" : esc(result);
	}

	static String digest(String s) {
		return "#" + s.hashCode() + ":" + s.length();
	}

	// D pattern bits result: Messages.decimalFormat on doubles given by their bits (hex).
	static void decimal() {
		String[] patterns = { "#.##", "#.##x", "#", "0.00", "#,##0.###", "00.#", "#.", "x#.##", ".##", "#,#", "#.####" };
		double[] values = { 0, -0.0, 0.5, 1, 1.5, 2.5, 3.5, -2.5, -1.5, 0.125, 0.375, 0.005, 0.015, 0.025, 0.045,
				1.005, 1.015, 99.995, 12.345, 0.001, -0.001, -0.004, -0.005, -0.006, 1234567.891, 1e-10, 123456789012.345,
				1.0 / 3, 2.0 / 3, 100, 1e15, 9.995, 0.995, 999.999, 4.35, 2.675, 1e22, 5e-324, Double.MAX_VALUE,
				Double.NaN, Double.POSITIVE_INFINITY, Double.NEGATIVE_INFINITY,
				0.1f, 0.2f, 0.7f, 1.1f, 2.345f, 12.5f, 33.333f, 66.67f, 0.015f, 1.125f, 3.14159f, 1e-5f,
				100f * (1.1f - 1f), 100f * (1f - 0.9f), 100f * (float) Math.pow(1.05f, 3) - 100f, (1f - 0.725f) * 100f,
				// one digit below 1e-3 (FloatingDecimal writes "5.0E-4"), next to two digits and 1e-3 itself
				5e-4, 4e-4, 6e-4, 5.5e-4, 5e-5, 1.5e-4, 2.5e-4, 0.0015, 0.0025, 5e-3, 1e-3 };
		for (String p : patterns) {
			for (double v : values) {
				line("D", p, Long.toHexString(Double.doubleToRawLongBits(v)), esc(Messages.decimalFormat(p, v)));
			}
		}
	}

	// A path value: every constant of Assets, by its nested class path; arrays as "|"-joined values.
	static void assets() throws Exception {
		walk(Assets.class, "");
	}

	static void walk(Class<?> c, String prefix) throws Exception {
		Class<?>[] nested = c.getDeclaredClasses();
		Arrays.sort(nested, Comparator.comparing(Class::getSimpleName));
		for (Class<?> n : nested) walk(n, prefix + n.getSimpleName() + ".");
		Field[] fields = c.getDeclaredFields();
		Arrays.sort(fields, Comparator.comparing(Field::getName));
		for (Field f : fields) {
			if (!Modifier.isStatic(f.getModifiers())) continue;
			Object v = f.get(null);
			if (v instanceof String[]) line("A", prefix + f.getName(), String.join("|", (String[]) v));
			else line("A", prefix + f.getName(), v);
		}
	}

	// The original's translations (issue #143), language by language after Messages.setup:
	// U name locale; N name grouping decimal minus zero (code points of the locale's
	// DecimalFormatSymbols); B name bundle keys (the keys of the language's own file in each of the
	// nine bundles; 0 for English, whose bundles are the base); H name bundle digest count (every key
	// of the English bundle, in order, through Messages.get: a digest of the results, and how many
	// came out as the English text); E name key text (a few keys in full); Q name format args
	// result (Messages.format in the locale); Y name value result (decimalFormat "#.##"); C name
	// upper lower capitalize title count (digests of the four over every one-line string of up to
	// 60 characters the language gives, and how many); X name input upper lower capitalize title
	// (written inputs in full).
	static void translations() throws Exception {
		Locale.setDefault(Locale.US);
		Messages.setup(Languages.ENGLISH);
		ArrayList<I18NBundle> english = bundles();
		List<TreeSet<String>> keys = new ArrayList<>();
		List<List<String>> englishText = new ArrayList<>();
		for (I18NBundle b : english) {
			TreeSet<String> k = new TreeSet<>();
			for (String key : b.keys()) k.add(key);
			keys.add(k);
			List<String> t = new ArrayList<>();
			for (String key : k) t.add(b.get(key));
			englishText.add(t);
		}
		String[] shown = { "actors.mobs.rat.name", "scenes.titlescene.play", "windows.wndsettings$langstab.title",
				"items.weapon.melee.wornshortsword.name", "ui.toolbar.examine_prompt", "journal.document.adventurers_guide.title" };
		String[] inputs = { "istanbul ılık", "İSTANBUL IŞIK", "ΟΔΥΣΣΕΑΣ ΚΑΙ ΣΟΦΟΣ.", "σοφός σοφός", "straße", "ǆungla",
				"éte à l'école", "ﬁn", "ёлка", "ŉ", "ΐ" };
		for (Languages l : Languages.values()) {
			Messages.setup(l);
			String n = l.name();
			line("U", n, Messages.locale());
			java.text.DecimalFormatSymbols sym = java.text.DecimalFormatSymbols.getInstance(Messages.locale());
			line("N", n, (int) sym.getGroupingSeparator(), (int) sym.getDecimalSeparator(), (int) sym.getMinusSign(),
					(int) sym.getZeroDigit());
			ArrayList<I18NBundle> bs = bundles();
			for (int i = 0; i < bs.size(); i++) {
				int count = 0;
				if (l != Languages.ENGLISH) for (String ignored : bs.get(i).keys()) count++;
				line("B", n, i + 1, count);
			}
			for (int i = 0; i < keys.size(); i++) {
				int h = 0, same = 0, j = 0;
				for (String key : keys.get(i)) {
					String v = Messages.get(key);
					h = 31 * h + v.hashCode();
					if (v.equals(englishText.get(i).get(j))) same++;
					j++;
				}
				line("H", n, i + 1, h, same);
			}
			for (String key : shown) line("E", n, key, esc(Messages.get(key)));
			Object[][] formats = { { "%,d", 1234567 }, { "%,d", -1234567 }, { "%.2f", 1234.5f }, { "%.1f", -0.5f },
					{ "%d", -42 }, { "%5.1f%%", 12.25f }, { "%,.2f", 1234567.891f }, { "%s: %,d", "a", 98765 } };
			for (Object[] f : formats) {
				Object[] a = Arrays.copyOfRange(f, 1, f.length);
				line("Q", n, esc((String) f[0]), args(a), esc(Messages.format((String) f[0], a)));
			}
			for (double v : new double[] { 0.5, -1234.5678, 12.345, 100, -0.004, 1234567.891, 0.125 }) {
				line("Y", n, Long.toHexString(Double.doubleToRawLongBits(v)), esc(Messages.decimalFormat("#.##", v)));
			}
			int hu = 0, hl = 0, hc = 0, ht = 0, count = 0;
			TreeSet<String> done = new TreeSet<>();
			for (TreeSet<String> k : keys) {
				for (String key : k) {
					String v = Messages.get(key);
					if (v.length() > 60 || v.contains("\n") || !done.add(key)) continue;
					hu = 31 * hu + Messages.upperCase(v).hashCode();
					hl = 31 * hl + Messages.lowerCase(v).hashCode();
					hc = 31 * hc + Messages.capitalize(v).hashCode();
					ht = 31 * ht + Messages.titleCase(v).hashCode();
					count++;
				}
			}
			line("C", n, hu, hl, hc, ht, count);
			for (String v : inputs) {
				line("X", n, esc(v), esc(Messages.upperCase(v)), esc(Messages.lowerCase(v)), esc(Messages.capitalize(v)),
						esc(Messages.titleCase(v)));
			}
		}
		Messages.setup(Languages.ENGLISH);
	}

	// L name ordinal nativeName code status reviewers translators; M locale language result for
	// matchLocale; C code result for matchCode; S name result for requiresSmoothFont; T the
	// Status constants; U the locale Messages.setup gives each language.
	static void languages() {
		for (Languages l : Languages.values()) {
			line("L", l.name(), l.ordinal(), l.nativeName(), l.code(), l.status().name(),
					String.join("|", l.reviewers()), String.join("|", l.translators()));
			line("S", l.name(), Languages.requiresSmoothFont(l));
			line("C", l.code(), Languages.matchCode(l.code()).name());
		}
		for (String code : new String[]{ "xx", "", "EN", "zh-Hant", "id" }) {
			line("C", code, Languages.matchCode(code).name());
		}
		Locale[] locales = { Locale.ENGLISH, Locale.US, Locale.forLanguageTag("zh-Hant-TW"), Locale.TRADITIONAL_CHINESE,
				Locale.SIMPLIFIED_CHINESE, Locale.forLanguageTag("zh-Hant"), new Locale("pt", "BR"), new Locale("ru"),
				Locale.forLanguageTag("id"), new Locale("in"), new Locale("zh-hant"), new Locale("xx") };
		for (Locale loc : locales) {
			line("M", loc.toString(), loc.getLanguage(), Languages.matchLocale(loc).name());
		}
		for (Languages.Status s : Languages.Status.values()) {
			line("T", s.name(), s.ordinal());
		}
		// U name locale: Messages.setup for every language, and the locale it leaves
		for (Languages l : Languages.values()) {
			Messages.setup(l);
			line("U", l.name(), Messages.locale());
		}
		Messages.setup(Languages.ENGLISH);
	}
}
