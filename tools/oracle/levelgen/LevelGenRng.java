import java.lang.reflect.Field;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicLong;
import java.util.stream.Collectors;

// Watches the original's generator stack (com.watabou.utils.Random) without changing a line of it.
// The stack is a private static ArrayDeque; this class swaps in an ArrayDeque subclass that sees
// every push and pop, and swaps every pushed java.util.Random for a Counting one in the same state,
// which counts calls to next(bits) (every draw goes through it) and otherwise is java.util.Random.
//
// The original seeds two kinds of generator from the clock: the base of the stack
// (Random.resetGenerators) and Random.pushGenerator() without a seed (EntranceRoom's guide pages).
// Here both get the fixed seed `unseeded` instead, so a dump repeats; see README.md.
final class LevelGenRng {

	static final long MULT = 0x5DEECE66DL;
	static final long MASK = (1L << 48) - 1;
	static final String PKG = "com.shatteredpixel.shatteredpixeldungeon.";

	// java.util.Random's seedUniquifier step: every new java.util.Random() multiplies it by this once
	static final long UNIQUIFIER_MULT = 1181783497276652981L;

	private static final Field SEED;
	private static final Field UNIQUIFIER;
	private static final Field GENERATORS;
	private static final StackWalker WALKER = StackWalker.getInstance();

	static {
		try {
			SEED = java.util.Random.class.getDeclaredField("seed");
			SEED.setAccessible(true);
			UNIQUIFIER = java.util.Random.class.getDeclaredField("seedUniquifier");
			UNIQUIFIER.setAccessible(true);
			GENERATORS = com.watabou.utils.Random.class.getDeclaredField("generators");
			GENERATORS.setAccessible(true);
		} catch (ReflectiveOperationException e) {
			throw new ExceptionInInitializerError(e);
		}
	}

	// The 48-bit state of a java.util.Random (needs --add-opens java.base/java.util=ALL-UNNAMED).
	static long stateOf(java.util.Random r) {
		try {
			return ((AtomicLong) SEED.get(r)).get();
		} catch (IllegalAccessException e) {
			throw new IllegalStateException(e);
		}
	}

	// The state new java.util.Random(seed) starts in.
	static long initialState(long seed) {
		return (seed ^ MULT) & MASK;
	}

	// java.util.Random's private static seed uniquifier, which new java.util.Random() steps and
	// then xors with System.nanoTime() to seed itself.
	static long uniquifier() {
		try {
			return ((AtomicLong) UNIQUIFIER.get(null)).get();
		} catch (IllegalAccessException e) {
			throw new IllegalStateException(e);
		}
	}

	static final class Counting extends java.util.Random {
		long draws;

		// starts in exactly this 48-bit state: the constructor xors the multiplier back in
		Counting(long state) {
			super(state ^ MULT);
		}

		@Override
		protected int next(int bits) {
			draws++;
			return super.next(bits);
		}
	}

	// One pushGenerator ... popGenerator block.
	static final class Phase {
		int n;
		int parent;
		int depth;
		String at;
		boolean seeded;
		long start;
		long draws;
		long end;
		long parentDraws;
		long parentState;
		String closedBy;
		Counting gen;
	}

	static final class Section {
		final String name;
		final List<Phase> phases = new ArrayList<>();
		long baseDrawsAtStart;
		long baseDraws;

		Section(String name) {
			this.name = name;
		}
	}

	// ------------------------------------------------------------------------------------------

	private static long unseeded;
	private static int unseededLine = -1;
	private static int calibrateLine;
	private static boolean calibrating;
	private static boolean paused;
	private static Section section;
	private static Tracer tracer;
	private static Counting base;
	// unseeded pushGenerator() calls seen: each one made a clock-seeded java.util.Random first
	private static int unseededPushes;
	// beforeInit: the clock and the uniquifier just before Dungeon.init, and the pushes seen by then
	private static long initNanos;
	private static long initUniquifier;
	private static int initUnseededPushes;

	// the phase each generator on the stack belongs to (0 for the base)
	private static final ArrayDeque<Phase> open = new ArrayDeque<>();

	static final class Tracer extends ArrayDeque<java.util.Random> {
		@Override
		public void push(java.util.Random r) {
			if (calibrating) {
				calibrateLine = pushLine();
				super.push(r);
				return;
			}
			int line = pushLine();
			boolean seeded = line != unseededLine;
			if (!seeded) {
				unseededPushes++;
			}
			if (paused) {
				super.push(r);
				return;
			}
			Counting c = new Counting(seeded ? stateOf(r) : initialState(unseeded));
			Phase p = new Phase();
			Phase parent = open.peekFirst();
			p.parent = parent == null ? 0 : parent.n;
			p.depth = size() + 1;
			p.at = caller();
			p.seeded = seeded;
			p.start = stateOf(c);
			p.gen = c;
			if (section != null) {
				p.n = section.phases.size() + 1;
				section.phases.add(p);
			}
			open.push(p);
			super.push(c);
		}

		@Override
		public java.util.Random pop() {
			java.util.Random r = super.pop();
			if (calibrating || paused) {
				return r;
			}
			Phase p = open.pop();
			close(p, "pop");
			return r;
		}
	}

	// p has just left `open`; the generator under it is the next open phase's, or the base
	private static void close(Phase p, String how) {
		p.draws = p.gen.draws;
		p.end = stateOf(p.gen);
		Phase under = open.peekFirst();
		Counting parent = under == null ? base : under.gen;
		p.parentDraws = parent.draws;
		p.parentState = stateOf(parent);
		p.closedBy = how;
	}

	// the line of com.watabou.utils.Random that called push: tells the two pushGenerator overloads apart
	private static int pushLine() {
		return WALKER.walk(s -> s.dropWhile(f -> !f.getClassName().equals("com.watabou.utils.Random"))
				.findFirst().map(StackWalker.StackFrame::getLineNumber).orElse(-1));
	}

