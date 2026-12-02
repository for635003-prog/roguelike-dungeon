// Stub for tools/oracle/MessagesOracle.java: Messages.format reports a formatting error here,
// and the oracle reads whether it did.
package com.shatteredpixel.shatteredpixeldungeon;

public class ShatteredPixelDungeon {
	public static Throwable reported;

	public static void reportException(Throwable tr) {
		reported = tr;
	}
}
