import com.shatteredpixel.shatteredpixeldungeon.messages.ArabicUtils;

import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Properties;

// Prints what the original's messages/ArabicUtils does, for tests/spec/arabic_utils.spec.luau:
//   bash tools/oracle/run-arabic-utils.sh > tests/fixtures/arabic_utils.txt
// The original's class, compiled unchanged, run on text (no libGDX needed): every value of the
// original's Arabic ui, scenes and windows messages (keys sorted), then hand-made cases (Lam-Alef
// ligatures, zero-width marks, parentheses, mixed English, a word whose only Arabic letter is its
// first, whitespace of every kind). For each: "I name text" (the input) and "O name contains text"
// (containsARChars, convertTextBlockForDisplay). Text is escaped: a backslash as two, newline,
// return and tab as backslash n, r, t, and every char outside printable ASCII (and the space) as
// backslash u and four hex digits, so the spec reads the UTF-16 chars exactly.
public class ArabicUtilsOracle {

	static final StringBuilder out = new StringBuilder();

	static String esc(String s) {
		StringBuilder b = new StringBuilder();
		for (int i = 0; i < s.length(); i++) {
			char c = s.charAt(i);
			if (c == '\\') b.append("\\\\");
			else if (c == '\n') b.append("\\n");
			else if (c == '\r') b.append("\\r");
			else if (c == '\t') b.append("\\t");
			else if (c < 0x20 || c > 0x7E || c == ' ') b.append(String.format("\\u%04X", (int) c));
			else b.append(c);
		}
		return b.toString();
	}

	static void one(String name, String text) {
		out.append("I " + name + " " + esc(text) + "\n");
		out.append("O " + name + " " + ArabicUtils.containsARChars(text) + " "
				+ esc(ArabicUtils.convertTextBlockForDisplay(text)) + "\n");
	}

	public static void main(String[] args) throws Exception {
		String assets = args[0];
		for (String file : new String[]{"ui/ui_ar", "scenes/scenes_ar", "windows/windows_ar"}) {
			Properties p = new Properties();
			try (InputStreamReader r = new InputStreamReader(
					Files.newInputStream(Paths.get(assets, "messages", file + ".properties")), StandardCharsets.UTF_8)) {
				p.load(r);
			}
			ArrayList<String> keys = new ArrayList<>(p.stringPropertyNames());
			Collections.sort(keys);
			for (String k : keys) one(k, p.getProperty(k));
		}
		char lam = 0x0644, alef = 0x0627, alefHamza = 0x0623, alefMadda = 0x0622, alefLow = 0x0625;
		char beh = 0x0628, meem = 0x0645, reh = 0x0631, waw = 0x0648, fatha = 0x064E, shadda = 0x0651;
		one("lam_alef", "" + lam + alef);
		one("lam_alef_word", "" + beh + lam + alef + meem);
		one("lam_alefs", "" + beh + lam + alefHamza + " " + lam + alefMadda + " " + meem + lam + alefLow + beh);
		one("lam_alef_after_final", "" + reh + lam + alef);
		one("lam_alone", "" + lam + " " + lam + beh + " " + beh + lam);
		one("finals", "" + reh + waw + beh + reh + " " + beh + waw + meem + reh);
		one("marks", "" + beh + fatha + meem + shadda + reh + " " + beh + fatha + lam + fatha + alef);
		one("parens", "(" + beh + meem + ") (abc) x(" + meem + ")y");
		one("mixed", "Hello " + beh + meem + "abc " + "abc" + beh + " 12" + meem + "34");
		one("first_only", "" + beh + "abc " + beh + " " + "a" + beh);
		one("whitespace", "" + beh + meem + (char) 0x09 + beh + (char) 0x0A + meem + (char) 0x0B + beh + (char) 0x1C
				+ meem + (char) 0xA0 + beh + (char) 0x2007 + meem + (char) 0x2003 + beh + (char) 0x3000 + meem
				+ (char) 0x2028 + beh + (char) 0x85 + meem);
		one("presentation", "" + (char) 0xFE8F + (char) 0xFE91 + " abc");
		one("latin", "No Arabic here (at all).");
		one("empty", "");
		System.out.print(out);
	}
}
