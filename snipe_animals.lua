-- snipe for animals :: range kit v1.2.2
-- one file. uses the game's own remotes and shared modules for exact values.
-- hotkeys: RightShift = pause / resume, End = menu (on/off toggles + unload).
-- every boot step prints to the executor console - a silent start is never a guess.

local okExec, execName = pcall(function()
	return type(identifyexecutor) == "function" and (identifyexecutor() or "unknown") or "unknown"
end)
print("[range kit] boot v1.2.2 - executor: " .. tostring(okExec and execName or "identifyexecutor errored"))

-- single instance: re-executing stops any previous run cleanly
local RUN = {}
local running = true
if getgenv and type(getgenv().RANGE_KIT_CLEANUP) == "function" then
	pcall(getgenv().RANGE_KIT_CLEANUP)
end
if getgenv then
	getgenv().RANGE_KIT_RUN = RUN
end

local connections = {}
local function track(conn)
	if conn then
		connections[#connections + 1] = conn
	end
	return conn
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local StarterPlayer = game:GetService("StarterPlayer")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	warn("[range kit] STOPPED: no LocalPlayer - join Snipe For Animals first, then execute again")
	return
end

local gui -- main hud, declared here so the main loop's unload can destroy it

local bootGui = Instance.new("ScreenGui")
bootGui.Name = "RangeKitBoot"
bootGui.ResetOnSpawn = false
bootGui.IgnoreGuiInset = true
pcall(function() bootGui.Parent = game:GetService("CoreGui") end)
if bootGui.Parent == nil then
	pcall(function() bootGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end)
end

local bootLabel = Instance.new("TextLabel")
bootLabel.Size = UDim2.fromOffset(430, 26)
bootLabel.Position = UDim2.fromOffset(14, 14)
bootLabel.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
bootLabel.BackgroundTransparency = 0.15
bootLabel.BorderSizePixel = 0
bootLabel.Font = Enum.Font.Code
bootLabel.TextSize = 13
bootLabel.TextColor3 = Color3.fromRGB(232, 234, 240)
bootLabel.TextXAlignment = Enum.TextXAlignment.Left
bootLabel.Text = " range kit: waiting for game services..."
bootLabel.Parent = bootGui

local bootCorner = Instance.new("UICorner")
bootCorner.CornerRadius = UDim.new(0, 6)
bootCorner.Parent = bootLabel

local bootStroke = Instance.new("UIStroke")
bootStroke.Color = Color3.fromRGB(52, 58, 70)
bootStroke.Thickness = 1
bootStroke.Parent = bootLabel

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 120)
local Shared = Remotes and ReplicatedStorage:WaitForChild("Shared", 30)
if not Remotes or not Shared or not Shared:FindFirstChild("Herd") then
	local okPlace, placeId = pcall(function() return game.PlaceId end)
	bootLabel.Text = " range kit: this is not Snipe For Animals (placeId " .. tostring(placeId) .. ")"
	warn("[range kit] STOPPED: game services not found. placeId=" .. tostring(placeId))
	print("[range kit] join Snipe For Animals, wait for the map, then re-execute")
	task.delay(12, function()
		pcall(function() bootGui:Destroy() end)
	end)
	return
end
pcall(function() bootGui:Destroy() end)
print("[range kit] game services found - arming (placeId " .. tostring(game.PlaceId) .. ")")

local function withGameIdentity(fn)
	-- identity switch is best-effort: if the executor restricts it, require still runs plain
	local okPrev, prev = pcall(getthreadidentity)
	if okPrev and type(setthreadidentity) == "function" then
		local okSet = pcall(setthreadidentity, 2)
		if okSet then
			local results = { pcall(fn) }
			pcall(setthreadidentity, prev)
			return table.unpack(results)
		end
	end
	return pcall(fn)
end

local function req(path)
	local node = Shared
	for _, part in ipairs(path) do
		node = node:FindFirstChild(part)
		if not node then return nil end
	end
	local ok, module = withGameIdentity(function() return require(node) end)
	if ok then return module end
	return nil
end

local Herd = req({ "Herd" })
local Eggs = req({ "Eggs" })
local Pets = req({ "Pets" })
local Farm = req({ "Farm" })
local Quests = req({ "Quests" })
local GunShop = req({ "GunShop" })
local Creatures = req({ "Creatures" })
local ScopeReach = req({ "ScopeReach" })
local AfkStation = req({ "AfkStation" })
local WorldEvent = req({ "WorldEvent" })
local AnimalIndex = req({ "AnimalIndex" })
local Clock = req({ "Clock" })

local CFG = {
	paused = false,
	snipe = true,
	bestFirst = true,
	newFirst = true,
	minCash = 0,
	extraDelay = 0,
	humanize = true,
	trainBetween = true,
	master = true,
	tapX2 = true,
	equipBest = true,
	equipEvery = 25,
	autoSell = true,
	sellEvery = 45,
	upgrades = true,
	guns = true,
	claims = true,
	antiAfk = true,
	autoRejoin = false,
	keepRarities = {
		Secret = true, Ancient = true, Divine = true, Ethereal = true,
		Cosmic = true, Eternal = true, Infinite = true, Mystery = true,
	},
	keepSize = 1.5,
	lineDistance = 12,
	lookAgain = 1.0,
}

