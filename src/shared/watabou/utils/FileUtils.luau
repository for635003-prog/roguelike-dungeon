-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/FileUtils.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original reads and writes files through libGDX FileHandles of a file type (Local, External)
-- and a base path. Roblox has no file system, so here the file type is a store: an object with the
-- methods below, holding files by path ("game1/game.dat") and the directories they sit in. The
-- functions are the original's, line for line, over a FileHandle that gives libGDX's semantics on
-- top of the store. FileUtils.MemoryStore keeps files in memory and is the default store until the
-- save service brings one backed by a DataStore.
--
-- A store:
--   exists(path): boolean                 a file or a directory is there
--   isDirectory(path): boolean
--   read(path): string?                   a file's bytes; nil for none or a directory
--   write(path, data)                     creates or replaces a file, making its directories
--   delete(path): boolean                 a file, or an empty directory
--   list(path): { string }                the names directly in a directory
--   rename(from, to): boolean             moves a file onto a path that is not a directory
--   lastModified(path): number            larger is newer; 0 for none
--
-- Errors are thrown as strings: "IOException: ..." where the original throws IOException, and
-- "GdxRuntimeException: ..." where libGDX would.

local J = require(script.Parent.Parent.Parent.J)

local FileUtils = {}

-- ---------- the in-memory store ----------

local MemoryStore = {}
MemoryStore.__index = MemoryStore
FileUtils.MemoryStore = MemoryStore

function MemoryStore.new(): any
	return setmetatable({ files = {}, dirs = { [""] = true }, time = 0 }, MemoryStore)
end

