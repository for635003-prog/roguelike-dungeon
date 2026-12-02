import com.watabou.noosa.Game;
import com.watabou.utils.Bundlable;
import com.watabou.utils.Bundle;

import org.json.JSONObject;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Random;
import java.util.function.Supplier;

// The golden master for the port's Bundle (tests/spec/bundle.spec.luau, which mirrors every case
// here in tests/lib/bundle_cases.luau). Run from the repository root, after the port has written
// its files:
//   lune run tools/oracle/bundle_port
//   tools/oracle/run-bundle.sh > tests/fixtures/bundle.txt
// It builds a bundle holding every kind of value through the original Bundle.java on org.json
// 20170516, prints its text (plain and gzip, as the game writes files) and a listing of what every
// getter returns after reading it back; prints the same listing for the files the port wrote;
// prints how the original reads a set of literal texts, strict JSON ("literal", which the port must
// read the same) and org.json's lenient forms ("lenient", which the port refuses, docs/DECISIONS.md
// A6); and prints how Java prints a set of doubles. A " !n" after a value says the original
// reported n exceptions while getting it. org.json is used here only, never in the port.
public class BundleOracle {

	public enum Kind { RAT, SNAKE, GNOLL }

	public static class Thing implements Bundlable {
		public int hp;
		public String name = "";
		public Kind kind = Kind.RAT;
		public Thing child;
		public ArrayList<Thing> parts = new ArrayList<>();

		@Override
		public void storeInBundle(Bundle bundle) {
			bundle.put("hp", hp);
			bundle.put("name", name);
			bundle.put("kind", kind);
			if (child != null) bundle.put("child", child);
			bundle.put("parts", parts);
		}

		@Override
		public void restoreFromBundle(Bundle bundle) {
			hp = bundle.getInt("hp");
			name = bundle.getString("name");
			kind = bundle.getEnum("kind", Kind.class);
			child = (Thing) bundle.get("child");
			parts = new ArrayList<>();
			for (Bundlable b : bundle.getCollection("parts")) parts.add((Thing) b);
		}
	}

	public static class Part extends Thing {
		public float weight;

		@Override
		public void storeInBundle(Bundle bundle) {
			super.storeInBundle(bundle);
			bundle.put("weight", weight);
		}

		@Override
		public void restoreFromBundle(Bundle bundle) {
			super.restoreFromBundle(bundle);
			weight = bundle.getFloat("weight");
		}
	}

	// non-static: skipped when a collection is stored, never made on restore
	public class Inner extends Thing {
	}

	static final String ESC = "quote\" back\\ slash/ </tag> tab\t nl\n cr\r ff\f bs\b nul\u0000 bell\u0007"
			+ " del\u007f c1\u0085 nbsp\u00a0 ls\u2028 euro\u20ac emoji\ud83d\ude00 cyr\u043a\u0440\u044b\u0441\u0430";

	static Thing thing(int hp, String name, Kind kind) {
		Thing t = new Thing();
		t.hp = hp;
		t.name = name;
		t.kind = kind;
		return t;
	}

	static Part part(int hp, String name, float weight) {
		Part p = new Part();
		p.hp = hp;
		p.name = name;
		p.weight = weight;
		return p;
	}

	static Inner inner(int hp) {
		Inner i = new BundleOracle().new Inner();
		i.hp = hp;
		return i;
	}

	// values that the port writes as the original does, character for character
	static Bundle nested() {
		Bundle n = new Bundle();
		n.put("a", 1);
		n.put("b", "two");
		n.put("c", 0.25f);
		n.put("d", true);
		n.put("e", new int[] { 1, 2, 3 });
		Bundle f = new Bundle();
		f.put("x", -5);
		n.put("f", f);
		Thing g = thing(5, "g", Kind.SNAKE);
		g.child = part(6, "gc", 1.5f);
		g.parts.add(part(7, "gp", 0.1f));
		n.put("g", g);
		n.put("h", new float[] { 0.5f, 0.1f, -1.0E-5f });
		n.put("i", Kind.RAT);
		n.put("j", Thing.class);
		n.put("k", new String[] { "p", "q" });
		n.put("l", new boolean[] { false });
		n.put("m", "</script>\u00e9\u2028");
		return n;
	}