local LINE_DISTANCE = CFG.lineDistance
local AIM_MIN, AIM_MAX = 0.3, 1.1
local HERD_TTL = 2.5
local SKIP_TTL = 15

local state = {
	caught = 0,
	taps = 0,
	best = "none yet",
	bestCash = 0,
	status = "Idle",
	nextShot = 0,
	nextSell = 0,
	nextEquip = 0,
	nextShop = 0,
	nextOffline = 0,
	nextClaim = 0,
	lastMoney = 0,
	herds = {},
	skipped = {},
	animals = {},
	indexStages = {},
	openedAt = os.clock(),
	autoTraining = false,
}

local function log(text)
	state.status = text
end

local function getRoot()
	local character = LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function getAttribute(name)
	return LocalPlayer:GetAttribute(name) or 0
end

local function teleport(cframe)
	local root = getRoot()
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = cframe
	end
end

local function loadGameData()
	local ok, err = withGameIdentity(function()
		if AnimalIndex and AnimalIndex.stages then
			state.indexStages = AnimalIndex.stages()
		end
		if Creatures and Creatures.index then
			for _, entry in ipairs(Creatures.index()) do
				if not AnimalIndex or not AnimalIndex.hunted or AnimalIndex.hunted(entry) then
					local name = entry.name
					state.animals[name] = {
						label = entry.shown or name,
						stage = entry.stage,
						tier = Eggs and Eggs.tierOf and Eggs.tierOf(name) or "?",
						cash = Eggs and Eggs.petCash and Eggs.petCash(name) or 0,
						odds = Herd and Herd.catchOdds and Herd.catchOdds(name) or 0,
					}
				end
			end
		end
	end)
	if not ok then
		warn("[range kit] loadGameData failed: " .. tostring(err))
	end
	return ok
end

loadGameData()

local function leaveTraining()
	if not LocalPlayer:GetAttribute("AfkTraining") then
		return
	end
	pcall(function() Remotes.AfkLeave:FireServer() end)
	local deadline = os.clock() + 2
	while LocalPlayer:GetAttribute("AfkTraining") and os.clock() < deadline do
		task.wait()
	end
end

local function getStation()
	local folder = workspace:FindFirstChild("AfkStations")
	return folder and folder:FindFirstChild(tostring(LocalPlayer.UserId))
end

local function train()
	local station = getStation()
	local root = getRoot()
	if not station or not root or LocalPlayer:GetAttribute("AfkTraining") then
		return false
	end
	if (station:GetAttribute("Level") or 0) < 1 then
		pcall(function() Remotes.AfkUpgrade:FireServer() end)
		task.wait(1)
		return false
	end
	local origin = station:GetAttribute("Origin")
	if origin == nil then return false end
	state.autoTraining = true
	local spot = origin + Vector3.new(0, 3, 0)
	local spotPos = spot.Position or spot
	if (root.Position - spotPos).Magnitude < 10 then
		teleport(spot + Vector3.new(0, 0, 20))
		task.wait(0.5)
		if not running or not CFG.master or not CFG.trainBetween or CFG.paused then
			return false
		end
	end
	teleport(spot)
	task.wait(1.5)
	return true
end

local function standAtLine()
	local root = getRoot()
	if not root or not ScopeReach or not ScopeReach.lines then
		return false, false
	end
	local ok, line = pcall(function() return ScopeReach.lines()[1] end)
	if not ok or not line then
		return false, false
	end
	local okFacing, facing = pcall(function() return select(2, ScopeReach.lineOf(line)) end)
	if not okFacing or not facing then
		return false, false
	end
	local position = line.Position - facing * LINE_DISTANCE + Vector3.new(0, 3.5, 0)
	local offset = root.Position - position
	local moved = math.abs(offset.Z) > 2 or math.abs(offset.X) > 35 or math.abs(offset.Y) > 8
	if moved then
		leaveTraining()
		teleport(CFrame.lookAlong(position, facing))
		task.wait(0.5)
	end
	return true, moved
end

