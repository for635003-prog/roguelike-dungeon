/*
 * Pixel Dungeon
 * Copyright (C) 2012-2015 Oleg Dolya
 *
 * Shattered Pixel Dungeon
 * Copyright (C) 2014-2026 Evan Debenham
 *
 * GPL-3.0-or-later: see LICENSE.
 */

package com.watabou.noosa.audio;

import oracle.Rec;

// For tools/oracle/SpritesRestOracle.java only: the sounds the sprites play, recorded as the
// original's four-argument play receives them (its shorter overloads pass their defaults on, as
// here). Nothing is loaded or played. Compiled ahead of the original's class.
public enum Sample {

	INSTANCE;

	public synchronized void reset() {
	}

	public synchronized void pause() {
	}

	public synchronized void resume() {
	}

	public synchronized void load(final String asset) {
	}

	public void load(final String[] assets) {
	}

	public synchronized void unload(Object src) {
	}

	public long play(Object id) {
		return play(id, 1);
	}

	public long play(Object id, float volume) {
		return play(id, volume, volume, 1);
	}

	public long play(Object id, float volume, float pitch) {
		return play(id, volume, volume, pitch);
	}

	public synchronized long play(Object id, float leftVolume, float rightVolume, float pitch) {
		Rec.fx("Sample.play " + id + " " + Rec.f(leftVolume) + " " + Rec.f(rightVolume) + " " + Rec.f(pitch));
		return -1;
	}

	public void playDelayed(Object id, float delay) {
		playDelayed(id, delay, 1);
	}

	public void playDelayed(Object id, float delay, float volume) {
		playDelayed(id, delay, volume, volume, 1);
	}

	public void playDelayed(Object id, float delay, float volume, float pitch) {
		playDelayed(id, delay, volume, volume, pitch);
	}

	public void playDelayed(Object id, float delay, float leftVolume, float rightVolume, float pitch) {
		Rec.fx("Sample.playDelayed " + id + " " + Rec.f(delay) + " " + Rec.f(leftVolume) + " " + Rec.f(rightVolume)
				+ " " + Rec.f(pitch));
	}

	public void update() {
	}

	public void enable(boolean value) {
	}

	public void volume(float value) {
	}

	public boolean isEnabled() {
		return true;
	}
}
