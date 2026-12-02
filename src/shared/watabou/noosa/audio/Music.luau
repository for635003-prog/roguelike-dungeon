-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/audio/Music.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An enum with one constant, INSTANCE. Players come from Gdx.audio (GdxAudio: the platform's audio
-- on Roblox, libGDX's headless mock without one). `synchronized` disappears (docs/PORTING.md
-- section 7). Fields that share a name with a method get a leading underscore: `volume` is
-- `_volume`, `paused` is `_paused`. `end()` is `end_()` (a Luau keyword). The private overload
-- play(track, listener) is playTrack(track, listener) beside the public play(assetName, looping).
-- The completion listener and fadeOut's Callback are functions.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Music = J.JEnum.new("com.watabou.noosa.audio.Music", { "INSTANCE" })

-- the constant's fields (they need the collections, so they are made here)
function Music.__clinit()
	local self = Music.INSTANCE
	self.player = nil

	self.lastPlayed = nil
	self.looping = false

	self.enabled = true
	self._volume = 1

	self.fadeTime = -1
	self.fadeTotal = -1
	self.onFadeOut = nil

	self.trackList = nil
	self.trackChances = nil
	self.trackQueue = Class.make(J.ArrayList)
	self.trackPlayers = Class.make(J.HashMap)
	self.shuffle = false

	self._paused = false

	self.trackLooper = function(music: any)
		--don't play the next track if we're currently in the middle of a fade
		if self.fadeTotal == -1 then
			self:playNextTrack(music)
		end
	end
end

local function replaceOgg(s: string): string
	return (string.gsub(s, "%.ogg", ".mp3"))
end

function Music:play(assetName: string?, looping: boolean)
	--iOS cannot play ogg, so we use an mp3 alternative instead
	if assetName ~= nil and J.DeviceCompat.isiOS() then
		assetName = replaceOgg(assetName)
	end

	if self.player ~= nil and self.lastPlayed ~= nil and self.lastPlayed == assetName then
		self.player:setVolume(self:volumeWithFade())
		if not self:isPlaying() then
			self.player:play()
		end
		return
	end

	self:reset()

	self.lastPlayed = assetName
	self.trackList = nil

	self.looping = looping
	self.shuffle = false

	if not self.enabled or assetName == nil then
		return
	end

	self:playTrack(assetName :: string, nil)
end

function Music:playTracks(tracks: any, chances: any, shuffle: boolean)
	if tracks == nil or tracks.length == 0 or tracks.length ~= chances.length then
		self:stop()
		return
	end

	--iOS cannot play ogg, so we use an mp3 alternative instead
	if tracks ~= nil and J.DeviceCompat.isiOS() then
		for i = 0, tracks.length - 1 do
			tracks[i] = replaceOgg(tracks[i])
		end
	end

	if self.player ~= nil and self.trackList ~= nil and tracks.length == self.trackList.length then
		--lists are considered the same if they are identical or merely shifted
		-- e.g. the regular title theme and the victory theme are considered equivalent
		local sameList = false
		for ofs = 0, tracks.length - 1 do
			sameList = true
			for j = 0, tracks.length - 1 do
				local i = (j + ofs) % tracks.length
				if tracks[i] ~= self.trackList[j] or chances[i] ~= self.trackChances[j] then
					sameList = false
					break
				end
			end
			if sameList then
				break
			end
		end

		if sameList then
			self.player:setVolume(self:volumeWithFade())
			if not self:isPlaying() then
				self.player:play()
			end
			return
		end
	end

	self:reset()

	self.lastPlayed = nil
	self.trackList = tracks
	self.trackChances = chances
	self.trackQueue:clear()

	local ok, err = pcall(function()
		local Random = J.Random
		for i = 0, self.trackList.length - 1 do
			--create all the players we need pre-emptively, so they will be cached
			self:createPlayer(self.trackList[i])
			if Random.Float() < self.trackChances[i] then
				self.trackQueue:add(self.trackList[i])
			end
		end
	end)
	if not ok then
		J.Game.reportException(err)
		--clear any players that may have been created
		self:reset()
		self.trackQueue:clear()
	end

	self.looping = false
	self.shuffle = shuffle

	if not self.enabled or self.trackQueue:isEmpty() then
		return
	end

	self:playTrack(self.trackQueue:removeAt(0), self.trackLooper)
