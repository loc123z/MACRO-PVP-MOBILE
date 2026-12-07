--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition
	Module: SharedCore/Theme.luau
	Responsibility:
		ZEN UI Modern Dark-Glass / Neon visual identity tokens, typography,
		touch target sizing, and spacing constants for Mobile Edition.
]]

local Theme = {}

Theme.Name = "ZenModernDarkMobile"

Theme.Colors = {
	-- Core Modern Dark Backgrounds
	Obsidian      = Color3.fromRGB(17, 19, 26),
	WindowBg      = Color3.fromRGB(17, 19, 26),
	SidebarBg     = Color3.fromRGB(13, 15, 20),
	TopBarBg      = Color3.fromRGB(13, 15, 20),
	CardBg        = Color3.fromRGB(26, 29, 38),
	CardActiveBg  = Color3.fromRGB(30, 27, 75),
	BadgeBg       = Color3.fromRGB(26, 29, 38),
	InputBg       = Color3.fromRGB(13, 15, 20),
	PopupBg       = Color3.fromRGB(17, 19, 26),
	OverlayBg     = Color3.fromRGB(7, 9, 14),

	-- Accents (Indigo + Emerald/Cyan)
	Accent        = Color3.fromRGB(99, 102, 241),
	AccentLight   = Color3.fromRGB(129, 140, 248),
	AccentDark    = Color3.fromRGB(30, 27, 75),
	AccentGlow    = Color3.fromRGB(165, 180, 252),
	Cyan          = Color3.fromRGB(52, 211, 153),
	CyanMuted     = Color3.fromRGB(16, 185, 129),

	-- Borders & Dividers
	Border        = Color3.fromRGB(42, 47, 61),
	BorderBright  = Color3.fromRGB(99, 102, 241),
	Divider       = Color3.fromRGB(30, 34, 46),

	-- Text (High Contrast)
	TextPrimary   = Color3.fromRGB(248, 250, 252),
	TextSecondary = Color3.fromRGB(148, 163, 184),
	TextMuted     = Color3.fromRGB(148, 163, 184),

	-- Status & Controls
	Success       = Color3.fromRGB(52, 211, 153),
	Warning       = Color3.fromRGB(245, 158, 11),
	Danger        = Color3.fromRGB(252, 165, 165),
	DangerBg      = Color3.fromRGB(42, 21, 25),
	DangerBorder  = Color3.fromRGB(127, 29, 29),
	ToggleOff     = Color3.fromRGB(42, 47, 61),
	Knob          = Color3.fromRGB(248, 250, 252),
}

Theme.Transparency = {
	Window  = 0.08,
	Sidebar = 0.00,
	TopBar  = 0.00,
	Card    = 0.00,
	Popup   = 0.04,
	Overlay = 0.45,
	Border  = 0.00,
}

Theme.Radius = {
	Window  = UDim.new(0, 12),
	Card    = UDim.new(0, 8),
	Control = UDim.new(0, 8),
	Small   = UDim.new(0, 6),
	Pill    = UDim.new(1, 0),
}

Theme.Fonts = {
	Bold     = Enum.Font.GothamBold,
	SemiBold = Enum.Font.GothamSemibold,
	Medium   = Enum.Font.GothamMedium,
	Regular  = Enum.Font.GothamMedium,
	Mono     = Enum.Font.Code,
}

Theme.Metrics = {
	MinTouchTarget = 44,
	RowHeight      = 48,
	ButtonHeight   = 44,
	SliderHeight   = 56,
	InputHeight    = 46,
	HeaderHeight   = 52,
	TabHeight      = 44,
	CardPadding    = 12,
	SectionGap     = 10,
	ControlGap     = 8,
}

Theme.Gradients = {
	AccentCyan = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(99, 102, 241)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(52, 211, 153)),
	}),
	RingGlow = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(99, 102, 241)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 180, 252)),
	}),
	BannerCard = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 29, 38)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 25, 34)),
	}),
}

Theme.Tweens = {
	Fast     = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Smooth   = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Spring   = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	SlowFade = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
}

function Theme.GetPalette()
	return {
		Colors = Theme.Colors,
		Transparency = Theme.Transparency,
		Radius = Theme.Radius,
		Fonts = Theme.Fonts,
		Metrics = Theme.Metrics,
		Gradients = Theme.Gradients,
		Tweens = Theme.Tweens,
	}
end

return Theme
