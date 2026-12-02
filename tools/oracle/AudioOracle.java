// Prints what the original's Sample and Music do under libGDX's headless backend (MockAudio, whose
// sounds and music play nothing), for tests/spec/audio.spec.luau:
//   bash tools/oracle/run-audio.sh > tests/fixtures/audio.txt
// Music: the track queues playTracks draws from the game's generator (seeds 1-5), the "same list"
// path that draws nothing, a different list, lists it refuses, the completion listener refilling
// and shuffling the queue (java.util.Collections' own generator set to new Random(77)), fades
// (volumeWithFade each frame and the callback), enable and play/end. Sample: the loading queue
// (one asset per update), play with and without the sound loaded or enabled, and delayed sounds
// counted down by Game.elapsed; for Sample, Gdx.audio is a MockAudio whose sounds print the volume,
// pitch and pan each play passes them (what reaches a Roblox Sound). Private fields are read by reflection (run with
// --add-opens java.base/java.util=ALL-UNNAMED for Collections.r).

import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.backends.headless.HeadlessApplication;
import com.badlogic.gdx.backends.headless.HeadlessApplicationConfiguration;
import com.badlogic.gdx.backends.headless.mock.audio.MockAudio;
import com.badlogic.gdx.backends.headless.mock.audio.MockSound;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.audio.Sound;
import com.badlogic.gdx.files.FileHandle;
import com.watabou.noosa.Game;
import com.watabou.noosa.audio.Music;
import com.watabou.noosa.audio.Sample;
import com.watabou.utils.Random;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;

public class AudioOracle {

	static Object get(Object o, String name) throws Exception {
		Field f = o.getClass().getDeclaredField(name);
		f.setAccessible(true);
		return f.get(o);
	}

	static Object getStatic(Class<?> c, String name) throws Exception {
		Field f = c.getDeclaredField(name);
		f.setAccessible(true);
		return f.get(null);
	}

	static float volume() throws Exception {
		Method m = Music.class.getDeclaredMethod("volumeWithFade");
		m.setAccessible(true);
		return (Float) m.invoke(Music.INSTANCE);
	}

	static String music(String tag) throws Exception {
		Music m = Music.INSTANCE;
		StringBuilder sb = new StringBuilder("M " + tag);
		ArrayList<?> queue = (ArrayList<?>) get(m, "trackQueue");
		sb.append(" queue");
		for (Object t : queue) sb.append(" ").append(t);
		sb.append(" | last ").append(get(m, "lastPlayed"));
		sb.append(" list ").append(get(m, "trackList") == null ? "null" : ((String[]) get(m, "trackList")).length);
		sb.append(" player ").append(get(m, "player") != null);
		sb.append(" cached ").append(((HashMap<?, ?>) get(m, "trackPlayers")).size());
		sb.append(" looping ").append(get(m, "looping"));
		sb.append(" shuffle ").append(get(m, "shuffle"));
		sb.append(" fade ").append(get(m, "fadeTime")).append(" ").append(get(m, "fadeTotal"));
		sb.append(" vol ").append(volume());
		sb.append(" next ").append(Random.Int(1000000));
		return sb.toString();
	}

	static final String[] SEWERS = {"music/sewers_1.ogg", "music/sewers_2.ogg", "music/sewers_2.ogg",
			"music/sewers_1.ogg", "music/sewers_3.ogg", "music/sewers_3.ogg"};
	static final float[] SEWER_CHANCES = {1f, 1f, 0.5f, 0.333f, 0.5f, 0.25f};

	static void p(String s) {
		System.out.println(s);
	}

	// the headless MockAudio, with sounds that print what they are asked to play
	static class RecordingAudio extends MockAudio {
		@Override
		public Sound newSound(FileHandle file) {
			final String name = file.path();
			return new MockSound() {
				@Override
				public long play(float volume, float pitch, float pan) {
					p("S sound " + name + " volume " + volume + " pitch " + pitch + " pan " + pan);
					return 0;
				}
			};
		}
	}

