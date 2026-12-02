-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/gltextures/TextureCache.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Keys are asset paths, "1x1:<color>" strings, or any object (createGradient keys on the colour
-- array itself, as Java's "" + int[] identity string does).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local TextureCache = {}

local all: { [any]: any } = {}

local function Pixmap()
	return J.Pixmap
end

local function argbToRgba(color: number): number
	-- (color << 8) | (color >>> 24)
	local c = color % 4294967296
	return bit32.bor(bit32.lshift(c, 8), bit32.rshift(c, 24))
end

function TextureCache.createSolid(color: number): any
	local key = "1x1:" .. J.Jm.str(J.Jm.i32(color))
	local tx = all[key]
	if tx then
		return tx
	end
	local pixmap = Pixmap().new(1, 1)
	pixmap:setColor(argbToRgba(color))
	pixmap:fill()
	tx = Class.make(J.SmartTexture, pixmap)
	all[key] = tx
	return tx
end

-- createGradient(colors...) takes a JArray or the colours themselves
function TextureCache.createGradient(...: any): any
	local first = ...
	local colors = if select("#", ...) == 1 and type(first) == "table" then first else J.JArray.of(...)
	local tx = all[colors]
	if tx then
		return tx
	end
	local pixmap = Pixmap().new(colors.length, 1)
	pixmap:setBlending(false)
	for i = 0, colors.length - 1 do
		pixmap:drawPixel(i, 0, argbToRgba(colors[i]))
	end
	local SmartTexture = J.SmartTexture
	tx = Class.make(SmartTexture, pixmap)
	tx:filter(SmartTexture.LINEAR, SmartTexture.LINEAR)
	tx:wrap(SmartTexture.CLAMP, SmartTexture.CLAMP)
	all[colors] = tx
	return tx
end

function TextureCache.create(key: any, width: number, height: number): any
	local tx = all[key]
	if tx then
		return tx
	end
	local SmartTexture = J.SmartTexture
	tx = Class.make(SmartTexture, Pixmap().new(width, height))
	tx:filter(SmartTexture.LINEAR, SmartTexture.LINEAR)
	tx:wrap(SmartTexture.CLAMP, SmartTexture.CLAMP)
	all[key] = tx
	return tx
end

function TextureCache.remove(key: any)
	local tx = all[key]
	if tx then
		all[key] = nil
		tx:delete()
	end
end

function TextureCache.get(src: any): any
	local tx = all[src]
	if tx then
		return tx
	elseif Class.isA(src, J.SmartTexture) then
		return src
	end
	local bitmap = TextureCache.getBitmap(src)
	tx = Class.make(J.SmartTexture, bitmap)
	all[src] = tx
	return tx
end

function TextureCache.clear()
	for _, tx in all do
		tx:delete()
	end
	table.clear(all)
end

function TextureCache.reload()
	for _, tx in all do
		tx:reload()
	end
end

function TextureCache.getBitmap(src: any): any
	if type(src) == "string" then
		return Pixmap().fromAsset(src)
	elseif type(src) == "table" and src.pixels then
		return src
	end
	return nil
end

function TextureCache.contains(key: any): boolean
	return all[key] ~= nil
end

return TextureCache
