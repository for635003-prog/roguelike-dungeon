-- Roblox's favourite and notification prompts in the first minutes (docs/DECISIONS.md D11;
-- src/client/Platform/SocialPrompts.luau).
--
-- - Favourites: once ever (the settings key), on floor 2 or after FAV_AFTER seconds of play.
-- - Notifications: once a visit, on floor 3 or after OPTIN_AFTER seconds, only when Roblox allows.
-- - Only in a calm moment: the dungeon on screen, the hero alive, no window, the Roblox menu closed
--   (#198), SETTLE seconds of calm,
--   GAP seconds after the other prompt.
local L = require("../lib/load")
local SocialPrompts = L.client("Platform/SocialPrompts")

local spec = {}

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

local function make(canOptIn: boolean?): any
	local w = {
		favs = 0,
		optins = 0,
		events = {},
		values = {},
		st = { scene = "GameScene", depth = 1, alive = true, window = false, menu = false },
	}
	w.settings = {
		getBoolean = function(key: string, def: boolean): boolean
			local v = w.values[key]
			return if v == nil then def else v
		end,
		put = function(key: string, value: any)
			w.values[key] = value
		end,
	}
	w.p = SocialPrompts.new({
		aes = {
			PromptSetFavorite = function(_self: any, placeId: number, itemType: any, fav: boolean)
				assert(placeId == 42 and itemType == "Asset" and fav == true, "the place as a favourite")
				w.favs += 1
			end,
		},
		ens = {
			CanPromptOptInAsync = function(_self: any): boolean
				return canOptIn ~= false
			end,
			PromptOptIn = function(_self: any)
				w.optins += 1
			end,
		},
		placeId = 42,
		itemType = "Asset",
		settings = w.settings,
		state = function(): any
			return w.st
		end,
		spawn = function(fn: any, ...: any)
			fn(...)
		end,
		event = function(kind: string, detail: string)
			table.insert(w.events, kind .. " " .. detail)
		end,
		log = function() end,
	})
	return w
end

local function run(w: any, seconds: number)
	for _ = 1, seconds // 2 do
		w.p:tick(2)
	end
end

function spec.a_floor_two_asks_for_a_favourite_once_ever()
	local w = make()
	run(w, 60)
	eq(w.favs, 0, "not on floor 1 in the first minute")
	w.st.depth = 2
	w.st.window = true
	run(w, 20)
	eq(w.favs, 0, "not over a window")
	w.st.window = false
	w.st.menu = true
	run(w, 20)
	eq(w.favs, 0, "not over the Roblox menu")
	w.st.menu = false
	run(w, 2)
	eq(w.favs, 0, "not before a calm moment")
	run(w, 4)
	eq(w.favs, 1, "asked on floor 2")
	eq(w.values[SocialPrompts.FAV_KEY], true, "remembered in the settings")
	eq(w.events[1], "prompt favourite", "the black box hears it")
	run(w, 600)
	eq(w.favs, 1, "never again this visit")
	-- the next visit, same settings: not asked again
	local w2 = make()
	w2.values = w.values
	w2.st.depth = 5
	run(w2, 600)
	eq(w2.favs, 0, "never again on this account")
end

function spec.b_floor_one_too_long_asks_anyway_and_only_in_the_dungeon()
	local w = make()
	w.st.scene = "TitleScene"
	run(w, SocialPrompts.FAV_AFTER + 60)
	eq(w.favs, 0, "the title counts no play")
	w.st.scene = "GameScene"
	run(w, SocialPrompts.FAV_AFTER - 10)
	eq(w.favs, 0, "not yet")
	run(w, 12)
	eq(w.favs, 1, "after FAV_AFTER seconds of play")
	w.st.alive = false
	run(w, 600)
	eq(w.optins, 0, "never on a dead hero")
end

function spec.c_floor_three_asks_for_notifications_after_the_gap()
	local w = make()
	w.st.depth = 3
	run(w, 6)
	eq(w.favs, 1, "the favourite first")
	eq(w.optins, 0, "not together")
	run(w, SocialPrompts.GAP - 10)
	eq(w.optins, 0, "not within the gap")
	run(w, 12)
	eq(w.optins, 1, "then the notifications")
	eq(w.events[2], "prompt notifications", "the black box hears it")
	run(w, 600)
	eq(w.optins, 1, "once a visit")
	-- Roblox does not allow it: never shown
	local w2 = make(false)
	w2.values[SocialPrompts.FAV_KEY] = true
	w2.st.depth = 3
	run(w2, 60)
	eq(w2.optins, 0, "not when Roblox says no")
end

return spec
