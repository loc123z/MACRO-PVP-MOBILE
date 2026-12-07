--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/MobileComboBuilder.luau
	Responsibility:
		Mobile-friendly Custom Combo Builder & Profile Manager wired to
		SharedCore/ComboSequence, SharedCore/ConfigStore,
		MobilePlatform/ComboRunner, and MobilePlatform/MobileUI.
		Supports profile switching, block creation/editing, direct apply,
		and ZEN1-... ComboShare encode/decode preview.
]]

local MobileComboBuilder = {}

function MobileComboBuilder.Create(Core: any, ComboSequence: any, ConfigStore: any, ComboRunner: any)
	local builder = {}

	local initialized = false
	local cleanedUp = false

	local DEFAULT_SLOT = {
		Name = "Mobile Starter",
		ExtraActions = {
			SoruAim = false,
			RaceV3 = false,
			BlockM1 = false,
		},
		Blocks = {
			{ Enabled = true, Mode = "CHẠM", Hold = 0.4, Weapon = "Melee", Skill = "Z", Jumps = 0, Backup = "Không Có", Delay = 0.12 },
			{ Enabled = true, Mode = "CHẠM", Hold = 0.4, Weapon = "Melee", Skill = "X", Jumps = 0, Backup = "Không Có", Delay = 0.12 },
			{ Enabled = true, Mode = "HOLD", Hold = 0.6, Weapon = "Sword", Skill = "Z", Jumps = 0, Backup = "Không Có", Delay = 0.15 },
			{ Enabled = true, Mode = "CHẠM", Hold = 0.4, Weapon = "Fruit", Skill = "C", Jumps = 1, Backup = "Không Có", Delay = 0.14 },
		},
	}

	local function cloneTable(val: any): any
		if type(val) ~= "table" then
			return val
		end
		local out = {}
		for k, v in pairs(val) do
			out[k] = cloneTable(v)
		end
		return out
	end

	local function ensureProfiles(): { [string]: any }
		local profiles = ConfigStore.GetSection("profiles")
		if type(profiles) ~= "table" then
			profiles = {}
		end
		if profiles["Slot 1"] == nil then
			profiles["Slot 1"] = cloneTable(DEFAULT_SLOT)
		end
		if profiles["Slot 2"] == nil then
			local s2 = cloneTable(DEFAULT_SLOT)
			s2.Name = "Mobile Burst"
			profiles["Slot 2"] = s2
		end
		if profiles["Slot 3"] == nil then
			local s3 = cloneTable(DEFAULT_SLOT)
			s3.Name = "Mobile Custom"
			profiles["Slot 3"] = s3
		end
		return profiles
	end

	local activeSlotKey = "Slot 1"
	local draftWeapon = "Melee"
	local draftSkill = "Z"
	local draftMode = "CHẠM"
	local draftHold = 0.5
	local draftDelay = 0.12
	local draftJumps = 0

	function builder.GetActiveSlot(): any
		local profiles = ensureProfiles()
		return profiles[activeSlotKey] or profiles["Slot 1"]
	end

	function builder.ApplyActiveSlot(): (boolean, string)
		local slot = builder.GetActiveSlot()
		local steps, seqStr = ComboSequence.SlotToSteps(slot)
		local okVal, errVal = ComboSequence.ValidateSteps(steps)
		if not okVal then
			return false, tostring(errVal or "Invalid slot")
		end
		ConfigStore.UpdateSection("autocombo", { Sequence = seqStr })
		ConfigStore.Save()
		return true, seqStr
	end

	function builder.ExportActiveSlot(): (boolean, string)
		local slot = builder.GetActiveSlot()
		return ComboSequence.EncodeShare(slot)
	end

	function builder.ImportIntoActiveSlot(shareCode: string): (boolean, string)
		local ok, decodedOrErr = ComboSequence.DecodeShare(shareCode)
		if not ok then
			return false, tostring(decodedOrErr)
		end
		local profiles = ensureProfiles()
		profiles[activeSlotKey] = decodedOrErr
		ConfigStore.Save()
		local title, desc = ComboSequence.FormatPreview(decodedOrErr)
		return true, title .. " — " .. desc
	end

	function builder.Mount(tab: any)
		if initialized or cleanedUp or not tab then
			return
		end
		initialized = true
		ensureProfiles()

		tab.AddSection("Profile Slot")

		local previewCard: any = nil
		local function refreshPreview()
			if not previewCard then
				return
			end
			local slot = builder.GetActiveSlot()
			local title, desc = ComboSequence.FormatPreview(slot)
			previewCard.SetText(title, desc)
		end

		tab.AddDropdown({
			Title = "Active Profile",
			Options = { "Slot 1", "Slot 2", "Slot 3" },
			Default = activeSlotKey,
			Callback = function(selected: string)
				activeSlotKey = selected
				refreshPreview()
			end,
		})

		previewCard = tab.AddParagraph({
			Title = "Slot Preview",
			Body = "Loading...",
		})
		refreshPreview()

		tab.AddButton({
			Title = "Apply Profile to Runner",
			Style = "Primary",
			Callback = function()
				local ok, info = builder.ApplyActiveSlot()
				if previewCard then
					if ok then
						previewCard.SetText("Applied to Runner", info)
					else
						previewCard.SetText("Apply Failed", info)
					end
				end
			end,
		})

		tab.AddButton({
			Title = "Test Run Active Profile",
			Style = "Secondary",
			Callback = function()
				local ok, seq = builder.ApplyActiveSlot()
				if ok and ComboRunner then
					ComboRunner.RunSequence(seq)
				end
			end,
		})

		tab.AddSection("Add Skill Block")

		tab.AddDropdown({
			Title = "Weapon",
			Options = ComboSequence.WEAPON_LIST,
			Default = draftWeapon,
			Callback = function(v: string)
				draftWeapon = v
			end,
		})

		tab.AddDropdown({
			Title = "Skill",
			Options = ComboSequence.SKILL_LIST,
			Default = draftSkill,
			Callback = function(v: string)
				draftSkill = v
			end,
		})

		tab.AddDropdown({
			Title = "Trigger Mode",
			Options = { "CHẠM", "HOLD" },
			Default = draftMode,
			Callback = function(v: string)
				draftMode = v
			end,
		})

		tab.AddSlider({
			Title = "Hold Duration",
			Min = 0.1,
			Max = 3.0,
			Step = 0.1,
			Default = draftHold,
			Suffix = "s",
			Callback = function(v: number)
				draftHold = v
			end,
		})

		tab.AddSlider({
			Title = "Delay After Step",
			Min = 0.05,
			Max = 2.0,
			Step = 0.05,
			Default = draftDelay,
			Suffix = "s",
			Callback = function(v: number)
				draftDelay = v
			end,
		})

		tab.AddSlider({
			Title = "Pre-Step Jumps",
			Min = 0,
			Max = 3,
			Step = 1,
			Default = draftJumps,
			Suffix = "",
			Callback = function(v: number)
				draftJumps = math.floor(v + 0.5)
			end,
		})

		tab.AddButton({
			Title = "Append Block to Profile",
			Style = "Primary",
			Callback = function()
				local slot = builder.GetActiveSlot()
				if type(slot.Blocks) ~= "table" then
					slot.Blocks = {}
				end
				if #slot.Blocks >= ComboSequence.MAX_BLOCKS then
					if previewCard then
						previewCard.SetText("Limit Reached", "Maximum 32 blocks per profile.")
					end
					return
				end
				table.insert(slot.Blocks, {
					Enabled = true,
					Mode = draftMode,
					Hold = draftHold,
					Weapon = draftWeapon,
					Skill = draftSkill,
					Jumps = draftJumps,
					Backup = "Không Có",
					Delay = draftDelay,
				})
				ConfigStore.Save()
				refreshPreview()
			end,
		})

		tab.AddButton({
			Title = "Remove Last Block",
			Style = "Danger",
			Callback = function()
				local slot = builder.GetActiveSlot()
				if type(slot.Blocks) == "table" and #slot.Blocks > 0 then
					table.remove(slot.Blocks, #slot.Blocks)
					ConfigStore.Save()
					refreshPreview()
				end
			end,
		})

		tab.AddSection("ComboShare (ZEN1-...)")

		local shareInput = tab.AddInput({
			Title = "Share Code (Import / Export)",
			Placeholder = "Paste ZEN1-... code here",
			Default = "",
		})

		tab.AddButton({
			Title = "Generate Share Code",
			Style = "Secondary",
			Callback = function()
				local ok, codeOrErr = builder.ExportActiveSlot()
				if ok then
					shareInput.SetText(codeOrErr)
					if previewCard then
						previewCard.SetText("Exported ZEN1 Code", "Copy the code from the box below.")
					end
				elseif previewCard then
					previewCard.SetText("Export Error", codeOrErr)
				end
			end,
		})

		tab.AddButton({
			Title = "Import Share Code into Slot",
			Style = "Primary",
			Callback = function()
				local ok, msg = builder.ImportIntoActiveSlot(shareInput.GetText())
				if previewCard then
					previewCard.SetText(if ok then "Imported Successfully" else "Import Failed", msg)
				end
			end,
		})
	end

	function builder.Cleanup()
		cleanedUp = true
	end

	Core.OnCleanup(function()
		builder.Cleanup()
	end)

	return builder
end

return MobileComboBuilder