	public static void main(String[] args) throws Exception {
		HeadlessApplicationConfiguration config = new HeadlessApplicationConfiguration();
		config.updatesPerSecond = -1;
		new HeadlessApplication(new ApplicationAdapter() {}, config);
		Field cr = Collections.class.getDeclaredField("r");
		cr.setAccessible(true);
		cr.set(null, new java.util.Random(77));

		Music m = Music.INSTANCE;
		for (int seed = 1; seed <= 5; seed++) {
			Random.pushGenerator(seed);
			m.end();
			m.reset();
			m.playTracks(SEWERS.clone(), SEWER_CHANCES.clone(), true);
			p(music("sewers " + seed));
			// the same list, shifted: nothing drawn
			m.playTracks(new String[]{"music/sewers_2.ogg", "music/sewers_2.ogg", "music/sewers_1.ogg",
					"music/sewers_3.ogg", "music/sewers_3.ogg", "music/sewers_1.ogg"},
					new float[]{1f, 0.5f, 0.333f, 0.5f, 0.25f, 1f}, true);
			p(music("shifted " + seed));
			m.playTracks(new String[]{"music/theme_1.ogg", "music/theme_2.ogg"}, new float[]{1f, 1f}, false);
			p(music("theme " + seed));
			Random.popGenerator();
		}

		Random.pushGenerator(11);
		m.playTracks(new String[]{"music/theme_1.ogg"}, new float[]{1f, 1f}, false);
		p(music("mismatched"));
		m.playTracks(new String[0], new float[0], false);
		p(music("empty"));
		m.playTracks(null, null, false);
		p(music("null"));

		// the completion listener: the queue empties, then refills (shuffled) from the chances
		m.playTracks(SEWERS.clone(), SEWER_CHANCES.clone(), true);
		p(music("listener start"));
		Object looper = get(m, "trackLooper");
		Method done = looper.getClass().getMethod("onCompletion", com.badlogic.gdx.audio.Music.class);
		done.setAccessible(true);
		for (int i = 0; i < 8; i++) {
			done.invoke(looper, get(m, "player"));
			p(music("listener " + i));
		}
		// a player that is not the current one is ignored
		done.invoke(looper, com.badlogic.gdx.Gdx.audio.newMusic(com.badlogic.gdx.Gdx.files.internal("x.ogg")));
		p(music("listener other"));
		Random.popGenerator();

		// a single track, the same track again, a fade and its callback
		Random.pushGenerator(12);
		m.play("music/theme_1.ogg", true);
		p(music("play"));
		m.play("music/theme_1.ogg", true);
		p(music("play again"));
		m.volume(0.64f);
		final int[] calls = {0};
		m.fadeOut(1f, () -> calls[0]++);
		for (int i = 0; i < 6; i++) {
			Game.elapsed = 0.25f;
			m.update();
			p(music("fade " + i + " calls " + calls[0]));
		}
		m.fadeOut(2f, null);
		Game.elapsed = 0.5f;
		m.update();
		m.fadeOut(1f, () -> calls[0] += 10);
		p(music("refade calls " + calls[0]));
		for (int i = 0; i < 3; i++) {
			Game.elapsed = 0.3f;
			m.update();
			p(music("refade " + i + " calls " + calls[0]));
		}
		m.pause();
		m.fadeOut(1f, null);
		Game.elapsed = 0.5f;
		m.update();
		p(music("paused " + m.paused()));
		m.resume();
		m.update();
		p(music("resumed " + m.paused()));
		m.enable(false);
		p(music("disabled"));
		m.play("music/theme_2.ogg", false);
		p(music("play disabled"));
		m.enable(true);
		p(music("enabled"));
		m.end();
		p(music("end"));
		m.playTracks(new String[]{"music/theme_1.ogg", "music/theme_2.ogg"}, new float[]{1f, 1f}, false);
		m.enable(true);
		p(music("enable with tracks"));
		Random.popGenerator();

		// Sample
		Gdx.audio = new RecordingAudio();
		Sample s = Sample.INSTANCE;
		Collection<?> queue = (Collection<?>) getStatic(Sample.class, "loadingQueue");
		Collection<?> delayed = (Collection<?>) getStatic(Sample.class, "delayedSFX");
		HashMap<?, ?> ids = (HashMap<?, ?>) get(s, "ids");
		p("S play unloaded " + s.play("sounds/click.mp3"));
		s.load(new String[]{"sounds/click.mp3", "sounds/hit.mp3", "sounds/click.mp3", "sounds/step.mp3"});
		p("S queued " + queue.size() + " loaded " + ids.size());
		for (int i = 0; i < 4; i++) {
			Game.elapsed = 0.1f;
			s.update();
			p("S update " + i + " queued " + queue.size() + " loaded " + ids.size());
		}
		s.load(new String[]{"sounds/click.mp3", "sounds/door_open.mp3"});
		p("S queued again " + queue.size());
		p("S play " + s.play("sounds/click.mp3") + " " + s.play("sounds/hit.mp3", 0.5f) + " "
				+ s.play("sounds/hit.mp3", 0.5f, 1.2f) + " " + s.play("sounds/hit.mp3", 0.2f, 0.9f, 1f)
				+ " " + s.play("sounds/miss.mp3"));
		s.enable(false);
		p("S disabled " + s.play("sounds/click.mp3") + " " + s.isEnabled());
		s.enable(true);
		s.playDelayed("sounds/click.mp3", 0.25f);
		s.playDelayed("sounds/hit.mp3", 0.5f, 0.7f);
		s.playDelayed("sounds/hit.mp3", 0f, 0.7f, 1.1f);
		s.playDelayed("sounds/step.mp3", 0.1f, 0.3f, 0.6f, 1f);
		p("S delayed " + delayed.size());
		for (int i = 0; i < 6; i++) {
			Game.elapsed = 0.1f;
			s.update();
			p("S delayed " + i + " " + delayed.size());
		}
		s.unload("sounds/click.mp3");
		p("S unloaded " + ids.size() + " " + s.play("sounds/click.mp3"));
		s.playDelayed("sounds/click.mp3", 1f);
		s.reset();
		p("S reset " + ids.size() + " " + delayed.size() + " queued " + queue.size());
		System.exit(0);
	}
}
