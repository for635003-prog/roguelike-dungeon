import com.shatteredpixel.shatteredpixeldungeon.utils.Holiday;

import java.lang.reflect.Field;
import java.util.Calendar;
import java.util.GregorianCalendar;

// Prints what the original's utils/Holiday gives, for tests/spec/holiday.spec.luau:
//   bash tools/oracle/run-holiday.sh > tests/fixtures/holiday.txt
// The original's class, compiled unchanged, run on plain dates (no libGDX needed):
// - "H y m d n NAME": getHolidayForDate(new GregorianCalendar(y, m, d)) for every day of 1990 to
//   2110, as runs: from month m (0-based) day d, n days in a row give NAME;
// - "L y from to": the days of the year isLunarNewYear(y, day) is true on, for 1990 to 2110;
// - "E y leap from to": the days of the year isEaster(y, day, leap) is true on, both leap values,
//   for 1583 to 2400 (none: "E y leap -");
// - "C NAME": getCurrentHoliday() after setting the private cache, and after clearCachedHoliday
//   the cache is empty again ("C cleared null").
public class HolidayOracle {

	public static void main(String[] args) throws Exception {
		StringBuilder out = new StringBuilder();
		for (int y = 1990; y <= 2110; y++) {
			GregorianCalendar cal = new GregorianCalendar(y, Calendar.JANUARY, 1);
			Holiday run = null;
			int rm = 0, rd = 0, n = 0;
			while (cal.get(Calendar.YEAR) == y) {
				Holiday h = Holiday.getHolidayForDate(new GregorianCalendar(y, cal.get(Calendar.MONTH),
						cal.get(Calendar.DAY_OF_MONTH)));
				if (h != run) {
					if (run != null) out.append("H " + y + " " + rm + " " + rd + " " + n + " " + run + "\n");
					run = h;
					rm = cal.get(Calendar.MONTH);
					rd = cal.get(Calendar.DAY_OF_MONTH);
					n = 0;
				}
				n++;
				cal.add(Calendar.DAY_OF_MONTH, 1);
			}
			out.append("H " + y + " " + rm + " " + rd + " " + n + " " + run + "\n");
		}
		for (int y = 1990; y <= 2110; y++) {
			out.append("L " + y + range(y, 0, false) + "\n");
		}
		for (int y = 1583; y <= 2400; y++) {
			out.append("E " + y + " false" + range(y, 1, false) + "\n");
			out.append("E " + y + " true" + range(y, 1, true) + "\n");
		}
		Field cached = Holiday.class.getDeclaredField("cached");
		cached.setAccessible(true);
		for (Holiday h : Holiday.values()) {
			cached.set(null, h);
			out.append("C " + Holiday.getCurrentHoliday() + "\n");
		}
		Holiday.clearCachedHoliday();
		out.append("C cleared " + cached.get(null) + "\n");
		System.out.print(out);
	}

	// " from to" of the days 1..366 the test is true on (they are one run), or " -"
	static String range(int y, int which, boolean leap) {
		int from = -1, to = -1;
		for (int d = 1; d <= 366; d++) {
			boolean t = which == 0 ? Holiday.isLunarNewYear(y, d) : Holiday.isEaster(y, d, leap);
			if (t) {
				if (from == -1) from = d;
				else if (to != d - 1) throw new IllegalStateException("two runs in " + y);
				to = d;
			}
		}
		return from == -1 ? " -" : " " + from + " " + to;
	}
}
