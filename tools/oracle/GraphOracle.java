import com.watabou.utils.Graph;

import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Random;

// Prints the original Graph's results (compiled from ../spd-reference unchanged) on random room
// graphs, for tests/spec/graph.spec.luau, which replays every line:
//   tools/oracle/run.sh GraphOracle > tests/fixtures/graph.txt
//
// Every line is fields joined by " | ". The first field is the call:
// G n | p e e ... | p e e ...   a graph of n nodes; then each node's price and its edges, in order
// D focus                      buildDistanceMap(all nodes, focus)
// U a b focus                  buildDistanceMap(nodes a..b-1 only, focus): the rest keep theirs
// C a b value                  setPrice(nodes a..b-1, value)
// P from to                    buildPath(nodes, from, to)
// then, for D and U, every node's distance afterwards (x for Integer.MAX_VALUE); for C every
// node's price; for P "path" and the nodes on it, or null.
public class GraphOracle {
	static class N implements Graph.Node {
		final int id;
		int distance;
		int price = 1;
		final ArrayList<N> edges = new ArrayList<>();

		N(int id) {
			this.id = id;
		}

		public int distance() {
			return distance;
		}

		public void distance(int value) {
			distance = value;
		}

		public int price() {
			return price;
		}

		public void price(int value) {
			price = value;
		}

		public Collection<N> edges() {
			return edges;
		}
	}

	static String distances(List<N> nodes) {
		StringBuilder b = new StringBuilder();
		for (N n : nodes) {
			if (b.length() > 0) b.append(' ');
			if (n.distance == Integer.MAX_VALUE) b.append('x');
			else b.append(n.distance);
		}
		return b.toString();
	}

	public static void main(String[] args) {
		Random r = new Random(4L);
		// about 1.5, 2.5 or 4 edges a node, as rooms have
		float[] degree = { 1.5f, 2.5f, 4f };
		for (int g = 0; g < 48; g++) {
			int n = 1 + r.nextInt(g < 8 ? 4 : 28);
			boolean directed = g % 4 == 3;
			float p = degree[g % 3] / n;
			ArrayList<N> nodes = new ArrayList<>();
			for (int i = 0; i < n; i++) nodes.add(new N(i));
			// rooms are joined both ways (Room.connect); directed graphs join one way, in a random order
			for (int i = 0; i < n; i++) {
				for (int j = 0; j < n; j++) {
					if (i == j || (!directed && j < i)) continue;
					if (r.nextFloat() < p) {
						nodes.get(i).edges.add(nodes.get(j));
						if (!directed) nodes.get(j).edges.add(nodes.get(i));
					}
				}
			}
			for (N node : nodes) java.util.Collections.shuffle(node.edges, r);
			for (N node : nodes) node.price = 1 + r.nextInt(4);

			StringBuilder b = new StringBuilder("G " + n);
			for (N node : nodes) {
				b.append(" | ").append(node.price);
				for (N e : node.edges) b.append(' ').append(e.id);
			}
			System.out.println(b);

			for (int q = 0; q < 10; q++) {
				int kind = q < 2 ? q : r.nextInt(5);
				String line;
				if (kind == 0 || kind == 4) {
					int focus = r.nextInt(n);
					Graph.buildDistanceMap(nodes, nodes.get(focus));
					line = "D " + focus + " | " + distances(nodes);
					System.out.println(line);
					// a path to the focus, and one to any node
					for (int t = 0; t < 2; t++) {
						int from = r.nextInt(n);
						int to = t == 0 ? focus : r.nextInt(n);
						List<N> path = Graph.buildPath(nodes, nodes.get(from), nodes.get(to));
						StringBuilder s = new StringBuilder("P " + from + " " + to + " | ");
						if (path == null) {
							s.append("null");
						} else {
							s.append("path");
							for (N x : path) s.append(' ').append(x.id);
						}
						System.out.println(s);
					}
				} else if (kind == 1 || kind == 2) {
					int a = r.nextInt(n), c = a + r.nextInt(n - a + 1);
					int focus = r.nextInt(n);
					Graph.buildDistanceMap(nodes.subList(a, c), nodes.get(focus));
					System.out.println("U " + a + " " + c + " " + focus + " | " + distances(nodes));
				} else {
					int a = r.nextInt(n), c = a + r.nextInt(n - a + 1);
					int value = r.nextInt(5);
					Graph.setPrice(nodes.subList(a, c), value);
					StringBuilder s = new StringBuilder("C " + a + " " + c + " " + value + " |");
					for (N node : nodes) s.append(' ').append(node.price);
					System.out.println(s);
				}
			}
		}
	}
}