	static Bundle build() {
		Bundle b = new Bundle();
		b.put("bool_t", true);
		b.put("bool_f", false);
		b.put("int_0", 0);
		b.put("int_neg", -17);
		b.put("int_max", Integer.MAX_VALUE);
		b.put("int_min", Integer.MIN_VALUE);
		b.put("long_small", 42L);
		b.put("long_mid", 5429503678976L);
		b.put("long_big", 8123456789012345678L);
		b.put("long_min", Long.MIN_VALUE);
		b.put("long_max", Long.MAX_VALUE);
		b.put("long_neg", -6917529027641081856L);
		b.put("float_tenth", 0.1f);
		b.put("float_half", 0.5f);
		b.put("float_int", 3f);
		b.put("float_big", 1.0E7f);
		b.put("float_small", 1.0E-5f);
		b.put("float_negzero", -0f);
		b.put("float_neg", -2.75f);
		b.put("float_max", Float.MAX_VALUE);
		b.put("float_nan", Float.NaN);
		b.put("float_inf", Float.POSITIVE_INFINITY);
		b.put("str", "rat");
		b.put("str_empty", "");
		b.put("str_esc", ESC);
		b.put("cls", Thing.class);
		b.put("cls_nested", Part.class);
		b.put("cls_iface", Bundlable.class);
		b.put("enum", Kind.SNAKE);
		b.put("enum_bad", "DRAGON");
		b.put("ints", new int[] { 3, -1, 0, Integer.MAX_VALUE, Integer.MIN_VALUE });
		b.put("ints_empty", new int[0]);
		b.put("longs", new long[] { 0, -1, 5429503678976L, -4503599627370496L });
		// SecureRandom set ids (MissileWeapon) fill a long[] with any 64-bit values
		b.put("longs_big", new long[] { Long.MIN_VALUE, -8123456789012345677L, Long.MAX_VALUE, 7L, 9007199254740993L });
		b.put("floats", new float[] { 0.1f, -2.5f, 3f, 1.0E-5f, 1.0E7f });
		b.put("floats_nan", new float[] { 1f, Float.NaN });
		b.put("bools", new boolean[] { true, false, true });
		b.put("strs", new String[] { "a", "", "\u00e9" });
		b.put("strs_null", new String[] { "a", null });
		b.put("classes", new Class[] { Thing.class, Part.class });
		b.put("nested", nested());

		Thing t = thing(12, "Goo \u00e9", Kind.GNOLL);
		t.child = part(3, "slime", 0.75f);
		Part p = part(1, "p1", 2.5f);
		p.child = thing(9, "", Kind.RAT);
		t.parts.add(p);
		t.parts.add(null);
		t.parts.add(inner(5));
		t.parts.add(thing(2, "x", Kind.SNAKE));
		b.put("thing", t);

		ArrayList<Thing> things = new ArrayList<>();
		things.add(thing(4, "four", Kind.RAT));
		things.add(inner(6));
		things.add(part(8, "eight", 0.125f));
		b.put("things", things);

		b.put("inner", inner(11));

		Bundle ghost = new Bundle();
		ghost.put("__className", "BundleOracle$Missing");
		ghost.put("hp", 1);
		b.put("ghost", ghost);

		Bundle aliased = new Bundle();
		aliased.put("__className", "old.Thing");
		aliased.put("hp", 7);
		b.put("aliased", aliased);
		return b;
	}

	// ---------- the listing ----------

	static List<String> out;

	static void row(String name, Supplier<String> f) {
		int before = Game.reports;
		String v = f.get();
		int n = Game.reports - before;
		out.add(name + " " + v + (n > 0 ? " !" + n : ""));
	}

