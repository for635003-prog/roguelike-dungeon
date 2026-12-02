// Prints reference sequences of java.util.Random with the original's seed scrambling (watabou
// Random.scrambleSeed), for tests/spec/random.spec.luau.
//   java tools/oracle/RandomOracle.java > tests/fixtures/random.txt
public class RandomOracle {
	static long scrambleSeed(long seed) {
		seed ^= seed >>> 32;
		seed *= 0xbea225f9eb34556dL;
		seed ^= seed >>> 29;
		seed *= 0xbea225f9eb34556dL;
		seed ^= seed >>> 32;
		seed *= 0xbea225f9eb34556dL;
		seed ^= seed >>> 29;
		return seed;
	}

	public static void main(String[] args) {
		long[] seeds = { 0L, 1L, 42L, 123456789L, -1L, 9007199254740993L, -5764607523034234880L };
		for (long s : seeds) {
			long sc = scrambleSeed(s);
			java.util.Random r = new java.util.Random(sc);
			StringBuilder b = new StringBuilder();
			b.append("seed ").append(s).append(" scrambled ").append(sc);
			for (int i = 0; i < 5; i++) b.append(" int ").append(r.nextInt());
			for (int i = 0; i < 5; i++) b.append(" intn ").append(r.nextInt(10 + i * 97));
			b.append(" intn ").append(r.nextInt(1 << 20));
			b.append(" intn ").append(r.nextInt(1000000007));
			for (int i = 0; i < 5; i++) b.append(" float ").append(Float.floatToIntBits(r.nextFloat()));
			for (int i = 0; i < 3; i++) b.append(" long ").append(r.nextLong());
			for (int i = 0; i < 3; i++) b.append(" bool ").append(r.nextBoolean() ? 1 : 0);
			b.append(" double ").append(Double.doubleToLongBits(r.nextDouble()));
			System.out.println(b);
		}
	}
}
