--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/MobileHUD.luau
	Responsibility:
		Dedicated Mobile HUD:
		- Draggable, viewport-clamped Cooldown & Combo Status HUD
		  (clamped on load, ViewportSize change, CurrentCamera change, and drag)
		- Floating touch Menu & Combo action pills positioned with safe-area insets
		  so they NEVER cover Roblox's default bottom-left thumbstick or bottom-right jump button.
		- Standard PlayerGui parenting only; zero hover or PC hotkeys.
]]

type MobileHUDCallbacks = {
	OnToggleMenu: () -> (),
	OnToggleCombo: () -> (),
}

type SkillCooldownSlot = {
	Key: string,
	Container: Frame,
	Label: TextLabel,
	Fill: Frame,
	Remaining: number,
	Duration: number,
}

-- Reserved Roblox default mobile touch control zones (safe margins)
local BOTTOM_LEFT_THUMBSTICK_RESERVE_Y = 175
local BOTTOM_RIGHT_JUMP_RESERVE_Y = 165

local MobileHUD = {}

function MobileHUD.Create(
	Core: any,
	Theme: any,
	ConfigStore: any,
	TouchManager: any,
	ComboRunner: any,
	callbacks: MobileHUDCallbacks
)
	local hud = {}

	local screenGui: ScreenGui? = nil
	local statusCard: Frame? = nil
	local statusTitle: TextLabel? = nil
	local statusStep: TextLabel? = nil
	local menuPill: TextButton? = nil
	local comboPill: TextButton? = nil
	local comboPillLabel: TextLabel? = nil
	local comboPillStroke: UIStroke? = nil

	local cooldownSlots: { [string]: SkillCooldownSlot } = {}
	local viewportConn: RBXScriptConnection? = nil
	local cameraConn: RBXScriptConnection? = nil
	local unsubRunner: (() -> ())? = nil
	local touchHandles: { any } = {}

	local initialized = false
	local cleanedUp = false

	local HUD_WIDTH = 224
	local HUD_HEIGHT = 86
	local PILL_SIZE = 52 -- >= 44px touch target

	local function getHudPadding(): number
		local mcfg = ConfigStore.GetSection("mobile_settings")
		return math.max(8, tonumber(mcfg.SafeAreaPadding) or 12)
	end

	local function clampAndApplyHudPosition(x: number, y: number, persist: boolean)
		local card = statusCard
		if not card then
			return
		end
		local pad = getHudPadding()
		local cx, cy = Core.ClampToViewport(x, y, HUD_WIDTH, HUD_HEIGHT, pad)
		card.Position = UDim2.fromOffset(cx, cy)
		if persist then
			ConfigStore.UpdateSection("cooldownhud", {
				PosX = cx,
				PosY = cy,
			})
			ConfigStore.Save()
		end
	end

	local function positionFloatingPills()
		local vp = Core.GetViewportSize()
		local insets = Core.GetSafeAreaInsets()
		local pad = getHudPadding()

		-- Menu pill: top-right, clear of topbar inset and bottom touch zones
		if menuPill then
			local mx, my = Core.ClampToViewport(
				vp.X - insets.Right - PILL_SIZE - pad,
				insets.Top + pad + 8,
				PILL_SIZE,
				PILL_SIZE,
				pad
			)
			menuPill.Position = UDim2.fromOffset(mx, my)
		end

		-- Combo pill: mid-right, strictly ABOVE Roblox's bottom-right jump button zone
		if comboPill then
			local safeMaxBottomY = vp.Y - insets.Bottom - BOTTOM_RIGHT_JUMP_RESERVE_Y - PILL_SIZE
			local desiredY = math.min(math.floor(vp.Y * 0.44), safeMaxBottomY)
			local minTopY = insets.Top + pad + PILL_SIZE + 20
			desiredY = math.max(minTopY, desiredY)
			local cx, cy = Core.ClampToViewport(
				vp.X - insets.Right - PILL_SIZE - pad,
				desiredY,
				PILL_SIZE,
				PILL_SIZE,
				pad
			)
			comboPill.Position = UDim2.fromOffset(cx, cy)
		end
	end

	local function clampAllToViewport()
		if cleanedUp then
			return
		end
		local cfg = ConfigStore.GetSection("cooldownhud")
		local card = statusCard
		if card then
			local curX = card.Position.X.Offset
			local curY = card.Position.Y.Offset
			if curX == 0 and curY == 0 then
				curX = tonumber(cfg.PosX) or 24
				curY = tonumber(cfg.PosY) or 120
			end
			-- Ensure default position also stays clear of bottom-left thumbstick
			local vp = Core.GetViewportSize()
			local maxSafeLeftY = vp.Y - BOTTOM_LEFT_THUMBSTICK_RESERVE_Y - HUD_HEIGHT
			if curX < 180 and curY > maxSafeLeftY then
				curY = math.max(Core.GetSafeAreaInsets().Top + getHudPadding(), maxSafeLeftY)
			end
			clampAndApplyHudPosition(curX, curY, false)
		end
		positionFloatingPills()
	end

	local function bindCameraViewportWatcher()
		if viewportConn then
			Core.Disconnect(viewportConn)
			viewportConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			viewportConn = Core.Connect(cam:GetPropertyChangedSignal("ViewportSize"), function()
				clampAllToViewport()
			end)
		end
	end

	local function makeRoundedPill(parent: Instance, name: string, labelText: string, accentColor: Color3): (TextButton, TextLabel, UIStroke)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.fromOffset(PILL_SIZE, PILL_SIZE)
		btn.BackgroundColor3 = Theme.Colors.WindowBg
		btn.BackgroundTransparency = 0.08
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = parent

		local corner = Instance.new("UICorner")
		corner.CornerRadius = Theme.Radius.Pill
		corner.Parent = btn

		local stroke = Instance.new("UIStroke")
		stroke.Color = accentColor
		stroke.Thickness = 2
		stroke.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Theme.Fonts.Bold
		lbl.TextSize = 13
		lbl.TextColor3 = Theme.Colors.TextPrimary
		lbl.Text = labelText
		lbl.Parent = btn

		return btn, lbl, stroke
	end

	local function buildCooldownRow(parent: Instance)
		local row = Instance.new("Frame")
		row.Name = "CooldownRow"
		row.Size = UDim2.new(1, -16, 0, 28)
		row.Position = UDim2.new(0, 8, 1, -34)
		row.BackgroundTransparency = 1
		row.Parent = parent

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 6)
		layout.Parent = row

		local keys = { "Z", "X", "C", "V", "F" }
		for _, key in ipairs(keys) do
			local pill = Instance.new("Frame")
			pill.Name = "CD_" .. key
			pill.Size = UDim2.fromOffset(36, 26)
			pill.BackgroundColor3 = Theme.Colors.CardBg
			pill.BorderSizePixel = 0
			pill.ClipsDescendants = true
			pill.Parent = row

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Small
			corner.Parent = pill

			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.Colors.Border
			stroke.Thickness = 1
			stroke.Parent = pill

			local fill = Instance.new("Frame")
			fill.Name = "Fill"
			fill.Size = UDim2.fromScale(0, 1)
			fill.BackgroundColor3 = Theme.Colors.Accent
			fill.BackgroundTransparency = 0.55
			fill.BorderSizePixel = 0
			fill.Parent = pill

			local lbl = Instance.new("TextLabel")
			lbl.Name = "KeyLabel"
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Theme.Fonts.Bold
			lbl.TextSize = 11
			lbl.TextColor3 = Theme.Colors.TextPrimary
			lbl.Text = key
			lbl.ZIndex = 2
			lbl.Parent = pill

			cooldownSlots[key] = {
				Key = key,
				Container = pill,
				Label = lbl,
				Fill = fill,
				Remaining = 0,
				Duration = 0,
			}
		end
	end

	function hud.SetSkillCooldown(skillKey: string, remainingSec: number, totalSec: number?)
		local key = string.upper(tostring(skillKey or ""))
		local slot = cooldownSlots[key]
		if not slot then
			return
		end
		local rem = math.max(0, tonumber(remainingSec) or 0)
		local dur = math.max(rem, tonumber(totalSec) or rem)
		slot.Remaining = rem
		slot.Duration = dur

		if rem <= 0.05 then
			slot.Fill.Size = UDim2.fromScale(0, 1)
			slot.Label.Text = key
			slot.Label.TextColor3 = Theme.Colors.Success
		else
			local ratio = if dur > 0 then math.clamp(rem / dur, 0, 1) else 0
			slot.Fill.Size = UDim2.fromScale(ratio, 1)
			slot.Label.Text = string.format("%.1f", rem)
			slot.Label.TextColor3 = Theme.Colors.Warning
		end
	end

	function hud.SetHudVisible(visible: boolean)
		if statusCard then
			statusCard.Visible = visible
		end
		ConfigStore.UpdateSection("cooldownhud", { Enabled = visible })
	end

	function hud.SetPillsVisible(showMenu: boolean, showCombo: boolean)
		if menuPill then
			menuPill.Visible = showMenu
		end
		if comboPill then
			comboPill.Visible = showCombo
		end
	end

	function hud.Init()
		if initialized or cleanedUp then
			return
		end
		initialized = true

		local playerGui = Core.GetPlayerGui(5)
		if not playerGui then
			Core.LogError("MobileHUD.Init", "PlayerGui unavailable")
			return
		end

		local gui = Instance.new("ScreenGui")
		gui.Name = "ZEN_MobileHUD"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.DisplayOrder = 20
		gui.Parent = playerGui
		Core.TrackInstance(gui)
		screenGui = gui

		-- 1. Draggable Cooldown / Combo Status HUD Card
		local cfg = ConfigStore.GetSection("cooldownhud")
		local mcfg = ConfigStore.GetSection("mobile_settings")

		local card = Instance.new("Frame")
		card.Name = "CooldownStatusHUD"
		card.Size = UDim2.fromOffset(HUD_WIDTH, HUD_HEIGHT)
		card.BackgroundColor3 = Theme.Colors.WindowBg
		card.BackgroundTransparency = Theme.Transparency.Window
		card.BorderSizePixel = 0
		card.Visible = cfg.Enabled ~= false
		card.Parent = gui
		statusCard = card

		local cardCorner = Instance.new("UICorner")
		cardCorner.CornerRadius = Theme.Radius.Card
		cardCorner.Parent = card

		local cardStroke = Instance.new("UIStroke")
		cardStroke.Color = Theme.Colors.Border
		cardStroke.Thickness = 1
		cardStroke.Parent = card

		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.new(1, -16, 0, 20)
		title.Position = UDim2.fromOffset(8, 6)
		title.BackgroundTransparency = 1
		title.Font = Theme.Fonts.Bold
		title.TextSize = 12
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = Theme.Colors.AccentLight
		title.Text = "ZEN MOBILE HUD"
		title.Parent = card
		statusTitle = title

		local stepLbl = Instance.new("TextLabel")
		stepLbl.Name = "StepStatus"
		stepLbl.Size = UDim2.new(1, -16, 0, 18)
		stepLbl.Position = UDim2.fromOffset(8, 26)
		stepLbl.BackgroundTransparency = 1
		stepLbl.Font = Theme.Fonts.Medium
		stepLbl.TextSize = 12
		stepLbl.TextXAlignment = Enum.TextXAlignment.Left
		stepLbl.TextColor3 = Theme.Colors.TextSecondary
		stepLbl.Text = "Status: Ready"
		stepLbl.Parent = card
		statusStep = stepLbl

		buildCooldownRow(card)

		-- Attach multi-touch-safe drag to HUD card
		local dragOriginX = tonumber(cfg.PosX) or 24
		local dragOriginY = tonumber(cfg.PosY) or 120
		local hudDragHandle = TouchManager.AttachTapAndDrag(card, {
			DragThresholdPx = tonumber(mcfg.DragThresholdPx) or 8,
			TapDebounceSec = tonumber(mcfg.TapDebounceSec) or 0.18,
			OnDragStart = function()
				dragOriginX = card.Position.X.Offset
				dragOriginY = card.Position.Y.Offset
			end,
			OnDragMove = function(delta: Vector2)
				clampAndApplyHudPosition(dragOriginX + delta.X, dragOriginY + delta.Y, false)
			end,
			OnDragEnd = function(_endPos: Vector2, wasDragged: boolean)
				if wasDragged then
					clampAndApplyHudPosition(card.Position.X.Offset, card.Position.Y.Offset, true)
				end
			end,
		})
		table.insert(touchHandles, hudDragHandle)

		-- 2. Floating Menu Pill (draggable + tap to open/close drawer)
		local mBtn, _mLbl, _mStroke = makeRoundedPill(gui, "MobileMenuPill", "ZEN", Theme.Colors.Accent)
		mBtn.Visible = mcfg.ShowMenuPill ~= false
		menuPill = mBtn

		local menuOriginX, menuOriginY = 0, 0
		local menuHandle = TouchManager.AttachTapAndDrag(mBtn, {
			DragThresholdPx = tonumber(mcfg.DragThresholdPx) or 8,
			TapDebounceSec = tonumber(mcfg.TapDebounceSec) or 0.18,
			OnTap = function()
				if callbacks and callbacks.OnToggleMenu then
					callbacks.OnToggleMenu()
				end
			end,
			OnDragStart = function()
				menuOriginX = mBtn.Position.X.Offset
				menuOriginY = mBtn.Position.Y.Offset
			end,
			OnDragMove = function(delta: Vector2)
				local nx, ny = Core.ClampToViewport(
					menuOriginX + delta.X,
					menuOriginY + delta.Y,
					PILL_SIZE,
					PILL_SIZE,
					getHudPadding()
				)
				mBtn.Position = UDim2.fromOffset(nx, ny)
			end,
		})
		table.insert(touchHandles, menuHandle)

		-- 3. Floating Combo Action Pill (draggable + tap to run/stop combo)
		local cBtn, cLbl, cStroke = makeRoundedPill(gui, "MobileComboPill", "GO", Theme.Colors.Cyan)
		cBtn.Visible = mcfg.ShowComboPill ~= false
		comboPill = cBtn
		comboPillLabel = cLbl
		comboPillStroke = cStroke

		local comboOriginX, comboOriginY = 0, 0
		local comboHandle = TouchManager.AttachTapAndDrag(cBtn, {
			DragThresholdPx = tonumber(mcfg.DragThresholdPx) or 8,
			TapDebounceSec = tonumber(mcfg.TapDebounceSec) or 0.18,
			OnTap = function()
				if callbacks and callbacks.OnToggleCombo then
					callbacks.OnToggleCombo()
				end
			end,
			OnDragStart = function()
				comboOriginX = cBtn.Position.X.Offset
				comboOriginY = cBtn.Position.Y.Offset
			end,
			OnDragMove = function(delta: Vector2)
				local nx, ny = Core.ClampToViewport(
					comboOriginX + delta.X,
					comboOriginY + delta.Y,
					PILL_SIZE,
					PILL_SIZE,
					getHudPadding()
				)
				cBtn.Position = UDim2.fromOffset(nx, ny)
			end,
		})
		table.insert(touchHandles, comboHandle)

		-- 4. Subscribe to ComboRunner status updates
		if ComboRunner and type(ComboRunner.OnStatusChanged) == "function" then
			unsubRunner = ComboRunner.OnStatusChanged(function(status: any)
				if cleanedUp then
					return
				end
				if statusStep then
					if status.Running then
						statusStep.Text = string.format(
							"Step %d/%d: %s",
							status.CurrentStepIndex,
							status.TotalSteps,
							tostring(status.CurrentStepLabel)
						)
						statusStep.TextColor3 = Theme.Colors.Cyan
					else
						statusStep.Text = "Status: " .. tostring(status.CurrentStepLabel)
						statusStep.TextColor3 = Theme.Colors.TextSecondary
					end
				end
				if comboPillLabel and comboPillStroke then
					if status.Running then
						comboPillLabel.Text = "STOP"
						comboPillStroke.Color = Theme.Colors.Danger
					else
						comboPillLabel.Text = "GO"
						comboPillStroke.Color = Theme.Colors.Cyan
					end
				end
			end)
		end

		-- 5. Initial viewport clamp & CurrentCamera / ViewportSize listeners
		clampAndApplyHudPosition(tonumber(cfg.PosX) or 24, tonumber(cfg.PosY) or 120, false)
		positionFloatingPills()
		bindCameraViewportWatcher()
		cameraConn = Core.Connect(workspace:GetPropertyChangedSignal("CurrentCamera"), function()
			bindCameraViewportWatcher()
			clampAllToViewport()
		end)
	end

	function hud.Cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		if unsubRunner then
			pcall(unsubRunner)
			unsubRunner = nil
		end
		for _, h in ipairs(touchHandles) do
			pcall(h.Disconnect)
		end
		table.clear(touchHandles)
		if viewportConn then
			Core.Disconnect(viewportConn)
			viewportConn = nil
		end
		if cameraConn then
			Core.Disconnect(cameraConn)
			cameraConn = nil
		end
		if screenGui then
			Core.UntrackInstance(screenGui)
			pcall(function()
				(screenGui :: ScreenGui):Destroy()
			end)
			screenGui = nil
		end
		table.clear(cooldownSlots)
		statusTitle = nil
		statusStep = nil
		statusCard = nil
		menuPill = nil
		comboPill = nil
		comboPillLabel = nil
		comboPillStroke = nil
	end

	Core.OnCleanup(function()
		hud.Cleanup()
	end)

	return hud
end

return MobileHUD
