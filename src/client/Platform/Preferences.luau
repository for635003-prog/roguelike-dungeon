-- The settings file on Roblox (issue #111): libGDX's desktop Preferences, which the original's
-- DesktopLauncher gives SPDSettings (Lwjgl3Preferences over "settings.xml"), kept in the same file
-- store as the game's other files (SaveStore), so the server saves them too. The desktop backend
-- reads and writes the file with java.util.Properties' XML form (loadFromXML, storeToXML); this
-- writes the same form, keys sorted, and reads it back. Values are GameSettings.MemoryPreferences'
-- text, as java.util.Properties keeps them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local J: any = require(if typeof(Shared) == "Instance" then Shared:WaitForChild("J") else Shared.J)

local Preferences = {}

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }

local function escape(s: string): string
	return (string.gsub(s, "[&<>\"']", ESCAPES))
end

local NAMED = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'" }

local function unescape(s: string): string
	return (
		string.gsub(
			s,
			"&(#?x?)(%w+);",
			function(kind: string, body: string): any
				if kind == "" then
					return NAMED[body]
				end
				local code = if kind == "#x" then tonumber(body, 16) else tonumber(body)
				return if code then utf8.char(code) else nil
			end :: any
		)
	)
end

-- Properties.storeToXML(out, null, "UTF-8")
function Preferences.toXml(values: { [string]: string }): string
	local keys = {}
	for k in values do
		table.insert(keys, k)
	end
	table.sort(keys)
	local lines = {
		'<?xml version="1.0" encoding="UTF-8" standalone="no"?>',
		'<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">',
		"<properties>",
	}
	for _, k in keys do
		table.insert(lines, '<entry key="' .. escape(k) .. '">' .. escape(values[k]) .. "</entry>")
	end
	table.insert(lines, "</properties>")
	return table.concat(lines, "\n") .. "\n"
end

-- Properties.loadFromXML: the entries of the file (an empty entry is written <entry key="k"/>)
function Preferences.fromXml(text: string): { [string]: string }
	local values = {}
	for key, value in string.gmatch(text, '<entry%s+key="([^"]*)"%s*>(.-)</entry>') do
		values[unescape(key)] = unescape(value)
	end
	for key in string.gmatch(text, '<entry%s+key="([^"]*)"%s*/>') do
		values[unescape(key)] = ""
	end
	return values
end

-- new(store, fileName?): GameSettings' preferences over the store's settings file, read now
-- and written on every flush (GameSettings.put flushes after each change)
function Preferences.new(store: any, fileName: string?): any
	local name = fileName or J.GameSettings.DEFAULT_PREFS_FILE
	local prefs = J.GameSettings.MemoryPreferences.new(function(values: { [string]: string })
		store:write(name, Preferences.toXml(values))
	end)
	local text = store:read(name)
	if text ~= nil then
		local ok, values = pcall(Preferences.fromXml, text)
		if ok then
			prefs.values = values
		end
	end
	return prefs
end

return Preferences
