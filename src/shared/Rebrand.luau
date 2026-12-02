-- Roguelike Dungeon: what makes this game itself rather than Shattered Pixel Dungeon (issue #115;
-- docs/DECISIONS.md D8). Not a port of the original: it follows the original's
-- docs/recommended-changes.md for a game built on its source. Every original credit stays
-- (AboutScene); the port's own entry, name and version are added.
-- GPL-3.0-or-later: see LICENSE.
--
-- Where it acts, each under `Rebrand.ON` (docs/PORTING.md section 9):
-- - Messages: the texts that name the game, in this game's own bundle, read before the
--   original's bundles (TEXTS lists them in English);
-- - TitleScene: the supporter button and the news button are made but never added, and the
--   other buttons close up the rows they leave;
-- - WornKey: the one-time support window (WndSupportPrompt) after Goo is never shown;
-- - WndVictoryCongrats: no support prompt or button, Close takes the whole row;
-- - WndSettings.WndArabicWarn: its two texts name this game (own bundle);
-- - AboutScene: the port's entry above the original's credits;
-- - ChangesScene: a notice above the original's change history saying whose it is;
-- - WndSettings.LangsTab: every language complete (Languages:status), the Transifex credit and the
--   "completed" line saying the translations were completed for this game (own bundle, #194);
-- - HeroSelectScene: in portrait with no bottom inset the hero row and what sits on it are raised
--   by HeroBtn.BOTTOM_LIFT, so the buttons' frames end on the screen (#190);
-- - the client sets Game.version to VERSION (Game.versionCode stays the original's).
-- The news feed and the update check have no service (services/news/News, updates/Updates), so
-- nothing is ever fetched. Specs that compare the port with the original turn ON off and check
-- these differences one by one (messages, scenes_menu, windows_b, food and armor_misc specs).

local Rebrand = {}

-- false only while a spec compares the port with the original's own output
Rebrand.ON = true

Rebrand.NAME = "Roguelike Dungeon"

-- the version players see; the internal version code stays the original's 932, as the original's
-- guide advises (its compatibility code reads the code, never the name)
Rebrand.VERSION = "0.1.0"

-- the public repository of this game's source (GPL-3), shown in the credits; no link is shown while
-- it is empty
Rebrand.SOURCE_URL = "https://github.com/for635003-prog/roguelike-dungeon"

-- This game's texts are a bundle of their own (assets/messages/own, converted with the original's
-- by tools/messages/convert.py; what each is: tools/messages/own-strings.md), so they are
-- translated as the original's are: Messages reads it first while ON is set. Its keys are the
-- original's keys whose text names the game, and the texts the port adds, under "roguelike.":
-- the port's entry in the credits (roguelike.aboutscene.title, .body), the notice above the
-- original's change history (roguelike.changesscene.intro), the Arabic support window
-- (roguelike.wndarabicwarn.*) and the revive for Robux (roguelike.revive.*, src/shared/Revive).

-- key -> the English text this game shows in place of the original's (the own bundle's keys that
-- are the original's)
Rebrand.TEXTS = {} :: { [string]: string }
do
	local files: any = require(script.Parent.spd.messages.properties.files)
	for _, part in files["messages/own/own"]() do
		for k, v in part do
			if string.sub(k, 1, 10) ~= "roguelike." then
				Rebrand.TEXTS[k] = v
			end
		end
	end
end

return Rebrand
