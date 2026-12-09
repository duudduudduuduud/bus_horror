--!strict
-- Authoritative server economy and penalty service.
-- Owns idempotent rewards and active-driving exit penalties (cash deduction + dropping materials/accessories/items).

export type EconomyServiceDeps = {
	RunService: any,
	GameConfig: any,
	Validate: any,
	clockFn: (() -> number)?,
}

local function resolveCore(runSvc: any): any
	if runSvc ~= nil and typeof(runSvc.getCore) == "function" then
		local core = runSvc:getCore()
		if core ~= nil then
			return core
		end
	end
	return runSvc
end

local EconomyService = {}

function EconomyService.new(deps: EconomyServiceDeps)
	local GameConfig = deps.GameConfig
	local Validate = deps.Validate
	local nowFn = deps.clockFn or os.clock
	local runSvcRef = deps.RunService

	local lastPenaltyAt: { [number]: number } = {}
	local destroyed = false

	local instance = {}

	local function getRunCore(): any
		return resolveCore(runSvcRef)
	end

	function instance.grantReward(
		_self: any,
		userId: number,
		token: string,
		cashDelta: number,
		lootAdditions: { { category: string, id: string } }?
	): (boolean, string?)
		if destroyed then
			return false, "service destroyed"
		end
		if Validate.string(token, 1, 64) == nil then
			return false, "invalid reward token"
		end
		local cleanCash = Validate.number(cashDelta, 0, 1000000)
		if cleanCash == nil then
			return false, "invalid cash delta"
		end

		local runCore = getRunCore()
		if runCore == nil then
			return false, "RunService unavailable"
		end
		local state = runCore:getServerState(userId)
		if state == nil then
			return false, "run state not found"
		end

		if state.rewardLedger[token] == true then
			return false, "reward already claimed"
		end
		state.rewardLedger[token] = true
		state.onboardCash += cleanCash

		if lootAdditions ~= nil then
			for _, entry in lootAdditions do
				local cat = entry.category
				if state.lootBag[cat] ~= nil and Validate.string(entry.id, 1, 64) ~= nil then
					table.insert(state.lootBag[cat], entry.id)
				end
			end
		end

		runCore:notifyStateChanged(userId, nil)
		return true, nil
	end

	function instance.applyExitPenalty(
		_self: any,
		userId: number,
		reason: string?,
		rngFn: ((min: number, max: number) -> number)?
	)
		local runCore = getRunCore()
		if destroyed or runCore == nil then
			return {
				applied = false,
				cashDeducted = 0,
				remainingCash = 0,
				droppedLoot = {},
				reason = "service unavailable",
			}
		end

		local state = runCore:getServerState(userId)
		if state == nil then
			return {
				applied = false,
				cashDeducted = 0,
				remainingCash = 0,
				droppedLoot = {},
				reason = "run state not found",
			}
		end

		local now = nowFn()
		local cooldown = GameConfig.PENALTY.ExitPenaltyCooldownSeconds
		if lastPenaltyAt[userId] ~= nil and (now - lastPenaltyAt[userId]) < cooldown then
			return {
				applied = false,
				cashDeducted = 0,
				remainingCash = state.onboardCash,
				droppedLoot = {},
				reason = "exit penalty cooldown active",
			}
		end
		lastPenaltyAt[userId] = now

		local rollInt = rngFn
			or function(minVal: number, maxVal: number): number
				return math.random(minVal, maxVal)
			end

		-- Cash penalty: deduct 20% of onboard cash (at least 1 when onboardCash > 0)
		local cashDeducted = 0
		if state.onboardCash > 0 then
			local rawCut = math.floor(state.onboardCash * GameConfig.PENALTY.ExitCashPenaltyRatio + 0.5)
			cashDeducted = math.clamp(math.max(1, rawCut), 1, state.onboardCash)
			state.onboardCash -= cashDeducted
		end

		-- Collect available loot across materials / accessories / items and drop 1..2 items
		local pool: { { category: string, index: number, id: string } } = {}
		for _, category in GameConfig.PENALTY.LootCategories do
			local list = state.lootBag[category]
			if list ~= nil then
				for i, itemId in list do
					table.insert(pool, { category = category, index = i, id = itemId })
				end
			end
		end

		local droppedLoot: { { category: string, id: string } } = {}
		if #pool > 0 then
			local targetDrops =
				math.clamp(rollInt(GameConfig.PENALTY.ExitLootDropMin, GameConfig.PENALTY.ExitLootDropMax), 1, #pool)
			for _ = 1, targetDrops do
				local pickIdx = math.clamp(rollInt(1, #pool), 1, #pool)
				local chosen = table.remove(pool, pickIdx)
				if chosen ~= nil then
					local list = state.lootBag[chosen.category]
					for idx, idVal in list do
						if idVal == chosen.id then
							table.remove(list, idx)
							break
						end
					end
					table.insert(droppedLoot, {
						category = chosen.category,
						id = chosen.id,
					})
				end
			end
		end

		local summary = string.format(
			"%s (-%d cash, -%d loot)",
			reason or "Active-driving exit violation",
			cashDeducted,
			#droppedLoot
		)
		state.lastPenaltySummary = summary
		runCore:notifyStateChanged(userId, summary)

		return {
			applied = true,
			cashDeducted = cashDeducted,
			remainingCash = state.onboardCash,
			droppedLoot = droppedLoot,
			reason = summary,
		}
	end

	function instance.clearPlayer(_self: any, userId: number)
		lastPenaltyAt[userId] = nil
	end

	function instance.destroy(_self: any)
		destroyed = true
		table.clear(lastPenaltyAt)
	end

	return instance
end

-- Roblox Server singleton wrapper for Bootstrap discovery (`init` -> `start`).
local singletonDeps: EconomyServiceDeps? = nil
local coreInstance: any = nil

function EconomyService:init(deps: any?)
	local resolved: EconomyServiceDeps
	if deps ~= nil and deps.GameConfig ~= nil and deps.Validate ~= nil then
		local runSvc = if deps.services ~= nil and deps.services.RunService ~= nil
			then deps.services.RunService
			else deps.RunService
		resolved = {
			RunService = runSvc,
			GameConfig = deps.GameConfig,
			Validate = deps.Validate,
		}
	else
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
		local servicesFolder = script.Parent
		resolved = {
			RunService = (require :: any)(servicesFolder:WaitForChild("RunService")),
			GameConfig = (require :: any)(sharedFolder:WaitForChild("Config"):WaitForChild("GameConfig")),
			Validate = (require :: any)(sharedFolder:WaitForChild("Util"):WaitForChild("Validate")),
		}
	end
	singletonDeps = resolved
	coreInstance = EconomyService.new(resolved)
end

function EconomyService:start()
	assert(coreInstance ~= nil and singletonDeps ~= nil, "EconomyService:init() must run before :start()")
	local runCore = resolveCore(singletonDeps.RunService)
	if runCore ~= nil and typeof(runCore.setPenaltyHandler) == "function" then
		runCore:setPenaltyHandler(coreInstance)
	end
end

function EconomyService:getCore(): any
	return coreInstance
end

function EconomyService:teardown()
	if coreInstance ~= nil then
		coreInstance:destroy()
		coreInstance = nil
	end
end

return EconomyService
