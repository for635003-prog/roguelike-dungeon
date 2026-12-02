package com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic;

import com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon;
import com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions;

// The window ScrollOfEnchantment.WndEnchantSelect for tools/oracle/ScrollsSpellsEffectsOracle.java,
// compiled as the nested class's binary name ahead of the original's. The original's constructor
// needs textures and fonts (WndOptions) and throws headless; this one records the weapon and the three
// enchantments the scroll offers, then throws before any window is made. Only the constructor the
// scroll calls is here.
public class ScrollOfEnchantment$WndEnchantSelect extends WndOptions {

	public static String LAST = null;

	public ScrollOfEnchantment$WndEnchantSelect(Weapon wep, Weapon.Enchantment ench1, Weapon.Enchantment ench2,
			Weapon.Enchantment ench3) {
		super(record(wep, ench1, ench2, ench3), "");
	}

	static String record(Object item, Object... choices) {
		StringBuilder s = new StringBuilder(item.getClass().getName().replaceAll(".*\\.", ""));
		for (Object c : choices) s.append(',').append(c == null ? "null" : c.getClass().getName().replaceAll(".*\\.", ""));
		LAST = s.toString();
		throw new IllegalStateException("WndEnchantSelect: no window headless");
	}
}
