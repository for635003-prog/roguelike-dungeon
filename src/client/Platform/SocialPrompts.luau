-- Roguelike Dungeon: Roblox's own "add to favourites" and "allow notifications" prompts, asked at
-- moments in a player's first minutes (docs/DECISIONS.md D11). Not a port of the original. No
-- reward of any kind: Roblox's rules forbid paying for favourites.
--
-- - Favourites (AvatarEditorService.PromptSetFavorite with the place): once ever for the account
--   (the settings key roguelike_fav_asked), when the hero first stands on floor 2, or after
--   FAV_AFTER seconds of play in the dungeon if floor 1 takes longer.
-- - Notifications (ExperienceNotificationService.PromptOptIn): once a visit, when the hero first
--   stands on floor 3, or after OPTIN_AFTER seconds of play; Roblox shows it only to players 13+ who
--   have not turned notifications on and were not asked in the last 30 days (CanPromptOptInAsync).
--
-- A prompt waits for a calm moment: the dungeon on screen (GameScene), the hero alive, no window
-- open, the Roblox menu closed (the first player opened it on floor 2 and got the prompt over it,
-- issue #198), and at least GAP seconds after the other prompt, so the two never come together.
--
-- Everything Roblox is given to new(), so the module runs in Lune (tests/spec/social_prompts.spec):
--   aes         AvatarEditorService (PromptSetFavorite)
--   ens         ExperienceNotificationService (CanPromptOptInAsync, PromptOptIn)
--   placeId     game.PlaceId
--   itemType    Enum.AvatarItemType.Asset (a place is favourited as an asset)
--   settings    GameSettings (getBoolean, put): the game's settings file
--   state       () -> { scene: string, depth: number, alive: boolean, window: boolean, menu: boolean }
--   spawn       task.spawn (the Roblox calls yield)
--   event       (kind, detail) -> (), the black box's event log, optional
--   log         warn

local SocialPrompts = {}
SocialPrompts.__index = SocialPrompts

SocialPrompts.FAV_KEY = "roguelike_fav_asked"
-- seconds of play in the dungeon before a prompt comes anyway
SocialPrompts.FAV_AFTER = 5 * 60
SocialPrompts.OPTIN_AFTER = 9 * 60
-- floors whose first arrival asks
SocialPrompts.FAV_DEPTH = 2
SocialPrompts.OPTIN_DEPTH = 3
-- seconds between the two prompts, and of calm play on a floor before one
SocialPrompts.GAP = 90
SocialPrompts.SETTLE = 4

function SocialPrompts.new(opts: any): any
	local self = setmetatable({}, SocialPrompts)
	self.aes = opts.aes
	self.ens = opts.ens
	self.placeId = opts.placeId
	self.itemType = opts.itemType
	self.settings = opts.settings
	self.state = opts.state
	self.spawn = opts.spawn
	self.event = opts.event or function() end
	self.log = opts.log or print
	-- seconds of dungeon play this visit, the time the last prompt came (-inf: none yet)
	self.played = 0
	self.calm = 0
	self.lastPrompt = -math.huge
	self.optinAsked = false
	return self
end

function SocialPrompts:favAsked(): boolean
	return self.settings.getBoolean(SocialPrompts.FAV_KEY, false)
end

function SocialPrompts:askFavourite()
	self.settings.put(SocialPrompts.FAV_KEY, true)
	self.lastPrompt = self.played
	self.spawn(function()
		local ok, err = pcall(function()
			self.aes:PromptSetFavorite(self.placeId, self.itemType, true)
		end)
		if ok then
			self.event("prompt", "favourite")
		else
			self.log("[prompts] the favourite prompt could not open: " .. tostring(err))
		end
	end)
end

function SocialPrompts:askOptIn()
	self.optinAsked = true
	self.lastPrompt = self.played
	self.spawn(function()
		local ok, can = pcall(self.ens.CanPromptOptInAsync, self.ens)
		if not ok or can ~= true then
			return
		end
		if pcall(self.ens.PromptOptIn, self.ens) then
			self.event("prompt", "notifications")
		end
	end)
end

-- called every `dt` seconds
function SocialPrompts:tick(dt: number)
	local s = self.state()
	if s.scene ~= "GameScene" or not s.alive then
		self.calm = 0
		return
	end
	self.played += dt
	if s.window or s.menu then
		self.calm = 0
		return
	end
	self.calm += dt
	if self.calm < SocialPrompts.SETTLE or self.played - self.lastPrompt < SocialPrompts.GAP then
		return
	end
	if not self:favAsked() and (s.depth >= SocialPrompts.FAV_DEPTH or self.played >= SocialPrompts.FAV_AFTER) then
		self:askFavourite()
	elseif
		not self.optinAsked and (s.depth >= SocialPrompts.OPTIN_DEPTH or self.played >= SocialPrompts.OPTIN_AFTER)
	then
		self:askOptIn()
	end
end

return SocialPrompts
