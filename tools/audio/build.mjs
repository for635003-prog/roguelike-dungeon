// Packs the original's sounds and music (spd-reference core/src/main/assets/sounds and music) into a
// few long files, so the game needs ~9 Roblox audio uploads instead of 98 (the monthly audio quota
// is shared by every game). The game plays a piece of a file through Sound.PlaybackRegion.
//   node tools/audio/build.mjs [<spd-reference dir>]
// Writes assets/upload/sfx.ogg and music_<n>.ogg (gitignored, rebuilt on demand) and
// assets/audio/layout.json: { "<game path>": { file, start, length } } in seconds.
// Needs ffmpeg and ffprobe on PATH.
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, "..", "..");
const ref = process.argv[2] ?? path.join(root, "..", "spd-reference");
const assets = path.join(ref, "core", "src", "main", "assets");
const outDir = path.join(root, "assets", "upload");
const layoutFile = path.join(root, "assets", "audio", "layout.json");

const RATE = 44100;
const CHANNELS = 2;
const FRAME = CHANNELS * 2; // s16le
const SFX_GAP = 0.25; // silence after each sound, s
const MUSIC_GAP = 0.5;
const MUSIC_PACK_MAX = 360; // s per music file; Roblox takes up to 7 min per audio asset

function decode(file) {
	return execFileSync("ffmpeg", ["-v", "error", "-i", file, "-f", "s16le", "-ac", String(CHANNELS), "-ar", String(RATE), "-"], {
		maxBuffer: 1 << 30,
	});
}

function encode(pcm, out) {
	execFileSync(
		"ffmpeg",
		["-v", "error", "-y", "-f", "s16le", "-ac", String(CHANNELS), "-ar", String(RATE), "-i", "-", "-c:a", "libvorbis", "-q:a", "5", out],
		{ input: pcm, maxBuffer: 1 << 30 },
	);
}

const silence = (seconds) => Buffer.alloc(Math.round(seconds * RATE) * FRAME);
const round = (x) => Math.round(x * 10000) / 10000;

// pack(items, gap) -> { pcm, entries }: items are [gamePath, pcm]
function pack(items, gap, file) {
	const parts = [];
	const entries = {};
	let frames = 0;
	for (const [gamePath, pcm] of items) {
		const n = pcm.length / FRAME;
		entries[gamePath] = { file, start: round(frames / RATE), length: round(n / RATE) };
		parts.push(pcm, silence(gap));
		frames += n + Math.round(gap * RATE);
	}
	return { pcm: Buffer.concat(parts), entries, seconds: frames / RATE };
}

fs.mkdirSync(outDir, { recursive: true });
fs.mkdirSync(path.dirname(layoutFile), { recursive: true });
const layout = {};

const sfx = fs
	.readdirSync(path.join(assets, "sounds"))
	.sort()
	.map((f) => [`sounds/${f}`, decode(path.join(assets, "sounds", f))]);
const sfxPack = pack(sfx, SFX_GAP, "sfx");
encode(sfxPack.pcm, path.join(outDir, "sfx.ogg"));
Object.assign(layout, sfxPack.entries);
console.log(`sfx.ogg: ${sfx.length} sounds, ${sfxPack.seconds.toFixed(1)} s`);

const music = fs
	.readdirSync(path.join(assets, "music"))
	.sort()
	.map((f) => [`music/${f}`, decode(path.join(assets, "music", f))]);
// First fit, longest track first: the fewest files under MUSIC_PACK_MAX.
const seconds = (item) => item[1].length / FRAME / RATE + MUSIC_GAP;
const bins = [];
for (const item of [...music].sort((a, b) => seconds(b) - seconds(a) || (a[0] < b[0] ? -1 : 1))) {
	let bin = bins.find((b) => b.seconds + seconds(item) <= MUSIC_PACK_MAX);
	if (!bin) {
		bin = { items: [], seconds: 0 };
		bins.push(bin);
	}
	bin.items.push(item);
	bin.seconds += seconds(item);
}
let n = 0;
for (const bin of bins) {
	n += 1;
	const name = `music_${n}`;
	const items = bin.items.sort((a, b) => (a[0] < b[0] ? -1 : 1));
	const p = pack(items, MUSIC_GAP, name);
	encode(p.pcm, path.join(outDir, `${name}.ogg`));
	Object.assign(layout, p.entries);
	console.log(`${name}.ogg: ${items.length} tracks, ${p.seconds.toFixed(1)} s`);
}

const sorted = Object.fromEntries(Object.keys(layout).sort().map((k) => [k, layout[k]]));
fs.writeFileSync(layoutFile, JSON.stringify(sorted, null, 1) + "\n");
console.log(`layout: ${Object.keys(sorted).length} paths in ${n + 1} files`);
