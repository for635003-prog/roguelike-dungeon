// The original's text renderer without a window: com.watabou.utils.PlatformSupport compiled from
// ../spd-reference as it is (so getFont runs with exactly the original's FreeType parameters), with
// the font setup of desktop/.../DesktopPlatformSupport.java copied below, on libGDX 1.14.2's own
// FreeType. libGDX wants a GL context for the glyph page textures; a GL that does nothing stands in,
// and the pages keep their pixels in Pixmaps, which is where the tools read them back from.
import com.badlogic.gdx.Application;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.Graphics;
import com.badlogic.gdx.files.FileHandle;
import com.badlogic.gdx.graphics.GL20;
import com.badlogic.gdx.graphics.Pixmap;
import com.badlogic.gdx.graphics.g2d.PixmapPacker;
import com.badlogic.gdx.graphics.g2d.freetype.FreeTypeFontGenerator;
import com.badlogic.gdx.utils.GdxNativesLoader;
import com.watabou.utils.PlatformSupport;

import java.io.File;
import java.lang.reflect.Proxy;
import java.util.HashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class BakePlatform extends PlatformSupport {

	// the original's sources, next to this repository
	public static File ref = new File(System.getProperty("spd.ref", "../spd-reference"));

	public static PixmapPacker packer(PlatformSupport p) {
		return ((BakePlatform) p).packer;
	}

	@SuppressWarnings("unchecked")
	static <T> T nothing(Class<T> iface) {
		final int[] ids = { 0 };
		return (T) Proxy.newProxyInstance(iface.getClassLoader(), new Class<?>[] { iface }, (proxy, m, args) -> {
			Class<?> r = m.getReturnType();
			if (m.getName().startsWith("glGen")) return ++ids[0];
			if (r == boolean.class) return false;
			if (r == int.class) return 0;
			if (r == long.class) return 0L;
			if (r == float.class) return 0f;
			if (r == double.class) return 0d;
			if (r == String.class) return "";
			return null;
		});
	}

	// libGDX natives (Pixmap, FreeType) and a GL, graphics and application that do nothing.
	public static void headless() {
		GdxNativesLoader.load();
		Gdx.gl = Gdx.gl20 = nothing(GL20.class);
		Gdx.graphics = nothing(Graphics.class);
		Gdx.app = nothing(Application.class);
	}

	@Override
	public void updateDisplaySize() {
	}

	@Override
	public void updateSystemUI() {
	}

	@Override
	public boolean connectedToUnmeteredNetwork() {
		return true;
	}

	@Override
	public boolean supportsVibration() {
		return false;
	}

	/* FONT SUPPORT: DesktopPlatformSupport, with the font files read from the original's assets */

	//custom pixel font, for use with Latin and Cyrillic languages
	private static FreeTypeFontGenerator pixelFontGenerator;
	//smooth font (droid sans / noto sans), for asian and arabic fonts
	private static FreeTypeFontGenerator smoothFontGenerator;

	@Override
	public void setupFontGenerators(int pageSize, boolean systemfont) {
		//don't bother doing anything if nothing has changed
		if (fonts != null && this.pageSize == pageSize && this.systemfont == systemfont){
			return;
		}
		this.pageSize = pageSize;
		this.systemfont = systemfont;

		resetGenerators(false);
		fonts = new HashMap<>();

		if (systemfont) {
			throw new IllegalArgumentException("only the pixel font is baked");
		} else {
			pixelFontGenerator = new FreeTypeFontGenerator(new FileHandle(new File(ref, "core/src/main/assets/fonts/pixel_font.ttf")));
			smoothFontGenerator = new FreeTypeFontGenerator(new FileHandle(new File(ref, "desktop/src/main/assets/fonts/droid_sans.ttf")));
		}

		fonts.put(pixelFontGenerator, new HashMap<>());
		fonts.put(smoothFontGenerator, new HashMap<>());

		packer = new PixmapPacker(pageSize, pageSize, Pixmap.Format.RGBA8888, 1, false);
	}

	private static Matcher smoothMatcher = Pattern.compile("\\p{InHangul_Syllables}|" +
			"\\p{InCJK_Unified_Ideographs}|\\p{InCJK_Symbols_and_Punctuation}|\\p{InHalfwidth_and_Fullwidth_Forms}|" +
			"\\p{InHiragana}|\\p{InKatakana}|\\p{InArabic}|\\p{InARABIC_PRESENTATION_FORMS_B}").matcher("");

	@Override
	protected FreeTypeFontGenerator getGeneratorForString( String input ){
		if (smoothMatcher.reset(input).find()){
			throw new IllegalArgumentException("only the pixel font is baked: " + input);
		} else {
			return pixelFontGenerator;
		}
	}

	@Override
	public String[] splitforTextBlock(String text, boolean multiline) {
		throw new UnsupportedOperationException();
	}

	// The page size PixelScene.create asks for at a zoom (English: no CJK doubling).
	public static int pageSize(int defaultZoom) {
		int renderedTextPageSize;
		if (defaultZoom <= 3){
			renderedTextPageSize = 256;
		} else if (defaultZoom <= 8){
			renderedTextPageSize = 512;
		} else {
			renderedTextPageSize = 1024;
		}
		return renderedTextPageSize;
	}
}
