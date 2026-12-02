-- The server: keeps the players' saves (docs/DECISIONS.md A1; issue #111). The game runs on the
-- client; its files reach the server through the SaveFiles RemoteFunction and are kept in a
-- DataStore by SaveService (one key per player per file group). Groups are written when the game
-- saves a game.dat, every minute while something changed, when a player leaves and when the
-- server shuts down. In Studio without API access the saves stay in memory and the log says so.
-- It also keeps the text of every language but English, and hands a client the one it reads
-- (MessageService, issue #143). And it grants the revives bought for Robux (ReviveService,
-- MarketplaceService.ProcessReceipt; docs/DECISIONS.md D9). And it keeps the black box, a record
-- of each visit (BlackBox; docs/DECISIONS.md A12).

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SaveService = require(script:WaitForChild("SaveService"))
local MessageService = require(script:WaitForChild("MessageService"))
local ReviveService = require(script:WaitForChild("ReviveService"))
local BlackBox = require(script:WaitForChild("BlackBox"))

local STORE_NAME = "RoguelikeSaves_v1"
local REVIVE_STORE_NAME = "RoguelikeRevives_v1"

local function log(line: string)
	print(line)
end

-- zstd through EncodingService when the engine has it, checked once with a round trip
local function zstdCodec(): any
	local ok, codec = pcall(function()
		local EncodingService = game:GetService("EncodingService") :: any
		local algorithm = (Enum :: any).CompressionAlgorithm.Zstd
		local c = {
			name = "zstd",
			compress = function(s: string): string
				return buffer.tostring(EncodingService:CompressBuffer(buffer.fromstring(s), algorithm, 9))
			end,
			decompress = function(s: string): string
				return buffer.tostring(EncodingService:DecompressBuffer(buffer.fromstring(s), algorithm))
			end,
		}
		assert(c.decompress(c.compress("RDS1 probe")) == "RDS1 probe", "zstd round trip")
		return c
	end)
	if not ok then
		log("[saves] no compression (" .. tostring(codec) .. "): groups are stored as they are")
		return nil
	end
	return codec
end

-- Studio only: with the workspace attribute StudioNoSaves the saves stay in memory, so a playtest
-- (screenshots, checks) starts as a new player and never touches the owner's real saves
local studioNoSaves = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("StudioNoSaves") == true
if studioNoSaves then
	log("[saves] StudioNoSaves: saves stay in memory")
end
local store = if studioNoSaves
	then nil
	else SaveService.openStore(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end, log)

local service = SaveService.new({
	store = store,
	codec = zstdCodec(),
	wait = function(s: number)
		task.wait(s)
	end,
	clock = os.clock,
	log = log,
})

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local saveFiles = Instance.new("RemoteFunction")
saveFiles.Name = "SaveFiles"
saveFiles.Parent = remotes
local messages = Instance.new("RemoteFunction")
messages.Name = "Messages"
messages.Parent = remotes
local revive = Instance.new("RemoteFunction")
revive.Name = "Revive"
revive.Parent = remotes
BlackBox.start(remotes)
remotes.Parent = ReplicatedStorage

-- the revive credits: one per purchase, granted once per receipt (ReviveService)
local revives = ReviveService.new({
	store = SaveService.openStore(function()
		return DataStoreService:GetDataStore(REVIVE_STORE_NAME)
	end, log),
	wait = function(s: number)
		task.wait(s)
	end,
	log = log,
})
revive.OnServerInvoke = function(player: Player, request: any): any
	return revives:handle(player.UserId, request)
end
MarketplaceService.ProcessReceipt = function(info: any): Enum.ProductPurchaseDecision
	if revives:processReceipt(info) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local languages = MessageService.new(ServerStorage:WaitForChild("Lang"))
messages.OnServerInvoke = function(_player: Player, request: any): any
	return languages:handle(request)
end

saveFiles.OnServerInvoke = function(player: Player, request: any): any
	return service:handle(player.UserId, request)
end

local function added(player: Player)
	service:load(player.UserId)
end

Players.PlayerAdded:Connect(added)
for _, player in Players:GetPlayers() do
	task.spawn(added, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	service:release(player.UserId)
	revives:forget(player.UserId)
end)

game:BindToClose(function()
	local pending = 0
	service:closeAll(function(f: () -> ())
		pending += 1
		task.spawn(function()
			f()
			pending -= 1
		end)
	end)
	while pending > 0 do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(1)
		service:tick()
	end
end)
