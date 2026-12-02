package oracle;

import com.watabou.utils.Callback;

import java.util.ArrayList;

// For tools/oracle/SpritesRestOracle.java only: where the view stubs of stubs-sprites-rest write what
// the sprites asked of them ("F" lines, tagged with the oracle's frame number), and where they keep
// the callbacks a bolt or a lightning would call when its flight ends, for the oracle to fire.
public class Rec {

	public static final StringBuilder out = new StringBuilder();
	public static int frame = 0;

	public static final ArrayList<Callback> pending = new ArrayList<>();

	public static void p(String s) {
		out.append(s).append('\n');
	}

	public static String f(float v) {
		return Float.toString(v);
	}

	public static void fx(String s) {
		p("F " + frame + " " + s);
	}
}
