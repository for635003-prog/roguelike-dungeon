import com.badlogic.gdx.files.FileHandle;
import com.badlogic.gdx.graphics.Color;
import com.badlogic.gdx.graphics.Pixmap;
import com.badlogic.gdx.graphics.Texture;
import com.badlogic.gdx.graphics.g2d.Batch;
import com.badlogic.gdx.graphics.g2d.BitmapFont;
import com.badlogic.gdx.graphics.g2d.GlyphLayout;
import com.badlogic.gdx.graphics.g2d.PixmapPacker;
import com.badlogic.gdx.graphics.g2d.TextureRegion;
import com.badlogic.gdx.graphics.glutils.ShaderProgram;
import com.badlogic.gdx.math.Affine2;
import com.badlogic.gdx.math.Matrix4;
import com.watabou.gltextures.SmartTexture;
import com.watabou.gltextures.TextureCache;
import com.watabou.noosa.BitmapText;
import com.watabou.utils.RectF;

import java.io.File;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.zip.Adler32;

// Prints what the original's text renderer makes, for tests/spec/fonts.spec.luau (floats as Java's
// Float.toString, which names each float exactly):
//   bash tools/oracle/run-fonts.sh > tests/fixtures/fonts.txt
// It renders afresh, in another order than tools/fonts/FontBaker.java did, with the original's
// PlatformSupport.getFont on libGDX 1.14.2 FreeType (tools/fonts/BakePlatform.java):
// - per baked pixel size, the font's metrics and one Adler-32 over every baked glyph's metrics and
//   pixels as the PixmapPacker page holds them (RGBA, rows top down), in code point order;
// - for sample texts, sizes and zooms, what RenderedText.measure takes from GlyphLayout and the
//   quads BitmapFont.draw hands the batch (RenderedText's TextRenderBatch), with each quad's glyph
//   and an Adler-32 of the page pixels its texture coordinates cover;
// - BitmapText.Font.colorMarked on fonts/pixel_font.png, as PixelScene.create makes it.
public class FontsOracle {

	static final String[] SAMPLES = {
		"Hello",
		"The quick brown fox jumps over the lazy dog.",
		"0123456789",
		"!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~",
		"Shattered",
		"WWW.iii",
		" lead and trail ",
		"\u041F\u0440\u0438\u0432\u0435\u0442, \u043C\u0438\u0440!",
		"\u0451\u0401\u0439\u0419\u0429\u044B",
		"\u00AB\u00BB\u2013\u2014\u2019\u201C\u201D\u221E\uFFFD",
		"8/20",
		"a\r\nb",
		"two\n\nlines",
		"snow\u2603man",
		"smile\uD83D\uDE00",
		"",
		// a Russian score as WndRanking prints it, NumberFormat.getInstance(Messages.locale()).format(score),
		// with the grouping separator this JDK's locale data gives (U+00A0 on Java 21)
		NumberFormat.getInstance(Locale.forLanguageTag("ru")).format(1234),
	};

	static PrintStream out;

	// with \n line ends on every platform
	static void println(Object o) {
		out.print(o + "\n");
	}

