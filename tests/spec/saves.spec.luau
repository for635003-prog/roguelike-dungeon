-- The saves on Roblox (issue #111): the file groups and their stored form (SaveFormat), the server's
-- DataStore adapter (SaveService) over a fake DataStore that keeps values as the JSON a DataStore
-- would, refuses values over its 4,194,304-character limit and fails on demand, the client's store
-- (SaveStore) talking to it, and the settings file (Preferences). The game's own files go through
-- FileUtils exactly as the original's do; tests/spec/boot_smoke.spec.luau saves a real game through
-- the same pieces.
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local SaveFormat = L.shared("Platform/SaveFormat")
local SaveService = L.server("SaveService")
local SaveStore = L.client("Platform/SaveStore")
local Preferences = L.client("Platform/Preferences")

local LIMIT = 4194304

local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

-- ---------- a fake DataStore ----------

local function fakeStore(): any
	local s = { values = {}, calls = {}, failing = {}, writes = 0 }
	-- fail(op, n, message?): the next n calls of op ("GetAsync", "SetAsync") throw
	function s.fail(op: string, n: number, message: string?)
		s.failing[op] = { n = n, message = message or "502: API Services rejected request" }
	end
	local function call(op: string)
		table.insert(s.calls, op)
		local f = s.failing[op]
		if f and f.n > 0 then
			f.n -= 1
			error(f.message, 0)
		end
	end
	function s:GetAsync(key: string): any
		call("GetAsync")
		local v = s.values[key]
		return if v == nil then nil else serde.decode("json", v)
	end
	function s:SetAsync(key: string, value: any, userIds: any)
		call("SetAsync")
		assert(type(userIds) == "table", "SetAsync without the user id")
		local text = serde.encode("json", value)
		if #text > LIMIT then
			error("105: Serialized value exceeds 4MB limit.", 0)
		end
		s.writes += 1
		s.values[key] = text
	end
	function s:RemoveAsync(key: string)
		call("RemoveAsync")
		s.values[key] = nil
	end
	return s
end

local function service(store: any, clock: { t: number }, logs: { string }?): any
	return SaveService.new({
		store = store,
		clock = function()
			return clock.t
		end,
		wait = function(sec: number)
			clock.t += sec
			if logs then
				table.insert(logs, "wait " .. sec)
			end
		end,
		log = function(line: string)
			if logs then
				table.insert(logs, line)
			end
		end,
	})
end

-- a client store talking to the service as one player
local function client(svc: any, userId: number, logs: { string }?): any
	return SaveStore.new(function(request: any): any
		return svc:handle(userId, request)
	end, function(line: string)
		if logs then
			table.insert(logs, line)
		end
	end)
end

-- every byte value, and text that is not valid UTF-8
local function binary(n: number, seed: number): string
	local t = table.create(n)
	local x = seed
	for i = 1, n do
		x = (x * 1103515245 + 12345) % 2147483648
		t[i] = string.char(x // 65536 % 256)
	end
	return table.concat(t)
end

local spec = {}

-- ---------- SaveFormat ----------

function spec.groups_take_only_the_games_files()
	local ok = {
		["settings.xml"] = "settings",
		["badges.dat"] = "global",
		["journal.dat.spdtmp"] = "global",
		["rankings.dat"] = "global",
		["keybinds.dat"] = "global",
		["bones.dat"] = "global",
		["game1/game.dat"] = "game1",
		["game6/depth26.dat"] = "game6",
		["game3/depth12-branch1.dat"] = "game3",
		["game2/game.dat.spdtmp"] = "game2",
	}
	for path, group in ok do
		eq(SaveFormat.groupOf(path), group, path)
	end
	for _, bad in
		{
			"game7/game.dat",
			"game0/game.dat",
			"game01/game.dat",
			"game1/evil.lua",
			"../badges.dat",
			"game1/../badges.dat",
			"game1/depth1.dat/x",
			"settings.xml.bak",
			"",
			string.rep("a", 100) .. ".dat",
		}
	do
		eq(SaveFormat.groupOf(bad), nil, bad)
	end
	eq(SaveFormat.groupOf(42), nil, "a number")
	eq(#SaveFormat.groups(), 8, "settings, global and six game folders")
end

function spec.base64_matches_rfc4648()
	local vectors =
		{ [""] = "", f = "Zg==", fo = "Zm8=", foo = "Zm9v", foob = "Zm9vYg==", fooba = "Zm9vYmE=", foobar = "Zm9vYmFy" }
	for plain, coded in vectors do
		eq(SaveFormat.toBase64(plain), coded, plain)
		eq(SaveFormat.fromBase64(coded), plain, coded)
	end
	for n = 0, 300 do
		local s = binary(n, n + 1)
		eq(SaveFormat.fromBase64(SaveFormat.toBase64(s)), s, "round trip of " .. n .. " bytes")
	end
	check(not pcall(SaveFormat.fromBase64, "Zm9"), "a length not a multiple of 4 is refused")
	check(not pcall(SaveFormat.fromBase64, "Zm9!"), "a character outside the alphabet is refused")
end

function spec.packing_keeps_every_byte()
	local files = { ["game1/game.dat"] = binary(5000, 7), ["game1/depth1.dat"] = "", ["game1/depth2.dat"] = "\n12\n" }
	local back = SaveFormat.unpack(SaveFormat.pack(files))
	for path, data in files do
		eq(back[path], data, path)
	end
	local text, codec = SaveFormat.encode(files)
	eq(codec, "raw", "no codec")
	eq(SaveFormat.decode(text, codec)["game1/game.dat"], files["game1/game.dat"], "encoded and decoded")
	check(not pcall(SaveFormat.unpack, "nonsense"), "not a packed group")
	-- a codec that fails is passed over
	local _, name = SaveFormat.encode(files, {
		name = "broken",
		compress = function()
			error("no")
		end,
	})
	eq(name, "raw", "a failing codec stores raw")
	check(not pcall(SaveFormat.decode, text, "zstd"), "a codec this server lacks is an error")
end

function spec.split_keeps_chunks_under_the_limit()
	local text = string.rep("A", SaveFormat.CHUNK * 2 + 5)
	local chunks = SaveFormat.split(text)
	eq(#chunks, 3, "chunks")
	eq(#chunks[1], SaveFormat.CHUNK, "first")
	eq(#chunks[3], 5, "last")
	eq(table.concat(chunks), text, "joined")
	eq(#SaveFormat.split(""), 1, "an empty text is one empty chunk")
end

-- ---------- SaveService and SaveStore ----------

local function ascii(n: number, seed: number): string
	-- a bundle's JSON is text: quotes and backslashes make the DataStore's JSON longer
	local b = binary(n, seed)
	return (
		string.gsub(b, ".", function(c: string): string
			local v = string.byte(c) % 64
			return if v == 0 then '"' elseif v == 1 then "\\" else string.char(48 + v)
		end)
	)
end

function spec.round_trip_through_the_datastore()
	local store, clock = fakeStore(), { t = 0 }
	local svc = service(store, clock)
	svc:load(1)
	local c = client(svc, 1)
	check(c:load(), "loaded")
	c:write("settings.xml", "<properties/>")
	c:write("game1/depth1.dat", ascii(20000, 3))
	c:write("game1/game.dat", binary(3000, 4))
	c:write("not/a/save.txt", "kept on the client only")
	check(c:push(), "pushed")
	svc:tick()
	-- the commit (game.dat) wrote every dirty group
	check(store.values["p1/game1"] ~= nil, "game1 written")
	check(store.values["p1/settings"] ~= nil, "settings written")
	eq(store.values["p1/global"], nil, "nothing global changed")

	local svc2 = service(store, { t = 100 })
	svc2:load(1)
	local c2 = client(svc2, 1)
	check(c2:load(), "loaded again")
	eq(c2:read("game1/game.dat"), binary(3000, 4), "game.dat")
	eq(c2:read("game1/depth1.dat"), ascii(20000, 3), "depth1.dat")
	eq(c2:read("settings.xml"), "<properties/>", "settings")
	eq(c2:read("not/a/save.txt"), nil, "a path the server refuses")
	check(c2:isDirectory("game1"), "the game folder exists")
end

-- issue #144: the client reads its files before the game starts (init.client.luau calls load()
-- before it makes the game), and a request that reaches the server before PlayerAdded loaded the
-- player waits for that load: the title screen sees the saved game
function spec.the_client_waits_for_the_servers_files()
	local store = fakeStore()
	local svc = service(store, { t = 0 })
	svc:load(5)
	local c = client(svc, 5)
	check(c:load(), "loaded")
	c:write("game1/game.dat", binary(500, 9))
	c:write("game1/depth3.dat", ascii(4000, 2))
	check(c:push(), "pushed")
	svc:release(5)

	-- a new server: the client asks first, PlayerAdded's load runs while the request waits
	local clock = { t = 0 }
	local waits = 0
	local svc2
	svc2 = SaveService.new({
		store = store,
		clock = function()
			return clock.t
		end,
		wait = function(sec: number)
			clock.t += sec
			waits += 1
			if waits == 3 then
				svc2:load(5)
			end
		end,
		log = function() end,
	})
	local c2 = client(svc2, 5)
	check(c2:load(), "loaded once the server had the files")
	check(waits >= 3, "the request waited for the load")
	eq(c2:read("game1/game.dat"), binary(500, 9), "game.dat")
	eq(c2:read("game1/depth3.dat"), ascii(4000, 2), "depth3.dat")
end

-- the timeout: no session after ten seconds, the client plays on files in memory and says so; it
-- sends nothing, so it can never write over the save it could not read
function spec.a_client_the_server_never_loads_keeps_its_files_in_memory()
	local store = fakeStore()
	local clock = { t = 0 }
	local svc = service(store, clock)
	local logs = {}
	local c = client(svc, 6, logs)
	check(not c:load(), "not loaded")
	check(clock.t >= 9.9 and clock.t <= 10.5, "after ten seconds, got " .. clock.t)
	check(string.find(logs[1] or "", "kept in memory only", 1, true) ~= nil, "said so: " .. tostring(logs[1]))
	c:write("game1/game.dat", "x")
	check(not c:push(), "nothing sent")
	eq(store.writes, 0, "nothing written")
end

function spec.a_big_game_folder_is_split_under_the_limit()
	local store, clock = fakeStore(), { t = 0 }
	local svc = service(store, clock)
	svc:load(7)
	local c = client(svc, 7)
	c:load()
	-- 26 floors of 300 KB: about 10 MB of base64 text
	for d = 1, 26 do
		c:write("game2/depth" .. d .. ".dat", ascii(300000, d))
	end
	c:write("game2/game.dat", ascii(50000, 99))
	check(c:push(), "pushed")
	svc:tick()
	local record = serde.decode("json", store.values["p7/game2"])
	check(record.n >= 3, "split into " .. record.n .. " chunks")
	for key, text in store.values do
		check(#text <= LIMIT, key .. " is under the limit")
	end
	local svc2 = service(store, { t = 0 })
	svc2:load(7)
	local c2 = client(svc2, 7)
	c2:load()
	for d = 1, 26 do
		eq(c2:read("game2/depth" .. d .. ".dat"), ascii(300000, d), "depth " .. d)
	end
	-- the next write uses a new generation and removes the old chunks
	c2:write("game2/game.dat", "x")
	c2:push()
	svc2:tick()
	local again = serde.decode("json", store.values["p7/game2"])
	eq(again.gen, record.gen + 1, "a new generation")
	for i = 2, record.n do
		eq(store.values["p7/game2/" .. record.gen .. "/" .. i], nil, "old chunk " .. i .. " removed")
	end
end

function spec.writes_are_retried_with_a_doubling_wait()
	local store, clock, logs = fakeStore(), { t = 0 }, {}
	local svc = service(store, clock, logs)
	svc:load(2)
	local c = client(svc, 2)
	c:load()
	c:write("game1/game.dat", "save")
	c:push()
	store.fail("SetAsync", 3)
	svc:tick()
	check(store.values["p2/game1"] ~= nil, "written on the fourth try")
	local waits = {}
	for _, l in logs do
		local s = string.match(l, "^wait (%d+)")
		if s then
			table.insert(waits, s)
		end
	end
	eq(table.concat(waits, " "), "1 2 4", "waits")

	-- five failures in a row: given up, still dirty, written by a later tick
	c:write("game1/game.dat", "save 2")
	c:push()
	clock.t += 10
	store.fail("SetAsync", 5)
	svc:tick()
	eq(serde.decode("json", store.values["p2/game1"]).gen, 1, "not written")
	clock.t += 10
	svc:tick()
	eq(serde.decode("json", store.values["p2/game1"]).gen, 2, "written later")
end

function spec.a_group_that_cannot_be_read_is_never_written()
	local store, clock, logs = fakeStore(), { t = 0 }, {}
	local svc = service(store, clock)
	svc:load(3)
	local c = client(svc, 3)
	c:load()
	c:write("settings.xml", "first")
	c:write("game1/game.dat", "kept")
	c:push()
	svc:tick()
	local before = store.values["p3/game1"]

	-- the next session cannot read settings (the first group read) five times over
	local svc2 = service(store, { t = 0 }, logs)
	store.fail("GetAsync", 5)
	svc2:load(3)
	local c2 = client(svc2, 3)
	c2:load()
	eq(c2:read("settings.xml"), nil, "settings not loaded")
	eq(c2:read("game1/game.dat"), "kept", "the other groups loaded")
	c2:write("settings.xml", "would wipe it")
	c2:write("game1/game.dat", "new")
	c2:push()
	svc2:release(3)
	local stored = serde.decode("json", store.values["p3/settings"])
	eq(SaveFormat.decode(stored.data, stored.codec)["settings.xml"], "first", "settings untouched")
	check(store.values["p3/game1"] ~= before, "game1 was written")
	local said = false
	for _, l in logs do
		said = said or string.find(l, "will not be saved", 1, true) ~= nil
	end
	check(said, "the log says why")
end

function spec.the_server_refuses_what_the_game_does_not_write()
	local svc = service(fakeStore(), { t = 0 })
	svc:load(4)
	local function put(r: any): any
		r.op = "put"
		return svc:handle(4, r)
	end
	check(not put({ path = "../x.dat", data = "x", part = 1, last = true }).ok, "bad path")
	check(not put({ path = "game9/game.dat", data = "x", part = 1, last = true }).ok, "slot out of range")
	check(not put({ path = "game1/game.dat", data = 5, part = 1, last = true }).ok, "data not a string")
	check(
		not put({ path = "game1/game.dat", data = string.rep("x", SaveFormat.PIECE + 1), part = 1, last = true }).ok,
		"a piece too large"
	)
	check(not put({ path = "game1/game.dat", data = "x", part = 2, last = true }).ok, "a piece out of order")
	check(not put({ path = "game1/game.dat", data = "x", part = 1.5, last = true }).ok, "a fractional part")
	check(not put({ path = "game1/game.dat", data = false, part = 1, last = false }).ok, "a delete in pieces")
	check(not svc:handle(4, { op = "read", path = "game1/game.dat", from = 1, count = 1e9 }).ok, "a read too large")
	check(not svc:handle(4, "list").ok, "not a table")
	check(not svc:handle(4, { op = "drop" }).ok, "unknown op")
	check(not svc:handle(5, { op = "list" }).ok, "no session")

	-- a file over MAX_FILE, sent in pieces
	local max = SaveFormat.MAX_FILE
	SaveFormat.MAX_FILE = 10
	check(put({ path = "game1/game.dat", data = "123456", part = 1, last = false }).ok, "first piece")
	local r = put({ path = "game1/game.dat", data = "123456", part = 2, last = true })
	SaveFormat.MAX_FILE = max
	check(not r.ok and r.err == "file too large", "a file too large")

	-- a group over MAX_GROUP keeps what it had
	local maxGroup = SaveFormat.MAX_GROUP
	SaveFormat.MAX_GROUP = 40
	check(put({ path = "game1/game.dat", data = "small", part = 1, last = true }).ok, "a small file")
	r = put({ path = "game1/depth1.dat", data = string.rep("y", 30), part = 1, last = true })
	SaveFormat.MAX_GROUP = maxGroup
	check(not r.ok and r.err == "group too large", "a group too large")
	local list = svc:handle(4, { op = "list" })
	eq(list.files["game1/depth1.dat"], nil, "the refused file is not kept")
	eq(list.files["game1/game.dat"], 5, "the earlier file is")
end

function spec.a_key_is_written_once_every_six_seconds()
	local store, clock = fakeStore(), { t = 0 }
	local svc = service(store, clock)
	svc:load(5)
	local c = client(svc, 5)
	c:load()
	c:write("game1/game.dat", "a")
	c:push()
	svc:tick()
	eq(store.writes, 1, "first commit written")
	clock.t = 2
	c:write("game1/game.dat", "b")
	c:push()
	svc:tick()
	eq(store.writes, 1, "a commit inside the cooldown waits")
	clock.t = 6.5
	svc:tick()
	eq(store.writes, 2, "and is written once it passed")
	-- a change without a commit is written after AUTOSAVE seconds
	c:write("badges.dat", "b")
	c:push()
	clock.t = 20
	svc:tick()
	eq(store.writes, 2, "not yet")
	clock.t = 20 + SaveService.AUTOSAVE
	svc:tick()
	eq(store.writes, 3, "autosaved")
end

-- A player leaves inside a key's cooldown, so the release waits before it writes, and comes back to
-- the same server in that time: the new session reads what the release wrote, and the release does
-- not forget the new session. The DataStore's waits are yields here, as task.wait is on Roblox.
function spec.a_player_back_before_the_release_wrote_keeps_the_new_session()
	local store, clock = fakeStore(), { t = 0 }
	local threads = {}
	local svc = SaveService.new({
		store = store,
		clock = function()
			return clock.t
		end,
		wait = function(sec: number)
			clock.t += sec
			if threads[coroutine.running()] then
				coroutine.yield()
			end
		end,
		log = function(_line: string) end,
	})
	local function start(fn: () -> ()): thread
		local co = coroutine.create(fn)
		threads[co] = true
		local ok, err = coroutine.resume(co)
		check(ok, tostring(err))
		return co
	end
	local function finish(co: thread)
		for _ = 1, 1000 do
			if coroutine.status(co) == "dead" then
				return
			end
			local ok, err = coroutine.resume(co)
			check(ok, tostring(err))
		end
		error("a thread never finished")
	end

	svc:load(20)
	local a = client(svc, 20)
	a:load()
	a:write("game1/game.dat", "old")
	a:push()
	svc:tick()
	eq(store.writes, 1, "the first commit is written")
	clock.t = 1
	a:write("game1/game.dat", "new")
	a:push()

	local releasing = start(function()
		svc:release(20)
	end)
	check(coroutine.status(releasing) == "suspended", "the release waits for the cooldown")
	local loading = start(function()
		svc:load(20)
	end)
	finish(releasing)
	finish(loading)

	local session = svc.sessions[20]
	check(session ~= nil, "the new session is kept")
	check(session.loaded, "and loaded")
	local b = client(svc, 20)
	check(b:load(), "the client loads")
	eq(b:read("game1/game.dat"), "new", "the save the release wrote")
	eq(next(svc.releasing), nil, "no release left")
end

function spec.leaving_and_closing_write_everything()
	local store, clock = fakeStore(), { t = 0 }
	local svc = service(store, clock)
	svc:load(8)
	svc:load(9)
	local a, b = client(svc, 8), client(svc, 9)
	a:load()
	b:load()
	a:write("journal.dat", "j")
	a:push()
	b:write("settings.xml", "s")
	b:push()
	svc:release(8)
	check(store.values["p8/global"] ~= nil, "written on leaving")
	eq(svc.sessions[8], nil, "forgotten")
	svc:closeAll()
	check(store.values["p9/settings"] ~= nil, "written on closing")
	eq(next(svc.sessions), nil, "every session closed")
end

function spec.the_client_sends_again_what_did_not_go()
	local svc = service(fakeStore(), { t = 0 })
	svc:load(10)
	local fail = 0
	local logs = {}
	local c = SaveStore.new(function(request: any): any
		if request.op == "put" and fail > 0 then
			fail -= 1
			error("network")
		end
		return svc:handle(10, request)
	end, function(line: string)
		table.insert(logs, line)
	end)
	c:load()
	c:write("game1/depth1.dat", string.rep("z", SaveFormat.PIECE * 2 + 3))
	c:write("game1/game.dat", "g")
	fail = 1
	check(not c:push(), "the push failed")
	check(c:isDirty(), "still marked")
	check(c.commit, "the commit is kept")
	check(c:push(), "sent the second time")
	eq(svc:handle(10, { op = "list" }).files["game1/depth1.dat"], SaveFormat.PIECE * 2 + 3, "whole file")
	check(svc.sessions[10].commit, "the commit reached the server")
	check(string.find(logs[1], "network", 1, true) ~= nil, "the failure is in the log")
	-- deleting and renaming are sent too
	c:write("game1/depth2.dat", "d")
	c:rename("game1/depth2.dat", "game1/depth3.dat")
	c:delete("game1/depth1.dat")
	check(c:push(), "pushed")
	local files = svc:handle(10, { op = "list" }).files
	eq(files["game1/depth1.dat"], nil, "deleted")
	eq(files["game1/depth2.dat"], nil, "renamed away")
	eq(files["game1/depth3.dat"], 1, "renamed to")
end

function spec.without_a_datastore_saves_stay_in_memory()
	local logs = {}
	local function log(line: string)
		table.insert(logs, line)
	end
	local studio = {
		GetAsync = function()
			error("Studio access to APIs is not allowed.", 0)
		end,
	}
	eq(
		SaveService.openStore(function()
			return studio
		end, log),
		nil,
		"no API access"
	)
	eq(
		SaveService.openStore(function()
			error("DataStoreService: not available")
		end, log),
		nil,
		"no DataStores"
	)
	local flaky = fakeStore()
	flaky.fail("GetAsync", 1)
	eq(
		SaveService.openStore(function()
			return flaky
		end, log),
		flaky,
		"a probe that fails otherwise keeps the store"
	)
	local svc = SaveService.new({ log = log })
	check(not svc.persistent, "memory only")
	svc:load(11)
	local c = client(svc, 11, logs)
	c:load()
	check(not c.persistent, "the client knows")
	c:write("game1/game.dat", "x")
	check(c:push(), "pushed to the memory store")
	svc:tick()
	eq(#logs, 5, "each case said so in the log")
	-- no server at all
	local alone = SaveStore.new(nil, log)
	check(not alone:load(), "no remote")
	alone:write("game1/game.dat", "y")
	eq(alone:read("game1/game.dat"), "y", "files kept in memory")
end

-- ---------- FileUtils and SPDSettings over the store ----------

function spec.fileutils_and_settings_go_through_the_store()
	local svc = service(fakeStore(), { t = 0 })
	svc:load(12)
	local c = client(svc, 12)
	c:load()
	local FileUtils, GameSettings = J.FileUtils, J.GameSettings
	FileUtils.setDefaultFileProperties(c, "")
	local bundle = J.Class.make(J.Bundle)
	bundle:put("depth", 3)
	bundle:put("name", 'a "quoted" <name> & more')
	FileUtils.bundleToFile("game1/game.dat", bundle)
	FileUtils.bundleToFile("game1/game.dat", bundle)
	check(c.commit, "a game.dat asks for a commit")
	GameSettings.set(Preferences.new(c))
	J.SPDSettings.zoom(2)
	J.SPDSettings.customSeed('<seed & "x">')
	check(c:push(), "pushed")
	svc:release(12)

	svc:load(12)
	local c2 = client(svc, 12)
	c2:load()
	FileUtils.setDefaultFileProperties(c2, "")
	local back = FileUtils.bundleFromFile("game1/game.dat")
	eq(back:getInt("depth"), 3, "depth")
	eq(back:getString("name"), 'a "quoted" <name> & more', "name")
	eq(FileUtils.fileExists("game1/game.dat.spdtmp"), false, "no temp file left")
	GameSettings.set(Preferences.new(c2))
	eq(J.SPDSettings.zoom(), 2, "zoom")
	eq(J.SPDSettings.customSeed(), '<seed & "x">', "seed")
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	GameSettings.set(GameSettings.MemoryPreferences.new())
end

function spec.settings_xml_is_the_properties_form()
	local xml = Preferences.toXml({ b = "1", a = "x<y>&'\"" })
	eq(
		xml,
		'<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
			.. '<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">\n'
			.. "<properties>\n"
			.. '<entry key="a">x&lt;y&gt;&amp;&apos;&quot;</entry>\n'
			.. '<entry key="b">1</entry>\n'
			.. "</properties>\n",
		"written"
	)
	local back = Preferences.fromXml(xml .. '<entry key="e"/><entry key="n">&#65;&#x42;</entry>')
	eq(back.a, "x<y>&'\"", "a")
	eq(back.b, "1", "b")
	eq(back.e, "", "an empty entry")
	eq(back.n, "AB", "character references")
end

return spec
