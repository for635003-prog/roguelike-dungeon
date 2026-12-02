// Bakes the original's FreeType text into Luau data (issue #7). For every pixel size the original
// asks PlatformSupport.getFont for (a text size times PixelScene.defaultZoom), it makes the font with
// the original's own getFont (BakePlatform), has libGDX render each character the way GlyphLayout
// would on first use (FreeTypeBitmapFontData.getGlyph), reads the glyph back from the PixmapPacker
// page it was packed into, and writes the font's metrics, every glyph's metrics and its pixels into
// src/shared/Assets/Fonts. src/shared/Gfx/Fonts.luau reads them.
//   bash tools/fonts/run.sh FontBaker        (from the repository root)
//
// The original draws glyphs white with a black border, blended in a Pixmap, so a pixel is a grey
// level and an alpha. One blob per pixel size, zlib-deflated and base64-encoded, all little-endian:
//   u8 version (1), u16 size,
//   i16 lineHeight, capHeight, ascent, descent, down, spaceXadvance, xHeight,
//   u16 glyph count, u16 missing glyph id (0 if none),
//   per glyph: u16 id, u16 width, u16 height, i16 xoffset, i16 yoffset, i16 xadvance,
//   u8 mode, then the pixels of every glyph (glyph by glyph, rows top down) as
//   mode 0: the alpha of every pixel, then the grey level of every pixel whose alpha is not 0;
//   mode 1: runs of equal pixels: u32 run count, the alpha of each run, the grey level of each run
//     whose alpha is not 0, then each run's length minus one as a varint (7 bits a byte, low first).
// The baker keeps whichever mode deflates smaller (runs win from about 40 px). A pixel with alpha 0
// is 0x00000000 in the original's page, as the tool checks.
import com.badlogic.gdx.files.FileHandle;
import com.badlogic.gdx.graphics.Pixmap;
import com.badlogic.gdx.graphics.g2d.BitmapFont;
import com.badlogic.gdx.graphics.g2d.PixmapPacker;
import com.badlogic.gdx.graphics.g2d.freetype.FreeType;
import com.badlogic.gdx.graphics.g2d.freetype.FreeTypeFontGenerator;
import com.badlogic.gdx.utils.ObjectMap;
import com.badlogic.gdx.utils.PropertiesUtils;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.Reader;
import java.io.Writer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.DecimalFormatSymbols;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.regex.Pattern;
import java.util.zip.Deflater;

public class FontBaker {

