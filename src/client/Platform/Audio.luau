-- libGDX's Gdx.audio on Roblox (issue #111): the original's Sample and Music (src/shared/watabou/
-- noosa/audio) ask it for a Sound or a Music by asset path ("sounds/hit.mp3", "music/theme_1.ogg");
-- this gives them Roblox Sounds for the manifest (src/shared/Assets/Sounds.luau). The sounds and
-- the music are packed into a few long uploads (tools/audio/build.mjs), so each path is a piece of
-- one: the Sound plays only its PlaybackRegion, and a Music's position is counted from the piece's
-- start. A path with no id yet gets libGDX's headless mock, which plays nothing, so the game runs
-- the same with or without sound.
--
-- What maps: a Sound's play(volume, pitch, pan) plays a copy of the Sound at that volume and
-- PlaybackSpeed (libGDX plays overlapping instances of one sound; so do the copies), removed when
-- it ends; a Music is one Sound with Looped, Volume, Play/Pause/Resume/Stop, and its Ended event
-- calls the completion listener. What does not: pan (Roblox has no stereo pan for a 2D sound; the
-- volume is the louder side's, as Sample computes it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local J: any = require(Shared:WaitForChild("J"))
type Piece = { id: string, start: number, length: number }
local Pieces = require(Shared:WaitForChild("Assets"):WaitForChild("Sounds")) :: { [string]: Piece }

-- A frame's worth of slack when deciding that a piece has played to its end.
local END_SLACK = 1 / 30

local Audio = {}
Audio.__index = Audio

-- ---------- Sound ----------

local RobloxSound = {}
RobloxSound.__index = RobloxSound

function RobloxSound:play(volume: number?, pitch: number?, _pan: number?): number
	local copy = self.template:Clone()
	copy.Volume = volume or 1
	copy.PlaybackSpeed = pitch or 1
	copy.Parent = self.folder
	copy.Ended:Once(function()
		copy:Destroy()
	end)
	-- a region's end may stop the copy without Ended: remove it once its piece has had time to play
	task.delay(self.length / math.max(copy.PlaybackSpeed, 0.05) + 0.5, function()
		if copy.Parent ~= nil then
			copy:Destroy()
		end
	end)
	copy:Play()
	self.lastId += 1
	self.playing[self.lastId] = copy
	-- forget instances that have ended
	for id, s in self.playing do
		if s.Parent == nil then
			self.playing[id] = nil
		end
	end
	return self.lastId
end

function RobloxSound:stop(soundId: number?)
	for id, s in self.playing do
		if soundId == nil or soundId == id then
			s:Destroy()
			self.playing[id] = nil
		end
	end
end

function RobloxSound:pause(_soundId: number?)
	for _, s in self.playing do
		if s.Parent ~= nil then
			s:Pause()
		end
	end
end

function RobloxSound:resume(_soundId: number?)
	for _, s in self.playing do
		if s.Parent ~= nil then
			s:Resume()
		end
	end
end

function RobloxSound:dispose()
	self:stop()
	self.template:Destroy()
end

-- ---------- Music ----------

local RobloxMusic = {}
RobloxMusic.__index = RobloxMusic

-- Watches for the end of the piece while it plays: the file goes on past it, so a Music that does
-- not loop is stopped there and its completion listener called (libGDX's onCompletion).
function RobloxMusic:watch()
	if self.watcher ~= nil then
		return
	end
	self.watcher = RunService.Heartbeat:Connect(function()
		local sound = self.sound
		if sound.Looped or sound.IsPaused then
			return
		end
		-- the region's end may stop the Sound itself; between play() and pause()/stop() that is the end
		if not sound.IsPlaying or sound.TimePosition >= self.start + self.length - END_SLACK then
			self:unwatch()
			sound:Stop()
			local listener = self.listener
			if listener ~= nil then
				listener(self)
			end
		end
	end)
end

function RobloxMusic:unwatch()
	if self.watcher ~= nil then
		self.watcher:Disconnect()
		self.watcher = nil
	end
end

function RobloxMusic:play()
	if self.sound.IsPaused then
		self.sound:Resume()
	elseif not self.sound.IsPlaying then
		self.sound:Play()
	end
	self:watch()
end

function RobloxMusic:pause()
	self:unwatch()
	self.sound:Pause()
end

function RobloxMusic:stop()
	self:unwatch()
	self.sound:Stop()
end

function RobloxMusic:isPlaying(): boolean
	return self.sound.IsPlaying
end

function RobloxMusic:setLooping(looping: boolean)
	self.sound.Looped = looping
end

function RobloxMusic:isLooping(): boolean
	return self.sound.Looped
end

function RobloxMusic:setVolume(volume: number)
	self.sound.Volume = volume
end

function RobloxMusic:getVolume(): number
	return self.sound.Volume
end

function RobloxMusic:setPan(_pan: number, volume: number)
	self.sound.Volume = volume
end

function RobloxMusic:setPosition(position: number)
	self.sound.TimePosition = self.start + math.clamp(position, 0, self.length)
end

function RobloxMusic:getPosition(): number
	return math.max(self.sound.TimePosition - self.start, 0)
end

function RobloxMusic:setOnCompletionListener(listener: any)
	self.listener = listener
end

function RobloxMusic:dispose()
	self:unwatch()
	self.sound:Destroy()
end

-- ---------- Gdx.audio ----------

-- new(parent): sounds are made under a folder in `parent` (SoundService on the client)
function Audio.new(parent: Instance): any
	local self = setmetatable({}, Audio)
	local folder = Instance.new("Folder")
	folder.Name = "GameAudio"
	folder.Parent = parent
	self.folder = folder
	return self
end

local function pieceOf(asset: string): Piece?
	local piece = Pieces[asset]
	if piece == nil or piece.id == "" then
		return nil
	end
	return piece
end

-- A Sound that plays only `piece` of its upload; Looped repeats the same piece.
local function newPieceSound(asset: string, piece: Piece, folder: Instance): Sound
	local sound = Instance.new("Sound")
	sound.Name = asset
	sound.SoundId = piece.id
	sound.PlaybackRegionsEnabled = true
	local region = NumberRange.new(piece.start, piece.start + piece.length)
	sound.PlaybackRegion = region
	sound.LoopRegion = region
	sound.Parent = folder
	return sound
end

function Audio:newSound(asset: string): any
	local piece = pieceOf(asset)
	if piece == nil then
		return J.GdxAudio.MockSound.new()
	end
	local template = newPieceSound(asset, piece, self.folder)
	return setmetatable(
		{ template = template, folder = self.folder, length = piece.length, playing = {}, lastId = 0 },
		RobloxSound
	)
end

function Audio:newMusic(asset: string): any
	local piece = pieceOf(asset)
	if piece == nil then
		return J.GdxAudio.MockMusic.new()
	end
	local sound = newPieceSound(asset, piece, self.folder)
	return setmetatable(
		{ sound = sound, start = piece.start, length = piece.length, listener = nil, watcher = nil },
		RobloxMusic
	)
end

return Audio