local function parentOf(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or ""
end

local function mkdirs(self: any, dir: string)
	while not self.dirs[dir] do
		if self.files[dir] then
			error("GdxRuntimeException: Error writing file: " .. dir .. " is a file", 0)
		end
		self.dirs[dir] = true
		dir = parentOf(dir)
	end
end

function MemoryStore:exists(path: string): boolean
	return self.files[path] ~= nil or self.dirs[path] ~= nil
end

function MemoryStore:isDirectory(path: string): boolean
	return self.dirs[path] ~= nil
end

function MemoryStore:read(path: string): string?
	local f = self.files[path]
	return if f then f.data else nil
end

function MemoryStore:write(path: string, data: string)
	if self.dirs[path] then
		error("GdxRuntimeException: Cannot open a stream to a directory: " .. path, 0)
	end
	mkdirs(self, parentOf(path))
	self.time += 1
	self.files[path] = { data = data, time = self.time }
end

function MemoryStore:list(path: string): { string }
	local names = {}
	if not self.dirs[path] then
		return names
	end
	local prefix = if path == "" then "" else path .. "/"
	local function take(p: string)
		if p ~= "" and string.sub(p, 1, #prefix) == prefix then
			local rest = string.sub(p, #prefix + 1)
			if not string.find(rest, "/", 1, true) then
				table.insert(names, rest)
			end
		end
	end
	for p in self.files do
		take(p)
	end
	for p in self.dirs do
		take(p)
	end
	table.sort(names)
	return names
end

function MemoryStore:delete(path: string): boolean
	if self.files[path] then
		self.files[path] = nil
		return true
	elseif self.dirs[path] and path ~= "" and #self:list(path) == 0 then
		self.dirs[path] = nil
		return true
	end
	return false
end

function MemoryStore:rename(from: string, to: string): boolean
	local f = self.files[from]
	if f == nil or self.dirs[to] then
		return false
	end
	mkdirs(self, parentOf(to))
	self.files[from] = nil
	self.files[to] = f
	return true
end

function MemoryStore:lastModified(path: string): number
	local f = self.files[path]
	return if f then f.time else 0
end

-- ---------- libGDX's FileHandle over a store ----------

local FileHandle = {}
FileHandle.__index = FileHandle
FileUtils.FileHandle = FileHandle

function FileHandle.new(store: any, path: string): any
	path = string.gsub(path, "\\", "/")
	path = string.gsub(path, "/+$", "")
	return setmetatable({ store = store, _path = path }, FileHandle)
end

function FileHandle:path(): string
	return self._path
end

function FileHandle:name(): string
	return string.match(self._path, "([^/]*)$") :: string
end

function FileHandle:child(name: string): any
	return FileHandle.new(self.store, if self._path == "" then name else self._path .. "/" .. name)
end

function FileHandle:exists(): boolean
	return self.store:exists(self._path)
end

function FileHandle:isDirectory(): boolean
	return self.store:isDirectory(self._path)
end

function FileHandle:length(): number
	local data = self.store:read(self._path)
	return if data then #data else 0
end

function FileHandle:delete(): boolean
	return self.store:delete(self._path)
end

-- deletes the directory and everything in it
function FileHandle:deleteDirectory(): boolean
	for _, file in self:list() do
		if not file:isDirectory() then
			file:delete()
		else
			file:deleteDirectory()
		end
	end
	return self:delete()
end

function FileHandle:list(): { any }
	local result = {}
	for _, name in self.store:list(self._path) do
		table.insert(result, self:child(name))
	end
	return result
end

-- the file's bytes (libGDX's read() gives a stream)
function FileHandle:read(): string
	if self:isDirectory() then
		error("GdxRuntimeException: Cannot open a stream to a directory: " .. self._path, 0)
	end
	local data = self.store:read(self._path)
	if data == nil then
		error("GdxRuntimeException: File not found: " .. self._path, 0)
	end
	return data
end

-- replaces the file's bytes (libGDX's write(false) gives a stream)
function FileHandle:write(data: string)
	self.store:write(self._path, data)
end

function FileHandle:writeBytes(data: string, _append: boolean?)
	self.store:write(self._path, data)
end

function FileHandle:moveTo(dest: any)
	if self.store == dest.store and self.store:rename(self._path, dest._path) then
		return
	end
	-- copyTo(dest), then delete()
	local target = if dest:isDirectory() then dest:child(self:name()) else dest
	target:write(self:read())
	self:delete()
end

function FileHandle:lastModified(): number
	return self.store:lastModified(self._path)
end

-- Helper methods for setting/using a default base path and file address mode

local defaultFileType: any = MemoryStore.new()
local defaultPath = ""

-- setDefaultFileProperties(store, path): the store takes the place of libGDX's file type
function FileUtils.setDefaultFileProperties(fileType: any, path: string)
	defaultFileType = fileType
	defaultPath = path
end

-- getFileHandle(name), getFileHandle(store, name), getFileHandle(store, basePath, name)
function FileUtils.getFileHandle(...: any): any
	local n = select("#", ...)
	if n == 1 then
		return FileUtils.getFileHandle(defaultFileType, defaultPath, (...))
	elseif n == 2 then
		local fileType, name = ...
		return FileUtils.getFileHandle(fileType, "", name)
	end
	local fileType, basePath, name = ...
	if fileType == nil then
		error("NullPointerException: no file store", 2)
	end
	return FileHandle.new(fileType, basePath .. name)
end

-- Files

-- the original's bundleFromStream: reads a bundle from a file's bytes
local function bundleFromStream(input: string): any
	return J.Bundle.read(input)
end

-- the original's bundleToStream: writes a bundle into a file
local function bundleToStream(output: any, bundle: any)
	output:write(J.Bundle.write(bundle))
end

-- Runs f, turning libGDX's errors into the IOException game classes expect.
local function wrapGdx(f: () -> any): any
	local ok, result = pcall(f)
	if not ok then
		if type(result) == "string" and string.sub(result, 1, 20) == "GdxRuntimeException:" then
			error("IOException: " .. result, 0)
		end
		error(result, 0)
	end
	return result
end

--looks to see if there is any evidence of interrupted saving
function FileUtils.cleanTempFiles(dirName: string?): boolean
	dirName = dirName or ""
	local dir = FileUtils.getFileHandle(dirName)
	local foundTemp = false
	for _, file in dir:list() do
		if file:isDirectory() then
			foundTemp = FileUtils.cleanTempFiles((dirName :: string) .. file:name()) or foundTemp
		elseif file:length() == 0 then
			file:delete()
		else
			if string.sub(file:name(), -7) == ".spdtmp" then
				local temp = file
				local original =
					FileUtils.getFileHandle(defaultFileType, "", (string.gsub(temp:path(), "%.spdtmp", "")))

				--replace the base file with the temp one if base is invalid or temp is valid and newer
				local tempOk = pcall(function()
					bundleFromStream(temp:read())
				end)
				if tempOk then
					local originalOk = pcall(function()
						bundleFromStream(original:read())
					end)
					if originalOk then
						if temp:lastModified() > original:lastModified() then
							temp:moveTo(original)
						else
							temp:delete()
						end
					else
						temp:moveTo(original)
					end
				else
					temp:delete()
				end

				foundTemp = true
			end
		end
	end
	return foundTemp
end

function FileUtils.fileExists(name: string): boolean
	local file = FileUtils.getFileHandle(name)
	return file:exists() and not file:isDirectory() and file:length() > 0
end

--returns length of a file in bytes, or 0 if file does not exist
function FileUtils.fileLength(name: string): number
	local file = FileUtils.getFileHandle(name)
	if not file:exists() or file:isDirectory() then
		return 0
	else
		return file:length()
	end
end

function FileUtils.deleteFile(name: string): boolean
	return FileUtils.getFileHandle(name):delete()
end

--replaces a file with junk data, for as many bytes as given
--This is helpful as some cloud sync systems do not persist deleted, empty, or zeroed files
function FileUtils.overwriteFile(name: string, bytes: number)
	FileUtils.getFileHandle(name):writeBytes(string.rep("\1", bytes), false)
end

-- Directories

function FileUtils.dirExists(name: string): boolean
	local dir = FileUtils.getFileHandle(name)
	return dir:exists() and dir:isDirectory()
end

function FileUtils.deleteDir(name: string): boolean
	local dir = FileUtils.getFileHandle(name)

	if dir == nil or not dir:isDirectory() then
		return false
	else
		return dir:deleteDirectory()
	end
end

-- the names in a directory, as an ArrayList (sorted by name in the memory store; Java's order is
-- the file system's)
function FileUtils.filesInDir(name: string): any
	local dir = FileUtils.getFileHandle(name)
	local result = J.Class.make(J.ArrayList)
	if dir ~= nil and dir:isDirectory() then
		for _, file in dir:list() do
			result:add(file:name())
		end
	end
	return result
end

-- bundle reading

--only works for base path
function FileUtils.bundleFromFile(fileName: string): any
	return wrapGdx(function()
		local file = FileUtils.getFileHandle(fileName)
		if not file:exists() or file:isDirectory() or file:length() == 0 then
			error("IOException: file does not exist!", 0)
		end
		return bundleFromStream(file:read())
	end)
end

-- bundle writing

--only works for base path
function FileUtils.bundleToFile(fileName: string, bundle: any)
	wrapGdx(function()
		local file = FileUtils.getFileHandle(fileName)

		--write to a temp file, then move the files.
		-- This helps prevent save corruption if writing is interrupted
		if file:exists() then
			local temp = FileUtils.getFileHandle(fileName .. ".spdtmp")
			bundleToStream(temp, bundle)
			file:delete()
			temp:moveTo(file)
		else
			bundleToStream(file, bundle)
		end
	end)
end

return FileUtils