	// the first frame outside Random: who pushed the generator
	private static String caller() {
		List<StackWalker.StackFrame> frames = WALKER.walk(s -> s
				.dropWhile(f -> !f.getClassName().equals("com.watabou.utils.Random"))
				.dropWhile(f -> f.getClassName().equals("com.watabou.utils.Random"))
				.limit(1).collect(Collectors.toList()));
		if (frames.isEmpty()) {
			return "?";
		}
		StackWalker.StackFrame f = frames.get(0);
		String cls = f.getClassName();
		if (cls.startsWith(PKG)) {
			cls = cls.substring(PKG.length());
		}
		return cls + "." + f.getMethodName() + ":" + f.getLineNumber();
	}

	@SuppressWarnings("unchecked")
	private static ArrayDeque<java.util.Random> stack() {
		try {
			return (ArrayDeque<java.util.Random>) GENERATORS.get(null);
		} catch (IllegalAccessException e) {
			throw new IllegalStateException(e);
		}
	}

	private static void setStack(ArrayDeque<java.util.Random> d) {
		try {
			GENERATORS.set(null, d);
		} catch (IllegalAccessException e) {
			throw new IllegalStateException(e);
		}
	}

	// Puts the tracer in place of the current stack, with a fixed-seed Counting base, and finds the
	// line of the unseeded pushGenerator() overload by calling both once.
	static void install(long unseededSeed) {
		unseeded = unseededSeed;
		ArrayDeque<java.util.Random> old = stack();
		if (old.size() != 1) {
			throw new IllegalStateException("generator stack is not at its base: " + old.size());
		}
		tracer = new Tracer();
		base = new Counting(initialState(unseeded));
		tracer.addLast(base);
		setStack(tracer);
		open.clear();

		calibrating = true;
		com.watabou.utils.Random.pushGenerator();
		int a = calibrateLine;
		com.watabou.utils.Random.popGenerator();
		com.watabou.utils.Random.pushGenerator(0L);
		int b = calibrateLine;
		com.watabou.utils.Random.popGenerator();
		calibrating = false;
		if (a == b || a < 0) {
			throw new IllegalStateException("cannot tell the pushGenerator overloads apart: " + a + " " + b);
		}
		unseededLine = a;
	}

	// Called right before Dungeon.init. See reinstallAfterReset.
	static void beforeInit() {
		initUnseededPushes = unseededPushes;
		initUniquifier = uniquifier();
		initNanos = System.nanoTime();
	}

	// Dungeon.init ends its pushGenerator(seed+1) block with resetGenerators(), which throws the
	// stack away instead of popping it. This closes what was left open and installs a fresh tracer.
	//
	// The rest of Dungeon.init (Statistics.reset ... new Hero(), hero.live(), initHero) runs on the
	// base resetGenerators made, a clock-seeded new java.util.Random() the tracer cannot see or
	// replace until init returns. Nothing must use that window, and this checks that nothing did:
	// java.util.Random's uniquifier tells how many clock-seeded generators were made since
	// beforeInit (the base, plus one per unseeded pushGenerator() the tracer saw before the reset);
	// and a java.util.Random() that was never drawn holds (uniquifier ^ nanoTime ^ MULT) & MASK, so
	// the base's state gives back a nanoTime between beforeInit and now only if nothing drew from it.
	static void reinstallAfterReset() {
		long nanos = System.nanoTime();
		long uniq = uniquifier();
		ArrayDeque<java.util.Random> now = stack();
		if (now == tracer) {
			return;
		}
		while (!open.isEmpty()) {
			Phase p = open.pop();
			close(p, "resetGenerators");
		}
		if (now.size() != 1) {
			throw new IllegalStateException("stack after reset has " + now.size() + " generators");
		}
		int expected = 1 + unseededPushes - initUnseededPushes;
		int made = -1;
		long u = initUniquifier;
		for (int k = 0; k <= expected + 64; k++) {
			if (u == uniq) {
				made = k;
				break;
			}
			u *= UNIQUIFIER_MULT;
		}
		if (made != expected) {
			throw new IllegalStateException("Dungeon.init made " + (made < 0 ? "more than " + (expected + 64) : made)
					+ " clock-seeded java.util.Random, " + expected + " expected (resetGenerators' base and "
					+ (expected - 1) + " traced unseeded pushes): something used an untraced unseeded"
					+ " generator after resetGenerators");
		}
		long seededAt = (stateOf(now.peekLast()) ^ MULT ^ uniq) & MASK;
		if (((seededAt - initNanos) & MASK) > nanos - initNanos) {
			throw new IllegalStateException("the clock-seeded base resetGenerators made in Dungeon.init was drawn"
					+ " from before init returned: those draws are not traced or counted");
		}
		long baseDraws = base.draws;
		tracer = new Tracer();
		base = new Counting(initialState(unseeded));
		base.draws = baseDraws;
		tracer.addLast(base);
		setStack(tracer);
	}

	static void begin(Section s) {
		section = s;
		s.baseDrawsAtStart = base.draws;
	}

	static void end(Section s) {
		s.baseDraws = base.draws - s.baseDrawsAtStart;
		section = null;
	}

	static void pause(boolean p) {
		paused = p;
	}

	// The generator on top of the stack and its phase (0 for the base).
	static long topDraws() {
		java.util.Random r = tracer.peekFirst();
		return r instanceof Counting ? ((Counting) r).draws : -1;
	}

	static long topState() {
		return stateOf(tracer.peekFirst());
	}

	static int topPhase() {
		Phase p = open.peekFirst();
		return p == null ? 0 : p.n;
	}
}
