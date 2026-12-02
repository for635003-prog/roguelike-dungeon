-- libGDX
-- Copyright 2011 See AUTHORS file.
-- Licensed under the Apache License, Version 2.0 (http://www.apache.org/licenses/LICENSE-2.0).
--
-- Roguelike Dungeon: ported to Luau for Roblox from libGDX 1.14.2, the version the original
-- builds against: com/badlogic/gdx/Audio.java, audio/Sound.java and audio/Music.java as the
-- headless backend gives them (backends/headless/mock/audio/MockAudio, MockSound, MockMusic).
-- Apache-2.0 code may be used under the GPL-3 the port is under (see LICENSE).
--
-- The original's Sample and Music play through Gdx.audio. The port has no libGDX: Gdx.audio is
-- the platform's audio (Game.platform.audio, an object with newSound(asset) and newMusic(asset)),
-- and without one (tests, a platform with no sound) it is libGDX's headless MockAudio, whose
-- sounds and music do nothing. Gdx.files.internal(asset) is the asset's path: the platform knows
-- where its sounds are (src/client/Platform/Audio.luau and the manifest src/shared/Assets/Sounds).
--
-- A Sound: play(volume, pitch, pan): id, stop(), pause(), resume(), dispose().
-- A Music: play(), pause(), stop(), isPlaying(), setLooping(b), isLooping(), setVolume(v),
--   getVolume(), setPan(pan, volume), setPosition(s), getPosition(), dispose(),
--   setOnCompletionListener(fn), fn(music) being called when a track that does not loop ends.

local J = require(script.Parent.Parent.Parent.Parent.J)

local GdxAudio = {}

-- ---------- MockSound ----------

local MockSound = {}
MockSound.__index = MockSound
GdxAudio.MockSound = MockSound

function MockSound.new(): any
	return setmetatable({}, MockSound)
end

function MockSound:play(_volume: number?, _pitch: number?, _pan: number?): number
	return 0
end

function MockSound:loop(_volume: number?, _pitch: number?, _pan: number?): number
	return 0
end

function MockSound:stop(_soundId: number?) end
function MockSound:pause(_soundId: number?) end
function MockSound:resume(_soundId: number?) end
function MockSound:dispose() end
function MockSound:setLooping(_soundId: number, _looping: boolean) end
function MockSound:setPitch(_soundId: number, _pitch: number) end
function MockSound:setVolume(_soundId: number, _volume: number) end
function MockSound:setPan(_soundId: number, _pan: number, _volume: number) end

-- ---------- MockMusic ----------

local MockMusic = {}
MockMusic.__index = MockMusic
GdxAudio.MockMusic = MockMusic

function MockMusic.new(): any
	return setmetatable({}, MockMusic)
end

function MockMusic:play() end
function MockMusic:pause() end
function MockMusic:stop() end

function MockMusic:isPlaying(): boolean
	return false
end

function MockMusic:setLooping(_isLooping: boolean) end

function MockMusic:isLooping(): boolean
	return false
end

function MockMusic:setVolume(_volume: number) end

function MockMusic:getVolume(): number
	return 0
end

function MockMusic:setPan(_pan: number, _volume: number) end
function MockMusic:setPosition(_position: number) end

function MockMusic:getPosition(): number
	return 0
end

function MockMusic:dispose() end
function MockMusic:setOnCompletionListener(_listener: any) end

-- ---------- MockAudio ----------

local MockAudio = {}
MockAudio.__index = MockAudio
GdxAudio.MockAudio = MockAudio

function MockAudio.new(): any
	return setmetatable({}, MockAudio)
end

function MockAudio:newSound(_asset: string): any
	return MockSound.new()
end

function MockAudio:newMusic(_asset: string): any
	return MockMusic.new()
end

local mock = MockAudio.new()

-- Gdx.audio: the platform's audio, or the headless mock
function GdxAudio.get(): any
	local platform = J.Game.platform
	if platform ~= nil and platform.audio ~= nil then
		return platform.audio
	end
	return mock
end

return GdxAudio
