-- Roguelike Dungeon: what the black box's two halves agree on (docs/DECISIONS.md A12;
-- tools/blackbox/README.md). Not a port of the original. The client's tap
-- (src/client/Platform/BlackBoxTap.luau) builds the stats rows and names events with these; the
-- server (src/server/BlackBox.luau) checks every string and number the client sends with them.
-- Pure: no Instances, no services, so both halves run in Lune.
-- GPL-3.0-or-later: see LICENSE.

local Format = {}

-- the record's format, `v` in every record
Format.FORMAT = 1

-- the stats row's columns, in order; the client sends every column after `t`, the server puts `t`
-- (seconds since join) first
Format.SK = {
	"t",
	"scene", -- the scene on screen, its place in SCENES (0: another)
	"cls", -- the hero's class, its place in HEROES (0: no hero)
	"depth", -- the floor the hero is on
	"deep", -- the deepest floor of this run (Statistics.deepestFloor)
	"lvl", -- the hero's level
	"hp",
	"ht",
	"gold", -- gold in hand (Dungeon.gold)
	"turns", -- the run's game turns (Statistics.duration)
	"kills", -- the run's enemies slain (Statistics.enemiesSlain)
	"seed", -- 0 a normal run, 1 a custom seed (never its text), 2 the daily, 3 a daily replay
	"chal", -- challenges on
	"slot", -- the save slot played (GamesInProgress.curSlot)
	"wnds", -- windows open
}

Format.SCENES = {
	"WelcomeScene",
	"TitleScene",
	"HeroSelectScene",
	"StartScene",
	"InterlevelScene",
	"GameScene",
	"AlchemyScene",
	"AmuletScene",
	"RankingsScene",
	"JournalScene",
	"SurfaceScene",
	"AboutScene",
	"ChangesScene",
	"NewsScene",
	"SupporterScene",
}

Format.HEROES = { "WARRIOR", "MAGE", "ROGUE", "HUNTRESS", "DUELIST", "CLERIC" }

-- the bosses whose fights are timed, by class name
Format.BOSSES = {
	Goo = true,
	Tengu = true,
	DM300 = true,
	DwarfKing = true,
	YogDzewa = true,
}

-- the quest givers and traders whose first sighting in a run is an event, by class name
Format.NPCS = {
	Ghost = true,
	Wandmaker = true,
	Blacksmith = true,
	Imp = true,
	Shopkeeper = true,
	ImpShopkeeper = true,
	RatKing = true,
}

-- the moments whose first time this visit is kept in `first` (seconds since join)
Format.FIRSTS = {
	title = true, -- TitleScene shown
	heroes = true, -- HeroSelectScene shown
	newgame = true, -- a new run started
	continue = true, -- a saved run loaded
	game = true, -- GameScene shown
	turn = true, -- the first game turn passed in GameScene
	kill = true, -- the first enemy slain
	item = true, -- the first item picked up
	floor2 = true,
	floor3 = true,
	boss = true, -- a boss fight started
	death = true,
	revive = true, -- a revive bought
	win = true, -- the Amulet taken out
}

-- what only the server records: a client report of these kinds is dropped
Format.SERVER_KINDS = {
	join = true,
	left = true,
	bought = true,
	cancel = true,
	ping = true,
}

-- Limits (roblox-game howto/blackbox.md section 3)
Format.MAX_EVENTS = 6000
Format.KEEP_FIRST = 600
Format.KEEP_LAST = 300
Format.MAX_SNAPS = 600
Format.MAX_SAMPLES = 180
Format.MAX_DEATHS = 50
Format.MAX_ERRORS = 10
Format.MAX_BYTES = 400000
Format.MERGE_SECONDS = 30
Format.MERGE_LOOKBACK = 4
-- kinds whose numbers add up when repeats merge (a window's seconds open)
Format.SUM = { close = true }

-- Names only: letters, digits and . _ / - :, 1 to 40 characters. Anything else is nil.
function Format.clean(s: any): string?
	if type(s) ~= "string" or #s == 0 or #s > 40 then
		return nil
	end
	if string.match(s, "^[%w%._/%-:]+$") == nil then
		return nil
	end
	return s
end

-- An event kind: a name of at most 20 characters
function Format.kind(s: any): string?
	local k = Format.clean(s)
	if k == nil or #k > 20 then
		return nil
	end
	return k
end

-- A finite number rounded to hundredths and kept within a billion, else nil
function Format.num(v: any): number?
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return nil
	end
	v = math.clamp(v, -1e9, 1e9)
	return math.floor(v * 100 + 0.5) / 100
end

-- A detail cut to the 40 characters a detail may hold, cleaned
function Format.detail(s: string): string?
	return Format.clean(string.sub(s, 1, 40))
end

-- A script error as "<script>:<line>", from an error message or a stack trace ("ReplicatedStorage.
-- Shared.spd.actors.hero.Hero:2131: attempt to ...", "src/shared/spd/Foo.luau:12: ..."), never its
-- message; frames of the scripts in `skip` (the black box's own) are passed over. Nil when there is
-- no such place in it.
function Format.errorId(text: any, skip: { [string]: boolean }?): string?
	if type(text) ~= "string" then
		return nil
	end
	text = string.gsub(text, "%.luau:", ":")
	for name, line in string.gmatch(text, "([%w_]+):(%d+)") do
		if skip == nil or not skip[name] then
			return Format.clean(string.sub(name, 1, 30) .. ":" .. line)
		end
	end
	return nil
end

-- Place of a name in a list, 0 when it is not there
function Format.indexOf(list: { string }, name: string?): number
	if name == nil then
		return 0
	end
	return table.find(list, name) or 0
end

return Format
