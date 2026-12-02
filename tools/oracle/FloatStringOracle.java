import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.Random;

// Prints Float.toString and Double.toString (what "" + f and "" + d give) for tests/spec/
// float_string.spec.luau, which checks Jm.fstr and Jm.dstr against them:
//   bash tools/oracle/run-float-string.sh > tests/fixtures/float_string.txt
// Run on the JDK 17 every other oracle runs on (tools/oracle/run-levelgen.sh downloads it): JDK 19
// replaced the digit generation of both methods, and the two print some values differently.
// Each line is "F <float bits> <Float.toString>" or "D <double bits> <Double.toString>", the bits
// in hex, so the value reaches the spec exactly (docs/PORTING.md section 8). The values: NaN, the
// infinities, both zeros, the extremes, every power of ten and of two with its neighbours, both
// signs, around the plain-to-E-notation boundaries (10^-3 and 10^7), whole numbers, short decimals,
// floats widened to double, and pseudo-random bit patterns and values from fixed seeds.
public class FloatStringOracle {

	static final StringBuilder out = new StringBuilder();

	static void f(float x) {
		out.append("F ").append(Integer.toHexString(Float.floatToRawIntBits(x))).append(' ')
				.append(Float.toString(x)).append('\n');
	}

	static void fBoth(float x) {
		f(x);
		f(-x);
		f(Math.nextUp(x));
		f(Math.nextDown(x));
	}

	static void d(double x) {
		out.append("D ").append(Long.toHexString(Double.doubleToRawLongBits(x))).append(' ')
				.append(Double.toString(x)).append('\n');
	}

	static void dBoth(double x) {
		d(x);
		d(-x);
		d(Math.nextUp(x));
		d(Math.nextDown(x));
	}

	public static void main(String[] args) throws Exception {
		out.append("# FloatStringOracle: JDK ").append(System.getProperty("java.version")).append('\n');

		// ---- float ----
		float[] special = { Float.NaN, Float.POSITIVE_INFINITY, Float.NEGATIVE_INFINITY, 0f, -0f,
				Float.MIN_VALUE, -Float.MIN_VALUE, Float.MIN_NORMAL, Float.MAX_VALUE, -Float.MAX_VALUE,
				Float.intBitsToFloat(0x7fc00001), Float.intBitsToFloat(0x007fffff), Float.intBitsToFloat(0x00000003),
				// values the port's specs met: a decay, a charge, the E-notation boundary
				5.222559E-4f, -7.4505806E-8f, 1.0E7f, 9999999f, 0.001f, 0.00099999993f, 1.0E-3f, 1.0E-4f, 0.1f, 0.2f,
				0.3f, 1f / 3, 2f / 3, 16777216f, 16777217f, 1.0E10f, 1.23456789E8f, 8.5E7f, 33554432f, 2.0E-3f };
		for (float x : special) f(x);
		for (int k = -45; k <= 38; k++) fBoth(Float.parseFloat("1e" + k));
		for (int k = -149; k <= 127; k++) fBoth(Math.scalb(1f, k));
		for (int k = -45; k <= 38; k++) {
			for (int m : new int[] { 2, 3, 5, 7, 9, 15, 25, 99, 125, 999, 12345 }) f(Float.parseFloat(m + "e" + k));
		}
		for (int i = 0; i <= 1000; i++) {
			f(i / 1000f);
			f(i * 0.01f);
			f(i * 0.1f + 0.05f);
		}
		for (int i = 1; i <= 300; i++) f(i * 33331f);
		Random r = new Random(74);
		for (int i = 0; i < 3000; i++) f(Float.intBitsToFloat(r.nextInt()));
		for (int i = 0; i < 1500; i++) f(r.nextFloat() * (float) Math.pow(10, r.nextInt(20) - 10));

		// ---- double ----
		double[] dspecial = { Double.NaN, Double.POSITIVE_INFINITY, Double.NEGATIVE_INFINITY, 0d, -0d,
				Double.MIN_VALUE, -Double.MIN_VALUE, Double.MIN_NORMAL, Double.MAX_VALUE, -Double.MAX_VALUE,
				Double.longBitsToDouble(0x000fffffffffffffL), Double.longBitsToDouble(3L), 2.0E-3, 1.0E23, 2.0E23,
				8.41E21, 5.0E-324, 9007199254740992d, 9007199254740993d, 1.0E7, 9999999.999999998, 0.001,
				1.0E-4, 0.1, 0.2, 0.30000000000000004, 1d / 3, 123456789012345680d, 1.0E15, 1.0E16, 1.0E17,
				4.35, 0.1 + 0.7, 100.0 / 3, Math.PI, Math.E };
		for (double x : dspecial) d(x);
		for (int k = -324; k <= 308; k++) dBoth(Double.parseDouble("1e" + k));
		for (int k = -1074; k <= 1023; k++) dBoth(Math.scalb(1d, k));
		for (int k = -30; k <= 30; k++) {
			for (int m : new int[] { 2, 3, 5, 7, 9, 15, 25, 99, 125, 999, 12345 }) d(Double.parseDouble(m + "e" + k));
		}
		for (int i = 0; i <= 1000; i++) {
			d(i / 1000d);
			d(i * 0.01);
			d(i * 0.1 + 0.05);
			// a float widened to double, as the original's float arithmetic hands it to a double
			d((double) (i * 0.1f));
		}
		for (int i = 1; i <= 300; i++) d(i * 333333331d);
		for (int i = 0; i < 3000; i++) d(Double.longBitsToDouble(r.nextLong()));
		for (int i = 0; i < 1500; i++) d(r.nextDouble() * Math.pow(10, r.nextInt(40) - 20));

		OutputStream o = System.out;
		o.write(out.toString().getBytes(StandardCharsets.UTF_8));
		o.flush();
	}
}
