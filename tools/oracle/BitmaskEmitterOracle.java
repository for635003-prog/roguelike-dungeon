import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.shatteredpixel.shatteredpixeldungeon.Assets;
import com.watabou.noosa.Image;
import com.watabou.noosa.TextureFilm;
import com.watabou.noosa.particles.BitmaskEmitter;
import com.watabou.noosa.particles.Emitter;
import com.watabou.utils.Random;

import java.lang.reflect.Method;

// Prints where the original's BitmaskEmitter emits over an image, for
// tests/spec/bitmask_emitter.spec.luau:
//   bash tools/oracle/run-bitmask-emitter.sh > tests/fixtures/bitmask_emitter.txt
// The original is compiled unchanged by run-levelgen.sh; nothing here replaces any of its classes.
//
// Lines "E <case> <seed> <x,y;...> <next>": an image of a sprite sheet, on a frame of it, placed and
// scaled, gets a BitmaskEmitter whose factory records the points it is given; emit(i) runs twelve
// times under the seed (each draws until it lands on a pixel that is not transparent), then the
// next Random.Int() of that generator. Points are Double.toString of the floats.
public class BitmaskEmitterOracle {

	static StringBuilder pts = new StringBuilder();

	static void run(String name, String asset, int fw, int fh, int frame, float x, float y, float sx, float sy, long seed)
			throws Exception {
		Image img = new Image(asset);
		img.frame(new TextureFilm(img.texture, fw, fh).get(frame));
		img.x = x;
		img.y = y;
		img.scale.set(sx, sy);
		BitmaskEmitter e = new BitmaskEmitter(img);
		pts.setLength(0);
		java.lang.reflect.Field factory = Emitter.class.getDeclaredField("factory");
		factory.setAccessible(true);
		factory.set(e, new Emitter.Factory() {
			@Override
			public void emit(Emitter emitter, int index, float px, float py) {
				if (pts.length() > 0) pts.append(';');
				pts.append(index).append(':').append(Double.toString(px)).append(',').append(Double.toString(py));
			}
		});
		Method emit = BitmaskEmitter.class.getDeclaredMethod("emit", int.class);
		emit.setAccessible(true);
		Random.pushGenerator(seed);
		for (int i = 0; i < 12; i++) emit.invoke(e, i);
		int next = Random.Int();
		Random.popGenerator();
		System.out.println("E " + name + " " + seed + " " + pts + " " + next);
	}

	public static void main(String[] args) {
		try {
			new HeadlessApplication(new ApplicationAdapter() {});
			com.watabou.noosa.Game.version = "4.0.3";
			com.watabou.noosa.Game.versionCode = 932;
			run("rat", Assets.Sprites.RAT, 16, 15, 0, 10, 20, 2, 3, 1);
			run("rat", Assets.Sprites.RAT, 16, 15, 0, 10, 20, 2, 3, 2);
			run("rat_die", Assets.Sprites.RAT, 16, 15, 12, -4.5f, 7.25f, 1, 1, 3);
			run("goo", Assets.Sprites.GOO, 20, 14, 3, 100, 50, 0.5f, 0.5f, 4);
			run("spinner", Assets.Sprites.SPINNER, 16, 16, 5, 0, 0, 1.5f, 1.5f, 5);
		} catch (Throwable t) {
			// the headless application's thread would keep the JVM alive after a failure
			t.printStackTrace();
			System.exit(1);
		}
		System.exit(0);
	}
}