	// Text sizes: every literal size passed to PixelScene.renderTextBlock and the button and header
	// constructors in core (5, 6, 7, 8, 9, 12), and everything below 9 that the shrinking loops reach
	// (CheckBox from 9, the WndHero, WndGameInProgress and WndRanking stat slots from 8 and 7, down
	// while the text is too wide; at 0 FreeType fails and getFont returns null, as it does here).
	static final int[] SIZES = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 12 };
	// PixelScene.defaultZoom values baked
	static final int MIN_ZOOM = 2, MAX_ZOOM = 8;
	// Languages whose bundles give the characters: every language the original ships (issue #143),
	// each code of messages/Languages.java ("en" is the files without a suffix), read from the
	// bundle folders; with this game's own texts (assets/messages/own).
	static final List<String> LANGS = new ArrayList<>();
	// characters per string literal, so a module stays under 180k characters
	static final int CHUNK = 170_000;

	public static void main(String[] args) throws Exception {
		File out = new File(args.length > 0 ? args[0] : "src/shared/Assets/Fonts");
		BakePlatform.headless();

		FileHandle ttf = new FileHandle(new File(BakePlatform.ref, "core/src/main/assets/fonts/pixel_font.ttf"));
		FreeTypeFontGenerator probe = new FreeTypeFontGenerator(ttf);
		TreeSet<Integer> chars = charset(probe);
		probe.dispose();

		// No glyph is ever kerned: FreeTypeFontGenerator.generateData does parameter.kerning &=
		// face.hasKerning(), so a face without FT_FACE_FLAG_KERNING never gets kerning, in whatever
		// order its glyphs are made. Fonts.luau's Glyph:getKerning returns 0 on that ground.
		FreeType.Library library = FreeType.initFreeType();
		FreeType.Face face = library.newFace(ttf, 0);
		check(!face.hasKerning() && (face.getFaceFlags() & FreeType.FT_FACE_FLAG_KERNING) == 0,
				"pixel_font.ttf has no kerning");
		face.dispose();
		library.dispose();

		TreeMap<Integer, List<Integer>> zoomsOf = new TreeMap<>();
		for (int z = MIN_ZOOM; z <= MAX_ZOOM; z++)
			for (int s : SIZES) zoomsOf.computeIfAbsent(s * z, k -> new ArrayList<>()).add(z);

		BakePlatform p = new BakePlatform();
		// glyph pixels do not depend on the page size; the largest a zoom up to 8 uses
		p.setupFontGenerators(BakePlatform.pageSize(MAX_ZOOM), false);

		out.mkdirs();
		for (File f : out.listFiles()) if (f.getName().endsWith(".luau")) f.delete();

		TreeMap<Integer, List<String>> modules = new TreeMap<>();
		TreeMap<Integer, Integer> lengths = new TreeMap<>();
		for (int size : zoomsOf.keySet()) {
			byte[] blob = bake(p, size, chars);
			String b64 = Base64.getEncoder().encodeToString(blob);
			lengths.put(size, b64.length());
			List<String> names = new ArrayList<>();
			for (int i = 0, part = 1; i < b64.length(); i += CHUNK, part++) {
				String name = b64.length() > CHUNK ? "Px" + size + "_" + part : "Px" + size;
				write(new File(out, name + ".luau"),
						"-- pixel_font.ttf from Shattered Pixel Dungeon (GPL-3) rendered by libGDX FreeType at " + size + " px,"
						+ (b64.length() > CHUNK ? " part " + part + "," : "") + " as base64.\n"
						+ "-- Generated by tools/fonts/FontBaker.java; read by src/shared/Gfx/Fonts.luau.\n"
						+ "return {\n\t\"" + b64.substring(i, Math.min(b64.length(), i + CHUNK)) + "\",\n}\n");
				names.add(name);
			}
			modules.put(size, names);
			System.out.println("px " + size + ": " + blob.length + " bytes deflated, " + b64.length() + " base64");
		}

		StringBuilder index = new StringBuilder();
		index.append("-- The baked FreeType fonts (tools/fonts/FontBaker.java): which modules hold each pixel size, and\n");
		index.append("-- which pixel sizes each PixelScene.defaultZoom uses (text sizes ");
		for (int i = 0; i < SIZES.length; i++) index.append(i > 0 ? ", " : "").append(SIZES[i]);
		index.append(" times the zoom).\n");
		index.append("-- Characters: printable ASCII, U+FFFD, the bundles of every language and this game's own texts,\n");
		index.append("-- the original's Java sources,\n");
		index.append("-- in both cases, and the symbols they format numbers with, as far as pixel_font.ttf has them.\n");
		index.append("return {\n");
		index.append("\tchars = \"").append(utf8(chars)).append("\",\n");
		// the glyphs a font holds while a language is chosen: base, and the language's extra
		// (Fonts.setLanguage); missing: characters of the bundles no font of the original draws
		index.append("\tbase = \"").append(utf8(BASE)).append("\",\n");
		index.append("\textra = {\n");
		for (Map.Entry<String, TreeSet<Integer>> e : EXTRA.entrySet()) {
			String key = "[\"" + e.getKey() + "\"]";
			index.append("\t\t").append(key).append(" = \"").append(utf8(e.getValue())).append("\",\n");
		}
		index.append("\t},\n");
		index.append("\tmissing = \"").append(utf8(MISSING)).append("\",\n");
		index.append("\tsizes = {\n");
		// (in StyLua's layout, so a bake needs no formatting)
		for (Map.Entry<Integer, List<String>> e : modules.entrySet()) {
			List<String> quoted = new ArrayList<>();
			for (String n : e.getValue()) quoted.add('"' + n + '"');
			index.append("\t\t[").append(e.getKey()).append("] = { ").append(String.join(", ", quoted)).append(" },\n");
		}
		index.append("\t},\n");
		index.append("\tzooms = {\n");
		long[] perZoom = new long[MAX_ZOOM + 1];
		for (int z = MIN_ZOOM; z <= MAX_ZOOM; z++) {
			List<String> sizes = new ArrayList<>();
			for (Map.Entry<Integer, List<Integer>> e : zoomsOf.entrySet()) {
				if (e.getValue().contains(z)) {
					sizes.add(String.valueOf(e.getKey()));
					perZoom[z] += lengths.get(e.getKey());
				}
			}
			index.append("\t\t[").append(z).append("] = { ").append(String.join(", ", sizes)).append(" },\n");
		}
		index.append("\t},\n");
		index.append("}\n");
		write(new File(out, "Index.luau"), index.toString());

		long total = 0;
		for (int l : lengths.values()) total += l;
		System.out.println(chars.size() + " characters, " + lengths.size() + " pixel sizes, " + total + " base64 characters in all");
		for (int z = MIN_ZOOM; z <= MAX_ZOOM; z++)
			System.out.println("zoom " + z + ": " + perZoom[z] + " base64 characters");
	}

	// Printable ASCII, the replacement character the original falls back to, every character of the
	// bundles of every language (and this game's own texts) and of the original's Java sources, with
	// their upper and lower case in each language's locale, and the symbols those languages format
	// numbers with, that the font has and that DesktopPlatformSupport does not send to droid_sans.
	// BASE gets what English needs (ASCII, U+FFFD, the English bundles, the Java sources, which hold
	// every language's name and its translators', and their cases and number symbols); EXTRA, per
	// language, what its own bundles add to that; MISSING, the characters the bundles use that
	// neither the pixel font has nor droid_sans is given (the original draws them as the missing
	// glyph too).
	static final TreeSet<Integer> BASE = new TreeSet<>();
	static final TreeMap<String, TreeSet<Integer>> EXTRA = new TreeMap<>();
	static final TreeSet<Integer> MISSING = new TreeSet<>();

	static final Pattern SMOOTH = Pattern.compile("\\p{InHangul_Syllables}|"
			+ "\\p{InCJK_Unified_Ideographs}|\\p{InCJK_Symbols_and_Punctuation}|\\p{InHalfwidth_and_Fullwidth_Forms}|"
			+ "\\p{InHiragana}|\\p{InKatakana}|\\p{InArabic}|\\p{InARABIC_PRESENTATION_FORMS_B}");

	static TreeSet<Integer> charset(FreeTypeFontGenerator gen) throws IOException {
		TreeMap<String, TreeSet<Integer>> perLang = new TreeMap<>();
		TreeSet<Integer> supplementary = new TreeSet<>();
		File messages = new File(BakePlatform.ref, "core/src/main/assets/messages");
		List<File> dirs = new ArrayList<>(List.of(messages.listFiles()));
		dirs.add(new File("assets/messages/own"));
		for (File dir : dirs) {
			if (!dir.isDirectory()) continue;
			for (File f : dir.listFiles()) {
				String name = f.getName();
				if (!name.startsWith(dir.getName()) || !name.endsWith(".properties")) continue;
				String rest = name.substring(dir.getName().length(), name.length() - ".properties".length());
				String lang = rest.isEmpty() ? "en" : rest.substring(1);
				TreeSet<Integer> set = perLang.computeIfAbsent(lang, k -> new TreeSet<>());
				ObjectMap<String, String> props = new ObjectMap<>();
				try (Reader r = new InputStreamReader(Files.newInputStream(f.toPath()), StandardCharsets.UTF_8)) {
					PropertiesUtils.load(props, r);
				}
				for (String v : props.values()) {
					for (char c : v.toCharArray()) set.add((int) c);
					v.codePoints().filter(cp -> cp >= 0x10000).forEach(supplementary::add);
				}
			}
		}
		LANGS.clear();
		LANGS.addAll(perLang.keySet());

		TreeSet<Integer> base = perLang.get("en");
		for (int c = 0x20; c < 0x7F; c++) base.add(c);
		base.add(0xFFFD);
		for (String root : new String[] { "core/src/main/java", "SPD-classes/src/main/java" }) {
			try (var files = Files.walk(new File(BakePlatform.ref, root).toPath())) {
				for (var path : (Iterable<java.nio.file.Path>) files::iterator) {
					if (!path.toString().endsWith(".java")) continue;
					for (char c : Files.readString(path).toCharArray()) if (c > 0x7E) base.add((int) c);
				}
			}
		}
		// on Android, ICU may group digits with U+202F where the JDK uses U+00A0, so both are added
		base.add(0x00A0);
		base.add(0x202F);

		TreeSet<Integer> all = new TreeSet<>();
		for (Map.Entry<String, TreeSet<Integer>> e : perLang.entrySet()) {
			String lang = e.getKey();
			TreeSet<Integer> set = e.getValue();
			// Messages.setup: Locale.ENGLISH for English (and Arabic), new Locale(code) for the others
			Locale l = lang.equals("en") || lang.equals("ar") ? Locale.ENGLISH : new Locale(lang);
			// Messages.capitalize, titleCase, upperCase and lowerCase change case with that locale
			for (Integer c : new ArrayList<>(set)) {
				String s = String.valueOf((char) (int) c);
				for (Locale cl : new Locale[] { Locale.ROOT, l }) {
					for (char x : s.toUpperCase(cl).toCharArray()) set.add((int) x);
					for (char x : s.toLowerCase(cl).toCharArray()) set.add((int) x);
				}
			}
			// numbers the game formats in the locale (Messages.format, decimalFormat) use its symbols
			DecimalFormatSymbols sym = DecimalFormatSymbols.getInstance(l);
			for (char c : new char[] { sym.getGroupingSeparator(), sym.getDecimalSeparator(), sym.getMinusSign(),
					sym.getPercent(), sym.getPerMill() })
				set.add((int) c);
			for (char c : sym.getExponentSeparator().toCharArray()) set.add((int) c);
			for (int c : set) {
				if (Character.isSurrogate((char) c) || SMOOTH.matcher(String.valueOf((char) c)).find()) continue;
				if (!gen.hasGlyph(c)) {
					if (c >= 0x20) MISSING.add(c);
					continue;
				}
				all.add(c);
			}
		}
		// characters past U+FFFF (an emoji): the original looks each half up and finds no glyph
		for (int cp : supplementary) if (!gen.hasGlyph(cp)) MISSING.add(cp);
		BASE.clear();
		for (int c : base) if (all.contains(c)) BASE.add(c);
		EXTRA.clear();
		for (Map.Entry<String, TreeSet<Integer>> e : perLang.entrySet()) {
			if (e.getKey().equals("en")) continue;
			TreeSet<Integer> extra = new TreeSet<>();
			for (int c : e.getValue()) if (all.contains(c) && !BASE.contains(c)) extra.add(c);
			EXTRA.put(e.getKey(), extra);
		}
		return all;
	}

	static byte[] bake(BakePlatform p, int size, TreeSet<Integer> chars) {
		BitmapFont font = p.getFont(size, "a", true, true);
		BitmapFont.BitmapFontData d = font.getData();
		check(d.scaleX == 1 && d.scaleY == 1 && d.padLeft == 0 && d.padRight == 0 && d.padTop == 0 && d.padBottom == 0
				&& !d.markupEnabled && d.blankLineScale == 1 && d.flipped, "font data defaults at " + size);
		float[] metrics = { d.lineHeight, d.capHeight, d.ascent, d.descent, d.down, d.spaceXadvance, d.xHeight };
		for (float m : metrics) check(m == (int) m, "integral metrics at " + size);

		// render every glyph first, as the game does on first use
		List<BitmapFont.Glyph> glyphs = new ArrayList<>();
		for (int c : chars) {
			BitmapFont.Glyph g = d.getGlyph((char) c);
			check(g != null && g.id == c, "glyph " + c + " at " + size);
			check(g.kerning == null && !g.fixedWidth, "no kerning at " + size);
			glyphs.add(g);
		}

		Blob b = new Blob();
		b.u8(1);
		b.u16(size);
		for (float m : metrics) b.i16((int) m);
		b.u16(glyphs.size());
		b.u16(d.missingGlyph != null ? d.missingGlyph.id : 0);
		for (BitmapFont.Glyph g : glyphs) {
			b.u16(g.id);
			b.u16(g.width);
			b.u16(g.height);
			b.i16(g.xoffset);
			b.i16(g.yoffset);
			b.i16(g.xadvance);
		}
		// every pixel as grey << 8 | alpha
		PixmapPacker packer = BakePlatform.packer(p);
		List<Integer> pixels = new ArrayList<>();
		for (BitmapFont.Glyph g : glyphs) {
			Pixmap page = packer.getPages().get(g.page).getPixmap();
			for (int y = 0; y < g.height; y++) {
				for (int x = 0; x < g.width; x++) {
					int v = page.getPixel(g.srcX + x, g.srcY + y);
					int r = v >>> 24, gr = (v >>> 16) & 0xFF, bl = (v >>> 8) & 0xFF, a = v & 0xFF;
					check(r == gr && gr == bl, "grey pixel in " + g.id + " at " + size);
					check(a != 0 || v == 0, "clear pixel in " + g.id + " at " + size);
					pixels.add(r << 8 | a);
				}
			}
		}

		// mode 0: planes
		Blob planes = new Blob();
		planes.u8(0);
		for (int v : pixels) planes.u8(v & 0xFF);
		for (int v : pixels) if ((v & 0xFF) != 0) planes.u8(v >>> 8);
		// mode 1: runs
		List<int[]> runs = new ArrayList<>();
		for (int i = 0; i < pixels.size();) {
			int j = i;
			while (j < pixels.size() && pixels.get(j).equals(pixels.get(i))) j++;
			runs.add(new int[] { pixels.get(i), j - i });
			i = j;
		}
		Blob rle = new Blob();
		rle.u8(1);
		rle.u32(runs.size());
		for (int[] r : runs) rle.u8(r[0] & 0xFF);
		for (int[] r : runs) if ((r[0] & 0xFF) != 0) rle.u8(r[0] >>> 8);
		for (int[] r : runs) rle.varint(r[1] - 1);

		byte[] head = b.toByteArray();
		byte[] best = null;
		int mode = 0;
		for (Blob body : new Blob[] { planes, rle }) {
			Blob all = new Blob();
			all.bytes(head);
			all.bytes(body.toByteArray());
			byte[] z = deflate(all.toByteArray());
			if (best == null || z.length < best.length) {
				best = z;
				mode = body == planes ? 0 : 1;
			}
		}
		System.out.print("mode " + mode + ", " + pixels.size() + " pixels, ");
		return best;
	}

	static byte[] deflate(byte[] data) {
		Deflater d = new Deflater(9);
		d.setInput(data);
		d.finish();
		ByteArrayOutputStream o = new ByteArrayOutputStream();
		byte[] buf = new byte[65536];
		while (!d.finished()) o.write(buf, 0, d.deflate(buf));
		d.end();
		return o.toByteArray();
	}

	static String utf8(TreeSet<Integer> chars) {
		StringBuilder s = new StringBuilder();
		for (int c : chars) {
			if (c < 0x20 || c == 0x7F) s.append(String.format("\\u{%X}", c));
			else if (c == '"' || c == '\\') s.append('\\').append((char) c);
			else s.appendCodePoint(c);
		}
		return s.toString();
	}

	static void write(File f, String s) throws IOException {
		try (Writer w = Files.newBufferedWriter(f.toPath(), StandardCharsets.UTF_8)) {
			w.write(s);
		}
	}

	static void check(boolean ok, String what) {
		if (!ok) throw new IllegalStateException("unexpected: " + what);
	}

	static class Blob extends ByteArrayOutputStream {
		void u8(int v) {
			write(v & 0xFF);
		}

		void u16(int v) {
			check(v >= 0 && v < 65536, "u16 " + v);
			write(v & 0xFF);
			write((v >>> 8) & 0xFF);
		}

		void i16(int v) {
			check(v >= -32768 && v < 32768, "i16 " + v);
			write(v & 0xFF);
			write((v >>> 8) & 0xFF);
		}

		void u32(int v) {
			check(v >= 0, "u32 " + v);
			u16(v & 0xFFFF);
			u16(v >>> 16);
		}

		void varint(int v) {
			check(v >= 0, "varint " + v);
			while (v >= 0x80) {
				write((v & 0x7F) | 0x80);
				v >>>= 7;
			}
			write(v);
		}

		void bytes(byte[] b) {
			write(b, 0, b.length);
		}
	}
}