	public static void main(String[] args) throws Exception {
		out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
		BakePlatform.headless();
		BakePlatform p = new BakePlatform();

		// every baked size: metrics and a checksum over every glyph
		String index = Files.readString(new File("src/shared/Assets/Fonts/Index.luau").toPath());
		int from = index.indexOf("chars = \"") + 9;
		String chars = index.substring(from, index.indexOf("\",\n\tbase", from));
		chars = chars.replace("\\\"", "\"").replace("\\\\", "\\");
		List<Integer> sizes = new ArrayList<>();
		for (String line : index.substring(index.indexOf("sizes = {"), index.indexOf("zooms = {")).split("\n")) {
			int a = line.indexOf('['), b = line.indexOf(']');
			if (a >= 0 && b > a) sizes.add(Integer.parseInt(line.substring(a + 1, b)));
		}
		// a fresh generator, and the sizes and characters in reverse of the baker's order
		p.setupFontGenerators(BakePlatform.pageSize(8), false);
		for (int i = sizes.size() - 1; i >= 0; i--) {
			int size = sizes.get(i);
			BitmapFont.BitmapFontData d = p.getFont(size, "a", true, true).getData();
			for (int k = chars.length() - 1; k >= 0; k--) d.getGlyph(chars.charAt(k));
		}
		for (int size : sizes) {
			BitmapFont.BitmapFontData d = p.getFont(size, "a", true, true).getData();
			PixmapPacker packer = BakePlatform.packer(p);
			Adler32 sum = new Adler32();
			for (int k = 0; k < chars.length(); k++) {
				BitmapFont.Glyph g = d.getGlyph(chars.charAt(k));
				for (int v : new int[] { g.id, g.width, g.height, g.xoffset, g.yoffset, g.xadvance }) sum.update(v & 0xFF);
				Pixmap page = packer.getPages().get(g.page).getPixmap();
				rgba(sum, page, g.srcX, g.srcY, g.width, g.height);
			}
			println("font " + size + " " + (int) d.lineHeight + " " + (int) d.capHeight + " " + (int) d.ascent + " "
					+ (int) d.descent + " " + (int) d.down + " " + (int) d.spaceXadvance + " " + (int) d.xHeight + " "
					+ d.missingGlyph.id + " " + chars.length() + " " + sum.getValue());
		}

		// sample texts, as PixelScene.renderTextBlock sizes them at a zoom
		// every text size at zoom 2 with every sample, then some sizes at the other zooms with a few
		int[][] cases = {
			{ 2, 1 }, { 2, 2 }, { 2, 3 }, { 2, 4 }, { 2, 5 }, { 2, 6 }, { 2, 7 }, { 2, 8 }, { 2, 9 }, { 2, 12 },
			{ 3, 6 }, { 3, 9 }, { 4, 5 }, { 4, 6 }, { 5, 7 }, { 6, 8 }, { 7, 6 }, { 8, 6 }, { 8, 9 }, { 8, 12 },
		};
		for (int[] c : cases) {
			int zoom = c[0], size = c[1] * zoom;
			p.setupFontGenerators(BakePlatform.pageSize(zoom), false);
			for (int i = 0; i < SAMPLES.length; i++)
				if (zoom == 2 || i % 3 == 0) measure(p, zoom, c[1], size, SAMPLES[i]);
		}
		// sizes FreeType cannot make: getFont returns null
		println("null 0 " + (p.getFont(0, "a", true, true) == null) + " -1 " + (p.getFont(-1, "a", true, true) == null));

		pixelFont();
	}

	// RenderedText.measure, then RenderedText.draw's font.draw
	static void measure(BakePlatform p, int zoom, int textSize, int size, String text) {
		BitmapFont font = p.getFont(size, text, true, true);
		BitmapFont.BitmapFontData d = font.getData();
		GlyphLayout glyphs = new GlyphLayout(font, text);
		StringBuilder b = new StringBuilder();
		b.append("text ").append(zoom).append(' ').append(textSize).append(' ').append(size).append(' ').append(escape(text));
		b.append(" | ").append(glyphs.width).append(' ').append(glyphs.height);
		b.append(' ').append(glyphs.glyphCount).append(' ').append(glyphs.runs.size);
		for (GlyphLayout.GlyphRun run : glyphs.runs) {
			b.append(" run ").append(run.x).append(' ').append(run.y).append(' ').append(run.width).append(' ').append(run.glyphs.size);
		}
		if (text.length() > 0) {
			BitmapFont.Glyph last = d.getGlyph(text.charAt(text.length() - 1));
			b.append(" last ").append(last == null ? "null" : last.id + " " + last.width + " " + last.xadvance);
		}
		println(b);
		if (text.length() == 0) return;
		Capture cap = new Capture(BakePlatform.packer(p), font);
		font.draw(cap, text, 0, 0);
		for (String q : cap.quads) println(q);
	}

	static String escape(String s) {
		StringBuilder b = new StringBuilder("\"");
		for (char c : s.toCharArray()) {
			if (c == '"' || c == '\\') b.append('\\').append(c);
			else if (c < 0x20 || c > 0x7E) b.append(String.format("\\u{%X}", (int) c));
			else b.append(c);
		}
		return b.append('"').toString();
	}

	static void rgba(Adler32 sum, Pixmap page, int x0, int y0, int w, int h) {
		for (int y = 0; y < h; y++) {
			for (int x = 0; x < w; x++) {
				int v = page.getPixel(x0 + x, y0 + y);
				sum.update(v >>> 24);
				sum.update((v >>> 16) & 0xFF);
				sum.update((v >>> 8) & 0xFF);
				sum.update(v & 0xFF);
			}
		}
	}

	// The batch RenderedText draws through, recording the quads instead of drawing them.
	static class Capture implements Batch {
		final PixmapPacker packer;
		final BitmapFont font;
		final List<String> quads = new ArrayList<>();

		Capture(PixmapPacker packer, BitmapFont font) {
			this.packer = packer;
			this.font = font;
		}

