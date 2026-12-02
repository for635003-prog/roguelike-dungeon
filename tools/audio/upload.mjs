// Uploads the packed sound files of assets/upload/ (tools/audio/build.mjs) as Roblox Audio assets
// through Open Cloud, records them in assets/audio/uploaded.json (file -> id and content hash), and
// regenerates src/shared/Assets/Sounds.luau. A file already uploaded with the same hash is skipped.
//   node tools/audio/upload.mjs
//   ENV_FILE=<path to another game's .env> node tools/audio/upload.mjs
// The env file needs ROBLOX_API_KEY (or ROBLOX_ASSET_KEY) with asset read and write, and
// ROBLOX_CREATOR_USER_ID. The key is read in place and never printed or copied. CI never uploads.
import { execFileSync } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, "..", "..");
const uploadDir = path.join(root, "assets", "upload");
const logFile = path.join(root, "assets", "audio", "uploaded.json");

const envPath = process.env.ENV_FILE ? path.resolve(process.env.ENV_FILE) : path.join(root, ".env");
if (!fs.existsSync(envPath)) throw new Error(`no env file at ${envPath}`);
const env = Object.fromEntries(
	fs
		.readFileSync(envPath, "utf8")
		.split(/\r?\n/)
		.filter((l) => l.includes("="))
		.map((l) => [l.slice(0, l.indexOf("=")).trim(), l.slice(l.indexOf("=") + 1).trim()]),
);
const key = env.ROBLOX_API_KEY || env.ROBLOX_ASSET_KEY;
const userId = env.ROBLOX_CREATOR_USER_ID;
if (!key || !userId) throw new Error("ROBLOX_API_KEY (or ROBLOX_ASSET_KEY) or ROBLOX_CREATOR_USER_ID missing");

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = fs.existsSync(logFile) ? JSON.parse(fs.readFileSync(logFile, "utf8")) : {};

async function json(res) {
	const text = await res.text();
	try {
		return JSON.parse(text);
	} catch {
		return { raw: text.slice(0, 300) };
	}
}

async function upload(file, name) {
	const form = new FormData();
	form.append(
		"request",
		JSON.stringify({
			assetType: "Audio",
			displayName: `Roguelike Dungeon ${name}`.slice(0, 50),
			description: "Roguelike Dungeon sounds and music (from Shattered Pixel Dungeon, GPLv3)",
			creationContext: { creator: { userId } },
		}),
	);
	form.append("fileContent", new Blob([fs.readFileSync(file)], { type: "audio/ogg" }), path.basename(file));
	let res;
	for (let attempt = 0; attempt < 6; attempt++) {
		res = await fetch("https://apis.roblox.com/assets/v1/assets", { method: "POST", headers: { "x-api-key": key }, body: form });
		if (res.status !== 429) break;
		console.error("429 rate limited, waiting 60 s");
		await sleep(60000);
	}
	const op = await json(res);
	if (!res.ok) throw new Error(`upload of ${name} failed: ${res.status} ${JSON.stringify(op)}`);
	let assetId = op.response?.assetId;
	for (let i = 0; i < 150 && !assetId; i++) {
		await sleep(2000);
		const r = await fetch(`https://apis.roblox.com/assets/v1/${op.path}`, { headers: { "x-api-key": key } });
		const j = await json(r);
		if (j.done) {
			if (j.error) throw new Error(`operation error for ${name}: ${JSON.stringify(j.error)}`);
			assetId = j.response?.assetId;
		}
	}
	if (!assetId) throw new Error(`timed out waiting for ${name}`);
	return String(assetId);
}

for (const file of fs.readdirSync(uploadDir).filter((f) => f.endsWith(".ogg")).sort()) {
	const name = path.basename(file, ".ogg");
	const hash = crypto.createHash("sha256").update(fs.readFileSync(path.join(uploadDir, file))).digest("hex").slice(0, 16);
	if (log[name]?.hash === hash) continue;
	const id = await upload(path.join(uploadDir, file), name);
	log[name] = { id, hash, time: new Date().toISOString() };
	fs.writeFileSync(logFile, JSON.stringify(log, null, 1) + "\n");
	console.log(`${name} -> ${id}`);
}

execFileSync(process.execPath, [path.join(here, "manifest.mjs")], { stdio: "inherit" });
