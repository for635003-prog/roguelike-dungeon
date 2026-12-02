import com.watabou.utils.PathFinder;

import java.util.Random;

// Times the original PathFinder (compiled from ../spd-reference unchanged) on the map
// tests/bench/pathfinder.luau times, for comparison with the port:
//   tools/oracle/run.sh PathFinderBench
public class PathFinderBench {
	static final int W = 48, H = 48;

	interface Op {
		void run();
	}

	// microseconds per call: the best of five rounds of n calls, after a warm-up
	static double time(int n, Op op) {
		for (int i = 0; i < n * 10; i++) op.run();
		long best = Long.MAX_VALUE;
		for (int round = 0; round < 5; round++) {
			long t = System.nanoTime();
			for (int i = 0; i < n; i++) op.run();
			best = Math.min(best, System.nanoTime() - t);
		}
		return best / 1000.0 / n;
	}

	public static void main(String[] args) {
		Random r = new Random(48L);
		boolean[] passable = new boolean[W * H];
		for (int i = 0; i < W * H; i++) {
			int x = i % W, y = i / W;
			boolean edge = x == 0 || y == 0 || x == W - 1 || y == H - 1;
			boolean open = r.nextFloat() >= 0.25f;
			passable[i] = !edge && open;
		}
		PathFinder.setMapSize(W, H);
		int from = W + 1, to = W * (H - 2) + W - 2;
		while (!passable[from]) from++;
		while (!passable[to]) to--;
		PathFinder.buildDistanceMap(to, passable);
		int reached = 0;
		for (int d : PathFinder.distance) if (d < Integer.MAX_VALUE) reached++;
		boolean[] copy = passable.clone();
		final int f = from, t = to;
		System.out.println("java: " + W + "x" + H + ", " + reached + " cells reachable from the target");
		print("buildDistanceMap(to, passable)", time(400, () -> PathFinder.buildDistanceMap(t, passable)));
		print("buildDistanceMap(to, passable, 8)", time(4000, () -> PathFinder.buildDistanceMap(t, passable, 8)));
		print("getStep(from, to, passable)", time(400, () -> PathFinder.getStep(f, t, passable)));
		print("find(from, to, passable)", time(400, () -> PathFinder.find(f, t, passable)));
		print("getStepBack(cur, from, 8, passable, true)",
				time(400, () -> PathFinder.getStepBack(t, t - W - 1, 8, passable, true)));
		print("getStepBack(cur, from, 4, passable, false)", time(400, () -> {
			System.arraycopy(passable, 0, copy, 0, passable.length);
			PathFinder.getStepBack(t, t - W - 1, 4, copy, false);
		}));
	}

	static void print(String label, double us) {
		System.out.println(String.format(java.util.Locale.ROOT, "  %-44s %8.1f us", label, us));
	}
}
