--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: MobilePlatform/MobileUI.luau
	Responsibility:
		Dedicated Mobile-first ZEN UI (NOT a shrunk PC UI):
		- Responsive portrait & landscape layout (ViewportSize + CurrentCamera listener)
		- Touch targets >= 44px, generous spacing, safe-area aware (GuiService:GetGuiInset)
		- Zero pointer hover listeners, zero keyboard/mouse/keybinds, zero vector overlays
		- Multi-touch-safe AddSlider (via TouchInputManager.AttachSliderTouch)
		- Viewport-clamped AddDropdown
		- AddToggle, AddButton, AddInput, AddSection, AddParagraph
		- Clean open/close drawer state (close hides drawer without unloading)
]]

type ToggleOptions = {
	Title: string,
	Subtitle: string?,
	Default: boolean?,
	Callback: ((value: boolean) -> ())?,
}

type ButtonOptions = {
	Title: string,
	Style: ("Primary" | "Secondary" | "Danger")?,
	Callback: (() -> ())?,
}

type SliderOptions = {
	Title: string,
	Min: number,
	Max: number,
	Step: number?,
	Default: number?,
	Suffix: string?,
	Callback: ((value: number) -> ())?,
}

type DropdownOptions = {
	Title: string,
	Options: { string },
	Default: string?,
	Callback: ((selected: string) -> ())?,
}

type InputOptions = {
	Title: string,
	Placeholder: string?,
	Default: string?,
	Callback: ((text: string) -> ())?,
}

type ParagraphOptions = {
	Title: string,
	Body: string,
}

local MobileUI = {}

