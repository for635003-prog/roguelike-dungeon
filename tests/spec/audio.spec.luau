-- Sample and Music (issue #111) against the original: every line of tests/fixtures/audio.txt, printed
-- by tools/oracle/AudioOracle.java from the original's classes under libGDX's headless MockAudio,
-- is rebuilt here by the same calls on the port with no platform audio (GdxAudio's mock), and
-- compared line for line. Music's track queues come from the game's generator, so seeds 1-5 check
-- the draws (and the "same list" path that draws none); the completion listener refills and
-- shuffles the queue from java.util.Collections' generator, set to new Random(77) on both sides.
-- Sample's sounds record the volume, pitch and pan each play passes them (what reaches a Roblox
-- Sound), on both sides. What a headless run cannot hear: no sound plays, so the Roblox Sound adapter
-- (src/client/Platform/Audio.luau) is the lead's check in Studio.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Jm = J.Jm

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/audio.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

local got: { string } = {}
local function p(s: string)
	table.insert(got, s)
end

local SEWERS = {
	"music/sewers_1.ogg",
	"music/sewers_2.ogg",
	"music/sewers_2.ogg",
	"music/sewers_1.ogg",
	"music/sewers_3.ogg",
	"music/sewers_3.ogg",
}
local SEWER_CHANCES = { 1, 1, 0.5, 0.333, 0.5, 0.25 }

local function arr(t: { any }): any
	local f32 = Jm.f32
	local a = J.JArray.new(#t, nil)
	for i, v in t do
		a[i - 1] = if type(v) == "number" then f32(v) else v
	end
	return a
end

local function music(tag: string): string
	local m = J.Music.INSTANCE
	local parts = { "M " .. tag .. " queue" }
	for _, t in m.trackQueue do
		table.insert(parts, t)
	end
	table.insert(parts, "| last " .. (m.lastPlayed or "null"))
	table.insert(parts, "list " .. (if m.trackList == nil then "null" else tostring(m.trackList.length)))
	table.insert(parts, "player " .. tostring(m.player ~= nil))
	table.insert(parts, "cached " .. m.trackPlayers:size())
	table.insert(parts, "looping " .. tostring(m.looping))
	table.insert(parts, "shuffle " .. tostring(m.shuffle))
	table.insert(parts, "fade " .. Jm.fstr(m.fadeTime) .. " " .. Jm.fstr(m.fadeTotal))
	table.insert(parts, "vol " .. Jm.fstr(m:volumeWithFade()))
	table.insert(parts, "next " .. J.Random.Int(1000000))
	return table.concat(parts, " ")
end

local function run()
	local Random, Game = J.Random, J.Game
	J.Collections.r = Random.JRandom.fromLong(0, 77)
	local m = J.Music.INSTANCE
	for seed = 1, 5 do
		Random.pushGenerator(seed)
		m:end_()
		m:reset()
		m:playTracks(arr(SEWERS), arr(SEWER_CHANCES), true)
		p(music("sewers " .. seed))
		m:playTracks(
			arr({
				"music/sewers_2.ogg",
				"music/sewers_2.ogg",
				"music/sewers_1.ogg",
				"music/sewers_3.ogg",
				"music/sewers_3.ogg",
				"music/sewers_1.ogg",
			}),
			arr({ 1, 0.5, 0.333, 0.5, 0.25, 1 }),
			true
		)
		p(music("shifted " .. seed))
		m:playTracks(arr({ "music/theme_1.ogg", "music/theme_2.ogg" }), arr({ 1, 1 }), false)
		p(music("theme " .. seed))
		Random.popGenerator()
	end

	Random.pushGenerator(11)
	m:playTracks(arr({ "music/theme_1.ogg" }), arr({ 1, 1 }), false)
	p(music("mismatched"))
	m:playTracks(arr({}), arr({}), false)
	p(music("empty"))
	m:playTracks(nil, nil, false)
	p(music("null"))

	m:playTracks(arr(SEWERS), arr(SEWER_CHANCES), true)
	p(music("listener start"))
	for i = 0, 7 do
		m.trackLooper(m.player)
		p(music("listener " .. i))
	end
	m.trackLooper(J.GdxAudio.get():newMusic("x.ogg"))
	p(music("listener other"))
	Random.popGenerator()

	Random.pushGenerator(12)
	m:play("music/theme_1.ogg", true)
	p(music("play"))
	m:play("music/theme_1.ogg", true)
	p(music("play again"))
	m:volume(Jm.f32(0.64))
	local calls = 0
	m:fadeOut(1, function()
		calls += 1
	end)
	for i = 0, 5 do
		Game.elapsed = Jm.f32(0.25)
		m:update()
		p(music("fade " .. i .. " calls " .. calls))
	end
	m:fadeOut(2, nil)
	Game.elapsed = 0.5
	m:update()
	m:fadeOut(1, function()
		calls += 10
	end)
	p(music("refade calls " .. calls))
	for i = 0, 2 do
		Game.elapsed = Jm.f32(0.3)
		m:update()
		p(music("refade " .. i .. " calls " .. calls))
	end
	m:pause()
	m:fadeOut(1, nil)
	Game.elapsed = 0.5
	m:update()
	p(music("paused " .. tostring(m:paused())))
	m:resume()
	m:update()
	p(music("resumed " .. tostring(m:paused())))
	m:enable(false)
	p(music("disabled"))
	m:play("music/theme_2.ogg", false)
	p(music("play disabled"))
	m:enable(true)
	p(music("enabled"))
	m:end_()
	p(music("end"))
	m:playTracks(arr({ "music/theme_1.ogg", "music/theme_2.ogg" }), arr({ 1, 1 }), false)
	m:enable(true)
	p(music("enable with tracks"))
	Random.popGenerator()

	-- Gdx.audio for Sample: the mock, with sounds that print what they are asked to play
	local GdxAudio = J.GdxAudio
	local recording = setmetatable({}, { __index = GdxAudio.MockAudio })
	function recording:newSound(asset: string): any
		local sound = setmetatable({}, { __index = GdxAudio.MockSound })
		function sound.play(_: any, volume: number, pitch: number, pan: number): number
			p(`S sound {asset} volume {Jm.fstr(volume)} pitch {Jm.fstr(pitch)} pan {Jm.fstr(pan)}`)
			return 0
		end
		return sound
	end
	local platform = Game.platform
	Game.platform = setmetatable({ audio = recording }, { __index = platform })

	local Sample = J.Sample
	local s = Sample.INSTANCE
	local f32 = Jm.f32
	local queue, delayed, ids = Sample.loadingQueue(), Sample.delayedSFX(), s.ids
	p("S play unloaded " .. s:play("sounds/click.mp3"))
	s:load(arr({ "sounds/click.mp3", "sounds/hit.mp3", "sounds/click.mp3", "sounds/step.mp3" }))
	p("S queued " .. queue:size() .. " loaded " .. ids:size())
	for i = 0, 3 do
		Game.elapsed = Jm.f32(0.1)
		s:update()
		p("S update " .. i .. " queued " .. queue:size() .. " loaded " .. ids:size())
	end
	s:load(arr({ "sounds/click.mp3", "sounds/door_open.mp3" }))
	p("S queued again " .. queue:size())
	p(
		"S play "
			.. s:play("sounds/click.mp3")
			.. " "
			.. s:play("sounds/hit.mp3", 0.5)
			.. " "
			.. s:play("sounds/hit.mp3", 0.5, f32(1.2))
			.. " "
			.. s:play("sounds/hit.mp3", f32(0.2), f32(0.9), 1)
			.. " "
			.. s:play("sounds/miss.mp3")
	)
	s:enable(false)
	p("S disabled " .. s:play("sounds/click.mp3") .. " " .. tostring(s:isEnabled()))
	s:enable(true)
	s:playDelayed("sounds/click.mp3", 0.25)
	s:playDelayed("sounds/hit.mp3", 0.5, f32(0.7))
	s:playDelayed("sounds/hit.mp3", 0, f32(0.7), f32(1.1))
	s:playDelayed("sounds/step.mp3", f32(0.1), f32(0.3), f32(0.6), 1)
	p("S delayed " .. delayed:size())
	for i = 0, 5 do
		Game.elapsed = Jm.f32(0.1)
		s:update()
		p("S delayed " .. i .. " " .. delayed:size())
	end
	s:unload("sounds/click.mp3")
	p("S unloaded " .. ids:size() .. " " .. s:play("sounds/click.mp3"))
	s:playDelayed("sounds/click.mp3", 1)
	s:reset()
	p("S reset " .. ids:size() .. " " .. delayed:size() .. " queued " .. queue:size())
	Game.platform = platform
end

local spec = {}

function spec.sample_and_music_match_the_original()
	run()
	local bad = {}
	for i = 1, math.max(#fixture, #got) do
		if fixture[i] ~= got[i] then
			table.insert(bad, `line {i}:\n  want {fixture[i]}\n  got  {got[i]}`)
			if #bad >= 6 then
				break
			end
		end
	end
	if #bad > 0 then
		error(table.concat(bad, "\n"), 0)
	end
end

return spec
