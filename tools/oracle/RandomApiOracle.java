import com.watabou.utils.Random;

import java.util.ArrayList;
import java.util.LinkedHashMap;

// Prints the original watabou Random's results (compiled from ../spd-reference unchanged) for
// tests/spec/random.spec.luau:
//   tools/oracle/run.sh RandomApiOracle > tests/fixtures/random_api.txt
public class RandomApiOracle {
	public static void main(String[] args) {
		long[] seeds = { 7L, 1234567L, -99L };
		for (long s : seeds) {
			Random.pushGenerator(s);
			StringBuilder b = new StringBuilder("seed " + s);
			for (int i = 0; i < 4; i++) b.append(" F ").append(Float.floatToIntBits(Random.Float()));
			for (int i = 0; i < 4; i++) b.append(" Fm ").append(Float.floatToIntBits(Random.Float(3.7f)));
			for (int i = 0; i < 4; i++) b.append(" Fmm ").append(Float.floatToIntBits(Random.Float(-2.5f, 9.1f)));
			for (int i = 0; i < 4; i++) b.append(" NF ").append(Float.floatToIntBits(Random.NormalFloat(0.3f, 7.9f)));
			for (int i = 0; i < 4; i++) b.append(" I ").append(Random.Int());
			for (int i = 0; i < 4; i++) b.append(" Im ").append(Random.Int(17 + i * 1000));
			for (int i = 0; i < 4; i++) b.append(" Imm ").append(Random.Int(-40, 25 + i));
			for (int i = 0; i < 4; i++) b.append(" IR ").append(Random.IntRange(3, 12 + i));
			for (int i = 0; i < 4; i++) b.append(" NIR ").append(Random.NormalIntRange(1, 4 + i * 3));
			for (int i = 0; i < 4; i++) b.append(" INIR ").append(Random.InvNormalIntRange(2, 9 + i));
			for (int i = 0; i < 4; i++) b.append(" L ").append(Random.Long());
			for (int i = 0; i < 4; i++) b.append(" Lm ").append(Random.Long(5429503678976L));
			for (int i = 0; i < 4; i++) b.append(" Lm2 ").append(Random.Long(1000L + i));
			float[] ch = { 0.5f, 0f, 3.25f, -1f, 1.1f };
			for (int i = 0; i < 6; i++) b.append(" C ").append(Random.chances(ch));
			LinkedHashMap<String, Float> m = new LinkedHashMap<>();
			m.put("a", 1.5f);
			m.put("b", 0.25f);
			m.put("c", 4f);
			for (int i = 0; i < 6; i++) b.append(" CM ").append(Random.chances(m));
			ArrayList<Integer> list = new ArrayList<>();
			for (int i = 0; i < 9; i++) list.add(i);
			Random.shuffle(list);
			b.append(" SL");
			for (int x : list) b.append(" ").append(x);
			Integer[] arr = { 0, 1, 2, 3, 4, 5, 6, 7, 8 };
			Random.shuffle(arr);
			b.append(" SA");
			for (int x : arr) b.append(" ").append(x);
			b.append(" end");
			Random.popGenerator();
			System.out.println(b);
		}
	}
}
