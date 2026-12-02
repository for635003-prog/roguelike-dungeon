import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.watabou.gltextures.Atlas;
import com.watabou.gltextures.SmartTexture;
import com.watabou.gltextures.TextureCache;
import com.watabou.utils.RectF;

// Prints what the original's Atlas gives over two textures, for tests/spec/atlas.spec.luau:
//   bash tools/oracle/run-atlas.sh > tests/fixtures/atlas.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
//
// Lines "A <texture> <case> <rect|null> <width> <height>": a frame by index after each grid form,
// named frames added by pixel bounds and by rect, a missing key, and uvRect; rects as l,t,r,b and
// floats as Double.toString.
public class AtlasOracle {

	static String r(RectF f) {
		if (f == null) return "null";
		return Double.toString(f.left) + "," + Double.toString(f.top) + "," + Double.toString(f.right) + ","
				+ Double.toString(f.bottom);
	}

	static void line(String tex, String name, Atlas a, RectF f) {
		System.out.println("A " + tex + " " + name + " " + r(f) + " "
				+ (f == null ? "-" : Double.toString(a.width(f))) + " " + (f == null ? "-" : Double.toString(a.height(f))));
	}

	static void run(String tex) {
		SmartTexture t = TextureCache.get(tex);
		Atlas a = new Atlas(t);
		System.out.println("T " + tex + " " + t.width + " " + t.height + " " + (t.atlas == a));
		a.grid(16);
		for (int i = 0; i < 12; i += 3) line(tex, "g1_" + i, a, a.get(i));
		a.grid(16, 15);
		for (int i = 0; i < 12; i += 3) line(tex, "g2_" + i, a, a.get(i));
		a.grid(3, 5, 10, 12, 7);
		for (int i = 0; i < 22; i += 3) line(tex, "g5_" + i, a, a.get(i));
		a.add("a", 1, 2, 30, 40);
		a.add("b", new RectF(0.25f, 0.5f, 0.75f, 1f));
		line(tex, "named_a", a, a.get("a"));
		line(tex, "named_b", a, a.get("b"));
		line(tex, "named_none", a, a.get("none"));
		line(tex, "uv", a, Atlas.uvRect(t, 7, 3, 21, 17));
	}

	public static void main(String[] args) {
		try {
			new HeadlessApplication(new ApplicationAdapter() {});
			com.watabou.noosa.Game.version = "4.0.3";
			com.watabou.noosa.Game.versionCode = 932;
			run("sprites/rat.png");
			run("interfaces/chrome.png");
		} catch (Throwable t) {
			// the headless application's thread would keep the JVM alive after a failure
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}
}