local function reachableStages()
	local list = {}
	local stagesFolder = workspace:FindFirstChild("Stages")
	if not stagesFolder or not ScopeReach then
		return list
	end
	local okEdge, edge = pcall(function()
		return ScopeReach.edge(ScopeReach.zoomOf(LocalPlayer))
	end)
	if not okEdge then edge = nil end
	for _, stage in ipairs(stagesFolder:GetChildren()) do
		local number = tonumber(stage.Name:match("^Stage(%d+)$"))
		local laneZ = stage:GetAttribute("LaneZ")
		local okOpen, isOpen = pcall(function() return ScopeReach.isOpen(stage) end)
		if number and laneZ and okOpen and isOpen and (not edge or laneZ - 36 < edge) then
			list[#list + 1] = number
		end
	end
	return list
end

local function refreshHerds(stages)
	local pending = 0
	for _, stage in ipairs(stages) do
		local cached = state.herds[stage]
		if not cached or os.clock() - cached.time > HERD_TTL then
			pending = pending + 1
			task.spawn(function()
				local ok, list = pcall(function()
					return Remotes.HerdList:InvokeServer(stage)
				end)
				state.herds[stage] = {
					time = os.clock(),
					list = ok and type(list) == "table" and list or {},
				}
				pending = pending - 1
			end)
		end
	end
	local deadline = os.clock() + 2
	while pending > 0 and os.clock() < deadline do
		task.wait()
	end
end

local function skipActive(id)
	local at = state.skipped[id]
	if not at then return false end
	if os.clock() - at > SKIP_TTL then
		state.skipped[id] = nil
		return false
	end
	return true
end

local function pickTarget()
	local stages = reachableStages()
	refreshHerds(stages)
	local unlocked = {}
	if AnimalIndex and AnimalIndex.unlocked then
		pcall(function() unlocked = AnimalIndex.unlocked(LocalPlayer) end)
	end
	local now = (Clock and Clock.now and Clock.now() or os.clock()) + 0.2
	local best, bestPriority, bestCash, bestOdds

	for _, stage in ipairs(stages) do
		local cached = state.herds[stage]
		for _, entry in ipairs(cached and cached.list or {}) do
			local info = state.animals[entry.Name]
			if info and not skipActive(entry.Id) and info.cash >= CFG.minCash then
				local okPose, pose = pcall(function() return Herd.pose(entry, now) end)
				if okPose and pose and pose.Position then
					local okX = math.abs(pose.Position.X) < (Herd.LeftX or math.huge)
					local okShot = false
					pcall(function() okShot = ScopeReach.canShoot(LocalPlayer, pose.Position.Z) end)
					if okX and okShot then
						local priority = 0
						if CFG.newFirst and unlocked[entry.Name] == nil then
							priority = priority + 1
						end
						local cash = CFG.bestFirst and info.cash or 0
						local odds = CFG.bestFirst and info.odds or 0
						local better = best == nil
							or priority > bestPriority
							or (priority == bestPriority and (cash > bestCash
								or (cash == bestCash and odds > bestOdds)))
						if better then
							best, bestPriority, bestCash, bestOdds = entry, priority, cash, odds
						end
					end
				end
			end
		end
	end
	return best
end

local pendingShot = nil

track(Remotes.HerdRefused.OnClientEvent:Connect(function(id, reason)
	if pendingShot and pendingShot.id == id then
		pendingShot.result = reason
	end
end))

local function onCatch(name, scale, mutation)
	local info = state.animals[name]
	local label = info and info.label or name
	if mutation then
		label = mutation .. " " .. label
	end
	state.caught = state.caught + 1
	local cash = info and info.cash or 0
	if cash > state.bestCash then
		state.bestCash = cash
		state.best = string.format("%s  $%s/s", label, tostring(math.floor(cash)))
	end
end

track(Remotes.HerdKill.OnClientEvent:Connect(function(id, userId, name, scale, mutation, mystery, _, dice, lucky, _, odds)
	local mine = userId == LocalPlayer.UserId
	scale = tonumber(scale) or 1
	mutation = type(mutation) == "string" and mutation or nil
	state.skipped[id] = os.clock()
	if pendingShot and pendingShot.id == id then
		pendingShot.kill = {
			scale = scale,
			mutation = mutation,
			mystery = mystery == true,
			dice = type(dice) == "table" and #dice or 0,
			lucky = lucky == true,
		}
		pendingShot.result = mine and "Caught" or "Gone"
	end
	if mine and state.animals[name] then
		onCatch(name, scale, mutation)
	end
end))

-- the game keeps a shot counter and a lucky toggle as upvalues of Client.Hunt.fire
local gameHunt = nil
local nextHuntSearch = 0

local function findHunt()
	if gameHunt then return true end
	if os.clock() < nextHuntSearch then return false end
	nextHuntSearch = os.clock() + 5
	if type(getgc) ~= "function" or type(islclosure) ~= "function" or type(isexecutorclosure) ~= "function" then
		return false
	end
	pcall(function()
		for _, object in ipairs(getgc()) do
			if type(object) == "function" and islclosure(object) and not isexecutorclosure(object) then
				local source = debug.info(object, "s")
				local name = debug.info(object, "n")
				if name == "fire" and source and source:match("Client%.Hunt$") then
					local upvalues = debug.getupvalues(object)
					for index, value in pairs(upvalues) do
						local counter = upvalues[index - 1]
						local switch = upvalues[index + 1]
						if typeof(value) == "Instance"
							and value.Name == "HerdShoot"
							and type(counter) == "number"
							and counter % 1 == 0
							and type(switch) == "table"
							and type(switch.isOn) == "function"
						then
							gameHunt = { fire = object, counterIndex = index - 1, switch = switch }
						end
					end
				end
			end
		end
	end)
	return gameHunt ~= nil
end

local function hitPoint(entry)
	if Herd and Herd.pose and state.lastPose then
		local p = state.lastPose.Position
		return p + Vector3.new((math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.2)
	end
	return Vector3.zero
end

local function shoot(entry, pose)
	local shot = { id = entry.Id }
	pendingShot = shot
	local lucky = false
	local count = nil
	if findHunt() then
		local okCount, current = pcall(debug.getupvalue, gameHunt.fire, gameHunt.counterIndex)
		if okCount and type(current) == "number" then
			count = current + 1
			pcall(debug.setupvalue, gameHunt.fire, gameHunt.counterIndex, count)
		end
		pcall(function() lucky = gameHunt.switch.isOn() == true end)
	end
	local point = pose and pose.Position or Vector3.zero
	if point ~= Vector3.zero then
		local jitter = Vector3.new((math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.2)
		pcall(function() Remotes.ShotFx:FireServer(point + jitter) end)
	end
	if count ~= nil then
		Remotes.HerdShoot:FireServer(entry.Id, lucky, count)
	else
		Remotes.HerdShoot:FireServer(entry.Id, false)
	end
	local deadline = os.clock() + 1.5
	while not shot.result and os.clock() < deadline do
		task.wait()
	end
	pendingShot = nil
	return shot.result, shot.kill
end

local function getCooldown(kill)
	if Herd and Herd.killLockFor and kill then
		local ok, seconds = pcall(Herd.killLockFor, false, kill.dice, kill.lucky, kill.scale, kill.mutation, kill.mystery)
		if ok and type(seconds) == "number" then
			return seconds + 0.3
		end
	end
	return ((Herd and Herd.KillLock) or 6) + 4
end

local lineMoves = 0

local function holdLine()
	local atLine = standAtLine()
	if not atLine then
		lineMoves = lineMoves + 1
		if lineMoves >= 3 then
			lineMoves = 0
			log("Paused: can't find the shooting line")
			state.nextShot = os.clock() + 30
		end
		return false
	end
	lineMoves = 0
	return true
end

local function snipe()
	if os.clock() < state.nextShot then
		if CFG.trainBetween then
			log("Training until the next shot")
			train()
		end
		return
	end
	if WorldEvent and WorldEvent.active and WorldEvent.active() then
		log("World event running - waiting")
		state.nextShot = os.clock() + 2
		return
	end
	if not holdLine() then
		return
	end
	local target = pickTarget()
	if not target then
		log("Waiting for an animal in range")
		state.nextShot = os.clock() + (CFG.trainBetween and 1.5 or CFG.lookAgain)
		if CFG.trainBetween then train() end
		return
	end

	local info = state.animals[target.Name]
	log("Sniping " .. (info and info.label or tostring(target.Name)))
	if CFG.humanize then
		task.wait(AIM_MIN + math.random() * (AIM_MAX - AIM_MIN))
	else
		task.wait(0.05)
	end
	if not running or not CFG.master or not CFG.snipe or CFG.paused then return end
	if not holdLine() then return end

	local okPose, pose = pcall(function()
		return Herd.pose(target, (Clock and Clock.now and Clock.now() or os.clock()) + 0.15)
	end)
	if not okPose or not pose or not pose.Position then
		state.skipped[target.Id] = os.clock()
		state.nextShot = os.clock() + 0.3
		return
	end

	local result, kill = shoot(target, pose)
	if result == "Caught" then
		state.nextShot = os.clock() + getCooldown(kill) + CFG.extraDelay
	elseif result == "Wait" or result == "Loading" or result == "Line" then
		state.nextShot = os.clock() + 0.8
	elseif result == "Event" then
		state.nextShot = os.clock() + 5
	else
		state.skipped[target.Id] = os.clock()
		state.nextShot = os.clock() + 0.3
	end
end

local function handleGuns()
	if not CFG.guns or os.clock() < state.nextShop then return false end
	if not GunShop or not GunShop.ById then return false end
	local okOwned, owned = pcall(function() return GunShop.owned(LocalPlayer) end)
	local okBest, current = pcall(function() return GunShop.best(LocalPlayer) end)
	if not okOwned or not okBest then return false end
	owned = owned or {}
	local money = getAttribute("Money")
	local pick
	for id, gun in pairs(GunShop.ById) do
		if not owned[id] and gun.Order > (current and current.Order or 0) and gun.Price > 0 then
			local okPrice, price = pcall(function() return GunShop.price(LocalPlayer, gun) end)
			if okPrice and price <= money and (not pick or gun.Order > pick.Order) then
				pick = gun
			end
		end
	end
	local remote, gunId
	if pick then
		remote, gunId = Remotes.GunShopBuy, pick.Id
	elseif CFG.equipBest and current and getAttribute("GunId") ~= current.Id then
		remote, gunId = Remotes.GunShopEquip, current.Id
	end
	if not remote then return false end

	state.nextShop = os.clock() + 10
	local pad = CollectionService:GetTagged("GunShopPad")[1]
	local root = getRoot()
	if not pad or not root then return false end
	leaveTraining()
	local home = root.CFrame
	teleport(CFrame.new(pad.Position + Vector3.new(12, 4, 0)))
	task.wait(0.8)
	pcall(function() remote:FireServer(gunId) end)
	task.wait(1)
	teleport(home)
	log(pick and ("Bought " .. tostring(gunId)) or ("Equipped " .. tostring(gunId)))
	return true
end

local function getQuestData()
	if not Quests then return nil end
	local raw = LocalPlayer:GetAttribute(Quests.Attribute)
	if type(raw) ~= "string" or raw == "" then return nil end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok and type(data) == "table" and type(data.Slots) == "table" then
		return data
	end
	return nil
end

local function claimBounties()
	local data = getQuestData()
	if not data then return end
	local done = 0
	for _, quest in ipairs(data.Slots) do
		if (tonumber(quest.Got) or 0) >= (tonumber(quest.Goal) or 1) then
			done = done + 1
		end
	end
	local reward = (data.Claimed or 0) + 1
	if reward <= done and (not Quests.Rewards or reward <= #Quests.Rewards) then
		pcall(function() Remotes.Bounty:FireServer("Reward", reward) end)
	end
end

local function claimIndexTrails()
	if not AnimalIndex or not AnimalIndex.unlocked then return end
	local okU, unlocked = pcall(function() return AnimalIndex.unlocked(LocalPlayer) end)
	local okC, claimed = pcall(function() return AnimalIndex.claimed(LocalPlayer) end)
	if not okU or not okC then return end
	unlocked = unlocked or {}
	claimed = claimed or {}
	local bestStage, bestPercent
	for _, stage in ipairs(state.indexStages) do
		if AnimalIndex.Trails and AnimalIndex.Trails[stage.Name]
			and AnimalIndex.complete and AnimalIndex.complete(stage, unlocked) then
			if claimed[stage.Name] then
				local okR, reward = pcall(function() return AnimalIndex.reward(stage) end)
				local percent = okR and reward and reward.Percent or 0
				if not bestPercent or percent > bestPercent then
					bestStage, bestPercent = stage.Name, percent
				end
			else
				pcall(function() Remotes.ClaimTrail:FireServer(stage.Name) end)
				task.wait(0.4)
			end
		end
	end
	if bestStage and LocalPlayer:GetAttribute(AnimalIndex.EquippedAttribute) ~= bestStage then
		pcall(function() Remotes.EquipTrail:FireServer(bestStage) end)
	end
end

local inventory = { Pets = {} }

track(Remotes.EggState.OnClientEvent:Connect(function(snapshot)
	if type(snapshot) == "table" and snapshot.Pets then
		inventory = snapshot
	end
end))

pcall(function() Remotes.EggAction:FireServer("Sync") end)

local function shouldSell(pet)
	local info = state.animals[pet.Animal]
	if not info or pet.Equipped or pet.Limited then return false end
	if CFG.keepRarities[info.tier] then return false end
	if pet.Mutation and CFG.keepRarities[pet.Mutation] then return false end
	if (tonumber(pet.Scale) or 1) >= CFG.keepSize then return false end
	return true
end

local selling = false

local function sellPets()
	if selling or not inventory.Pets then return 0 end
	selling = true
	if CFG.equipBest then
		pcall(function() Remotes.EggAction:FireServer("EquipBest") end)
		task.wait(0.8)
	end
	local ids = {}
	for _, pet in ipairs(inventory.Pets) do
		if shouldSell(pet) then
			ids[#ids + 1] = pet.Id
		end
	end
	local sold = 0
	for _, id in ipairs(ids) do
		if not running or not CFG.master or CFG.paused or not CFG.autoSell then break end
		pcall(function() Remotes.EggAction:FireServer("Sell", id) end)
		sold = sold + 1
		task.wait(0.3)
	end
	selling = false
	return sold
end

local function handleUpgrades()
	local money = getAttribute("Money")
	if Farm and Farm.plotOf and Farm.Prices then
		local okPlot, plot = pcall(function() return Farm.plotOf(LocalPlayer.UserId) end)
		if okPlot and plot then
			local level = plot:GetAttribute("Level") or 1
			local maxLevel = plot:GetAttribute("MaxLevel") or 1
			local price = level < maxLevel and Farm.Prices[level + 1]
			if price and money >= price then
				pcall(function() Remotes.FarmUpgrade:FireServer() end)
				task.wait(0.8)
			end
		end
	end
	local station = getStation()
	if station and AfkStation and AfkStation.after then
		local okNext, nextLevel = pcall(AfkStation.after, station:GetAttribute("Level") or 0)
		if okNext and nextLevel and nextLevel.Price and getAttribute("Money") >= nextLevel.Price then
			pcall(function() Remotes.AfkUpgrade:FireServer() end)
			task.wait(0.8)
		end
	end
end

-- 2x training boost: Snipe For Animals awards the 2x AFK boost via Remotes.AfkBoost:FireServer()
-- every ~2.55s while LocalPlayer:GetAttribute("AfkTraining") is true.
-- UI-button fallback stays ready only if a future update removes the AfkBoost remote.
local afkBoostRemote = Remotes:FindFirstChild("AfkBoost") or Remotes:WaitForChild("AfkBoost", 5)
print("[range kit] AfkBoost remote: " .. (afkBoostRemote and "ready" or "missing - using UI fallback"))

if afkBoostRemote then
	task.spawn(function()
		while running and (not getgenv or getgenv().RANGE_KIT_RUN == RUN) do
			if CFG.master and not CFG.paused and CFG.tapX2 and LocalPlayer:GetAttribute("AfkTraining") then
				local ok, err = pcall(function()
					afkBoostRemote:FireServer()
				end)
				if ok then
					state.taps = state.taps + 1
				else
					warn("[range kit] AfkBoost error: " .. tostring(err))
				end
			end
			task.wait(2.55)
		end
	end)
else
	local TAP_PATTERN = "tap|boost|x2|press|click|prompt"
	local lastTaps = {}

	local function ownGui(object)
		local node = object
		while node and node.Parent do
			node = node.Parent
		end
		local name = node and node.Name or ""
		return name == "RangeKit" or name == "RangeKitBoot"
	end

	local function visibleTree(object)
		local node = object
		while node do
			if node.Visible == false then
				return false
			end
			node = node.Parent
		end
		return true
	end

	local function findScreenGui(object)
		local node = object.Parent
		while node do
			if node:IsA("ScreenGui") then
				return node
			end
			node = node.Parent
		end
		return nil
	end

	local function tapBoost(object)
		if not running or not CFG.master or CFG.paused or not CFG.tapX2 or not LocalPlayer:GetAttribute("AfkTraining") then return end
		if ownGui(object) or not visibleTree(object) then return end
		local at = lastTaps[object]
		if at and os.clock() - at < 1.5 then return end
		lastTaps[object] = os.clock()
		task.delay(0.15 + math.random() * 0.45, function()
			if not running or not CFG.master or CFG.paused or not CFG.tapX2 or not LocalPlayer:GetAttribute("AfkTraining") then return end
			pcall(function()
				if type(firesignal) == "function" then
					pcall(firesignal, object.Activated)
					pcall(firesignal, object.MouseButton1Click)
				elseif object.Activated and object.Activated.Fire then
					pcall(function() object.Activated:Fire() end)
					pcall(function() object.MouseButton1Click:Fire() end)
				end
				local okService, virtualUser = pcall(function()
					return game:GetService("VirtualUser")
				end)
				if okService and virtualUser and virtualUser.ClickButton1 then
					local insetTop = Vector2.zero
					pcall(function()
						local guiService = game:GetService("GuiService")
						if guiService and guiService.GetGuiInset then
							local top = guiService:GetGuiInset()
							insetTop = top or Vector2.zero
						end
					end)
					local screenPos = object.AbsolutePosition + object.AbsoluteSize / 2
					local screenGui = findScreenGui(object)
					if screenGui and screenGui.IgnoreGuiInset ~= true then
						screenPos = screenPos + insetTop
					end
					pcall(function() virtualUser:ClickButton1(screenPos) end)
				end
			end)
			state.taps = state.taps + 1
		end)
	end

	local function watchTap(object)
		if not object or type(object.IsA) ~= "function" then return end
		local ok, isButton = pcall(function()
			return object:IsA("TextButton") or object:IsA("ImageButton")
		end)
		if not ok or not isButton then return end
		local okLabel, labelText = pcall(function()
			return ((object.Name or "") .. " " .. (object.Parent and object.Parent.Name or "")):lower()
		end)
		if okLabel and labelText and labelText:match(TAP_PATTERN) then
			tapBoost(object)
		end
	end

	LocalPlayer:WaitForChild("PlayerGui")
	pcall(function()
		track(LocalPlayer.PlayerGui.DescendantAdded:Connect(watchTap))
	end)
	task.spawn(function()
		while running and (not getgenv or getgenv().RANGE_KIT_RUN == RUN) do
			if CFG.master and not CFG.paused and CFG.tapX2 and LocalPlayer:GetAttribute("AfkTraining") then
				pcall(function()
					for _, object in ipairs(LocalPlayer.PlayerGui:GetDescendants()) do
						watchTap(object)
					end
				end)
				for key, when in pairs(lastTaps) do
					if os.clock() - when > 30 then
						lastTaps[key] = nil
					end
				end
			end
			task.wait(0.6)
		end
	end)
end

track(LocalPlayer.Idled:Connect(function()
	if CFG.master and not CFG.paused and CFG.antiAfk then
		pcall(function() VirtualUser:CaptureController() end)
		pcall(function() VirtualUser:ClickButton2(Vector2.new(0, 0)) end)
	end
end))

local function claimOnce()
	if not CFG.claims then return end
	if os.clock() >= state.nextOffline then
		state.nextOffline = os.clock() + 60
		pcall(function() Remotes.OfflineEarnings:FireServer("claim") end)
	end
	if os.clock() >= state.nextClaim then
		state.nextClaim = os.clock() + 5
		pcall(claimBounties)
		pcall(claimIndexTrails)
	end
end

local function loop()
	if not CFG.master then
		if state.autoTraining then
			state.autoTraining = false
			task.spawn(leaveTraining)
		end
		log("KIT OFF - press End for menu")
		return
	end
	if CFG.paused then
		log("Paused")
		return
	end
	if not CFG.snipe and not CFG.trainBetween and state.autoTraining then
		state.autoTraining = false
		task.spawn(leaveTraining)
	end
	if not getRoot() then
		log("Waiting for character")
		return
	end
	if handleGuns() then return end
	if CFG.upgrades and os.clock() >= (state.nextUpgrade or 0) then
		state.nextUpgrade = os.clock() + 2
		pcall(handleUpgrades)
	end
	claimOnce()
	if CFG.equipBest and os.clock() >= state.nextEquip then
		state.nextEquip = os.clock() + CFG.equipEvery
		pcall(function() Remotes.EggAction:FireServer("EquipBest") end)
	end
	if CFG.autoSell and os.clock() >= state.nextSell then
		state.nextSell = os.clock() + CFG.sellEvery
		task.spawn(function()
			local sold = sellPets()
			if sold > 0 then
				state.status = "Sold " .. sold .. " animals"
			end
		end)
	end
	if CFG.snipe then
		snipe()
	elseif CFG.trainBetween then
		log("Training")
		train()
	end
end

task.spawn(function()
	pcall(function() Remotes.FreeChestClaim:FireServer() end)
	pcall(function() Remotes.EggAction:FireServer("Sync") end)
	while running and (not getgenv or getgenv().RANGE_KIT_RUN == RUN) do
		local ok, err = pcall(loop)
		if not ok then
			log("step error: " .. tostring(err))
		end
		task.wait(0.15)
	end
	for _, conn in ipairs(connections) do
		pcall(function() conn:Disconnect() end)
	end
	pcall(function() gui:Destroy() end)
	print("[range kit] unloaded - loop stopped")
end)

if CFG.autoRejoin then
	task.spawn(function()
		while running and (not getgenv or getgenv().RANGE_KIT_RUN == RUN) do
			task.wait(5)
			if not Players.LocalPlayer then
				pcall(function() TeleportService:Teleport(game.PlaceId) end)
				break
			end
		end
	end)
end

-- hud
print("[range kit] building HUD")
gui = Instance.new("ScreenGui")
gui.Name = "RangeKit"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
pcall(function() gui.DisplayOrder = 50 end)
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if gui.Parent == nil then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(416, 114)
panel.Position = UDim2.new(0, 14, 0, 14)
panel.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(52, 58, 70)
stroke.Thickness = 1
stroke.Parent = panel

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -20, 1, -14)
label.Position = UDim2.fromOffset(12, 7)
label.BackgroundTransparency = 1
label.Font = Enum.Font.Code
label.TextSize = 13
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.TextColor3 = Color3.fromRGB(232, 234, 240)
label.Text = "range kit"
label.Parent = panel

local function refreshHud()
	local perHour = math.floor(state.caught * 3600 / math.max(os.clock() - state.openedAt, 30))
	local money = getAttribute("Money")
	label.Text = string.format(
		"RANGE KIT v1.2.2  |  %s\n%s\ncaught:%d (%d/h)  2x:%d  best:%s\nmoney:%s  next:%.1fs  End menu  RShift pause",
		not CFG.master and "KIT OFF" or (CFG.paused and "PAUSED" or "LIVE"),
		state.status,
		state.caught,
		perHour,
		state.taps,
		state.best,
		tostring(money),
		math.max(state.nextShot - os.clock(), 0)
	)
end

task.spawn(function()
	while running and (not getgenv or getgenv().RANGE_KIT_RUN == RUN) do
		pcall(refreshHud)
		task.wait(0.25)
	end
end)

-- menu (End opens / closes). pcall-wrapped: menu failure must not kill the kit.
print("[range kit] building menu")
local menuOk, menuErr = pcall(function()
local menuFrame = Instance.new("Frame")
menuFrame.Name = "RangeKitMenu"
menuFrame.Size = UDim2.fromOffset(260, 392)
menuFrame.Position = UDim2.fromOffset(14, 150)
menuFrame.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
menuFrame.BackgroundTransparency = 0.08
menuFrame.BorderSizePixel = 0
menuFrame.Visible = false
menuFrame.Parent = gui

local menuCorner = Instance.new("UICorner")
menuCorner.CornerRadius = UDim.new(0, 8)
menuCorner.Parent = menuFrame

local menuStroke = Instance.new("UIStroke")
menuStroke.Color = Color3.fromRGB(52, 58, 70)
menuStroke.Thickness = 1
menuStroke.Parent = menuFrame

local menuTitle = Instance.new("TextLabel")
menuTitle.Name = "RangeKitMenuTitle"
menuTitle.Size = UDim2.new(1, 0, 0, 34)
menuTitle.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
menuTitle.Text = "  RANGE KIT v1.2.2   (End closes)"
menuTitle.TextXAlignment = Enum.TextXAlignment.Left
menuTitle.Font = Enum.Font.Code
menuTitle.TextSize = 13
menuTitle.TextColor3 = Color3.fromRGB(232, 234, 240)
menuTitle.Parent = menuFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 8)
titleCorner.Parent = menuTitle

local menuRowY = 40
local menuRefresh = {}

local function menuToggle(name, labelText, getState, setState)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, -16, 0, 30)
	button.Position = UDim2.fromOffset(8, menuRowY)
	button.BackgroundColor3 = Color3.fromRGB(34, 36, 44)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.Code
	button.TextSize = 13
	button.TextXAlignment = Enum.TextXAlignment.Left
	button.TextColor3 = Color3.fromRGB(220, 222, 228)
	button.Text = ""
	button.Parent = menuFrame

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 6)
	buttonCorner.Parent = button

	local function refresh()
		local on = false
		pcall(function() on = getState() == true end)
		button.BackgroundColor3 = on and Color3.fromRGB(26, 46, 36) or Color3.fromRGB(34, 36, 44)
		button.Text = (on and " [ON]  " or " [OFF]  ") .. labelText
		button.TextColor3 = on and Color3.fromRGB(130, 235, 170) or Color3.fromRGB(190, 190, 196)
	end

	button.MouseButton1Click:Connect(function()
		pcall(function() setState(not (getState() == true)) end)
		for _, fn in ipairs(menuRefresh) do
			pcall(fn)
		end
	end)
	menuRefresh[#menuRefresh + 1] = refresh
	menuRowY = menuRowY + 34
	refresh()
end

menuToggle("RangeKitToggleMaster", "KIT (master)", function() return CFG.master end, function(v)
	CFG.master = v
	if not v and state.autoTraining then
		state.autoTraining = false
		task.spawn(leaveTraining)
	end
end)
menuToggle("RangeKitToggleSnipe", "Auto snipe", function() return CFG.snipe end, function(v) CFG.snipe = v end)
menuToggle("RangeKitToggleTrain", "Auto train", function() return CFG.trainBetween end, function(v)
	CFG.trainBetween = v
	if not v and state.autoTraining then
		state.autoTraining = false
		task.spawn(leaveTraining)
	end
end)
menuToggle("RangeKitToggleTap", "Auto 2x boost", function() return CFG.tapX2 end, function(v) CFG.tapX2 = v end)
menuToggle("RangeKitToggleEquip", "Auto equip best", function() return CFG.equipBest end, function(v) CFG.equipBest = v end)
menuToggle("RangeKitToggleSell", "Auto sell pets", function() return CFG.autoSell end, function(v) CFG.autoSell = v end)
menuToggle("RangeKitToggleShop", "Shop + upgrades", function() return CFG.guns and CFG.upgrades end, function(v)
	CFG.guns = v
	CFG.upgrades = v
end)
menuToggle("RangeKitToggleClaims", "Auto claims", function() return CFG.claims end, function(v) CFG.claims = v end)
menuToggle("RangeKitToggleAfk", "Anti-AFK", function() return CFG.antiAfk end, function(v) CFG.antiAfk = v end)

local unloadButton = Instance.new("TextButton")
unloadButton.Name = "RangeKitUnload"
unloadButton.Size = UDim2.new(1, -16, 0, 30)
unloadButton.Position = UDim2.fromOffset(8, menuRowY + 4)
unloadButton.BackgroundColor3 = Color3.fromRGB(64, 30, 34)
unloadButton.BorderSizePixel = 0
unloadButton.Font = Enum.Font.Code
unloadButton.TextSize = 13
unloadButton.TextColor3 = Color3.fromRGB(240, 160, 160)
unloadButton.Text = "  UNLOAD KIT"
unloadButton.Parent = menuFrame

local unloadCorner = Instance.new("UICorner")
unloadCorner.CornerRadius = UDim.new(0, 6)
unloadCorner.Parent = unloadButton

unloadButton.MouseButton1Click:Connect(function()
	running = false
	if getgenv then
		getgenv().RANGE_KIT_RUN = nil
	end
	pcall(function() gui:Destroy() end)
	pcall(function() bootGui:Destroy() end)
	print("[range kit] unload requested - stopping")
end)

local dragging = false
local dragStart
local startPos
menuTitle.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragStart = input.Position
		startPos = menuFrame.Position
	end
end)
if UserInputService.InputChanged then
	track(UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			menuFrame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end))
end
if UserInputService.InputEnded then
	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end))
end

track(UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		CFG.paused = not CFG.paused
	elseif input.KeyCode == Enum.KeyCode.End then
		menuFrame.Visible = not menuFrame.Visible
		if menuFrame.Visible then
			for _, fn in ipairs(menuRefresh) do
				pcall(fn)
			end
		end
	end
end))
end)
if not menuOk then
	warn("[range kit] menu failed - kit still runs: " .. tostring(menuErr))
end

if getgenv then
	getgenv().RANGE_KIT_CLEANUP = function()
		running = false
		if getgenv then
			getgenv().RANGE_KIT_RUN = nil
		end
	end
end

print("range kit armed - snipe:" .. tostring(CFG.snipe) .. " train:" .. tostring(CFG.trainBetween))

