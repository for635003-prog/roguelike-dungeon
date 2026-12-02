-- How a language reaches a client (issue #143): the server's MessageService hands out the index
-- and the parts of a language kept under src/lang (ServerStorage), and the client's MessageLoader
-- fetches all of them and adds them to Messages. Here the remote is a direct call and the folder
-- is src/lang on disk.
local fs = require("@lune/fs")
local task = require("@lune/task")
local L = require("../lib/load")
local J = L.shared("J")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local before = rawget(J, "SPDSettings")
rawset(J, "SPDSettings", {
	language = function()
		return J.Languages.ENGLISH
	end,
})
local Messages = J.Messages
rawset(J, "SPDSettings", before)
local Languages = J.Languages
J.Rebrand.ON = false

-- ServerStorage.Lang as src/lang: FindFirstChild gives a folder, then a module the loader requires
local folder = {
	FindFirstChild = function(_, code: string): any
		if not fs.isDir("src/lang/" .. code) then
			return nil
		end
		return {
			FindFirstChild = function(_, name: string): any
				local path = "src/lang/" .. code .. "/" .. name .. ".luau"
				if not fs.isFile(path) then
					return nil
				end
				return { __path = path, __file = true }
			end,
		}
	end,
}

local MessageService = L.server("MessageService")
local service = MessageService.new(folder)

local tests = {}

tests["the server hands out a language's index and parts"] = function()
	local index = service:handle({ code = "ru" })
	check(type(index) == "table", "no index for ru")
	local want = L.lang("ru")
	local n = 0
	for path, parts in want do
		check(index[path] == #parts, `{path}: {index[path]} parts, want {#parts}`)
		for i, part in parts do
			local got = service:handle({ code = "ru", path = path, part = i })
			check(got == part, `{path} part {i} is not the module's table`)
		end
		n += 1
	end
	-- the original's nine bundles and this game's own (assets/messages/own/own_ru.properties)
	check(n == 10, `{n} bundles`)
	check(index["messages/own/own_ru"] ~= nil, "no own bundle")
	-- what does not exist gets nil
	check(service:handle({ code = "xx" }) == nil, "unknown language")
	check(service:handle({ code = "ru", path = "messages/ui/ui_ru", part = 99 }) == nil, "no such part")
	check(service:handle({ code = "ru", path = "messages/ui/ui_de", part = 1 }) == nil, "another language's bundle")
	check(service:handle({ code = "ru", path = "messages/ui/ui_ru", part = 1.5 }) == nil, "not a part number")
	check(service:handle("ru") == nil and service:handle(nil) == nil, "not a request")
	check(service:handle({ code = string.rep("a", 100) }) == nil, "an overlong code")
end

tests["the client fetches a language and Messages reads it"] = function()
	local MessageLoader = L.client("Platform/MessageLoader")
	local asked = 0
	local loader = MessageLoader.new(function(request: any): any
		asked += 1
		return service:handle(request)
	end, Messages, function() end)

	local de = Languages.GERMAN
	check(not Messages.available(de), "German is here before it is fetched")
	check(loader:fetch(de), "German did not arrive")
	check(Messages.available(de), "German is not here after it arrived")
	local parts = 0
	for _, count in service:handle({ code = "de" }) do
		parts += count
	end
	check(asked == 1 + parts, `{asked} requests, want the index and one per part ({parts})`)
	Messages.setup(de)
	check(
		Messages.get("scenes.titlescene.play") == "Spielen",
		"German title button: " .. Messages.get("scenes.titlescene.play")
	)
	-- a key the German files lack reads English, as I18NBundle's parent gives it
	Messages.setup(Languages.ENGLISH)

	-- fetched again: nothing is asked
	asked = 0
	check(loader:fetch(de) and asked == 0, "fetched twice")

	-- Messages.whenAvailable through the loader: the change runs once the text is here
	local queued = {}
	Messages.loader = function(l: any, done: (boolean) -> ())
		loader:load(l, done, function(f: () -> ())
			table.insert(queued, f)
		end)
	end
	local ran = 0
	check(
		Messages.whenAvailable(Languages.FRENCH, function()
			ran += 10
		end),
		"French did not wait"
	)
	-- a second tap on the same language: one fetch, and the change runs once
	Messages.whenAvailable(Languages.FRENCH, function()
		ran += 1
	end)
	check(ran == 0, "ran before the text arrived")
	for _ = 1, 100 do
		if #queued > 0 then
			break
		end
		task.wait()
	end
	check(#queued == 1, `{#queued} render-thread calls, want one for both`)
	queued[1]()
	check(ran == 1 and Messages.available(Languages.FRENCH), `ran {ran} once French arrived, want the latest once`)
	-- English and a language already here run at once
	check(not Messages.whenAvailable(Languages.ENGLISH, function()
		ran += 1
	end), "English waited")
	check(ran == 2, "English did not run at once")

	-- a pick that arrives after a newer one does not override it: Italian is picked, then
	-- Spanish while Italian is still on its way
	table.clear(queued)
	local applied = {}
	Messages.whenAvailable(Languages.ITALIAN, function()
		table.insert(applied, "it")
	end)
	Messages.whenAvailable(Languages.SPANISH, function()
		table.insert(applied, "es")
	end)
	for _ = 1, 200 do
		if #queued == 2 then
			break
		end
		task.wait()
	end
	check(#queued == 2, `{#queued} render-thread calls, want one per language`)
	-- in whichever order they arrive, only the latest pick runs
	for _, f in queued do
		f()
	end
	check(#applied == 1 and applied[1] == "es", `applied {table.concat(applied, ",")}, want es only`)
	-- an earlier pick waiting while the latest is a language already here: the late one is dropped
	table.clear(queued)
	table.clear(applied)
	Messages.whenAvailable(Languages.PORTUGUESE, function()
		table.insert(applied, "pt")
	end)
	check(not Messages.whenAvailable(Languages.GERMAN, function()
		table.insert(applied, "de")
	end), "German waited")
	for _ = 1, 200 do
		if #queued == 1 then
			break
		end
		task.wait()
	end
	check(#queued == 1, `{#queued} render-thread calls for Portuguese`)
	queued[1]()
	check(#applied == 1 and applied[1] == "de", `applied {table.concat(applied, ",")}, want de only`)
	Messages.loader = nil

	-- a server without the language: the change still runs, in English
	local broken = MessageLoader.new(function(_request: any): any
		return nil
	end, Messages, function() end)
	check(not broken:fetch(Languages.KOREAN), "Korean arrived from nowhere")
	check(not Messages.available(Languages.KOREAN), "Korean is here")
end

return tests
