import com.watabou.utils.Bundlable;
import com.watabou.utils.Bundle;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

// The small JSON writer the dump uses. Keys keep the order they are written in, so the output is
// the same on every run and every JDK. Bundles are printed as the original stores them, with their
// keys sorted (org.json keeps them in a HashMap).
final class LevelGenJson {

	private static final long EXACT = 1L << 53;

	// Bundle keys whose value is not made by the seed, written as "*". MissileWeapon.setID is
	// `new SecureRandom().nextLong()`: it only tells stacks of thrown weapons apart.
	static final java.util.Set<String> MASKED = java.util.Set.of("set_id");

	// Bundle keys holding a HashSet of classes (identity hashes, so the order is the JVM's whim):
	// written sorted. Statistics.itemTypesDiscovered.
	static final java.util.Set<String> UNORDERED = java.util.Set.of("item_types_discovered");

	// A piece of JSON that is already written.
	static final class Raw {
		final String s;

		Raw(String s) {
			this.s = s;
		}

		@Override
		public String toString() {
			return s;
		}
	}

	static Raw raw(String s) {
		return new Raw(s);
	}

	static String quote(String s) {
		StringBuilder b = new StringBuilder(s.length() + 2);
		b.append('"');
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			switch (c) {
				case '"':
					b.append("\\\"");
					break;
				case '\\':
					b.append("\\\\");
					break;
				case '\n':
					b.append("\\n");
					break;
				case '\r':
					b.append("\\r");
					break;
				case '\t':
					b.append("\\t");
					break;
				default:
					if (c < 0x20 || c > 0x7e) {
						b.append(String.format("\\u%04x", (int) c));
					} else {
						b.append(c);
					}
			}
		}
		return b.append('"').toString();
	}

	static String val(Object v) {
		if (v == null) {
			return "null";
		} else if (v instanceof Raw) {
			return ((Raw) v).s;
		} else if (v instanceof String) {
			return quote((String) v);
		} else if (v instanceof Long) {
			long l = (Long) v;
			// a long past 2^53 does not survive a trip through a double: written as a string
			return (l > EXACT || l < -EXACT) ? quote(Long.toString(l)) : Long.toString(l);
		} else if (v instanceof Integer || v instanceof Boolean) {
			return v.toString();
		} else if (v instanceof Enum) {
			return quote(((Enum<?>) v).name());
		} else if (v instanceof List) {
			return arr((List<?>) v);
		}
		throw new IllegalArgumentException("no JSON for " + v.getClass());
	}

	// {"k1":v1,"k2":v2,...} from alternating keys and values
	static String obj(Object... kv) {
		StringBuilder b = new StringBuilder("{");
		for (int i = 0; i < kv.length; i += 2) {
			if (i > 0) {
				b.append(',');
			}
			b.append(quote((String) kv[i])).append(':').append(val(kv[i + 1]));
		}
		return b.append('}').toString();
	}

	static String arr(List<?> items) {
		StringBuilder b = new StringBuilder("[");
		for (int i = 0; i < items.size(); i++) {
			if (i > 0) {
				b.append(',');
			}
			b.append(val(items.get(i)));
		}
		return b.append(']').toString();
	}

	// An array with one element per line, indented by `pad`.
	static String lines(List<String> items, String pad) {
		if (items.isEmpty()) {
			return "[]";
		}
		StringBuilder b = new StringBuilder("[\n");
		for (int i = 0; i < items.size(); i++) {
			b.append(pad).append("  ").append(items.get(i));
			b.append(i + 1 < items.size() ? ",\n" : "\n");
		}
		return b.append(pad).append(']').toString();
	}

	// ---------- bundles ----------

	// What Bundle.put(key, object) stores for the object: its __className and storeInBundle.
	static String bundle(Bundlable o) {
		Bundle outer = new Bundle();
		outer.put("o", o);
		return canon(new JSONObject(outer.toString()).get("o"));
	}

	static String bundle(Bundle b) {
		return canon(new JSONObject(b.toString()));
	}

	static String canon(Object v) {
		if (v instanceof JSONObject) {
			JSONObject o = (JSONObject) v;
			List<String> keys = new ArrayList<>(o.keySet());
			Collections.sort(keys);
			StringBuilder b = new StringBuilder("{");
			for (int i = 0; i < keys.size(); i++) {
				if (i > 0) {
					b.append(',');
				}
				String k = keys.get(i);
				Object e = o.get(k);
				String out;
				if (MASKED.contains(k)) {
					out = quote("*");
				} else if (UNORDERED.contains(k) && e instanceof JSONArray) {
					JSONArray a = (JSONArray) e;
					List<String> items = new ArrayList<>();
					for (int j = 0; j < a.length(); j++) {
						items.add(canon(a.get(j)));
					}
					Collections.sort(items);
					out = "[" + String.join(",", items) + "]";
				} else {
					out = canon(e);
				}
				b.append(quote(k)).append(':').append(out);
			}
			return b.append('}').toString();
		} else if (v instanceof JSONArray) {
			JSONArray a = (JSONArray) v;
			StringBuilder b = new StringBuilder("[");
			for (int i = 0; i < a.length(); i++) {
				if (i > 0) {
					b.append(',');
				}
				b.append(canon(a.get(i)));
			}
			return b.append(']').toString();
		} else if (v == JSONObject.NULL) {
			return "null";
		} else if (v instanceof String) {
			return quote((String) v);
		} else if (v instanceof Boolean || v instanceof Integer) {
			return v.toString();
		} else if (v instanceof Long) {
			return val(v);
		} else if (v instanceof Number) {
			return JSONObject.numberToString((Number) v);
		}
		throw new IllegalArgumentException("no JSON for " + v.getClass());
	}
}