		@Override
		public void draw(Texture texture, float[] v, int offset, int count) {
			int pageIndex = -1;
			for (int i = 0; i < packer.getPages().size; i++)
				if (packer.getPages().get(i).getTexture() == texture) pageIndex = i;
			Pixmap page = packer.getPages().get(pageIndex).getPixmap();
			for (int i = offset; i < offset + count; i += 20) {
				float x = v[i], y = v[i + 1], u = v[i + 3], vv = v[i + 4];
				float y2 = v[i + 6], v2 = v[i + 9], x2 = v[i + 10], u2 = v[i + 13];
				// the glyph whose region this is
				int id = -1;
				for (BitmapFont.Glyph[] gp : font.getData().glyphs) {
					if (gp == null) continue;
					for (BitmapFont.Glyph g : gp)
						if (g != null && g.page == pageIndex && g.u == u && g.v == vv && g.u2 == u2 && g.v2 == v2) id = g.id;
				}
				BitmapFont.Glyph m = font.getData().missingGlyph;
				if (id < 0 && m != null && m.page == pageIndex && m.u == u && m.v == vv) id = m.id;
				int px = Math.round(u * page.getWidth()), py = Math.round(vv * page.getHeight());
				int pw = Math.round(u2 * page.getWidth()) - px, ph = Math.round(v2 * page.getHeight()) - py;
				Adler32 sum = new Adler32();
				rgba(sum, page, px, py, pw, ph);
				quads.add("q " + id + " " + x + " " + y + " " + x2 + " " + y2 + " " + pw + " " + ph + " " + sum.getValue());
			}
		}

		public void begin() { }
		public void end() { }
		public void setColor(Color tint) { }
		public void setColor(float r, float g, float b, float a) { }
		public Color getColor() { return null; }
		public void setPackedColor(float packedColor) { }
		public float getPackedColor() { return 0; }
		public void draw(Texture texture, float x, float y, float originX, float originY, float width, float height, float scaleX, float scaleY, float rotation, int srcX, int srcY, int srcWidth, int srcHeight, boolean flipX, boolean flipY) { }
		public void draw(Texture texture, float x, float y, float width, float height, int srcX, int srcY, int srcWidth, int srcHeight, boolean flipX, boolean flipY) { }
		public void draw(Texture texture, float x, float y, int srcX, int srcY, int srcWidth, int srcHeight) { }
		public void draw(Texture texture, float x, float y, float width, float height, float u, float v, float u2, float v2) { }
		public void draw(Texture texture, float x, float y) { }
		public void draw(Texture texture, float x, float y, float width, float height) { }
		public void draw(TextureRegion region, float x, float y) { }
		public void draw(TextureRegion region, float x, float y, float width, float height) { }
		public void draw(TextureRegion region, float x, float y, float originX, float originY, float width, float height, float scaleX, float scaleY, float rotation) { }
		public void draw(TextureRegion region, float x, float y, float originX, float originY, float width, float height, float scaleX, float scaleY, float rotation, boolean clockwise) { }
		public void draw(TextureRegion region, float width, float height, Affine2 transform) { }
		public void flush() { }
		public void disableBlending() { }
		public void enableBlending() { }
		public void setBlendFunction(int srcFunc, int dstFunc) { }
		public void setBlendFunctionSeparate(int srcFuncColor, int dstFuncColor, int srcFuncAlpha, int dstFuncAlpha) { }
		public int getBlendSrcFunc() { return 0; }
		public int getBlendDstFunc() { return 0; }
		public int getBlendSrcFuncAlpha() { return 0; }
		public int getBlendDstFuncAlpha() { return 0; }
		public Matrix4 getProjectionMatrix() { return null; }
		public Matrix4 getTransformMatrix() { return null; }
		public void setProjectionMatrix(Matrix4 projection) { }
		public void setTransformMatrix(Matrix4 transform) { }
		public void setShader(ShaderProgram shader) { }
		public ShaderProgram getShader() { return null; }
		public boolean isBlendingEnabled() { return false; }
		public boolean isDrawing() { return false; }
		public void dispose() { }
	}

	// PixelScene.create: Font.colorMarked(TextureCache.get(Assets.Fonts.PIXELFONT), 0x00000000, LATIN_FULL)
	static void pixelFont() {
		Pixmap bitmap = new Pixmap(new FileHandle(new File(BakePlatform.ref, "core/src/main/assets/fonts/pixel_font.png")));
		SmartTexture tex = TextureCache.get(bitmap);
		BitmapText.Font font = BitmapText.Font.colorMarked(tex, 0x00000000, BitmapText.Font.LATIN_FULL);
		println("pixelfont " + tex.width + " " + tex.height + " " + font.lineHeight + " " + font.baseLine + " " + font.tracking);
		String chars = BitmapText.Font.LATIN_FULL + "\u00E9";
		for (char c : chars.toCharArray()) {
			RectF r = font.get(c);
			println("pf " + (int) c + " " + r.left + " " + r.top + " " + r.right + " " + r.bottom + " " + font.width(r) + " "
					+ font.height(r));
		}
	}
}
