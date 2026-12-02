-- Roguelike Dungeon: the player's Roblox locale as the Java Locale the original asks the device
-- for (Locale.getDefault(), in its Locale.toString() form), so that Languages.matchLocale picks
-- the language on a first run as the original does (issue #143). Not a port of an original file.
-- GPL-3.0-or-later: see LICENSE.
--
-- Roblox gives a locale id such as "en-us", "pt-br", "zh-tw" or "ar-001" (Player.LocaleId). The
-- Locale an Android device reports for the same setting is what the original was made for:
-- - language and region: "pt_BR", "ru_RU", "ar_001";
-- - Chinese carries its script: Traditional in Taiwan, Hong Kong and Macau ("zh_TW_#Hant"),
--   Simplified elsewhere ("zh_CN_#Hans"), which is how matchLocale tells CHI_TRAD from CHI_SMPL;
--   Roblox's "zh-cjv" (Chinese for its own Chinese platform) is Simplified;
-- - Indonesian keeps the old ISO code "in" ("in_ID"), as Android's Locale.getLanguage() gives it
--   and as Languages lists it. (A JDK 17 or later would say "id", which matches no language.)

local Locale = {}

local TRADITIONAL = { tw = true, hk = true, mo = true }

-- Locale.toString() of the Locale for a Roblox locale id ("en" for an empty or unknown one).
function Locale.fromRoblox(id: string?): string
	local parts = string.split(string.lower(id or ""), "-")
	local language, rest = parts[1], parts[2]
	if language == nil or language == "" then
		return "en"
	end
	if language == "id" then
		language = "in"
	end
	if language == "zh" then
		if rest == "hant" or TRADITIONAL[rest or ""] then
			local region = if rest == "hant" or rest == nil then "" else string.upper(rest)
			return "zh_" .. region .. "_#Hant"
		end
		local region = if rest == nil or rest == "hans" or rest == "cjv" then "CN" else string.upper(rest)
		return "zh_" .. region .. "_#Hans"
	end
	if rest == nil or rest == "" then
		return language
	end
	return language .. "_" .. string.upper(rest)
end

return Locale
