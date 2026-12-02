-- Roguelike Dungeon: hands a client the text of the language it chose (issue #143). Not a port of
-- an original file. GPL-3.0-or-later: see LICENSE.
--
-- English is in every client (ReplicatedStorage). The other 23 languages the original ships are
-- 0.65-1.14 MB of modules each, 19 MB in all, so they stay on the server (ServerStorage.Lang,
-- src/lang, made by tools/messages/convert.py) and a client gets only the one it reads, through
-- the Messages RemoteFunction:
--   { code = "ru" }                         -> { [bundle path] = number of parts }
--   { code = "ru", path = p, part = i }     -> the part's table (key -> text)
-- One part is one module (under 180,000 characters), so no answer is larger than that. A request
-- for a language, bundle or part that does not exist gets nil.

local MessageService = {}
MessageService.__index = MessageService

-- new(folder): `folder` holds one folder per language code, each with files.luau (bundle path ->
-- the names of its part modules) and the part modules; anything with FindFirstChild works
function MessageService.new(folder: any): any
	local self = setmetatable({}, MessageService)
	self.folder = folder
	self.indexes = {}
	return self
end

function MessageService:index(code: string): { [string]: { string } }?
	local cached = self.indexes[code]
	if cached ~= nil then
		return cached
	end
	local dir = self.folder:FindFirstChild(code)
	local files = if dir ~= nil then dir:FindFirstChild("files") else nil
	if files == nil then
		return nil
	end
	local index = require(files) :: any
	self.indexes[code] = index
	return index
end

function MessageService:handle(request: any): any
	if type(request) ~= "table" or type(request.code) ~= "string" or #request.code > 16 then
		return nil
	end
	local index = self:index(request.code)
	if index == nil then
		return nil
	end
	if request.path == nil then
		local counts = {}
		for path, names in index do
			counts[path] = #names
		end
		return counts
	end
	local names = if type(request.path) == "string" then index[request.path] else nil
	local part = request.part
	if names == nil or type(part) ~= "number" or names[part] == nil then
		return nil
	end
	return require(self.folder:FindFirstChild(request.code):FindFirstChild(names[part])) :: any
end

return MessageService
