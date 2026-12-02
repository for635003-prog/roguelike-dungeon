package com.shatteredpixel.shatteredpixeldungeon.ui;

import com.shatteredpixel.shatteredpixeldungeon.actors.Char;

// The HUD class AttackIndicator for tools/oracle/ClericSpellsOracle.java. The original's target()
// keeps the target and makes a sprite of its class for the indicator's image, which needs textures
// headless code does not have, then hands the target to QuickSlotButton; updateState() looks for
// enemies through the indicator's HUD state. With no HUD up, this one only logs the target and
// hands it to QuickSlotButton, as the original's does; updateState does nothing. Neither changes
// game state otherwise. tests/spec/cleric_spells.spec.luau puts the same two functions in the
// port's place.
public class AttackIndicator extends Tag {

	public static StringBuilder log = null;

	public AttackIndicator() {
		super(0);
	}

	public static void target(Char target) {
		if (target == null) return;
		if (log != null) {
			if (log.length() > 0) log.append('|');
			log.append("attack target ").append(target.pos);
		}
		QuickSlotButton.target(target);
	}

	public static void updateState() {
	}
}
