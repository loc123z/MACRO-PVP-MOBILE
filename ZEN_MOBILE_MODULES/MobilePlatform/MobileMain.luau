--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/MobileMain.luau
	Responsibility:
		Clean bootstrapper initializing:
		SharedCore -> MobilePlatform -> MobileUI -> MobileComboBuilder -> MobileHUD
		Registers idempotent unload/reload lifecycle with zero global-environment pollution.
]]

type MobileDependencies = {
	Core: any,
	Theme: any,
	ComboSequence: any,
	ConfigStore: any,
	TouchInputManager: any,
	MobileInputAdapter: any,
	ComboRunner: any,
	MobileHUD: any,
	MobileUI: any,
	MobileComboBuilder: any,
}

type MobileAppHandle = {
	Version: string,
	Platform: string,
	Core: any,
	ConfigStore: any,
	InputAdapter: any,
	ComboRunner: any,
	UI: any,
	HUD: any,
	Builder: any,
	Cleanup: () -> (),
	Reload: () -> MobileAppHandle,
}

local MobileMain = {}

function MobileMain.Bootstrap(deps: MobileDependencies): MobileAppHandle
	local Core = deps.Core
	local Theme = deps.Theme
	local ComboSequence = deps.ComboSequence
	local ConfigStore = deps.ConfigStore

	-- Reset Core state cleanly if reloading after a previous Cleanup
	if Core.IsDisposed() then
		Core.Reset()
	end

	-- 1. Load persisted or default config
	ConfigStore.Load()

	-- 2. Initialize Mobile Platform services
	local touchManager = deps.TouchInputManager.Create(Core)
	local inputAdapter = deps.MobileInputAdapter.Create(Core)
	inputAdapter.Init()

	local comboRunner = deps.ComboRunner.Create(Core, ComboSequence, ConfigStore, inputAdapter)
	comboRunner.Init()

	-- 3. Initialize Mobile-first UI Drawer
	local ui = deps.MobileUI.Create(Core, Theme, touchManager, "ZEN AUTO COMBO — MOBILE")
	ui.Init()

	-- Tab 1: Auto Combo Controls
	local comboTab = ui.AddTab("Combo")
	comboTab.AddSection("Execution")

	local autoCfg = ConfigStore.GetSection("autocombo")

	local seqInput = comboTab.AddInput({
		Title = "Combo Sequence",
		Placeholder = "Melee:Z, Melee:X, Sword:Z, Fruit:C(0.6s)",
		Default = tostring(autoCfg.Sequence or ""),
		Callback = function(text: string)
			ConfigStore.UpdateSection("autocombo", { Sequence = text })
			ConfigStore.Save()
		end,
	})

	comboTab.AddButton({
		Title = "Start / Stop Combo",
		Style = "Primary",
		Callback = function()
			comboRunner.Toggle(seqInput.GetText())
		end,
	})

	comboTab.AddToggle({
		Title = "Auto-Equip Weapons",
		Subtitle = "Uses standard Humanoid:EquipTool before each skill",
		Default = autoCfg.AutoEquip ~= false,
		Callback = function(v: boolean)
			ConfigStore.UpdateSection("autocombo", { AutoEquip = v })
			ConfigStore.Save()
		end,
	})

	comboTab.AddToggle({
		Title = "Loop Sequence",
		Subtitle = "Repeat combo until stopped or respawned",
		Default = autoCfg.LoopEnabled == true,
		Callback = function(v: boolean)
			ConfigStore.UpdateSection("autocombo", { LoopEnabled = v })
			ConfigStore.Save()
		end,
	})

	comboTab.AddSlider({
		Title = "Default Step Delay",
		Min = 0.04,
		Max = 1.5,
		Step = 0.02,
		Default = tonumber(autoCfg.StepDelay) or 0.12,
		Suffix = "s",
		Callback = function(v: number)
			ConfigStore.UpdateSection("autocombo", { StepDelay = v })
			ConfigStore.Save()
		end,
	})

	comboTab.AddSlider({
		Title = "Weapon Equip Delay",
		Min = 0.0,
		Max = 0.5,
		Step = 0.02,
		Default = tonumber(autoCfg.EquipDelay) or 0.08,
		Suffix = "s",
		Callback = function(v: number)
			ConfigStore.UpdateSection("autocombo", { EquipDelay = v })
			ConfigStore.Save()
		end,
	})

	-- Keep sequence input synced when Builder applies a profile
	local unsubConfig = ConfigStore.OnChanged(function(section: string, data: any)
		if section == "autocombo" and type(data) == "table" and type(data.Sequence) == "string" then
			seqInput.SetText(data.Sequence)
		end
	end)
	Core.OnCleanup(function()
		pcall(unsubConfig)
	end)

	-- Tab 2: Mobile Combo Builder & Profile Manager
	local builderTab = ui.AddTab("Builder")
	local builder = deps.MobileComboBuilder.Create(Core, ComboSequence, ConfigStore, comboRunner)
	builder.Mount(builderTab)

	-- 4. Initialize Mobile HUD & Floating Pills
	local hud = deps.MobileHUD.Create(Core, Theme, ConfigStore, touchManager, comboRunner, {
		OnToggleMenu = function()
			ui.ToggleOpen()
		end,
		OnToggleCombo = function()
			comboRunner.Toggle()
		end,
	})
	hud.Init()

	-- Tab 3: Mobile HUD & Lifecycle Settings
	local settingsTab = ui.AddTab("Settings")
	settingsTab.AddSection("Mobile HUD")

	local hudCfg = ConfigStore.GetSection("cooldownhud")
	local mobCfg = ConfigStore.GetSection("mobile_settings")

	settingsTab.AddToggle({
		Title = "Show Cooldown & Status HUD",
		Subtitle = "Draggable viewport-clamped status card",
		Default = hudCfg.Enabled ~= false,
		Callback = function(v: boolean)
			hud.SetHudVisible(v)
			ConfigStore.Save()
		end,
	})

	settingsTab.AddToggle({
		Title = "Show Floating Combo Pill",
		Subtitle = "Quick-trigger touch pill above jump zone",
		Default = mobCfg.ShowComboPill ~= false,
		Callback = function(v: boolean)
			ConfigStore.UpdateSection("mobile_settings", { ShowComboPill = v })
			hud.SetPillsVisible(mobCfg.ShowMenuPill ~= false, v)
			ConfigStore.Save()
		end,
	})

	settingsTab.AddSection("Session Lifecycle")

	local appHandle: MobileAppHandle
	settingsTab.AddButton({
		Title = "Unload Mobile Edition",
		Style = "Danger",
		Callback = function()
			appHandle.Cleanup()
		end,
	})

	appHandle = {
		Version = Core.Version,
		Platform = Core.Platform,
		Core = Core,
		ConfigStore = ConfigStore,
		InputAdapter = inputAdapter,
		ComboRunner = comboRunner,
		UI = ui,
		HUD = hud,
		Builder = builder,
		Cleanup = function()
			Core.Cleanup()
		end,
		Reload = function(): MobileAppHandle
			Core.Cleanup()
			return MobileMain.Bootstrap(deps)
		end,
	}

	return appHandle
end

return MobileMain
