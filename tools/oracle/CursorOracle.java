import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.mock.graphics.MockGraphics;
import com.badlogic.gdx.backends.headless.mock.input.MockInput;
import com.badlogic.gdx.graphics.Pixmap;
import com.watabou.input.ControllerHandler;
import com.watabou.input.PointerEvent;
import com.watabou.noosa.Game;
import com.watabou.noosa.ui.Cursor;
import com.watabou.utils.PointF;

// Runs noosa's Cursor (SPD-classes/.../noosa/ui/Cursor.java), compiled from ../spd-reference
// unchanged, on libGDX's headless backend with a Gdx.input and a Gdx.graphics that log what Cursor
// asks of them, and prints each step: the cursor types, capturing and releasing it with and
// without the controller pointer, a pointer event made while it is captured, the mouse delta, and
// the custom cursor's images (their power-of-two size, made from the original's gdx/ PNGs) and when
// they are kept, disposed or remade. tests/spec/cursor.spec.luau runs the same steps on the port:
//   bash tools/oracle/run-cursor.sh > tests/fixtures/cursor.txt
public class CursorOracle {

	static void log(String s) {
		System.out.println(s);
	}

	// a float as Java prints an int when it is one; otherwise Float.toString
	static String n(float f) {
		if (f == (long) f) return Long.toString((long) f);
		return Float.toString(f);
	}

	static String p(PointF p) {
		return n(p.x) + "," + n(p.y);
	}

	static void state(String step) {
		log(step + ": captured=" + Cursor.isCursorCaptured() + " pointer=" + ControllerHandler.controllerPointerActive()
				+ " controller=" + ControllerHandler.controllerActive + " delta=" + p(Cursor.getCursorDelta()));
	}

	public static void main(String[] args) throws Exception {
		new HeadlessApplication(new ApplicationAdapter() {
		}, new HeadlessApplicationConfiguration());

		Gdx.input = new MockInput() {
			@Override
			public void setCursorCatched(boolean catched) {
				log("catched " + catched);
			}

			@Override
			public void setCursorPosition(int x, int y) {
				log("cursor at " + x + "," + y);
			}

			@Override
			public int getDeltaX() {
				return 3;
			}

			@Override
			public int getDeltaY() {
				return -4;
			}
		};
		Gdx.graphics = new MockGraphics() {
			@Override
			public com.badlogic.gdx.graphics.Cursor newCursor(Pixmap pixmap, int xHotspot, int yHotspot) {
				final String size = pixmap.getWidth() + "x" + pixmap.getHeight();
				log("newCursor " + size + " at " + xHotspot + "," + yHotspot);
				return new com.badlogic.gdx.graphics.Cursor() {
					@Override
					public void dispose() {
						log("dispose " + size);
					}
				};
			}

			@Override
			public void setCursor(com.badlogic.gdx.graphics.Cursor cursor) {
				log("setCursor");
			}
		};
		Game.width = 301;
		Game.height = 200;

		for (Cursor.Type t : Cursor.Type.values()) log("type " + t.name() + " " + t.file);

		state("start");
		Cursor.captureCursor(true);
		state("captured");
		PointerEvent e = new PointerEvent(10, 20, 0, PointerEvent.Type.HOVER);
		log("event while captured at " + p(e.current));
		Cursor.captureCursor(false);
		state("released");
		e = new PointerEvent(10, 20, 0, PointerEvent.Type.HOVER);
		log("event while released at " + p(e.current));

		ControllerHandler.setControllerPointer(true);
		state("pointer on");
		Cursor.captureCursor(true);
		state("captured with the pointer");
		ControllerHandler.setControllerPointer(false);
		state("pointer off while captured");
		ControllerHandler.setControllerPointer(true);
		ControllerHandler.updateControllerPointer(new PointF(7, 9), false);
		state("pointer on again");
		Cursor.captureCursor(false);
		log("pointer at " + p(ControllerHandler.getControllerPointerPos()));
		state("released with the pointer");
		ControllerHandler.setControllerPointer(false);
		state("pointer off");

		int[][] calls = { { 0, 3 }, { 0, 3 }, { 0, 2 }, { 1, 2 }, { 1, 2 }, { 0, 5 } };
		for (int[] c : calls) {
			Cursor.Type t = Cursor.Type.values()[c[0]];
			log("setCustomCursor " + t.name() + " " + c[1]);
			Cursor.setCustomCursor(t, c[1]);
		}

		// the headless application's loop thread is not a daemon
		System.exit(0);
	}
}
