-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/audio/Sample.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An enum with one constant, INSTANCE. Sounds come from Gdx.audio (GdxAudio: the platform's audio
-- on Roblox, libGDX's headless mock without one). `synchronized` disappears (docs/PORTING.md
-- section 7). The overloads are one function each, told apart by their arguments:
-- load(asset) and load(assets[]); play(id[, volume[, pitch]]) and play(id, left, right, pitch);
-- playDelayed(id, delay[, volume[, pitch]]) and playDelayed(id, delay, left, right, pitch).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Sample = J.JEnum.new("com.watabou.noosa.audio.Sample", { "INSTANCE" })

-- private static final LinkedList<String> loadingQueue
local loadingQueue: any = nil
-- private static final HashSet<DelayedSoundEffect> delayedSFX
local delayedSFX: any = nil

-- the constant's fields, and the static ones (they need the collections, so they are made here)
function Sample.__clinit()
	local self = Sample.INSTANCE
	self.ids = Class.make(J.HashMap)

	self.enabled = true
	self.globalVolume = 1

	loadingQueue = Class.make(J.LinkedList)
	delayedSFX = Class.make(J.HashSet)
end

-- the private statics, read by tests/spec/audio.spec.luau as the oracle reads them by reflection
function Sample.loadingQueue(): any
	return loadingQueue
end

function Sample.delayedSFX(): any
	return delayedSFX
end

function Sample:reset()
	for _, sound in self.ids:values() do
		sound:dispose()
	end

	self.ids:clear()
	delayedSFX:clear()
end

function Sample:pause()
	for _, sound in self.ids:values() do
		sound:pause()
	end
end

function Sample:resume()
	for _, sound in self.ids:values() do
		sound:resume()
	end
end

-- load(String asset), and load(String[] assets): queues multiple assets for loading, which
-- happens in update(); this prevents blocking while we load many assets
function Sample:load(asset: any)
	if type(asset) == "table" then
		local assets = asset
		for _, a in assets do
			if not self.ids:containsKey(a) and not loadingQueue:contains(a) then
				loadingQueue:add(a)
			end
		end
		return
	end
	if asset ~= nil then
		local ok, err = pcall(function()
			local newSound = J.GdxAudio.get():newSound(asset)
			self.ids:put(asset, newSound)
		end)
		if not ok then
			J.Game.reportException(err)
		end
	end
end

function Sample:unload(src: any)
	if self.ids:containsKey(src) then
		self.ids:get(src):dispose()
		self.ids:remove(src)
	end
end

-- play(id), play(id, volume), play(id, volume, pitch), play(id, leftVolume, rightVolume, pitch)
function Sample:play(id: any, a: number?, b: number?, c: number?): number
	local leftVolume, rightVolume, pitch
	if a == nil then
		leftVolume, rightVolume, pitch = 1, 1, 1
	elseif b == nil then
		leftVolume, rightVolume, pitch = a, a, 1
	elseif c == nil then
		leftVolume, rightVolume, pitch = a, a, b
	else
		leftVolume, rightVolume, pitch = a, b, c
	end
	local f32 = J.Jm.f32
	local volume = math.max(leftVolume, rightVolume)
	local pan = f32(rightVolume - leftVolume)
	if self.enabled and self.ids:containsKey(id) then
		return self.ids:get(id):play(f32(self.globalVolume * volume), pitch, pan)
	else
		return -1
	end
end

-- private class DelayedSoundEffect
local function delayedSoundEffect(): any
	return { id = nil, delay = 0, leftVol = 0, rightVol = 0, pitch = 0 }
end

-- playDelayed(id, delay), (id, delay, volume), (id, delay, volume, pitch),
-- (id, delay, leftVolume, rightVolume, pitch)
function Sample:playDelayed(id: any, delay: number, a: number?, b: number?, c: number?)
	local leftVolume, rightVolume, pitch
	if a == nil then
		leftVolume, rightVolume, pitch = 1, 1, 1
	elseif b == nil then
		leftVolume, rightVolume, pitch = a, a, 1
	elseif c == nil then
		leftVolume, rightVolume, pitch = a, a, b
	else
		leftVolume, rightVolume, pitch = a, b, c
	end
	if delay <= 0 then
		self:play(id, leftVolume, rightVolume, pitch)
		return
	end
	local sfx = delayedSoundEffect()
	sfx.id = id
	sfx.delay = delay
	sfx.leftVol = leftVolume
	sfx.rightVol = rightVolume
	sfx.pitch = pitch
	delayedSFX:add(sfx)
end

function Sample:update()
	if not loadingQueue:isEmpty() then
		self:load(loadingQueue:pollFirst())
	end

	if delayedSFX:isEmpty() then
		return
	end
	for _, sfx in delayedSFX:toArray() do
		sfx.delay = J.Jm.f32(sfx.delay - J.Game.elapsed)
		if sfx.delay <= 0 then
			delayedSFX:remove(sfx)
			self:play(sfx.id, sfx.leftVol, sfx.rightVol, sfx.pitch)
		end
	end
end

function Sample:enable(value: boolean)
	self.enabled = value
end

function Sample:volume(value: number)
	self.globalVolume = value
end

function Sample:isEnabled(): boolean
	return self.enabled
end

return Sample
