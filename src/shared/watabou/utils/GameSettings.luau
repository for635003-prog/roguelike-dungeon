-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/GameSettings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original keeps its settings in libGDX Preferences. Here a Preferences is an object with
-- libGDX's methods (getInteger, getLong, getBoolean, getString, putInteger, putLong, putBoolean,
-- putString, contains, flush); GameSettings.MemoryPreferences is one in memory, the default until
-- the client brings one backed by a DataStore. It keeps every value as text, as the desktop and
-- headless backends do (java.util.Properties), so it reads back exactly what they would: an int
-- key that holds other text throws NumberFormatException, which getInt catches, reports and
-- replaces with the default, as the original does.
--
-- The four put overloads (int, long, boolean, String) are one put(key, value): an int and a long
-- are written as the same digits.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local GameSettings = Class.new("com.watabou.utils.GameSettings")

GameSettings.DEFAULT_PREFS_FILE = "settings.xml"

-- ---------- libGDX Preferences over text, as the desktop and headless backends keep them ----------

local MemoryPreferences = {}
MemoryPreferences.__index = MemoryPreferences
GameSettings.MemoryPreferences = MemoryPreferences

-- new preferences; `onFlush(values)` (optional) is called with the text table on every flush
function MemoryPreferences.new(onFlush: ((any) -> ())?): any
	return setmetatable({ values = {}, onFlush = onFlush }, MemoryPreferences)
end

local INT_MIN, INT_MAX = Jm.INT_MIN, Jm.INT_MAX
local LONG_LIMIT = 2 ^ 63

-- Integer.parseInt / Long.parseLong: an optional sign and decimal digits, inside the type's range
local function parseWhole(s: string, min: number, max: number): number
	local n = if string.find(s, "^[+-]?%d+$") then tonumber(s) else nil
	if n == nil or n < min or n > max then
		Jm.throw("NumberFormatException", 'For input string: "' .. s .. '"')
	end
	return n :: number
end

local function wholeText(v: number): string
	return string.format("%.0f", v)
end

function MemoryPreferences:contains(key: string): boolean
	return self.values[key] ~= nil
end

function MemoryPreferences:getInteger(key: string, defValue: number): number
	return parseWhole(self.values[key] or wholeText(defValue), INT_MIN, INT_MAX)
end

function MemoryPreferences:getLong(key: string, defValue: number): number
	return parseWhole(self.values[key] or wholeText(defValue), -LONG_LIMIT, LONG_LIMIT - 1)
end

-- Boolean.parseBoolean: true only for "true", in any case
function MemoryPreferences:getBoolean(key: string, defValue: boolean): boolean
	local s = self.values[key] or tostring(defValue)
	return string.lower(s) == "true"
end

function MemoryPreferences:getString(key: string, defValue: string?): string?
	local s = self.values[key]
	if s == nil then
		return defValue
	end
	return s
end

function MemoryPreferences:putInteger(key: string, val: number)
	self.values[key] = wholeText(val)
end

function MemoryPreferences:putLong(key: string, val: number)
	self.values[key] = wholeText(val)
end

function MemoryPreferences:putBoolean(key: string, val: boolean)
	self.values[key] = tostring(val)
end

function MemoryPreferences:putString(key: string, val: string)
	if val == nil then
		-- Properties.put(key, null)
		Jm.throw("NullPointerException")
	end
	self.values[key] = val
end

function MemoryPreferences:flush()
	if self.onFlush then
		self.onFlush(self.values)
	end
end

-- ---------- the original's GameSettings ----------

local prefs: any = nil

local function get(): any
	if prefs == nil then
		-- Gdx.app.getPreferences( DEFAULT_PREFS_FILE )
		prefs = MemoryPreferences.new()
	end
	return prefs
end

--allows setting up of preferences directly during game initialization
function GameSettings.set(p: any)
	prefs = p
end

function GameSettings.contains(key: string): boolean
	return get():contains(key)
end

-- catch (Exception e) { Game.reportException(e); ... }: runs f, reporting what it throws
local function try(f: () -> any): (boolean, any)
	local ok, result = pcall(f)
	if not ok then
		J.Game.reportException(result)
	end
	return ok, result
end

-- getInt(key, defValue) and getInt(key, defValue, min, max)
function GameSettings.getInt(key: string, defValue: number, min: number?, max: number?): number
	local lo: number = min or INT_MIN
	local hi: number = max or INT_MAX
	local ok, result = try(function()
		local i = get():getInteger(key, defValue)
		if i < lo or i > hi then
			local val = Jm.toInt(Jm.f32(J.GameMath.gate(lo, i, hi)))
			GameSettings.put(key, val)
			return val
		else
			return i
		end
	end)
	if ok then
		return result
	end
	GameSettings.put(key, defValue)
	return defValue
end

-- getLong(key, defValue) and getLong(key, defValue, min, max)
function GameSettings.getLong(key: string, defValue: number, min: number?, max: number?): number
	local lo: number = min or -LONG_LIMIT
	local hi: number = max or LONG_LIMIT - 1
	local ok, result = try(function()
		local i = get():getLong(key, defValue)
		if i < lo or i > hi then
			-- (long)GameMath.gate(min, i, max): gate takes floats
			local g = Jm.f32(J.GameMath.gate(lo, i, hi))
			local val = if g >= 0 then math.floor(g) else -math.floor(-g)
			GameSettings.put(key, val)
			return val
		else
			return i
		end
	end)
	if ok then
		return result
	end
	GameSettings.put(key, defValue)
	return defValue
end

function GameSettings.getBoolean(key: string, defValue: boolean): boolean
	local ok, result = try(function()
		return get():getBoolean(key, defValue)
	end)
	if ok then
		return result
	end
	return defValue
end

-- String.length(): UTF-16 code units of a well-formed string, bytes of one that is not
local function javaLength(s: string): number
	local ok, n = pcall(function()
		local count = 0
		for _, c in utf8.codes(s) do
			count += if c >= 0x10000 then 2 else 1
		end
		return count
	end)
	return if ok then n else #s
end

-- getString(key, defValue) and getString(key, defValue, maxLength)
function GameSettings.getString(key: string, defValue: string?, maxLength: number?): string?
	local limit: number = maxLength or INT_MAX
	local ok, result = try(function()
		local s = get():getString(key, defValue)
		-- String.length() counts UTF-16 units
		if s ~= nil and javaLength(s) > limit then
			GameSettings.put(key, defValue)
			return defValue
		else
			return s
		end
	end)
	if ok then
		return result
	end
	GameSettings.put(key, defValue)
	return defValue
end

-- put(key, int), put(key, long), put(key, boolean) and put(key, String)
function GameSettings.put(key: string, value: any)
	local t = type(value)
	if t == "boolean" then
		get():putBoolean(key, value)
	elseif t == "number" then
		if value >= INT_MIN and value <= INT_MAX then
			get():putInteger(key, value)
		else
			get():putLong(key, value)
		end
	else
		get():putString(key, value)
	end
	get():flush()
end

return GameSettings
