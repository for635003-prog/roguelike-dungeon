package com.watabou.noosa;

// The one piece of noosa that com.watabou.utils.Bundle and Reflection need, so BundleOracle can
// compile the original Bundle.java unchanged. It counts the reports, which the oracle prints so
// the port can be checked to report where the original does.
public class Game {
	public static int reports = 0;

	public static void reportException(Throwable t) {
		reports++;
		System.err.println(t);
	}
}
