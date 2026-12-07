--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/ComboRunner.luau
	Responsibility:
		Clean Mobile combo executor consuming SharedCore/ComboSequence and
		MobilePlatform/MobileInputAdapter.
		- Strict activeComboThread cancellation (status ~= "dead" guard)
		- CharacterAdded respawn reset
		- Pluggable cooldown check interface
		- Zero dependency on Aimbot or desktop input adapters
		- Idempotent Init & Cleanup
]]

local Players = game:GetService("Players")

type RunnerStatus = {
	Running: boolean,
	CurrentStepIndex: number,
	TotalSteps: number,
	CurrentStepLabel: string,
	LastRunClock: number,
}

type CooldownChecker = (toolType: string?, skillKey: string) -> boolean

local ComboRunner = {}

function ComboRunner.Create(Core: any, ComboSequence: any, ConfigStore: any, InputAdapter: any)
	local runner = {}

	local activeComboThread: thread? = nil
	local isRunning = false
	local currentStepIndex = 0
	local totalSteps = 0
	local currentStepLabel = "Idle"
	local lastRunClock = 0

	local cooldownChecker: CooldownChecker? = nil
	local statusListeners: { (status: RunnerStatus) -> () } = {}
	local charAddedConn: RBXScriptConnection? = nil

	local initialized = false
	local cleanedUp = false

	local function emitStatus()
		local status: RunnerStatus = {
			Running = isRunning,
			CurrentStepIndex = currentStepIndex,
			TotalSteps = totalSteps,
			CurrentStepLabel = currentStepLabel,
			LastRunClock = lastRunClock,
		}
		for _, cb in ipairs(statusListeners) do
			Core.SafeCall("ComboRunner.StatusListener", cb, status)
		end
	end

	local function cancelActiveThread()
		local thr = activeComboThread
		activeComboThread = nil
		if thr and thr ~= coroutine.running() and coroutine.status(thr) ~= "dead" then
			pcall(task.cancel, thr)
		end
	end

	function runner.Stop(reason: string?)
		cancelActiveThread()
		if InputAdapter and type(InputAdapter.ReleaseAllHeldActions) == "function" then
			pcall(InputAdapter.ReleaseAllHeldActions)
		end
		isRunning = false
		currentStepIndex = 0
		currentStepLabel = reason or "Idle"
		emitStatus()
	end

	function runner.IsRunning(): boolean
		return isRunning
	end

	function runner.GetStatus(): RunnerStatus
		return {
			Running = isRunning,
			CurrentStepIndex = currentStepIndex,
			TotalSteps = totalSteps,
			CurrentStepLabel = currentStepLabel,
			LastRunClock = lastRunClock,
		}
	end

	function runner.SetCooldownChecker(fn: CooldownChecker?)
		cooldownChecker = fn
	end

	function runner.OnStatusChanged(fn: (status: RunnerStatus) -> ()): () -> ()
		table.insert(statusListeners, fn)
		return function()
			for i = #statusListeners, 1, -1 do
				if statusListeners[i] == fn then
					table.remove(statusListeners, i)
					return
				end
			end
		end
	end

	local function isSkillReady(toolType: string?, skillKey: string): boolean
		if not cooldownChecker then
			return true
		end
		local ok, ready = pcall(cooldownChecker, toolType, skillKey)
		if ok and type(ready) == "boolean" then
			return ready
		end
		return true
	end

	local function executeSingleStep(step: any, autoEquip: boolean, equipDelay: number)
		if cleanedUp then
			return
		end
		if step.Kind == "Slot" then
			InputAdapter.EquipTool(step.Key)
			task.wait(equipDelay)
			return
		end

		if step.Jumps and step.Jumps > 0 then
			InputAdapter.Jump(step.Jumps)
		end

		if step.RaceV3 then
			InputAdapter.TapSkill("T", 0.04, { Extra = "RaceV3" })
		end
		if step.SoruAim then
			InputAdapter.TapSkill("R", 0.04, { Extra = "Soru" })
		end

		local targetTool = step.ToolType
		local targetKey = step.Key
		if not isSkillReady(targetTool, targetKey) and type(step.Backup) == "string" and step.Backup ~= "Không Có" then
			local bTool, bKey = string.match(step.Backup, "^([^:]+):([A-Za-z0-9]+)$")
			if bTool and bKey then
				targetTool = bTool
				targetKey = string.upper(bKey)
			end
		end

		if autoEquip and not step.NoToolRequired and type(targetTool) == "string" and #targetTool > 0 then
			local equipped = InputAdapter.EquipTool(targetTool)
			if equipped and equipDelay > 0 then
				task.wait(equipDelay)
			end
		end

		if step.IsClick or targetKey == "M1" then
			InputAdapter.ActivatePrimary({ ToolType = targetTool })
		elseif (step.HoldDuration or 0) > 0 then
			InputAdapter.PressSkill(targetKey, { ToolType = targetTool, Mode = "HOLD" })
			local elapsed = 0
			local targetHold = math.clamp(step.HoldDuration, 0.05, 10.0)
			while elapsed < targetHold and not cleanedUp and isRunning do
				local dt = math.min(0.03, targetHold - elapsed)
				task.wait(dt)
				elapsed += dt
			end
			InputAdapter.ReleaseSkill(targetKey)
		else
			InputAdapter.TapSkill(targetKey, 0.06, { ToolType = targetTool, Mode = "TAP" })
		end

		if step.M1 then
			InputAdapter.ActivatePrimary({ ToolType = targetTool, Extra = "BlockM1" })
		end
	end

	function runner.RunSteps(steps: { any }): (boolean, string?)
		if cleanedUp then
			return false, "Runner is disposed"
		end
		local okVal, errVal = ComboSequence.ValidateSteps(steps)
		if not okVal then
			return false, errVal
		end

		if isRunning then
			runner.Stop("Restarting")
		end

		local cfg = ConfigStore.GetSection("autocombo")
		local defaultStepDelay = math.clamp(tonumber(cfg.StepDelay) or 0.12, 0.02, 4.0)
		local equipDelay = math.clamp(tonumber(cfg.EquipDelay) or 0.08, 0.0, 1.0)
		local autoEquip = cfg.AutoEquip ~= false
		local loopEnabled = cfg.LoopEnabled == true

		isRunning = true
		totalSteps = #steps
		currentStepIndex = 0
		lastRunClock = os.clock()
		currentStepLabel = "Starting"
		emitStatus()

		activeComboThread = Core.SpawnTask(function()
			repeat
				for idx, step in ipairs(steps) do
					if cleanedUp or not isRunning then
						break
					end
					currentStepIndex = idx
					currentStepLabel = tostring(step.Label or step.Key)
					emitStatus()

					executeSingleStep(step, autoEquip, equipDelay)

					if cleanedUp or not isRunning then
						break
					end
					local waitAfter = tonumber(step.DelayAfter) or defaultStepDelay
					if waitAfter > 0 then
						task.wait(math.clamp(waitAfter, 0.02, 4.0))
					end
				end
			until not loopEnabled or cleanedUp or not isRunning

			if InputAdapter and type(InputAdapter.ReleaseAllHeldActions) == "function" then
				pcall(InputAdapter.ReleaseAllHeldActions)
			end
			activeComboThread = nil
			isRunning = false
			currentStepIndex = 0
			currentStepLabel = "Ready"
			emitStatus()
		end)

		return true, nil
	end

	function runner.RunSequence(seqText: string?): (boolean, string?)
		local cfg = ConfigStore.GetSection("autocombo")
		local source = seqText or tostring(cfg.Sequence or "")
		local steps = ComboSequence.ParseSequence(source)
		return runner.RunSteps(steps)
	end

	function runner.Toggle(seqText: string?): boolean
		if isRunning then
			runner.Stop("Stopped")
			return false
		end
		local ok = runner.RunSequence(seqText)
		return ok
	end

	function runner.Init()
		if initialized or cleanedUp then
			return
		end
		initialized = true

		local lp = Players.LocalPlayer
		if lp then
			charAddedConn = Core.Connect(lp.CharacterAdded, function()
				if isRunning then
					runner.Stop("Respawned")
				end
			end)
		end
	end

	function runner.Cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		runner.Stop("Disposed")
		if charAddedConn then
			Core.Disconnect(charAddedConn)
			charAddedConn = nil
		end
		table.clear(statusListeners)
		cooldownChecker = nil
	end

	Core.OnCleanup(function()
		runner.Cleanup()
	end)

	return runner
end

return ComboRunner