function MobileUI.Create(Core: any, Theme: any, TouchManager: any, windowTitle: string?)
	local ui = {}

	local screenGui: ScreenGui? = nil
	local backdrop: TextButton? = nil
	local drawer: Frame? = nil
	local tabBar: ScrollingFrame? = nil
	local contentHost: Frame? = nil
	local popupLayer: Frame? = nil

	local isOpen = false
	local cleanedUp = false
	local activeDropdownClose: (() -> ())? = nil
	local tabs: { { Name: string, Button: TextButton, Page: ScrollingFrame, Indicator: Frame } } = {}
	local activeTabIndex = 0
	local touchHandles: { any } = {}
	local viewportConn: RBXScriptConnection? = nil
	local cameraConn: RBXScriptConnection? = nil

	local function closeActiveDropdown()
		if activeDropdownClose then
			local fn = activeDropdownClose
			activeDropdownClose = nil
			pcall(fn)
		end
	end

	local function updateResponsiveLayout()
		local frame = drawer
		if not frame or cleanedUp then
			return
		end
		local vp = Core.GetViewportSize()
		local insets = Core.GetSafeAreaInsets()
		local isPortrait = vp.Y > vp.X

		local availW = math.max(280, vp.X - insets.Left - insets.Right - 20)
		local availH = math.max(260, vp.Y - insets.Top - insets.Bottom - 20)

		local targetW: number
		local targetH: number
		if isPortrait then
			targetW = math.min(460, math.floor(availW * 0.94))
			targetH = math.min(680, math.floor(availH * 0.82))
		else
			targetW = math.min(600, math.floor(availW * 0.78))
			targetH = math.min(480, math.floor(availH * 0.88))
		end

		frame.Size = UDim2.fromOffset(targetW, targetH)
		local cx = insets.Left + math.floor((vp.X - insets.Left - insets.Right - targetW) * 0.5)
		local cy = insets.Top + math.floor((vp.Y - insets.Top - insets.Bottom - targetH) * 0.5)
		frame.Position = UDim2.fromOffset(math.max(insets.Left + 8, cx), math.max(insets.Top + 8, cy))
		closeActiveDropdown()
	end

	local function bindViewportWatcher()
		if viewportConn then
			Core.Disconnect(viewportConn)
			viewportConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			viewportConn = Core.Connect(cam:GetPropertyChangedSignal("ViewportSize"), function()
				updateResponsiveLayout()
			end)
		end
	end

	local function selectTab(index: number)
		closeActiveDropdown()
		activeTabIndex = index
		for i, t in ipairs(tabs) do
			local selected = (i == index)
			t.Page.Visible = selected
			t.Button.BackgroundColor3 = if selected then Theme.Colors.CardActiveBg else Theme.Colors.CardBg
			t.Button.TextColor3 = if selected then Theme.Colors.TextPrimary else Theme.Colors.TextSecondary
			t.Indicator.Visible = selected
		end
	end

	function ui.SetOpen(openState: boolean)
		if cleanedUp then
			return
		end
		isOpen = openState == true
		if not isOpen then
			closeActiveDropdown()
		end
		if backdrop then
			backdrop.Visible = isOpen
		end
		if drawer then
			drawer.Visible = isOpen
		end
		if isOpen then
			updateResponsiveLayout()
		end
	end

	function ui.IsOpen(): boolean
		return isOpen
	end

	function ui.ToggleOpen(): boolean
		ui.SetOpen(not isOpen)
		return isOpen
	end

	function ui.AddTab(name: string)
		local tab = {}
		local tabIdx = #tabs + 1

		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. name
		btn.Size = UDim2.fromOffset(112, Theme.Metrics.TabHeight)
		btn.BackgroundColor3 = Theme.Colors.CardBg
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Font = Theme.Fonts.SemiBold
		btn.TextSize = 13
		btn.TextColor3 = Theme.Colors.TextSecondary
		btn.Text = name
		btn.Parent = tabBar

		local corner = Instance.new("UICorner")
		corner.CornerRadius = Theme.Radius.Control
		corner.Parent = btn

		local indicator = Instance.new("Frame")
		indicator.Name = "ActiveBar"
		indicator.Size = UDim2.new(1, -16, 0, 3)
		indicator.Position = UDim2.new(0, 8, 1, -4)
		indicator.BackgroundColor3 = Theme.Colors.Accent
		indicator.BorderSizePixel = 0
		indicator.Visible = false
		indicator.Parent = btn

		local page = Instance.new("ScrollingFrame")
		page.Name = "Page_" .. name
		page.Size = UDim2.fromScale(1, 1)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = Theme.Colors.Accent
		page.CanvasSize = UDim2.new(0, 0, 0, 0)
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.Visible = false
		page.Parent = contentHost

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 16)
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = page

		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Vertical
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, Theme.Metrics.ControlGap)
		list.Parent = page

		local tabHandle = TouchManager.AttachTapButton(btn, 0.12, function()
			selectTab(tabIdx)
		end)
		table.insert(touchHandles, tabHandle)

		table.insert(tabs, {
			Name = name,
			Button = btn,
			Page = page,
			Indicator = indicator,
		})

		if activeTabIndex == 0 then
			selectTab(1)
		end

		local orderCounter = 0
		local function nextOrder(): number
			orderCounter += 1
			return orderCounter
		end

		function tab.GetContainer(): ScrollingFrame
			return page
		end

		function tab.ClearChildren()
			for _, child in ipairs(page:GetChildren()) do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			orderCounter = 0
		end

		function tab.AddSection(titleText: string): Frame
			local sec = Instance.new("Frame")
			sec.Name = "Section_" .. titleText
			sec.Size = UDim2.new(1, 0, 0, 30)
			sec.BackgroundTransparency = 1
			sec.LayoutOrder = nextOrder()
			sec.Parent = page

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Theme.Fonts.Bold
			lbl.TextSize = 13
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = Theme.Colors.AccentLight
			lbl.Text = string.upper(titleText)
			lbl.Parent = sec

			local line = Instance.new("Frame")
			line.Size = UDim2.new(1, 0, 0, 1)
			line.Position = UDim2.new(0, 0, 1, -1)
			line.BackgroundColor3 = Theme.Colors.Divider
			line.BorderSizePixel = 0
			line.Parent = sec

			return sec
		end

		function tab.AddParagraph(opts: ParagraphOptions)
			local card = Instance.new("Frame")
			card.Name = "Paragraph"
			card.Size = UDim2.new(1, 0, 0, 0)
			card.AutomaticSize = Enum.AutomaticSize.Y
			card.BackgroundColor3 = Theme.Colors.CardBg
			card.BorderSizePixel = 0
			card.LayoutOrder = nextOrder()
			card.Parent = page

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Card
			corner.Parent = card

			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.Colors.Border
			stroke.Thickness = 1
			stroke.Parent = card

			local cpad = Instance.new("UIPadding")
			cpad.PaddingTop = UDim.new(0, 10)
			cpad.PaddingBottom = UDim.new(0, 10)
			cpad.PaddingLeft = UDim.new(0, 12)
			cpad.PaddingRight = UDim.new(0, 12)
			cpad.Parent = card

			local clist = Instance.new("UIListLayout")
			clist.FillDirection = Enum.FillDirection.Vertical
			clist.Padding = UDim.new(0, 4)
			clist.Parent = card

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, 0, 0, 18)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = Theme.Fonts.Bold
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = Theme.Colors.TextPrimary
			titleLbl.Text = opts.Title
			titleLbl.Parent = card

			local bodyLbl = Instance.new("TextLabel")
			bodyLbl.Size = UDim2.new(1, 0, 0, 0)
			bodyLbl.AutomaticSize = Enum.AutomaticSize.Y
			bodyLbl.BackgroundTransparency = 1
			bodyLbl.Font = Theme.Fonts.Regular
			bodyLbl.TextSize = 12
			bodyLbl.TextWrapped = true
			bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
			bodyLbl.TextColor3 = Theme.Colors.TextSecondary
			bodyLbl.Text = opts.Body
			bodyLbl.Parent = card

			return {
				Frame = card,
				SetText = function(newTitle: string, newBody: string)
					titleLbl.Text = newTitle
					bodyLbl.Text = newBody
				end,
			}
		end

		function tab.AddToggle(opts: ToggleOptions)
			local state = opts.Default == true

			local row = Instance.new("TextButton")
			row.Name = "Toggle_" .. opts.Title
			row.Size = UDim2.new(1, 0, 0, math.max(Theme.Metrics.MinTouchTarget, 50))
			row.BackgroundColor3 = Theme.Colors.CardBg
			row.BorderSizePixel = 0
			row.AutoButtonColor = false
			row.Text = ""
			row.LayoutOrder = nextOrder()
			row.Parent = page

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Card
			corner.Parent = row

			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.Colors.Border
			stroke.Thickness = 1
			stroke.Parent = row

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -76, 0, 22)
			titleLbl.Position = UDim2.fromOffset(12, if opts.Subtitle then 6 else 14)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = Theme.Fonts.SemiBold
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = Theme.Colors.TextPrimary
			titleLbl.Text = opts.Title
			titleLbl.Parent = row

			if opts.Subtitle then
				local subLbl = Instance.new("TextLabel")
				subLbl.Size = UDim2.new(1, -76, 0, 16)
				subLbl.Position = UDim2.fromOffset(12, 28)
				subLbl.BackgroundTransparency = 1
				subLbl.Font = Theme.Fonts.Regular
				subLbl.TextSize = 11
				subLbl.TextXAlignment = Enum.TextXAlignment.Left
				subLbl.TextColor3 = Theme.Colors.TextSecondary
				subLbl.Text = opts.Subtitle
				subLbl.Parent = row
			end

			local track = Instance.new("Frame")
			track.Size = UDim2.fromOffset(48, 26)
			track.Position = UDim2.new(1, -60, 0.5, -13)
			track.BackgroundColor3 = Theme.Colors.ToggleOff
			track.BorderSizePixel = 0
			track.Parent = row

			local trackCorner = Instance.new("UICorner")
			trackCorner.CornerRadius = Theme.Radius.Pill
			trackCorner.Parent = track

			local knob = Instance.new("Frame")
			knob.Size = UDim2.fromOffset(20, 20)
			knob.Position = UDim2.fromOffset(3, 3)
			knob.BackgroundColor3 = Theme.Colors.Knob
			knob.BorderSizePixel = 0
			knob.Parent = track

			local knobCorner = Instance.new("UICorner")
			knobCorner.CornerRadius = Theme.Radius.Pill
			knobCorner.Parent = knob

			local function render()
				track.BackgroundColor3 = if state then Theme.Colors.Accent else Theme.Colors.ToggleOff
				knob.Position = if state then UDim2.fromOffset(25, 3) else UDim2.fromOffset(3, 3)
			end
			render()

			local function setValue(v: boolean, fireCallback: boolean?)
				state = v == true
				render()
				if fireCallback ~= false and opts.Callback then
					Core.SafeCall("MobileUI.Toggle", opts.Callback, state)
				end
			end

			local h = TouchManager.AttachTapButton(row, 0.14, function()
				setValue(not state, true)
			end)
			table.insert(touchHandles, h)

			return {
				Frame = row,
				GetValue = function(): boolean
					return state
				end,
				SetValue = setValue,
			}
		end

		function tab.AddButton(opts: ButtonOptions)
			local style = opts.Style or "Secondary"
			local bg = Theme.Colors.CardBg
			local borderCol = Theme.Colors.Border
			local textCol = Theme.Colors.TextPrimary

			if style == "Primary" then
				bg = Theme.Colors.Accent
				borderCol = Theme.Colors.AccentLight
			elseif style == "Danger" then
				bg = Theme.Colors.DangerBg
				borderCol = Theme.Colors.DangerBorder
				textCol = Theme.Colors.Danger
			end

			local btn = Instance.new("TextButton")
			btn.Name = "Button_" .. opts.Title
			btn.Size = UDim2.new(1, 0, 0, math.max(Theme.Metrics.MinTouchTarget, Theme.Metrics.ButtonHeight))
			btn.BackgroundColor3 = bg
			btn.BorderSizePixel = 0
			btn.AutoButtonColor = false
			btn.Font = Theme.Fonts.Bold
			btn.TextSize = 13
			btn.TextColor3 = textCol
			btn.Text = opts.Title
			btn.LayoutOrder = nextOrder()
			btn.Parent = page

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Control
			corner.Parent = btn

			local stroke = Instance.new("UIStroke")
			stroke.Color = borderCol
			stroke.Thickness = 1
			stroke.Parent = btn

			local h = TouchManager.AttachTapButton(btn, 0.16, function()
				if opts.Callback then
					Core.SafeCall("MobileUI.Button", opts.Callback)
				end
			end)
			table.insert(touchHandles, h)

			return {
				Button = btn,
				SetTitle = function(t: string)
					btn.Text = t
				end,
			}
		end

		function tab.AddSlider(opts: SliderOptions)
			local minVal = opts.Min
			local maxVal = math.max(opts.Min + 0.01, opts.Max)
			local step = math.max(0.01, opts.Step or 0.05)
			local suffix = opts.Suffix or ""
			local currentVal = math.clamp(opts.Default or minVal, minVal, maxVal)

			local card = Instance.new("Frame")
			card.Name = "Slider_" .. opts.Title
			card.Size = UDim2.new(1, 0, 0, math.max(Theme.Metrics.MinTouchTarget, Theme.Metrics.SliderHeight))
			card.BackgroundColor3 = Theme.Colors.CardBg
			card.BorderSizePixel = 0
			card.LayoutOrder = nextOrder()
			card.Parent = page

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Card
			corner.Parent = card

			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.Colors.Border
			stroke.Thickness = 1
			stroke.Parent = card

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(0.65, -12, 0, 20)
			titleLbl.Position = UDim2.fromOffset(12, 6)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = Theme.Fonts.SemiBold
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = Theme.Colors.TextPrimary
			titleLbl.Text = opts.Title
			titleLbl.Parent = card

			local valueLbl = Instance.new("TextLabel")
			valueLbl.Size = UDim2.new(0.35, -12, 0, 20)
			valueLbl.Position = UDim2.new(0.65, 0, 0, 6)
			valueLbl.BackgroundTransparency = 1
			valueLbl.Font = Theme.Fonts.Bold
			valueLbl.TextSize = 13
			valueLbl.TextXAlignment = Enum.TextXAlignment.Right
			valueLbl.TextColor3 = Theme.Colors.Cyan
			valueLbl.Parent = card

			-- Large touch hit area (>= 44px effective interaction band)
			local touchTrack = Instance.new("Frame")
			touchTrack.Name = "TouchTrack"
			touchTrack.Size = UDim2.new(1, -24, 0, 28)
			touchTrack.Position = UDim2.fromOffset(12, 26)
			touchTrack.BackgroundTransparency = 1
			touchTrack.Parent = card

			local bar = Instance.new("Frame")
			bar.Size = UDim2.new(1, 0, 0, 8)
			bar.Position = UDim2.new(0, 0, 0.5, -4)
			bar.BackgroundColor3 = Theme.Colors.ToggleOff
			bar.BorderSizePixel = 0
			bar.Parent = touchTrack

			local barCorner = Instance.new("UICorner")
			barCorner.CornerRadius = Theme.Radius.Pill
			barCorner.Parent = bar

			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(0, 1)
			fill.BackgroundColor3 = Theme.Colors.Accent
			fill.BorderSizePixel = 0
			fill.Parent = bar

			local fillCorner = Instance.new("UICorner")
			fillCorner.CornerRadius = Theme.Radius.Pill
			fillCorner.Parent = fill

			local knob = Instance.new("Frame")
			knob.Size = UDim2.fromOffset(20, 20)
			knob.AnchorPoint = Vector2.new(0.5, 0.5)
			knob.Position = UDim2.fromScale(0, 0.5)
			knob.BackgroundColor3 = Theme.Colors.Knob
			knob.BorderSizePixel = 0
			knob.Parent = bar

			local knobCorner = Instance.new("UICorner")
			knobCorner.CornerRadius = Theme.Radius.Pill
			knobCorner.Parent = knob

			local function formatVal(v: number): string
				if step >= 1 then
					return string.format("%d%s", math.floor(v + 0.5), suffix)
				end
				return string.format("%.2f%s", v, suffix)
			end

			local function setValue(v: number, fireCallback: boolean?)
				local snapped = minVal + math.floor(((v - minVal) / step) + 0.5) * step
				currentVal = math.clamp(snapped, minVal, maxVal)
				local alpha = math.clamp((currentVal - minVal) / (maxVal - minVal), 0, 1)
				fill.Size = UDim2.fromScale(alpha, 1)
				knob.Position = UDim2.fromScale(alpha, 0.5)
				valueLbl.Text = formatVal(currentVal)
				if fireCallback ~= false and opts.Callback then
					Core.SafeCall("MobileUI.Slider", opts.Callback, currentVal)
				end
			end
			setValue(currentVal, false)

			-- Multi-touch-safe slider tracking via activeInput
			local h = TouchManager.AttachSliderTouch(touchTrack, {
				OnValuePosition = function(screenPos: any)
					local absPos = bar.AbsolutePosition
					local absSize = bar.AbsoluteSize
					if absSize.X <= 1 then
						return
					end
					local alpha = math.clamp((screenPos.X - absPos.X) / absSize.X, 0, 1)
					setValue(minVal + alpha * (maxVal - minVal), true)
				end,
			})
			table.insert(touchHandles, h)

			return {
				Frame = card,
				GetValue = function(): number
					return currentVal
				end,
				SetValue = setValue,
			}
		end

		function tab.AddDropdown(opts: DropdownOptions)
			local options = opts.Options or {}
			local selected = opts.Default or options[1] or ""

			local row = Instance.new("TextButton")
			row.Name = "Dropdown_" .. opts.Title
			row.Size = UDim2.new(1, 0, 0, math.max(Theme.Metrics.MinTouchTarget, 48))
			row.BackgroundColor3 = Theme.Colors.CardBg
			row.BorderSizePixel = 0
			row.AutoButtonColor = false
			row.Text = ""
			row.LayoutOrder = nextOrder()
			row.Parent = page

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Card
			corner.Parent = row

			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.Colors.Border
			stroke.Thickness = 1
			stroke.Parent = row

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(0.48, -12, 1, 0)
			titleLbl.Position = UDim2.fromOffset(12, 0)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = Theme.Fonts.SemiBold
			titleLbl.TextSize = 13
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = Theme.Colors.TextPrimary
			titleLbl.Text = opts.Title
			titleLbl.Parent = row

			local valLbl = Instance.new("TextLabel")
			valLbl.Size = UDim2.new(0.52, -16, 1, 0)
			valLbl.Position = UDim2.new(0.48, 0, 0, 0)
			valLbl.BackgroundTransparency = 1
			valLbl.Font = Theme.Fonts.Bold
			valLbl.TextSize = 13
			valLbl.TextXAlignment = Enum.TextXAlignment.Right
			valLbl.TextColor3 = Theme.Colors.AccentLight
			valLbl.Text = selected .. " v"
			valLbl.Parent = row

			local function setSelected(val: string, fireCallback: boolean?)
				selected = val
				valLbl.Text = selected .. " v"
				if fireCallback ~= false and opts.Callback then
					Core.SafeCall("MobileUI.Dropdown", opts.Callback, selected)
				end
			end

			local function openPopup()
				closeActiveDropdown()
				if not popupLayer then
					return
				end

				local itemH = math.max(Theme.Metrics.MinTouchTarget, 44)
				local popW = math.max(180, math.min(280, math.floor(row.AbsoluteSize.X)))
				local popH = math.min(240, (#options * itemH) + 12)
				local rawX = row.AbsolutePosition.X + row.AbsoluteSize.X - popW
				local rawY = row.AbsolutePosition.Y + row.AbsoluteSize.Y + 4
				local cx, cy = Core.ClampToViewport(rawX, rawY, popW, popH, 10)

				local pop = Instance.new("ScrollingFrame")
				pop.Name = "DropdownPopup"
				pop.Size = UDim2.fromOffset(popW, popH)
				pop.Position = UDim2.fromOffset(cx, cy)
				pop.BackgroundColor3 = Theme.Colors.PopupBg
				pop.BackgroundTransparency = Theme.Transparency.Popup
				pop.BorderSizePixel = 0
				pop.ScrollBarThickness = 4
				pop.AutomaticCanvasSize = Enum.AutomaticSize.Y
				pop.CanvasSize = UDim2.new(0, 0, 0, 0)
				pop.ZIndex = 40
				pop.Parent = popupLayer

				local pCorner = Instance.new("UICorner")
				pCorner.CornerRadius = Theme.Radius.Card
				pCorner.Parent = pop

				local pStroke = Instance.new("UIStroke")
				pStroke.Color = Theme.Colors.BorderBright
				pStroke.Thickness = 1
				pStroke.Parent = pop

				local pPad = Instance.new("UIPadding")
				pPad.PaddingTop = UDim.new(0, 6)
				pPad.PaddingBottom = UDim.new(0, 6)
				pPad.PaddingLeft = UDim.new(0, 6)
				pPad.PaddingRight = UDim.new(0, 6)
				pPad.Parent = pop

				local pList = Instance.new("UIListLayout")
				pList.FillDirection = Enum.FillDirection.Vertical
				pList.Padding = UDim.new(0, 4)
				pList.Parent = pop

				local localHandles: { any } = {}
				local function closeMe()
					for _, lh in ipairs(localHandles) do
						pcall(lh.Disconnect)
					end
					table.clear(localHandles)
					if pop.Parent then
						pop:Destroy()
					end
				end
				activeDropdownClose = closeMe

				for _, optText in ipairs(options) do
					local optBtn = Instance.new("TextButton")
					optBtn.Size = UDim2.new(1, 0, 0, itemH)
					optBtn.BackgroundColor3 = if optText == selected then Theme.Colors.CardActiveBg else Theme.Colors.CardBg
					optBtn.BorderSizePixel = 0
					optBtn.AutoButtonColor = false
					optBtn.Font = Theme.Fonts.SemiBold
					optBtn.TextSize = 13
					optBtn.TextColor3 = Theme.Colors.TextPrimary
					optBtn.Text = optText
					optBtn.ZIndex = 41
					optBtn.Parent = pop

					local oCorner = Instance.new("UICorner")
					oCorner.CornerRadius = Theme.Radius.Small
					oCorner.Parent = optBtn

					local oh = TouchManager.AttachTapButton(optBtn, 0.1, function()
						setSelected(optText, true)
						closeActiveDropdown()
					end)
					table.insert(localHandles, oh)
				end
			end

			local h = TouchManager.AttachTapButton(row, 0.14, function()
				openPopup()
			end)
			table.insert(touchHandles, h)

			return {
				Frame = row,
				GetValue = function(): string
					return selected
				end,
				SetValue = setSelected,
				SetOptions = function(newOpts: { string })
					options = newOpts
				end,
			}
		end

		function tab.AddInput(opts: InputOptions)
			local card = Instance.new("Frame")
			card.Name = "Input_" .. opts.Title
			card.Size = UDim2.new(1, 0, 0, 74)
			card.BackgroundColor3 = Theme.Colors.CardBg
			card.BorderSizePixel = 0
			card.LayoutOrder = nextOrder()
			card.Parent = page

			local corner = Instance.new("UICorner")
			corner.CornerRadius = Theme.Radius.Card
			corner.Parent = card

			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.Colors.Border
			stroke.Thickness = 1
			stroke.Parent = card

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -24, 0, 18)
			titleLbl.Position = UDim2.fromOffset(12, 6)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = Theme.Fonts.SemiBold
			titleLbl.TextSize = 12
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextColor3 = Theme.Colors.TextSecondary
			titleLbl.Text = opts.Title
			titleLbl.Parent = card

			local box = Instance.new("TextBox")
			box.Size = UDim2.new(1, -24, 0, 40)
			box.Position = UDim2.fromOffset(12, 26)
			box.BackgroundColor3 = Theme.Colors.InputBg
			box.BorderSizePixel = 0
			box.ClearTextOnFocus = false
			box.Font = Theme.Fonts.Mono
			box.TextSize = 13
			box.TextXAlignment = Enum.TextXAlignment.Left
			box.TextColor3 = Theme.Colors.TextPrimary
			box.PlaceholderColor3 = Theme.Colors.TextMuted
			box.PlaceholderText = opts.Placeholder or ""
			box.Text = opts.Default or ""
			box.Parent = card

			local bCorner = Instance.new("UICorner")
			bCorner.CornerRadius = Theme.Radius.Small
			bCorner.Parent = box

			local bPad = Instance.new("UIPadding")
			bPad.PaddingLeft = UDim.new(0, 10)
			bPad.PaddingRight = UDim.new(0, 10)
			bPad.Parent = box

			Core.Connect(box.FocusLost, function()
				if opts.Callback then
					Core.SafeCall("MobileUI.Input", opts.Callback, box.Text)
				end
			end)

			return {
				Frame = card,
				TextBox = box,
				GetText = function(): string
					return box.Text
				end,
				SetText = function(newText: string)
					box.Text = newText
				end,
			}
		end

		return tab
	end

	function ui.Init()
		if screenGui or cleanedUp then
			return
		end
		local playerGui = Core.GetPlayerGui(5)
		if not playerGui then
			Core.LogError("MobileUI.Init", "PlayerGui unavailable")
			return
		end

		local gui = Instance.new("ScreenGui")
		gui.Name = "ZEN_MobileUI"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.DisplayOrder = 30
		gui.Parent = playerGui
		Core.TrackInstance(gui)
		screenGui = gui

		-- Tap-outside backdrop closes drawer cleanly
		local bg = Instance.new("TextButton")
		bg.Name = "DrawerBackdrop"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Theme.Colors.OverlayBg
		bg.BackgroundTransparency = Theme.Transparency.Overlay
		bg.BorderSizePixel = 0
		bg.AutoButtonColor = false
		bg.Text = ""
		bg.Visible = false
		bg.Parent = gui
		backdrop = bg

		local bgHandle = TouchManager.AttachTapButton(bg, 0.15, function()
			ui.SetOpen(false)
		end)
		table.insert(touchHandles, bgHandle)

		local mainFrame = Instance.new("Frame")
		mainFrame.Name = "Drawer"
		mainFrame.BackgroundColor3 = Theme.Colors.WindowBg
		mainFrame.BackgroundTransparency = Theme.Transparency.Window
		mainFrame.BorderSizePixel = 0
		mainFrame.ClipsDescendants = true
		mainFrame.Visible = false
		mainFrame.ZIndex = 10
		mainFrame.Parent = gui
		drawer = mainFrame

		local mCorner = Instance.new("UICorner")
		mCorner.CornerRadius = Theme.Radius.Window
		mCorner.Parent = mainFrame

		local mStroke = Instance.new("UIStroke")
		mStroke.Color = Theme.Colors.Border
		mStroke.Thickness = 1
		mStroke.Parent = mainFrame

		-- Top header bar
		local header = Instance.new("Frame")
		header.Name = "Header"
		header.Size = UDim2.new(1, 0, 0, Theme.Metrics.HeaderHeight)
		header.BackgroundColor3 = Theme.Colors.TopBarBg
		header.BorderSizePixel = 0
		header.Parent = mainFrame

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -64, 1, 0)
		titleLbl.Position = UDim2.fromOffset(14, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Theme.Fonts.Bold
		titleLbl.TextSize = 15
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = Theme.Colors.TextPrimary
		titleLbl.Text = windowTitle or "ZEN AUTO COMBO — MOBILE"
		titleLbl.Parent = header

		local closeBtn = Instance.new("TextButton")
		closeBtn.Name = "CloseDrawer"
		closeBtn.Size = UDim2.fromOffset(Theme.Metrics.MinTouchTarget, Theme.Metrics.MinTouchTarget)
		closeBtn.Position = UDim2.new(1, -(Theme.Metrics.MinTouchTarget + 4), 0.5, -math.floor(Theme.Metrics.MinTouchTarget * 0.5))
		closeBtn.BackgroundColor3 = Theme.Colors.CardBg
		closeBtn.BorderSizePixel = 0
		closeBtn.AutoButtonColor = false
		closeBtn.Font = Theme.Fonts.Bold
		closeBtn.TextSize = 16
		closeBtn.TextColor3 = Theme.Colors.TextPrimary
		closeBtn.Text = "X"
		closeBtn.Parent = header

		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = Theme.Radius.Control
		cCorner.Parent = closeBtn

		local closeHandle = TouchManager.AttachTapButton(closeBtn, 0.14, function()
			-- Close hides drawer rather than unloading
			ui.SetOpen(false)
		end)
		table.insert(touchHandles, closeHandle)

		-- Horizontal scrollable touch tab bar
		local tBar = Instance.new("ScrollingFrame")
		tBar.Name = "TabBar"
		tBar.Size = UDim2.new(1, 0, 0, Theme.Metrics.TabHeight + 12)
		tBar.Position = UDim2.fromOffset(0, Theme.Metrics.HeaderHeight)
		tBar.BackgroundColor3 = Theme.Colors.SidebarBg
		tBar.BorderSizePixel = 0
		tBar.ScrollBarThickness = 0
		tBar.ScrollingDirection = Enum.ScrollingDirection.X
		tBar.AutomaticCanvasSize = Enum.AutomaticSize.X
		tBar.CanvasSize = UDim2.new(0, 0, 0, 0)
		tBar.Parent = mainFrame
		tabBar = tBar

		local tPad = Instance.new("UIPadding")
		tPad.PaddingTop = UDim.new(0, 6)
		tPad.PaddingBottom = UDim.new(0, 6)
		tPad.PaddingLeft = UDim.new(0, 10)
		tPad.PaddingRight = UDim.new(0, 10)
		tPad.Parent = tBar

		local tList = Instance.new("UIListLayout")
		tList.FillDirection = Enum.FillDirection.Horizontal
		tList.Padding = UDim.new(0, 8)
		tList.Parent = tBar

		-- Content host
		local hostTop = Theme.Metrics.HeaderHeight + Theme.Metrics.TabHeight + 12
		local host = Instance.new("Frame")
		host.Name = "ContentHost"
		host.Size = UDim2.new(1, 0, 1, -hostTop)
		host.Position = UDim2.fromOffset(0, hostTop)
		host.BackgroundTransparency = 1
		host.ClipsDescendants = true
		host.Parent = mainFrame
		contentHost = host

		-- Popup overlay layer (above drawer, viewport-clamped)
		local pLayer = Instance.new("Frame")
		pLayer.Name = "PopupLayer"
		pLayer.Size = UDim2.fromScale(1, 1)
		pLayer.BackgroundTransparency = 1
		pLayer.ZIndex = 35
		pLayer.Parent = gui
		popupLayer = pLayer

		updateResponsiveLayout()
		bindViewportWatcher()
		cameraConn = Core.Connect(workspace:GetPropertyChangedSignal("CurrentCamera"), function()
			bindViewportWatcher()
			updateResponsiveLayout()
		end)
	end

	function ui.Cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		closeActiveDropdown()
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
		table.clear(tabs)
		backdrop = nil
		drawer = nil
		tabBar = nil
		contentHost = nil
		popupLayer = nil
	end

	Core.OnCleanup(function()
		ui.Cleanup()
	end)

	return ui
end

return MobileUI