end

function Music:fadeOut(duration: number, onComplete: (() -> ())?)
	local f32 = J.Jm.f32
	if self.fadeTotal == -1 then
		self.fadeTotal = duration
		self.fadeTime = 0
	else
		self.fadeTime = f32(f32(self.fadeTime / self.fadeTotal) * duration)
		self.fadeTotal = duration
	end
	self.onFadeOut = onComplete
end

function Music:update()
	if self.fadeTotal > 0 and not self._paused then
		self.fadeTime = J.Jm.f32(self.fadeTime + J.Game.elapsed)

		if self.player ~= nil then
			self.player:setVolume(self:volumeWithFade())
		end

		if self.fadeTime >= self.fadeTotal then
			self.fadeTime = -1
			self.fadeTotal = -1
			if self.onFadeOut ~= nil then
				self.onFadeOut()
			end
		end
	end
end

function Music:playNextTrack(music: any)
	if self.trackList == nil or self.trackList.length == 0 or music ~= self.player or self.player:isLooping() then
		return
	end

	self:stop()

	if self.trackQueue:isEmpty() then
		local Random = J.Random
		for i = 0, self.trackList.length - 1 do
			if Random.Float() < self.trackChances[i] then
				self.trackQueue:add(self.trackList[i])
			end
		end
		if self.shuffle then
			J.Collections.shuffle(self.trackQueue)
		end
	end

	if not self.enabled or self.trackQueue:isEmpty() then
		return
	end

	self:playTrack(self.trackQueue:removeAt(0), self.trackLooper)
end

-- the private play(String track, OnCompletionListener listener)
function Music:playTrack(track: string, listener: any)
	local ok, err = pcall(function()
		self.fadeTime = -1
		self.fadeTotal = -1

		self.player = self:createPlayer(track)
		self.player:setLooping(self.looping)
		self.player:setVolume(self:volumeWithFade())
		if not self._paused then
			self.player:play()
		end
		if listener ~= nil then
			self.player:setOnCompletionListener(listener)
		else
			self.player:setOnCompletionListener(nil)
		end
	end)
	if not ok then
		J.Game.reportException(err)
		self.player = nil
	end
end

function Music:end_()
	self.lastPlayed = nil
	self.trackList = nil
	self:stop()
end

function Music:paused(): boolean
	return self._paused
end

function Music:pause()
	self._paused = true
	if self.player ~= nil then
		self.player:pause()
	end
end

function Music:resume()
	self._paused = false
	if self.player ~= nil then
		self.player:play()
		self.player:setLooping(self.looping)
	end
end

function Music:stop()
	if self.player ~= nil then
		self.player:stop()
		self.player = nil
	end
end

function Music:reset()
	if self.player ~= nil then
		self.player:stop()
		self.player = nil
	end
	for _, cached in self.trackPlayers:values() do
		cached:dispose()
	end
	self.trackPlayers:clear()
end

function Music:createPlayer(asset: string): any
	if self.trackPlayers:containsKey(asset) then
		return self.trackPlayers:get(asset)
	else
		local player = J.GdxAudio.get():newMusic(asset)
		self.trackPlayers:put(asset, player)
		return player
	end
end

function Music:volume(value: number)
	self._volume = value
	if self.player ~= nil then
		self.player:setVolume(self:volumeWithFade())
	end
end

function Music:volumeWithFade(): number
	if self.fadeTotal > 0 then
		local f32 = J.Jm.f32
		return math.max(0, f32(self._volume * f32(f32(self.fadeTotal - self.fadeTime) / self.fadeTotal)))
	else
		return self._volume
	end
end

function Music:isPlaying(): boolean
	return self.player ~= nil and self.player:isPlaying()
end

function Music:enable(value: boolean)
	self.enabled = value
	if self:isPlaying() and not value then
		self:stop()
	elseif not self:isPlaying() and value then
		if self.trackList ~= nil then
			self:playTracks(self.trackList, self.trackChances, self.shuffle)
		elseif self.lastPlayed ~= nil then
			self:play(self.lastPlayed, self.looping)
		end
	end
end

function Music:isEnabled(): boolean
	return self.enabled
end

return Music