	static String esc(String s) {
		if (s == null) return "null";
		StringBuilder sb = new StringBuilder("\"");
		for (char c : s.toCharArray()) {
			if (c >= 0x20 && c < 0x7f && c != '\\' && c != '"') sb.append(c);
			else sb.append(String.format("\\u%04x", (int) c));
		}
		return sb.append('"').toString();
	}

	static String fbits(float f) {
		return String.format("%08x", Float.floatToIntBits(f));
	}

	static String cls(Class<?> c) {
		return c == null ? "null" : c.getName();
	}

	static String thing(Bundlable o) {
		if (o == null) return "null";
		Thing t = (Thing) o;
		StringBuilder sb = new StringBuilder("{").append(t.getClass().getName());
		sb.append(" hp=").append(t.hp).append(" name=").append(esc(t.name)).append(" kind=").append(t.kind.name());
		if (t instanceof Part) sb.append(" weight=").append(fbits(((Part) t).weight));
		sb.append(" child=").append(thing(t.child)).append(" parts=[");
		for (int i = 0; i < t.parts.size(); i++) {
			if (i > 0) sb.append(',');
			sb.append(thing(t.parts.get(i)));
		}
		return sb.append("]}").toString();
	}

	static String ints(int[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(a[i]);
		return sb.append("]").toString();
	}

	static String longs(long[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(a[i]);
		return sb.append("]").toString();
	}

	static String floats(float[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(fbits(a[i]));
		return sb.append("]").toString();
	}

	static String bools(boolean[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(a[i]);
		return sb.append("]").toString();
	}

	static String strs(String[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(esc(a[i]));
		return sb.append("]").toString();
	}

	static String classes(Class[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(cls(a[i]));
		return sb.append("]").toString();
	}

	static String bundles(Bundle[] a) {
		if (a == null) return "null";
		StringBuilder sb = new StringBuilder("[");
		for (int i = 0; i < a.length; i++) sb.append(i > 0 ? "," : "").append(esc(a[i].getString("__className")));
		return sb.append("]").toString();
	}

	static String coll(java.util.Collection<Bundlable> c) {
		StringBuilder sb = new StringBuilder("[");
		int i = 0;
		for (Bundlable o : c) sb.append(i++ > 0 ? "," : "").append(thing(o));
		return sb.append("]").toString();
	}

	static final String[] BOOLS = { "bool_t", "bool_f" };
	static final String[] INTS = { "int_0", "int_neg", "int_max", "int_min" };
	static final String[] LONGS = { "long_small", "long_mid", "long_big", "long_min", "long_max", "long_neg" };
	static final String[] FLOATS = { "float_tenth", "float_half", "float_int", "float_big", "float_small",
			"float_negzero", "float_neg", "float_max", "float_nan", "float_inf" };
	static final String[] STRS = { "str", "str_empty", "str_esc" };
	static final String[] CLASSES = { "cls", "cls_nested", "cls_iface", "str" };

	static List<String> dump(Bundle b) {
		out = new ArrayList<>();
		row("keys", () -> b.getKeys().toString());
		for (String k : BOOLS) row(k + " bool", () -> "" + b.getBoolean(k));
		for (String k : INTS) row(k + " int", () -> "" + b.getInt(k));
		for (String k : LONGS) row(k + " long", () -> "" + b.getLong(k));
		for (String k : FLOATS) row(k + " float", () -> fbits(b.getFloat(k)));
		for (String k : FLOATS) row(k + " has", () -> "" + b.contains(k));
		for (String k : STRS) row(k + " str", () -> esc(b.getString(k)));
		for (String k : CLASSES) row(k + " class", () -> cls(b.getClass(k)));
		row("enum enum", () -> b.getEnum("enum", Kind.class).name());
		row("enum_bad enum", () -> b.getEnum("enum_bad", Kind.class).name());
		row("str enum", () -> b.getEnum("str", Kind.class).name());
		row("ints ints", () -> ints(b.getIntArray("ints")));
		row("ints_empty ints", () -> ints(b.getIntArray("ints_empty")));
		row("longs longs", () -> longs(b.getLongArray("longs")));
		row("longs_big longs", () -> longs(b.getLongArray("longs_big")));
		row("floats floats", () -> floats(b.getFloatArray("floats")));
		row("floats_nan has", () -> "" + b.contains("floats_nan"));
		row("bools bools", () -> bools(b.getBooleanArray("bools")));
		row("strs strs", () -> strs(b.getStringArray("strs")));
		row("strs_null strs", () -> strs(b.getStringArray("strs_null")));
		row("classes classes", () -> classes(b.getClassArray("classes")));
		row("strs classes", () -> classes(b.getClassArray("strs")));
		// one type read as another
		row("float_neg int", () -> "" + b.getInt("float_neg"));
		row("float_neg long", () -> "" + b.getLong("float_neg"));
		row("int_neg float", () -> fbits(b.getFloat("int_neg")));
		row("int_neg str", () -> esc(b.getString("int_neg")));
		row("bool_t str", () -> esc(b.getString("bool_t")));
		row("float_half str", () -> esc(b.getString("float_half")));
		row("float_neg str", () -> esc(b.getString("float_neg")));
		row("str bool", () -> "" + b.getBoolean("str"));
		row("str int", () -> "" + b.getInt("str"));
		row("enum int", () -> "" + b.getInt("enum"));
		row("ints str", () -> esc(b.getString("ints")));
		row("floats ints", () -> ints(b.getIntArray("floats")));
		row("ints strs", () -> strs(b.getStringArray("ints")));
		row("strs bools", () -> bools(b.getBooleanArray("strs")));
		row("ints coll", () -> coll(b.getCollection("ints")));
		row("ints bundles", () -> bundles(b.getBundleArray("ints")));
		row("int_0 bundle", () -> "" + b.getBundle("int_0").isNull());
		row("str obj", () -> thing(b.get("str")));
		row("nested obj", () -> thing(b.get("nested")));
		// nested bundles and objects
		Bundle n = b.getBundle("nested");
		row("nested keys", () -> n.getKeys().toString());
		row("nested text", n::toString);
		row("nested.f.x int", () -> "" + n.getBundle("f").getInt("x"));
		row("nested.g obj", () -> thing(n.get("g")));
		row("nested.h floats", () -> floats(n.getFloatArray("h")));
		row("nested.j class", () -> cls(n.getClass("j")));
		row("nested.m str", () -> esc(n.getString("m")));
		row("nested str", () -> esc(b.getString("nested")));
		row("thing obj", () -> thing(b.get("thing")));
		row("things coll", () -> coll(b.getCollection("things")));
		row("things bundles", () -> bundles(b.getBundleArray("things")));
		row("inner obj", () -> thing(b.get("inner")));
		row("ghost obj", () -> thing(b.get("ghost")));
		row("aliased obj", () -> thing(b.get("aliased")));
		// missing keys
		row("missing bool", () -> "" + b.getBoolean("missing"));
		row("missing int", () -> "" + b.getInt("missing"));
		row("missing long", () -> "" + b.getLong("missing"));
		row("missing float", () -> fbits(b.getFloat("missing")));
		row("missing str", () -> esc(b.getString("missing")));
		row("missing class", () -> cls(b.getClass("missing")));
		row("missing has", () -> "" + b.contains("missing"));
		row("missing bundle", () -> "" + b.getBundle("missing").isNull());
		row("missing obj", () -> thing(b.get("missing")));
		row("missing enum", () -> b.getEnum("missing", Kind.class).name());
		row("missing ints", () -> ints(b.getIntArray("missing")));
		row("missing longs", () -> longs(b.getLongArray("missing")));
		row("missing floats", () -> floats(b.getFloatArray("missing")));
		row("missing bools", () -> bools(b.getBooleanArray("missing")));
		row("missing strs", () -> strs(b.getStringArray("missing")));
		row("missing classes", () -> classes(b.getClassArray("missing")));
		row("missing bundles", () -> bundles(b.getBundleArray("missing")));
		row("missing coll", () -> coll(b.getCollection("missing")));
		return out;
	}

	// what every getter gives for every key of a bundle read from a literal text
	static List<String> dumpAny(Bundle b) {
		out = new ArrayList<>();
		row("keys", () -> b.getKeys().toString());
		ArrayList<String> keys = new ArrayList<>(b.getKeys());
		java.util.Collections.sort(keys);
		for (String k : keys) {
			row(esc(k) + " int", () -> "" + b.getInt(k));
			row(esc(k) + " long", () -> "" + b.getLong(k));
			row(esc(k) + " float", () -> fbits(b.getFloat(k)));
			row(esc(k) + " bool", () -> "" + b.getBoolean(k));
			row(esc(k) + " has", () -> "" + b.contains(k));
			row(esc(k) + " str", () -> esc(b.getString(k)));
			row(esc(k) + " ints", () -> ints(b.getIntArray(k)));
			row(esc(k) + " coll", () -> coll(b.getCollection(k)));
		}
		return out;
	}

	// strict JSON: the port reads each of these as the original does
	static final String[] LITERALS = {
		// numbers of every shape, the ones that fit nothing kept as text
		"{\"a\": 1.50, \"b\": -0, \"c\": 1e999, \"d\": 12345678901234567890, \"e\": 3.7, \"f\": -3.7,"
				+ " \"g\": 2147483648, \"h\": -2147483649, \"i\": 1.5e300, \"j\": 2.5E-3, \"k\": -0.0,"
				+ " \"l\": 9007199254740993, \"m\": -9223372036854775808, \"n\": 9223372036854775808, \"p\": 0,"
				+ " \"r\": -1e999, \"s\": 123456789012345, \"t\": -1234567890123456}",
		// strings the numeric and boolean getters parse
		"{\"a\": \"007\", \"b\": \"  7  \", \"c\": \"+5\", \"d\": \"1e3\", \"e\": \"TRUE\", \"f\": \"False\","
				+ " \"g\": \"Infinity\", \"h\": \"NaN\", \"i\": \"1.5f\", \"j\": \".5\", \"k\": \"0x10\", \"l\": \"-0\","
				+ " \"m\": \"5\", \"n\": \"-Infinity\", \"o\": \"1d\", \"p\": \"9223372036854775807\","
				+ " \"q\": \"-9223372036854775809\", \"r\": \"2147483648\", \"s\": \"\", \"t\": \" true\", \"u\": \"-\","
				+ " \"v\": \"1-2\", \"w\": \"5.\"}",
		"{\"k\": null, \"t\": true, \"f\": false, \"s\": {\"x\": [], \"y\": {}}, \"r\": [1, 2], \"h\": [1, null, 2]}",
		"[{\"__className\":\"BundleOracle$Thing\",\"hp\":3},5,{\"__className\":\"BundleOracle$Part\",\"hp\":4,\"weight\":0.5}]",
		"{\"u\": \"\\u00e9\\u20ac\\ud83d\\ude00\\u0041\\/\\b\", \"raw\": \"\u00e9\u20ac\ud83d\ude00\", \"k\\\"q\": \"a'b\","
				+ " \"esc\": \"<\\/x>\", \"all\": \"\\\"\\\\\\/\\b\\f\\n\\r\\t\\u0000\\u001f\\u007f\\u0080\\u2028\\uffff\\uD83D\\uDE00\"}",
		"  {\"spaces\" :\t\"tab\"\t}  ",
		"{}",
		"{\"a\": [1, [2, [3]]], \"b\": [true, false, \"x\"], \"c\": [0.5, -1e-7], \"d\": [{\"z\": 1}, {}]}",
		"{\"A\":1,\"a\":2,\"B\":{\"__className\":\"BundleOracle$Kind\"}}",
		// malformed: IOException in both
		"{\"a\":1,\"a\":2}",
		"{\"a\" 1}",
		"[\"a\" \"b\"]",
		"\"just a string\"",
		"",
		"{\"a\":\"unterminated}",
		"42",
		"{,}",
		"{\"a\":\"\\q\"}",
		"{\"a\":\"\\u00\"}",
		"{\"a\":[1,2]",
		"[",
	};

	// org.json's lenient forms: the original reads each of these, the port refuses them
	static final String[] LENIENT = {
		"{\"a\": 007, \"b\": 1.50, \"c\": -0, \"d\": 1e999, \"e\": 12345678901234567890, \"f\": 'single',"
				+ " g: unquoted text, \"h\": [1,,2], \"i\": TRUE, \"j\": \"TRUE\", \"k\": null, \"l\": \"5\", \"m\": 3.7,"
				+ " \"n\": -3.7 ; \"q\": 2147483648, \"r\": [1,2,], \"s\": {\"x\": [], \"y\": {}}, \"t\": \"  7  \","
				+ " \"u\": -2147483649, \"v\": 1.5e300, \"w\": \"1e3\",}",
		"{\"a\": -, \"b\": 1-2, \"c\": 0x10, \"d\": 1.5f, \"e\": .5, \"f\": +5, \"g\": Infinity, \"h\": NaN,"
				+ " \"i\": -Infinity, \"j\": 1e, \"k\": 1d, \"l\": -0.0, \"m\": \"-0\", \"n\": 2.5E-3}",
		"{\"u\": \"\\u00e9\", 'k\\'q': 'a\"b'}",
		"{\"n\": 1}garbage",
		"{1.0: 5}",
		"{\"a\":\"\\u+041\"}",
		"{\"a\":\"tab\there\"}",
		"{\"a\":tru}",
		"[1 2]",
	};

	static String readLiteral(String text) {
		try {
			Bundle b = Bundle.read(new ByteArrayInputStream(text.getBytes(StandardCharsets.UTF_8)));
			return String.join("\n", dumpAny(b));
		} catch (Exception e) {
			return e.getClass().getSimpleName();
		}
	}

	static double[] doubles() {
		ArrayList<Double> list = new ArrayList<>();
		double[] fixed = { 0.1, 0.5, 1.0 / 3, 2.0 / 3, 100.0, 1e7, 9999999.999, 1e-3, 9.99e-4, 1.0E-5f, 0.1f,
				Float.MAX_VALUE, Float.MIN_NORMAL, Float.MIN_VALUE, Double.MIN_VALUE, Double.MAX_VALUE,
				Double.MIN_NORMAL, Math.pow(2, 60), 1e21, 1e22, 1e23, 123456.789, -2.5, -0.0, 0.0, 3 * Double.MIN_VALUE,
				Math.PI, Math.E, 1.0E-7, 4.35, 0.3, 2.0E-3, 5e-324, 1.7976931348623157E308, 9007199254740993.0,
				2.2250738585072014E-308, 1.0E-323, 0.30000000000000004, 1234567.0, 12345678.0, 0.001, 0.0010000000000000002,
				-1.0E7, 4.9E-324 * 7, 8.41e21, 5.0E-324 * 1000 };
		for (double d : fixed) list.add(d);
		for (int k = -30; k <= 30; k++) list.add(Math.pow(2, k));
		Random r = new Random(42);
		for (int i = 0; i < 300; i++) {
			double d;
			switch (i % 4) {
				case 0: d = Double.longBitsToDouble(r.nextLong()); break;
				case 1: d = r.nextDouble(); break;
				case 2: d = r.nextFloat() * (r.nextBoolean() ? 1 : -1000); break;
				default: d = r.nextDouble() * Math.pow(10, r.nextInt(40) - 20);
			}
			if (!Double.isNaN(d) && !Double.isInfinite(d)) list.add(d);
		}
		double[] result = new double[list.size()];
		for (int i = 0; i < result.length; i++) result[i] = list.get(i);
		return result;
	}

	static String readFile(String path) throws Exception {
		Path p = Paths.get(path);
		return Files.exists(p) ? new String(Files.readAllBytes(p), StandardCharsets.UTF_8) : null;
	}

	static PrintStream ps;

	// lines end in a line feed on every system, so the fixture is the same everywhere
	static void line(String s) {
		ps.print(s + '\n');
	}

	static void section(String name) {
		line("== " + name);
	}

	public static void main(String[] args) throws Exception {
		ps = new PrintStream(System.out, true, "UTF-8");
		Bundle.addAlias(Thing.class, "old.Thing");

		int before = Game.reports;
		Bundle root = build();
		section("build");
		line("reports " + (Game.reports - before));

		ByteArrayOutputStream plain = new ByteArrayOutputStream();
		Bundle.write(root, plain, false);
		String text = new String(plain.toByteArray(), StandardCharsets.UTF_8);
		section("java.text");
		line(text);

		ByteArrayOutputStream gz = new ByteArrayOutputStream();
		Bundle.write(root, gz);
		section("java.gzip");
		line(Base64.getEncoder().encodeToString(gz.toByteArray()));

		section("java.listing");
		for (String line : dump(Bundle.read(new ByteArrayInputStream(plain.toByteArray())))) line(line);

		section("java.gzip.listing");
		for (String line : dump(Bundle.read(new ByteArrayInputStream(gz.toByteArray())))) line(line);

		section("nested.text");
		line(nested().toString());

		String portText = readFile("tests/fixtures/bundle_port.json");
		section("port.listing");
		if (portText == null) line("missing");
		else for (String line : dump(Bundle.read(new ByteArrayInputStream(portText.getBytes(StandardCharsets.UTF_8))))) line(line);

		String portGz = readFile("tests/fixtures/bundle_port_gz.b64");
		section("port.gzip.listing");
		if (portGz == null) line("missing");
		else for (String line : dump(Bundle.read(new ByteArrayInputStream(Base64.getDecoder().decode(portGz.trim()))))) line(line);

		for (String literal : LITERALS) {
			section("literal");
			line(literal);
			line(readLiteral(literal));
		}
		for (String literal : LENIENT) {
			section("lenient");
			line(literal);
			line(readLiteral(literal));
		}

		// gzip files of other shapes: a tiny one (fixed Huffman codes) and a level-sized one
		// (dynamic codes, long matches)
		Bundle small = new Bundle();
		small.put("hp", 5);
		Bundle big = new Bundle();
		int[] map = new int[4096];
		for (int i = 0; i < map.length; i++) map[i] = (i * 7919) % 13 == 0 ? 4 : (i % 64 < 3 ? 12 : 1);
		big.put("map", map);
		String[] names = new String[300];
		for (int i = 0; i < names.length; i++) names[i] = i % 3 == 0 ? "rat" : "snake" + (i % 7);
		big.put("names", names);
		boolean[] flags = new boolean[1024];
		for (int i = 0; i < flags.length; i++) flags[i] = (i * 31) % 5 == 0;
		big.put("flags", flags);
		for (Bundle b : new Bundle[] { small, big }) {
			ByteArrayOutputStream z = new ByteArrayOutputStream();
			Bundle.write(b, z);
			section("gzip");
			line(Base64.getEncoder().encodeToString(z.toByteArray()));
			line(String.join("\n", dumpAny(Bundle.read(new ByteArrayInputStream(z.toByteArray())))));
		}

		section("doubles");
		for (double d : doubles()) {
			line(String.format("%016x %s %s", Double.doubleToRawLongBits(d), Double.toString(d),
					JSONObject.numberToString(d)));
		}
	}
}
