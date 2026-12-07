--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/MobileInputAdapter.luau
	Responsibility:
		Clean standard-Roblox Mobile input adapter:
		- Humanoid:EquipTool for equipping tools by ToolType or slot index
		- Single-connection Tool.Activated tracking (bound/disconnected cleanly on equip/unequip/respawn)
		- Clean action dispatch (callback/BindableEvent/Tool:Activate/Humanoid.Jump)
		- Held-action registry with safe idempotent ReleaseAllHeldActions() running BEFORE teardown
		Uses only standard Roblox APIs; no input spoofing or third-party hooks.
]]

local Players = game:GetService("Players")

type ActionState = "Begin" | "End"

type ActionDispatcher = (actionKey: string, state: ActionState, meta: { [string]: any }?) -> ()

type HeldActionEntry = {
	Key: string,
	Kind: "Skill" | "Click" | "Jump",
	StartedAt: number,
	Meta: { [string]: any }?,
}

local MobileInputAdapter = {}

function MobileInputAdapter.Create(Core: any)
	local adapter = {}

	local heldActions: { [string]: HeldActionEntry } = {}
	local actionDispatchers: { ActionDispatcher } = {}
	local toolActivatedListeners: { (tool: Tool) -> () } = {}

	local activeTool: Tool? = nil
	local activeToolActivatedConn: RBXScriptConnection? = nil
	local charChildAddedConn: RBXScriptConnection? = nil
	local charChildRemovedConn: RBXScriptConnection? = nil
	local charAddedConn: RBXScriptConnection? = nil

	local initialized = false
	local cleanedUp = false

	local function getCharacter(): Model?
		local lp = Players.LocalPlayer
		return if lp then lp.Character else nil
	end

	local function getHumanoid(): Humanoid?
		local char = getCharacter()
		if not char then
			return nil
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		return hum
	end

	local function unbindActiveTool()
		if activeToolActivatedConn then
			Core.Disconnect(activeToolActivatedConn)
			activeToolActivatedConn = nil
		end
		activeTool = nil
	end

	local function bindActiveTool(tool: Tool)
		if cleanedUp or not tool then
			return
		end
		if activeTool == tool and activeToolActivatedConn and activeToolActivatedConn.Connected then
			return
		end
		unbindActiveTool()
		activeTool = tool
		activeToolActivatedConn = Core.Connect((tool :: any).Activated, function()
			if cleanedUp then
				return
			end
			for _, cb in ipairs(toolActivatedListeners) do
				Core.SafeCall("MobileInputAdapter.ToolActivated", cb, tool)
			end
		end)
	end

	local function unbindCharacterWatchers()
		unbindActiveTool()
		if charChildAddedConn then
			Core.Disconnect(charChildAddedConn)
			charChildAddedConn = nil
		end
		if charChildRemovedConn then
			Core.Disconnect(charChildRemovedConn)
			charChildRemovedConn = nil
		end
	end

	local function bindCharacterWatchers(char: Model)
		unbindCharacterWatchers()
		if cleanedUp then
			return
		end

		local currentTool = char:FindFirstChildOfClass("Tool")
		if currentTool then
			bindActiveTool(currentTool)
		end

		charChildAddedConn = Core.Connect(char.ChildAdded, function(child: Instance)
			if child:IsA("Tool") then
				bindActiveTool(child)
			end
		end)

		charChildRemovedConn = Core.Connect(char.ChildRemoved, function(child: Instance)
			if child == activeTool then
				unbindActiveTool()
			end
		end)
	end

	local function emitAction(actionKey: string, state: ActionState, meta: { [string]: any }?)
		local snapshot = table.clone(actionDispatchers)
		for _, dispatcher in ipairs(snapshot) do
			Core.SafeCall("MobileInputAdapter.Dispatch", dispatcher, actionKey, state, meta)
		end
	end

	function adapter.Init()
		if initialized or cleanedUp then
			return
		end
		initialized = true

		local lp = Players.LocalPlayer
		if lp then
			if lp.Character then
				bindCharacterWatchers(lp.Character)
			end
			charAddedConn = Core.Connect(lp.CharacterAdded, function(newChar: Model)
				adapter.ReleaseAllHeldActions()
				bindCharacterWatchers(newChar)
			end)
		end
	end

	function adapter.RegisterDispatcher(fn: ActionDispatcher): () -> ()
		table.insert(actionDispatchers, fn)
		return function()
			for i = #actionDispatchers, 1, -1 do
				if actionDispatchers[i] == fn then
					table.remove(actionDispatchers, i)
					return
				end
			end
		end
	end

	function adapter.OnToolActivated(fn: (tool: Tool) -> ()): () -> ()
		table.insert(toolActivatedListeners, fn)
		return function()
			for i = #toolActivatedListeners, 1, -1 do
				if toolActivatedListeners[i] == fn then
					table.remove(toolActivatedListeners, i)
					return
				end
			end
		end
	end

	function adapter.GetEquippedTool(): Tool?
		local char = getCharacter()
		if not char then
			return nil
		end
		return char:FindFirstChildOfClass("Tool")
	end

	function adapter.FindTool(toolTypeOrSlot: string): Tool?
		local lp = Players.LocalPlayer
		if not lp then
			return nil
		end
		local queryLower = string.lower(tostring(toolTypeOrSlot or ""))
		local slotIndex = tonumber(toolTypeOrSlot)

		local candidates: { Tool } = {}
		local char = lp.Character
		if char then
			for _, child in ipairs(char:GetChildren()) do
				if child:IsA("Tool") then
					table.insert(candidates, child)
				end
			end
		end
		local backpack = lp:FindFirstChildOfClass("Backpack")
		if backpack then
			for _, child in ipairs(backpack:GetChildren()) do
				if child:IsA("Tool") then
					table.insert(candidates, child)
				end
			end
		end

		if slotIndex and slotIndex >= 1 and slotIndex <= #candidates then
			return candidates[math.floor(slotIndex)]
		end

		for _, tool in ipairs(candidates) do
			local attrType = tool:GetAttribute("ToolType") or tool:GetAttribute("Category")
			if type(attrType) == "string" and string.lower(attrType) == queryLower then
				return tool
			end
			if string.find(string.lower(tool.Name), queryLower, 1, true) ~= nil then
				return tool
			end
		end

		return nil
	end

	function adapter.EquipTool(toolTypeOrSlot: string): boolean
		if cleanedUp then
			return false
		end
		local hum = getHumanoid()
		if not hum or hum.Health <= 0 then
			return false
		end
		local tool = adapter.FindTool(toolTypeOrSlot)
		if not tool then
			return false
		end
		local char = getCharacter()
		if char and tool.Parent == char then
			bindActiveTool(tool)
			return true
		end
		local ok = Core.SafeCall("MobileInputAdapter.EquipTool", function()
			hum:EquipTool(tool)
		end)
		if ok then
			bindActiveTool(tool)
		end
		return ok
	end

	function adapter.PressSkill(actionKey: string, meta: { [string]: any }?): boolean
		if cleanedUp or type(actionKey) ~= "string" or #actionKey == 0 then
			return false
		end
		local key = string.upper(actionKey)
		heldActions[key] = {
			Key = key,
			Kind = "Skill",
			StartedAt = os.clock(),
			Meta = meta,
		}
		emitAction(key, "Begin", meta)
		return true
	end

	function adapter.ReleaseSkill(actionKey: string): boolean
		if type(actionKey) ~= "string" or #actionKey == 0 then
			return false
		end
		local key = string.upper(actionKey)
		local entry = heldActions[key]
		heldActions[key] = nil
		emitAction(key, "End", if entry then entry.Meta else nil)
		return true
	end

	function adapter.TapSkill(actionKey: string, holdSec: number?, meta: { [string]: any }?): boolean
		if cleanedUp then
			return false
		end
		local duration = math.clamp(tonumber(holdSec) or 0.06, 0.02, 10.0)
		adapter.PressSkill(actionKey, meta)
		task.wait(duration)
		adapter.ReleaseSkill(actionKey)
		return true
	end

	function adapter.ActivatePrimary(meta: { [string]: any }?): boolean
		if cleanedUp then
			return false
		end
		-- Track M1 activation in heldActions BEFORE yielding (eliminates Phase 0.7 Scope 2.3 race)
		heldActions["M1"] = {
			Key = "M1",
			Kind = "Click",
			StartedAt = os.clock(),
			Meta = meta,
		}
		local equipped = adapter.GetEquippedTool()
		if equipped then
			Core.SafeCall("MobileInputAdapter.ToolActivate", function()
				equipped:Activate()
			end)
		end
		emitAction("M1", "Begin", meta)
		task.wait(0.03)
		if heldActions["M1"] ~= nil then
			heldActions["M1"] = nil
			emitAction("M1", "End", meta)
		end
		return true
	end

	function adapter.Jump(count: number?): boolean
		if cleanedUp then
			return false
		end
		local jumps = math.clamp(math.floor(tonumber(count) or 1), 1, 3)
		-- Track jump in heldActions BEFORE yielding (eliminates Phase 0.7 Scope 2.4 race)
		heldActions["JUMP"] = {
			Key = "JUMP",
			Kind = "Jump",
			StartedAt = os.clock(),
		}
		for i = 1, jumps do
			if cleanedUp then
				break
			end
			local hum = getHumanoid()
			if hum and hum.Health > 0 then
				hum.Jump = true
			end
			emitAction("JUMP", "Begin", { JumpIndex = i })
			if i < jumps then
				task.wait(0.18)
			end
		end
		if heldActions["JUMP"] ~= nil then
			heldActions["JUMP"] = nil
			emitAction("JUMP", "End", nil)
		end
		return true
	end

	function adapter.GetHeldActions(): { [string]: HeldActionEntry }
		return table.clone(heldActions)
	end

	function adapter.ReleaseAllHeldActions()
		-- Snapshot keys before mutating so concurrent release is always safe
		local snapshot: { HeldActionEntry } = {}
		for _, entry in pairs(heldActions) do
			table.insert(snapshot, entry)
		end
		table.clear(heldActions)

		for _, entry in ipairs(snapshot) do
			pcall(emitAction, entry.Key, "End" :: ActionState, entry.Meta)
		end
	end

	function adapter.Cleanup()
		if cleanedUp then
			return
		end
		-- CRITICAL Phase 0.7 RISK-01 ordering:
		-- 1) Release ALL held actions while dispatchers are still intact
		adapter.ReleaseAllHeldActions()
		-- 2) Mark cleaned up and tear down connections & registries
		cleanedUp = true
		unbindCharacterWatchers()
		if charAddedConn then
			Core.Disconnect(charAddedConn)
			charAddedConn = nil
		end
		table.clear(actionDispatchers)
		table.clear(toolActivatedListeners)
	end

	Core.OnCleanup(function()
		adapter.Cleanup()
	end)

	return adapter
end

return MobileInputAdapter
