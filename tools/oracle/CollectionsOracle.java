import com.badlogic.gdx.utils.IntMap;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;

// Prints the iteration order of Java's HashSet/HashMap and libGDX's IntMap after fixed sequences
// of operations, for tests/spec/collections.spec.luau, which replays the same sequences:
//   tools/oracle/run.sh CollectionsOracle > tests/fixtures/collections.txt
public class CollectionsOracle {
	static StringBuilder line(String tag) {
		return new StringBuilder(tag);
	}

	public static void main(String[] args) {
		// 1: cell-like ints through several resizes, with removals
		HashSet<Integer> a = new HashSet<>();
		for (int i = 0; i < 120; i++) a.add((i * 37 + 11) % 1500);
		for (int i = 0; i < 120; i += 3) a.remove((i * 37 + 11) % 1500);
		a.add(-5);
		a.add(70000);
		StringBuilder b = line("HS1");
		for (int x : a) b.append(' ').append(x);
		System.out.println(b);

		// 2: keys that share a bucket force a resize below 64 slots (10 keys: an 11th would treeify,
		// which is not emulated, see docs/PORTING.md §9)
		HashSet<Integer> c = new HashSet<>();
		for (int i = 0; i < 10; i++) c.add(i * 64);
		b = line("HS2");
		for (int x : c) b.append(' ').append(x);
		System.out.println(b);

		// 3: string keys
		HashMap<String, Integer> m = new HashMap<>();
		String[] names = { "rat", "albino", "gnoll", "crab", "snake", "slime", "swarm", "goo", "ghost",
				"warrior", "mage", "rogue", "huntress", "duelist", "cleric", "sewers", "prison" };
		for (int i = 0; i < names.length; i++) m.put(names[i], i);
		m.remove("goo");
		m.put("rat", 99);
		b = line("HM3");
		for (String k : m.keySet()) b.append(' ').append(k).append('=').append(m.get(k));
		System.out.println(b);

		// 4: a set copied from a list
		ArrayList<Integer> list = new ArrayList<>();
		for (int i = 0; i < 30; i++) list.add((i * 101) % 997);
		HashSet<Integer> d = new HashSet<>(list);
		b = line("HS4");
		for (int x : d) b.append(' ').append(x);
		System.out.println(b);

		// 5: a map copied from a map
		HashMap<Integer, Integer> e = new HashMap<>();
		for (int i = 0; i < 20; i++) e.put(i * 53 - 200, i);
		HashMap<Integer, Integer> f = new HashMap<>(e);
		f.put(12345, 1);
		b = line("HM5");
		for (int x : f.keySet()) b.append(' ').append(x);
		System.out.println(b);

		// 6: libGDX IntMap, the base of SparseArray, through a resize and removals
		IntMap<Integer> g = new IntMap<>();
		for (int i = 0; i < 70; i++) g.put((i * 29 + 3) % 2000, i);
		g.put(0, -1);
		for (int i = 0; i < 70; i += 4) g.remove((i * 29 + 3) % 2000);
		b = line("IM6");
		for (int k : g.keys().toArray().toArray()) b.append(' ').append(k);
		System.out.println(b);
	}
}
