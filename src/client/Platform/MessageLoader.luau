-- Fetches the text of a language from the server (issue #143; src/server/MessageService): the
-- index of its bundles, then every part at once, each in a thread of its own. What arrives is
-- added to Messages (Messages.addFiles). English is in every client and is never fetched.
--
-- Messages.loader is set to this module's `load`: Messages.whenAvailable calls it when the player
-- picks a language whose text is not here yet, and the original's change of language then runs
-- once the text has arrived (WndSettings.LangsTab). On a first run the client fetches the
-- language before the game starts (init.client.luau), so the first scene is already in it.

local MessageLoader = {}
MessageLoader.__index = MessageLoader

-- how long to wait for the whole language before giving up (the game then reads English)
local TIMEOUT = 30

-- new(invoke, Messages, log): invoke(request) asks the server and yields for its answer
function MessageLoader.new(invoke: (any) -> any, messages: any, log: (string) -> ()): any
	local self = setmetatable({}, MessageLoader)
	self.invoke = invoke
	self.Messages = messages
	self.log = log
	self.pending = {} -- code -> the callbacks waiting for it
	return self
end

-- Fetches and adds a language's bundles; yields. Returns whether all of them arrived.
function MessageLoader:fetch(l: any): boolean
	local Messages = self.Messages
	if Messages.available(l) then
		return true
	end
	local code = l:code()
	local started = os.clock()
	local ok, index = pcall(self.invoke, { code = code })
	if not ok or type(index) ~= "table" then
		self.log("[messages] no index for " .. code .. ": " .. tostring(index))
		return false
	end
	local files, waiting, failed = {}, 0, false
	for path, count in index do
		local parts = table.create(count)
		files[path] = parts
		for i = 1, count do
			waiting += 1
			task.spawn(function()
				local got, part = pcall(self.invoke, { code = code, path = path, part = i })
				if got and type(part) == "table" then
					parts[i] = part
				else
					failed = true
				end
				waiting -= 1
			end)
		end
	end
	while waiting > 0 and os.clock() - started < TIMEOUT do
		task.wait()
	end
	if waiting > 0 or failed then
		self.log("[messages] " .. code .. " did not arrive whole; the game reads English")
		return false
	end
	Messages.addFiles(files)
	self.log(string.format("[messages] %s arrived in %.2f s", code, os.clock() - started))
	return true
end

-- Messages.loader: fetches in a thread of its own and calls done(ok) on the render thread. Two
-- requests for the same language share one fetch.
function MessageLoader:load(l: any, done: (boolean) -> (), runOnRenderThread: (() -> ()) -> ())
	local code = l:code()
	local waiting = self.pending[code]
	if waiting ~= nil then
		table.insert(waiting, done)
		return
	end
	waiting = { done }
	self.pending[code] = waiting
	task.spawn(function()
		local ok = self:fetch(l)
		self.pending[code] = nil
		runOnRenderThread(function()
			for _, f in waiting do
				f(ok)
			end
		end)
	end)
end

return MessageLoader
