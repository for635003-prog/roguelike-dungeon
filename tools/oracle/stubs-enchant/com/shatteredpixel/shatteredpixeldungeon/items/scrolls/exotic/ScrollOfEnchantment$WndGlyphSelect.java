package com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic;

import com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions;

// The window ScrollOfEnchantment.WndGlyphSelect for tools/oracle/ScrollsSpellsEffectsOracle.java,
// compiled as the nested class's binary name ahead of the original's. The original's constructor
// needs textures and fonts (WndOptions) and throws headless; this one records the armour and the
// three glyphs the scroll offers, then throws before any window is made. Only the constructor the
// scroll calls is here.
public class ScrollOfEnchantment$WndGlyphSelect extends WndOptions {

	public static String LAST = null;

	public ScrollOfEnchantment$WndGlyphSelect(Armor arm, Armor.Glyph glyph1, Armor.Glyph glyph2, Armor.Glyph glyph3) {
		super(record(arm, glyph1, glyph2, glyph3), "");
	}

	static String record(Object item, Object... choices) {
		StringBuilder s = new StringBuilder(item.getClass().getName().replaceAll(".*\\.", ""));
		for (Object c : choices) s.append(',').append(c == null ? "null" : c.getClass().getName().replaceAll(".*\\.", ""));
		LAST = s.toString();
		throw new IllegalStateException("WndGlyphSelect: no window headless");
	}
}
