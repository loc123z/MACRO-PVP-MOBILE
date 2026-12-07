--!strict
--[[
	ZEN AUTO COMBO — Mobile Edition (Standalone Bundle)
	Generated deterministically by ZEN_MOBILE_MODULES/build_mobile.py
	Standard Roblox Luau only: zero exploit APIs, zero loadstring, zero global pollution.
]]

local _MODULES: { [string]: () -> any } = {}
local _CACHE: { [string]: any } = {}

local function _require(name: string): any
	if _CACHE[name] ~= nil then
		return _CACHE[name]
	end
	local loader = _MODULES[name]
	if type(loader) ~= "function" then
		error("ZEN_MOBILE missing module: " .. tostring(name))
	end
	local result = loader()
	_CACHE[name] = result
	return result
end

_MODULES["SharedCore/Core"] = function(): any
	-- [[MODULE_START:SharedCore/Core]]
	--!strict
	--[[
		ZEN AUTO COMBO — Mobile Edition
		Module: SharedCore/Core.luau
		Responsibility:
			Idempotent lifecycle management (Connect, Disconnect, SpawnTask, TrackInstance,
			OnCleanup, Cleanup with cleanedUp/disposed guard), SafeCall, LogError,
			standard PlayerGui helper, safe-area inset helper (GuiService:GetGuiInset()).
			Zero exploit globals, zero global-environment pollution.
	]]

	local Players = game:GetService("Players")
	local GuiService = game:GetService("GuiService")

	type CleanupCallback = () -> ()

	type SafeAreaInsets = {
		Top: number,
		Bottom: number,
		Left: number,
		Right: number,
	}

	type ErrorEntry = {
		Context: string,
		Message: string,
		Timestamp: number,
	}

	type CoreModule = {
		Version: string,
		Platform: string,
		State: {
			Disposed: boolean,
			CleanedUp: boolean,
			ErrorCount: number,
			Errors: { ErrorEntry },
			Connections: { RBXScriptConnection },
			Tasks: { thread },
			Instances: { Instance },
			CleanupCallbacks: { CleanupCallback },
		},
		Reset: () -> (),
		IsDisposed: () -> boolean,
		LogError: (context: string, err: any) -> (),
		SafeCall: (context: string, fn: (...any) -> ...any, ...any) -> (boolean, ...any),
		Connect: (signal: RBXScriptSignal, callback: (...any) -> ()) -> RBXScriptConnection?,
		Disconnect: (conn: RBXScriptConnection?) -> (),
		SpawnTask: (fn: () -> ()) -> thread?,
		CancelTask: (thr: thread?) -> (),
		TrackInstance: <T>(inst: T) -> T,
		UntrackInstance: (inst: Instance?) -> (),
		OnCleanup: (callback: CleanupCallback) -> (),
		Cleanup: () -> (),
		GetLocalPlayer: () -> Player?,
		GetPlayerGui: (timeoutSeconds: number?) -> PlayerGui?,
		GetSafeAreaInsets: () -> SafeAreaInsets,
		GetViewportSize: () -> Vector2,
		ClampToViewport: (x: number, y: number, width: number, height: number, padding: number?) -> (number, number),
	}

	local MAX_ERROR_LOG = 50

	local Core = {} :: CoreModule
	Core.Version = "2.0.0-mobile"
	Core.Platform = "Mobile"

	Core.State = {
		Disposed = false,
		CleanedUp = false,
		ErrorCount = 0,
		Errors = {},
		Connections = {},
		Tasks = {},
		Instances = {},
		CleanupCallbacks = {},
	}

	local function removeFromList<T>(list: { T }, item: T)
		for i = #list, 1, -1 do
			if list[i] == item then
				table.remove(list, i)
				return
			end
		end
	end

	function Core.Reset()
		Core.State.Disposed = false
		Core.State.CleanedUp = false
		Core.State.ErrorCount = 0
		table.clear(Core.State.Errors)
		table.clear(Core.State.Connections)
		table.clear(Core.State.Tasks)
		table.clear(Core.State.Instances)
		table.clear(Core.State.CleanupCallbacks)
	end

	function Core.IsDisposed(): boolean
		return Core.State.Disposed == true
	end

	function Core.LogError(context: string, err: any)
		Core.State.ErrorCount += 1
		local msg = tostring(err)
		local entry: ErrorEntry = {
			Context = tostring(context or "Unknown"),
			Message = msg,
			Timestamp = os.clock(),
		}
		table.insert(Core.State.Errors, entry)
		if #Core.State.Errors > MAX_ERROR_LOG then
			table.remove(Core.State.Errors, 1)
		end
		warn(string.format("[ZEN Mobile][%s] %s", entry.Context, entry.Message))
	end

	function Core.SafeCall(context: string, fn: (...any) -> ...any, ...: any): (boolean, ...any)
		if type(fn) ~= "function" then
			return false, "Invalid callback"
		end
		local results = table.pack(pcall(fn, ...))
		local ok = results[1] == true
		if not ok then
			Core.LogError(context, results[2])
			return false, results[2]
		end
		return true, table.unpack(results, 2, results.n)
	end

	function Core.Connect(signal: RBXScriptSignal, callback: (...any) -> ()): RBXScriptConnection?
		if Core.State.Disposed then
			return nil
		end
		if not signal or type(callback) ~= "function" then
			return nil
		end
		local conn = signal:Connect(function(...: any)
			if Core.State.Disposed then
				return
			end
			callback(...)
		end)
		table.insert(Core.State.Connections, conn)
		return conn
	end

	function Core.Disconnect(conn: RBXScriptConnection?)
		if not conn then
			return
		end
		removeFromList(Core.State.Connections, conn)
		if conn.Connected then
			pcall(function()
				conn:Disconnect()
			end)
		end
	end

	function Core.SpawnTask(fn: () -> ()): thread?
		if Core.State.Disposed or type(fn) ~= "function" then
			return nil
		end
		local thr: thread? = nil
		thr = task.spawn(function()
			local ok, err = pcall(fn :: () -> any)
			if not ok and not Core.State.Disposed then
				Core.LogError("Core.SpawnTask", err)
			end
			if thr then
				removeFromList(Core.State.Tasks, thr)
			end
		end)
		if thr and coroutine.status(thr) ~= "dead" then
			table.insert(Core.State.Tasks, thr)
		end
		return thr
	end

	function Core.CancelTask(thr: thread?)
		if not thr then
			return
		end
		removeFromList(Core.State.Tasks, thr)
		if thr ~= coroutine.running() and coroutine.status(thr) ~= "dead" then
			pcall(task.cancel, thr)
		end
	end

	function Core.TrackInstance<T>(inst: T): T
		if inst ~= nil then
			table.insert(Core.State.Instances, inst :: any)
		end
		return inst
	end

	function Core.UntrackInstance(inst: Instance?)
		if inst ~= nil then
			removeFromList(Core.State.Instances, inst)
		end
	end

	function Core.OnCleanup(callback: CleanupCallback)
		if type(callback) ~= "function" then
			return
		end
		if Core.State.Disposed then
			Core.SafeCall("Core.OnCleanup(Late)", callback)
			return
		end
		table.insert(Core.State.CleanupCallbacks, callback)
	end

	function Core.Cleanup()
		-- Idempotent double-cleanup guard (Phase 0.7 RISK-01)
		if Core.State.CleanedUp or Core.State.Disposed then
			return
		end
		Core.State.CleanedUp = true
		Core.State.Disposed = true

		-- 1. Run registered cleanup callbacks in reverse registration order (LIFO)
		--    so adapters/runners release held actions before UI/Core teardown.
		local callbacks = table.clone(Core.State.CleanupCallbacks)
		table.clear(Core.State.CleanupCallbacks)
		for i = #callbacks, 1, -1 do
			Core.SafeCall("Core.CleanupCallback", callbacks[i])
		end

		-- 2. Disconnect all tracked signal connections
		local conns = table.clone(Core.State.Connections)
		table.clear(Core.State.Connections)
		for _, conn in ipairs(conns) do
			if conn and conn.Connected then
				pcall(function()
					conn:Disconnect()
				end)
			end
		end

		-- 3. Cancel all active tracked tasks (excluding running/dead threads)
		local current = coroutine.running()
		local tasksList = table.clone(Core.State.Tasks)
		table.clear(Core.State.Tasks)
		for _, thr in ipairs(tasksList) do
			if thr and thr ~= current and coroutine.status(thr) ~= "dead" then
				pcall(task.cancel, thr)
			end
		end

		-- 4. Destroy all tracked UI/workspace instances
		local instances = table.clone(Core.State.Instances)
		table.clear(Core.State.Instances)
		for i = #instances, 1, -1 do
			local inst = instances[i]
			if inst and inst.Parent ~= nil then
				pcall(function()
					inst:Destroy()
				end)
			end
		end
	end

	function Core.GetLocalPlayer(): Player?
		return Players.LocalPlayer
	end

	function Core.GetPlayerGui(timeoutSeconds: number?): PlayerGui?
		local player = Players.LocalPlayer
		if not player then
			return nil
		end
		local existing = player:FindFirstChildOfClass("PlayerGui")
		if existing then
			return existing
		end
		local waited = player:WaitForChild("PlayerGui", timeoutSeconds or 5)
		if waited and waited:IsA("PlayerGui") then
			return waited
		end
		return nil
	end

	function Core.GetSafeAreaInsets(): SafeAreaInsets
		local topLeft, bottomRight = Vector2.zero, Vector2.zero
		local ok, tl, br = pcall(function(): (any, any)
			return GuiService:GetGuiInset()
		end)
		if ok and typeof(tl) == "Vector2" then
			topLeft = tl
		end
		if ok and typeof(br) == "Vector2" then
			bottomRight = br
		end
		return {
			Top = math.max(0, topLeft.Y),
			Bottom = math.max(0, bottomRight.Y),
			Left = math.max(0, topLeft.X),
			Right = math.max(0, bottomRight.X),
		}
	end

	function Core.GetViewportSize(): Vector2
		local cam = workspace.CurrentCamera
		if cam then
			local vp = cam.ViewportSize
			if vp.X > 0 and vp.Y > 0 then
				return vp
			end
		end
		return Vector2.new(844, 390)
	end

	function Core.ClampToViewport(
		x: number,
		y: number,
		width: number,
		height: number,
		padding: number?
	): (number, number)
		local vp = Core.GetViewportSize()
		local insets = Core.GetSafeAreaInsets()
		local pad = padding or 8

		local minX = insets.Left + pad
		local minY = insets.Top + pad
		local maxX = math.max(minX, vp.X - insets.Right - width - pad)
		local maxY = math.max(minY, vp.Y - insets.Bottom - height - pad)

		return math.clamp(math.floor(x + 0.5), minX, maxX), math.clamp(math.floor(y + 0.5), minY, maxY)
	end

	return Core

	-- [[MODULE_END:SharedCore/Core]]
end

_MODULES["SharedCore/Theme"] = function(): any
	-- [[MODULE_START:SharedCore/Theme]]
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

	-- [[MODULE_END:SharedCore/Theme]]
end

_MODULES["SharedCore/ComboSequence"] = function(): any
	-- [[MODULE_START:SharedCore/ComboSequence]]
	--!strict
	--[[
		ZEN AUTO COMBO — Mobile Edition
		Module: SharedCore/ComboSequence.luau
		Responsibility:
			Pure Luau combo sequence parser (ParseSequence), step validation,
			slot-to-sequence serialization, and ZEN1-... ComboShare binary codec
			(CRC16-CCITT + Base64URL). Zero platform or exploit dependencies.
	]]

	type ComboStep = {
		Kind: "Slot" | "Skill",
		Key: string,
		ToolType: string?,
		IsClick: boolean?,
		NoToolRequired: boolean?,
		HoldDuration: number,
		DelayAfter: number?,
		Jumps: number?,
		Backup: string?,
		SoruAim: boolean?,
		RaceV3: boolean?,
		M1: boolean?,
		Label: string,
	}

	type ComboBlock = {
		Enabled: boolean,
		Mode: "TAP" | "HOLD" | "CHẠM",
		Hold: number,
		Weapon: string,
		Skill: string,
		Jumps: number,
		Backup: string,
		Delay: number,
		soruAim: boolean?,
		raceV3: boolean?,
		m1: boolean?,
	}

	type ComboSlot = {
		Name: string,
		ExtraActions: {
			SoruAim: boolean,
			RaceV3: boolean,
			BlockM1: boolean,
		},
		Blocks: { ComboBlock },
	}

	local ComboSequence = {}

	ComboSequence.PREFIX = "ZEN1-"
	ComboSequence.FORMAT_VERSION = 1
	ComboSequence.MAX_CODE_LEN = 2048
	ComboSequence.MAX_BLOCKS = 32
	ComboSequence.MAX_NAME_BYTES = 64

	ComboSequence.WEAPON_LIST = { "Melee", "Fruit", "Sword", "Gun" }
	ComboSequence.SKILL_LIST = { "M1", "Z", "X", "C", "V", "F" }
	ComboSequence.BACKUP_LIST = {
		"Không Có",
		"Melee:Z",
		"Melee:X",
		"Melee:C",
		"Fruit:Z",
		"Fruit:X",
		"Sword:Z",
		"Sword:X",
		"Gun:Z",
		"Gun:X",
	}

	local VALID_SLOTS: { [string]: boolean } = {
		["1"] = true,
		["2"] = true,
		["3"] = true,
		["4"] = true,
		["5"] = true,
		["6"] = true,
		["7"] = true,
		["8"] = true,
		["9"] = true,
	}

	local VALID_SKILLS: { [string]: boolean } = {
		Z = true,
		X = true,
		C = true,
		V = true,
		F = true,
		R = true,
		T = true,
		E = true,
		Q = true,
		G = true,
		B = true,
		N = true,
	}

	local B64URL_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
	local B64URL_MAP: { [number]: number } = {}
	for i = 1, #B64URL_ALPHABET do
		B64URL_MAP[string.byte(B64URL_ALPHABET, i)] = i - 1
	end

	local function indexOf(list: { string }, val: string?): number
		for idx, item in ipairs(list) do
			if item == val then
				return idx - 1
			end
		end
		return 0
	end

	local function crc16(bytes: { number }, len: number): number
		local crc = 0xFFFF
		for i = 1, len do
			crc = bit32.bxor(crc, bit32.lshift(bytes[i], 8))
			for _ = 1, 8 do
				if bit32.band(crc, 0x8000) ~= 0 then
					crc = bit32.band(bit32.bxor(bit32.lshift(crc, 1), 0x1021), 0xFFFF)
				else
					crc = bit32.band(bit32.lshift(crc, 1), 0xFFFF)
				end
			end
		end
		return crc
	end

	local function base64UrlEncode(bytes: { number }): string
		local out: { string } = {}
		local n = #bytes
		local i = 1
		while i <= n do
			local b1 = bytes[i]
			local b2 = bytes[i + 1]
			local b3 = bytes[i + 2]
			local v = bit32.lshift(b1, 16) + bit32.lshift(b2 or 0, 8) + (b3 or 0)

			local c1 = bit32.band(bit32.rshift(v, 18), 63) + 1
			local c2 = bit32.band(bit32.rshift(v, 12), 63) + 1
			table.insert(out, string.sub(B64URL_ALPHABET, c1, c1))
			table.insert(out, string.sub(B64URL_ALPHABET, c2, c2))

			if b2 ~= nil then
				local c3 = bit32.band(bit32.rshift(v, 6), 63) + 1
				table.insert(out, string.sub(B64URL_ALPHABET, c3, c3))
			end
			if b3 ~= nil then
				local c4 = bit32.band(v, 63) + 1
				table.insert(out, string.sub(B64URL_ALPHABET, c4, c4))
			end
			i += 3
		end
		return table.concat(out)
	end

	local function base64UrlDecode(str: string): (boolean, any)
		if type(str) ~= "string" or #str < 2 then
			return false, "Code is too short"
		end
		if (#str % 4) == 1 then
			return false, "Invalid code length"
		end
		local out: { number } = {}
		local len = #str
		local i = 1
		while i <= len do
			local v1 = B64URL_MAP[string.byte(str, i)]
			local v2 = B64URL_MAP[string.byte(str, i + 1)]
			if v1 == nil or v2 == nil then
				return false, "Code contains invalid characters"
			end
			local b3ch = (i + 2 <= len) and string.byte(str, i + 2) or nil
			local b4ch = (i + 3 <= len) and string.byte(str, i + 3) or nil
			local v3 = b3ch and B64URL_MAP[b3ch] or nil
			local v4 = b4ch and B64URL_MAP[b4ch] or nil
			if (b3ch and v3 == nil) or (b4ch and v4 == nil) then
				return false, "Code contains invalid characters"
			end

			local v = bit32.lshift(v1, 18)
				+ bit32.lshift(v2, 12)
				+ (v3 and bit32.lshift(v3, 6) or 0)
				+ (v4 or 0)

			table.insert(out, bit32.band(bit32.rshift(v, 16), 0xFF))
			if v3 ~= nil then
				table.insert(out, bit32.band(bit32.rshift(v, 8), 0xFF))
			end
			if v4 ~= nil then
				table.insert(out, bit32.band(v, 0xFF))
			end
			i += 4
		end
		return true, out
	end

	local function trimUtf8Bytes(str: string, maxBytes: number): string
		local s = tostring(str or "")
		if #s <= maxBytes then
			return s
		end
		local cut = string.sub(s, 1, maxBytes)
		while #cut > 0 do
			local lastByte = string.byte(cut, #cut)
			if lastByte < 0x80 or lastByte >= 0xC0 then
				break
			end
			cut = string.sub(cut, 1, #cut - 1)
		end
		if #cut > 0 and string.byte(cut, #cut) >= 0xC0 then
			cut = string.sub(cut, 1, #cut - 1)
		end
		return cut
	end

	function ComboSequence.ParseSequence(seqText: string): { ComboStep }
		local steps: { ComboStep } = {}
		for token in string.gmatch(tostring(seqText or ""), "[^,]+") do
			local clean = string.gsub(token, "^%s*(.-)%s*$", "%1")
			if #clean > 0 then
				if VALID_SLOTS[clean] then
					table.insert(steps, {
						Kind = "Slot",
						Key = clean,
						HoldDuration = 0,
						Label = "Slot " .. clean,
					})
				else
					local parenKey, parenSec = string.match(clean, "^([A-Za-z])%((%d+%.?%d*)s?%)$")
					if parenKey and parenSec then
						local k = string.upper(parenKey)
						local sec = tonumber(parenSec) or 0
						if VALID_SKILLS[k] then
							table.insert(steps, {
								Kind = "Skill",
								Key = k,
								HoldDuration = math.clamp(sec, 0, 10),
								Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
							})
						end
					else
						local holdKey, holdSecStr = string.match(clean, "^([A-Za-z]):(%d+%.?%d*)s?$")
						if holdKey and holdSecStr then
							local k = string.upper(holdKey)
							local sec = tonumber(holdSecStr) or 0
							if VALID_SKILLS[k] then
								table.insert(steps, {
									Kind = "Skill",
									Key = k,
									HoldDuration = math.clamp(sec, 0, 10),
									Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
								})
							end
						else
							local tTypeHold, kHold, secHold = string.match(clean, "^([^:]+):([A-Za-z0-9]+):([%d%.]+)s?$")
							if not tTypeHold then
								tTypeHold, kHold, secHold = string.match(clean, "^([^:]+):([A-Za-z0-9]+)%(([%d%.]+)s?%)$")
							end
							if tTypeHold and kHold and secHold then
								local k = string.upper(kHold)
								local dur = math.clamp(tonumber(secHold) or 0, 0, 8)
								if VALID_SKILLS[k] then
									table.insert(steps, {
										Kind = "Skill",
										ToolType = tTypeHold,
										Key = k,
										HoldDuration = dur,
										Label = string.format("%s:%s(%.1fs)", tTypeHold, k, dur),
									})
								end
							else
								local toolType, keyPart = string.match(clean, "^([^:]+):([A-Za-z0-9]+)$")
								if toolType and keyPart then
									local k = string.upper(keyPart)
									if k == "M1" or k == "CLICK" then
										table.insert(steps, {
											Kind = "Skill",
											IsClick = true,
											ToolType = toolType,
											Key = "M1",
											HoldDuration = 0,
											Label = toolType .. ":M1",
										})
									elseif VALID_SKILLS[k] then
										table.insert(steps, {
											Kind = "Skill",
											ToolType = toolType,
											Key = k,
											HoldDuration = 0,
											Label = toolType .. ":" .. k,
										})
									end
								else
									local k = string.upper(clean)
									if k == "M1" or k == "CLICK" then
										table.insert(steps, {
											Kind = "Skill",
											IsClick = true,
											Key = "M1",
											HoldDuration = 0,
											Label = "M1",
										})
									elseif k == "SORU" then
										table.insert(steps, {
											Kind = "Skill",
											NoToolRequired = true,
											Key = "R",
											HoldDuration = 0,
											Label = "SORU",
										})
									elseif k == "V3" or k == "RACE" then
										table.insert(steps, {
											Kind = "Skill",
											NoToolRequired = true,
											Key = "T",
											HoldDuration = 0,
											Label = "V3",
										})
									elseif VALID_SKILLS[k] then
										table.insert(steps, {
											Kind = "Skill",
											Key = k,
											HoldDuration = 0,
											Label = k,
										})
									end
								end
							end
						end
					end
				end
			end
		end
		return steps
	end

	function ComboSequence.ValidateSteps(steps: { ComboStep }): (boolean, string?)
		if type(steps) ~= "table" or #steps == 0 then
			return false, "Sequence has no valid steps"
		end
		if #steps > ComboSequence.MAX_BLOCKS then
			return false, string.format("Sequence exceeds max %d steps", ComboSequence.MAX_BLOCKS)
		end
		for idx, step in ipairs(steps) do
			if type(step) ~= "table" or type(step.Key) ~= "string" or #step.Key == 0 then
				return false, string.format("Invalid step at index %d", idx)
			end
			if step.HoldDuration < 0 or step.HoldDuration > 10 then
				return false, string.format("Hold duration out of bounds at step %d", idx)
			end
		end
		return true, nil
	end

	function ComboSequence.SlotToSteps(slot: ComboSlot): ({ ComboStep }, string)
		local steps: { ComboStep } = {}
		local tokens: { string } = {}
		local blocks = type(slot) == "table" and type(slot.Blocks) == "table" and slot.Blocks or {}
		for _, blk in ipairs(blocks) do
			if type(blk) == "table" and blk.Enabled ~= false then
				local weapon = tostring(blk.Weapon or "Melee")
				local skill = string.upper(tostring(blk.Skill or "Z"))
				local isHold = blk.Mode == "HOLD" and skill ~= "M1"
				local holdDur = isHold and math.clamp(tonumber(blk.Hold) or 0.5, 0.1, 4.0) or 0
				local delayAfter = math.clamp(tonumber(blk.Delay) or 0.08, 0.02, 4.0)
				local jumps = math.clamp(math.floor((tonumber(blk.Jumps) or 0) + 0.5), 0, 3)

				local tok = isHold and string.format("%s:%s(%.1fs)", weapon, skill, holdDur)
					or string.format("%s:%s", weapon, skill)
				table.insert(tokens, tok)

				table.insert(steps, {
					Kind = "Skill",
					ToolType = weapon,
					Key = skill,
					IsClick = (skill == "M1"),
					HoldDuration = holdDur,
					DelayAfter = delayAfter,
					Jumps = jumps,
					Backup = blk.Backup,
					SoruAim = blk.soruAim == true,
					RaceV3 = blk.raceV3 == true,
					M1 = blk.m1 == true,
					Label = tok,
				})
			end
		end
		return steps, table.concat(tokens, ", ")
	end

	function ComboSequence.EncodeShare(slot: ComboSlot): (boolean, string)
		if type(slot) ~= "table" then
			return false, "Invalid combo data"
		end
		local blocks = type(slot.Blocks) == "table" and slot.Blocks or {}
		if #blocks == 0 then
			return false, "Slot has no blocks to share"
		end
		if #blocks > ComboSequence.MAX_BLOCKS then
			return false, string.format("Exceeds max %d blocks", ComboSequence.MAX_BLOCKS)
		end

		local bytes: { number } = {}
		table.insert(bytes, ComboSequence.FORMAT_VERSION)

		local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions
			or { SoruAim = false, RaceV3 = false, BlockM1 = false }
		local extraMask = (extra.SoruAim and 1 or 0) + (extra.RaceV3 and 2 or 0) + (extra.BlockM1 and 4 or 0)
		table.insert(bytes, extraMask)

		local cleanName = trimUtf8Bytes(slot.Name or "Shared Combo", ComboSequence.MAX_NAME_BYTES)
		table.insert(bytes, #cleanName)
		for i = 1, #cleanName do
			table.insert(bytes, string.byte(cleanName, i))
		end

		table.insert(bytes, #blocks)
		for _, blk in ipairs(blocks) do
			local enabledBit = (blk.Enabled ~= false) and 1 or 0
			local modeBit = (blk.Mode == "HOLD") and 1 or 0
			local weaponIdx = indexOf(ComboSequence.WEAPON_LIST, blk.Weapon)
			local skillIdx = indexOf(ComboSequence.SKILL_LIST, blk.Skill)
			local byte1 = bit32.lshift(enabledBit, 7)
				+ bit32.lshift(modeBit, 6)
				+ bit32.lshift(bit32.band(weaponIdx, 3), 4)
				+ bit32.band(skillIdx, 15)

			local jumps = math.clamp(math.floor((tonumber(blk.Jumps) or 0) + 0.5), 0, 3)
			local backupIdx = indexOf(ComboSequence.BACKUP_LIST, blk.Backup)
			local soruBit = (blk.soruAim == true) and 1 or 0
			local v3Bit = (blk.raceV3 == true) and 1 or 0
			local byte2 = bit32.lshift(jumps, 6)
				+ bit32.lshift(bit32.band(backupIdx, 15), 2)
				+ bit32.lshift(soruBit, 1)
				+ v3Bit

			local m1Bit = (blk.m1 == true) and 1 or 0
			local holdTenths = math.clamp(math.floor((tonumber(blk.Hold) or 0.5) * 10 + 0.5), 1, 40)
			local byte3 = bit32.lshift(m1Bit, 7) + bit32.band(holdTenths, 127)

			local delayVal = math.clamp(tonumber(blk.Delay) or 0.08, 0.02, 4.00)
			local delayEncoded = if delayVal <= 2.00
				then math.clamp(math.floor(delayVal * 100 + 0.5), 2, 200)
				else (200 + math.clamp(math.floor((delayVal - 2.00) * 20 + 0.5), 1, 40))

			table.insert(bytes, byte1)
			table.insert(bytes, byte2)
			table.insert(bytes, byte3)
			table.insert(bytes, delayEncoded)
		end

		local sum = crc16(bytes, #bytes)
		table.insert(bytes, bit32.band(bit32.rshift(sum, 8), 0xFF))
		table.insert(bytes, bit32.band(sum, 0xFF))

		local code = ComboSequence.PREFIX .. base64UrlEncode(bytes)
		if #code > ComboSequence.MAX_CODE_LEN then
			return false, "Share code exceeds max length"
		end
		return true, code
	end

	function ComboSequence.DecodeShare(rawInput: string): (boolean, any)
		if type(rawInput) ~= "string" then
			return false, "Invalid share code"
		end
		local trimmed = (string.gsub(rawInput, "%s+", ""))
		if #trimmed == 0 then
			return false, "Share code is empty"
		end
		if #trimmed > ComboSequence.MAX_CODE_LEN then
			return false, string.format("Share code exceeds %d chars", ComboSequence.MAX_CODE_LEN)
		end
		if string.sub(trimmed, 1, #ComboSequence.PREFIX) ~= ComboSequence.PREFIX then
			return false, "Code must start with " .. ComboSequence.PREFIX
		end

		local payloadStr = string.sub(trimmed, #ComboSequence.PREFIX + 1)
		local okB64, bytesOrErr = base64UrlDecode(payloadStr)
		if not okB64 then
			return false, bytesOrErr
		end
		local bytes = bytesOrErr :: { number }
		if #bytes < 7 then
			return false, "Share code data is truncated"
		end

		local payloadLen = #bytes - 2
		local expectedCrc = bit32.lshift(bytes[payloadLen + 1], 8) + bytes[payloadLen + 2]
		local actualCrc = crc16(bytes, payloadLen)
		if expectedCrc ~= actualCrc then
			return false, "Checksum mismatch"
		end

		local pos = 1
		local version = bytes[pos]
		pos += 1
		if version ~= ComboSequence.FORMAT_VERSION then
			return false, "Unsupported share code version"
		end

		local extraMask = bytes[pos]
		pos += 1
		local nameLen = bytes[pos]
		pos += 1
		if nameLen > ComboSequence.MAX_NAME_BYTES or (pos + nameLen) > payloadLen then
			return false, "Invalid combo name length"
		end

		local nameChars: { string } = {}
		for i = 1, nameLen do
			table.insert(nameChars, string.char(bytes[pos + i - 1]))
		end
		pos += nameLen

		local blockCount = bytes[pos]
		pos += 1
		if blockCount == 0 or blockCount > ComboSequence.MAX_BLOCKS then
			return false, "Invalid block count"
		end
		if (pos + blockCount * 4 - 1) ~= payloadLen then
			return false, "Block payload length mismatch"
		end

		local blocks: { ComboBlock } = {}
		for _ = 1, blockCount do
			local byte1 = bytes[pos]
			local byte2 = bytes[pos + 1]
			local byte3 = bytes[pos + 2]
			local byte4 = bytes[pos + 3]
			pos += 4

			local enabled = bit32.band(bit32.rshift(byte1, 7), 1) == 1
			local mode: "HOLD" | "CHẠM" = if bit32.band(bit32.rshift(byte1, 6), 1) == 1 then "HOLD" else "CHẠM"
			local weaponIdx = bit32.band(bit32.rshift(byte1, 4), 3) + 1
			local skillIdx = bit32.band(byte1, 15) + 1

			local jumps = bit32.band(bit32.rshift(byte2, 6), 3)
			local backupIdx = bit32.band(bit32.rshift(byte2, 2), 15) + 1
			local soruAim = bit32.band(bit32.rshift(byte2, 1), 1) == 1
			local raceV3 = bit32.band(byte2, 1) == 1

			local m1 = bit32.band(bit32.rshift(byte3, 7), 1) == 1
			local holdSec = math.clamp(bit32.band(byte3, 127) / 10, 0.1, 4.0)
			local delaySec = if byte4 <= 200
				then math.clamp(byte4 / 100, 0.02, 2.00)
				else math.clamp(2.00 + (byte4 - 200) / 20, 2.05, 4.00)

			table.insert(blocks, {
				Enabled = enabled,
				Mode = mode,
				Hold = holdSec,
				Weapon = ComboSequence.WEAPON_LIST[weaponIdx] or "Melee",
				Skill = ComboSequence.SKILL_LIST[skillIdx] or "Z",
				Jumps = jumps,
				Backup = ComboSequence.BACKUP_LIST[backupIdx] or "Không Có",
				Delay = delaySec,
				soruAim = soruAim,
				raceV3 = raceV3,
				m1 = m1,
			})
		end

		local decodedSlot: ComboSlot = {
			Name = if #nameChars > 0 then table.concat(nameChars) else "Shared Combo",
			ExtraActions = {
				SoruAim = bit32.band(extraMask, 1) ~= 0,
				RaceV3 = bit32.band(extraMask, 2) ~= 0,
				BlockM1 = bit32.band(extraMask, 4) ~= 0,
			},
			Blocks = blocks,
		}
		return true, decodedSlot
	end

	function ComboSequence.FormatPreview(slot: ComboSlot): (string, string)
		if type(slot) ~= "table" then
			return "No Data", ""
		end
		local blocks = type(slot.Blocks) == "table" and slot.Blocks or {}
		local tokens: { string } = {}
		local enabledCount = 0
		for _, b in ipairs(blocks) do
			if type(b) == "table" and b.Enabled ~= false then
				enabledCount += 1
				local w = tostring(b.Weapon or "Melee")
				local s = tostring(b.Skill or "Z")
				local tok = if b.Mode == "HOLD" and s ~= "M1"
					then string.format("%s:%s(%.1fs)", w, s, tonumber(b.Hold) or 0.5)
					else string.format("%s:%s", w, s)
				if (tonumber(b.Jumps) or 0) > 0 then
					tok ..= string.format("[J%d]", tonumber(b.Jumps) or 0)
				end
				table.insert(tokens, tok)
			end
		end
		local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions
			or { SoruAim = false, RaceV3 = false, BlockM1 = false }
		local ex: { string } = {}
		if extra.SoruAim then
			table.insert(ex, "Soru")
		end
		if extra.RaceV3 then
			table.insert(ex, "V3")
		end
		if extra.BlockM1 then
			table.insert(ex, "M1")
		end
		local exStr = if #ex > 0 then table.concat(ex, ", ") else "None"
		local seqStr = if #tokens > 0 then table.concat(tokens, " -> ") else "(Empty)"

		local title = string.format("%s (%d/%d skills)", tostring(slot.Name or "Combo"), enabledCount, #blocks)
		local desc = string.format("Extras: %s | %s", exStr, seqStr)
		return title, desc
	end

	-- Aliases for backward compatibility with ComboShare API
	ComboSequence.Encode = ComboSequence.EncodeShare
	ComboSequence.Decode = ComboSequence.DecodeShare

	return ComboSequence

	-- [[MODULE_END:SharedCore/ComboSequence]]
end

_MODULES["SharedCore/ConfigStore"] = function(): any
	-- [[MODULE_START:SharedCore/ConfigStore]]
	--!strict
	--[[
		ZEN AUTO COMBO — Mobile Edition
		Module: SharedCore/ConfigStore.luau
		Responsibility:
			Backwards-compatible configuration & profile store supporting:
			- autocombo (Sequence, StepDelay, EquipDelay, LoopEnabled)
			- cooldownhud (ConfigVersion, Enabled, PosX, PosY, Scale)
			- mobile_settings (ShowFloatingCombo, ShowMenuPill, CompactHUD, SafeAreaPadding)
			- profiles (CustomComboBuilder slots)
			Uses standard HttpService JSON encode/decode, in-memory persistence,
			and optional clean storage hooks (e.g. DataStore/Remote bridge) without exploit file I/O.
	]]

	local HttpService = game:GetService("HttpService")

	type StorageBackend = {
		Read: (key: string) -> string?,
		Write: (key: string, jsonPayload: string) -> boolean,
	}

	type AutoComboConfig = {
		Sequence: string,
		StepDelay: number,
		EquipDelay: number,
		LoopEnabled: boolean,
		AutoEquip: boolean,
	}

	type CooldownHudConfig = {
		ConfigVersion: number,
		Enabled: boolean,
		PosX: number,
		PosY: number,
		Scale: number,
	}

	type MobileSettingsConfig = {
		ShowMenuPill: boolean,
		ShowComboPill: boolean,
		SafeAreaPadding: number,
		DragThresholdPx: number,
		TapDebounceSec: number,
	}

	type ConfigSchema = {
		SchemaVersion: number,
		autocombo: AutoComboConfig,
		cooldownhud: CooldownHudConfig,
		mobile_settings: MobileSettingsConfig,
		profiles: { [string]: any },
	}

	local ConfigStore = {}

	local DEFAULT_CONFIG: ConfigSchema = {
		SchemaVersion = 2,
		autocombo = {
			Sequence = "Melee:Z, Melee:X, Sword:Z, Fruit:C(0.6s)",
			StepDelay = 0.12,
			EquipDelay = 0.08,
			LoopEnabled = false,
			AutoEquip = true,
		},
		cooldownhud = {
			ConfigVersion = 1,
			Enabled = true,
			PosX = 24,
			PosY = 120,
			Scale = 1.0,
		},
		mobile_settings = {
			ShowMenuPill = true,
			ShowComboPill = true,
			SafeAreaPadding = 12,
			DragThresholdPx = 8,
			TapDebounceSec = 0.18,
		},
		profiles = {},
	}

	local function deepCopy(val: any): any
		if type(val) ~= "table" then
			return val
		end
		local copy = {}
		for k, v in pairs(val) do
			copy[k] = deepCopy(v)
		end
		return copy
	end

	local function mergeDefaults(target: { [string]: any }, defaults: { [string]: any })
		for k, defVal in pairs(defaults) do
			if target[k] == nil then
				target[k] = deepCopy(defVal)
			elseif type(defVal) == "table" and type(target[k]) == "table" then
				mergeDefaults(target[k], defVal)
			elseif type(target[k]) ~= type(defVal) then
				target[k] = deepCopy(defVal)
			end
		end
	end

	local currentConfig: ConfigSchema = deepCopy(DEFAULT_CONFIG)
	local storageBackend: StorageBackend? = nil
	local listeners: { (section: string, data: any) -> () } = {}

	function ConfigStore.GetDefaults(): ConfigSchema
		return deepCopy(DEFAULT_CONFIG)
	end

	function ConfigStore.SetBackend(backend: StorageBackend?)
		storageBackend = backend
	end

	function ConfigStore.EncodeJson(tbl: any): (boolean, string)
		local ok, encoded = pcall(function(): any
			return HttpService:JSONEncode(tbl)
		end)
		if ok and type(encoded) == "string" then
			return true, encoded
		end
		return false, tostring(encoded)
	end

	function ConfigStore.DecodeJson(raw: string): (boolean, any)
		if type(raw) ~= "string" or #raw == 0 then
			return false, "Empty JSON input"
		end
		local ok, decoded = pcall(function(): any
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			return true, decoded
		end
		return false, tostring(decoded)
	end

	function ConfigStore.Load(storageKey: string?): ConfigSchema
		local key = storageKey or "zen_mobile_config"
		if storageBackend and type(storageBackend.Read) == "function" then
			local okRead, raw = pcall(storageBackend.Read, key)
			if okRead and type(raw) == "string" and #raw > 0 then
				local okDec, parsed = ConfigStore.DecodeJson(raw)
				if okDec and type(parsed) == "table" then
					mergeDefaults(parsed, DEFAULT_CONFIG :: any)
					currentConfig = parsed :: ConfigSchema
					return currentConfig
				end
			end
		end
		mergeDefaults(currentConfig :: any, DEFAULT_CONFIG :: any)
		return currentConfig
	end

	function ConfigStore.Save(storageKey: string?): boolean
		local key = storageKey or "zen_mobile_config"
		if not storageBackend or type(storageBackend.Write) ~= "function" then
			return true
		end
		local okEnc, payload = ConfigStore.EncodeJson(currentConfig)
		if not okEnc then
			return false
		end
		local okWrite, res = pcall(storageBackend.Write, key, payload)
		return okWrite and res ~= false
	end

	function ConfigStore.GetAll(): ConfigSchema
		return currentConfig
	end

	function ConfigStore.GetSection(sectionName: string): any
		local cfgAny = currentConfig :: any
		if cfgAny[sectionName] == nil then
			local defAny = DEFAULT_CONFIG :: any
			if defAny[sectionName] ~= nil then
				cfgAny[sectionName] = deepCopy(defAny[sectionName])
			else
				cfgAny[sectionName] = {}
			end
		end
		return cfgAny[sectionName]
	end

	function ConfigStore.UpdateSection(sectionName: string, patch: { [string]: any })
		if type(patch) ~= "table" then
			return
		end
		local sec = ConfigStore.GetSection(sectionName)
		if type(sec) ~= "table" then
			return
		end
		for k, v in pairs(patch) do
			sec[k] = v
		end
		for _, cb in ipairs(listeners) do
			pcall(cb, sectionName, sec)
		end
	end

	function ConfigStore.OnChanged(callback: (section: string, data: any) -> ()): () -> ()
		table.insert(listeners, callback)
		return function()
			for i = #listeners, 1, -1 do
				if listeners[i] == callback then
					table.remove(listeners, i)
					return
				end
			end
		end
	end

	function ConfigStore.Reset()
		currentConfig = deepCopy(DEFAULT_CONFIG)
		table.clear(listeners)
	end

	return ConfigStore

	-- [[MODULE_END:SharedCore/ConfigStore]]
end

_MODULES["MobilePlatform/TouchInputManager"] = function(): any
	-- [[MODULE_START:MobilePlatform/TouchInputManager]]
	--!strict
	--[[
		ZEN AUTO COMBO — Mobile Edition
		Module: MobilePlatform/TouchInputManager.luau
		Responsibility:
			Standard Roblox UserInputService touch manager with:
			- Strict activeInput multi-touch isolation
			- Tap-vs-drag threshold (>= 6px)
			- Anti-double-tap debounce
			- Automatic cleanup on InputEnded / TouchEnded / Cleanup
			No hover, no mouse cursor dependencies, no PC hotkeys.
	]]

	local UserInputService = game:GetService("UserInputService")

	type DragTapOptions = {
		DragThresholdPx: number?,
		TapDebounceSec: number?,
		OnTap: (() -> ())?,
		OnDragStart: ((startPos: Vector2) -> ())?,
		OnDragMove: ((delta: Vector2, currentPos: Vector2) -> ())?,
		OnDragEnd: ((endPos: Vector2, wasDragged: boolean) -> ())?,
	}

	type SliderTouchOptions = {
		OnValuePosition: (screenPos: Vector2) -> (),
		OnDragEnd: (() -> ())?,
	}

	type TouchHandle = {
		Disconnect: () -> (),
		Reset: () -> (),
		IsActive: () -> boolean,
	}

	local MIN_DRAG_THRESHOLD_PX = 6

	local TouchInputManager = {}

	function TouchInputManager.Create(Core: any)
		local manager = {}
		local activeHandles: { TouchHandle } = {}
		local cleanedUp = false

		local function isValidTouch(input: InputObject): boolean
			return input.UserInputType == Enum.UserInputType.Touch
		end

		function manager.AttachTapAndDrag(target: GuiObject, opts: DragTapOptions): TouchHandle
			local threshold = math.max(MIN_DRAG_THRESHOLD_PX, tonumber(opts.DragThresholdPx) or 8)
			local debounceSec = math.max(0.05, tonumber(opts.TapDebounceSec) or 0.18)

			local activeInput: InputObject? = nil
			local startPos = Vector2.zero
			local dragging = false
			local lastTapClock = 0
			local conns: { RBXScriptConnection } = {}

			local function resetState()
				activeInput = nil
				dragging = false
			end

			local function addConn(sig: RBXScriptSignal, fn: (...any) -> ())
				local c = Core.Connect(sig, fn)
				if c then
					table.insert(conns, c)
				end
			end

			addConn(target.InputBegan, function(input: InputObject)
				if cleanedUp or activeInput ~= nil then
					return
				end
				if not isValidTouch(input) then
					return
				end
				activeInput = input
				startPos = Vector2.new(input.Position.X, input.Position.Y)
				dragging = false
			end)

			addConn(UserInputService.InputChanged, function(input: InputObject)
				if cleanedUp or activeInput == nil or input ~= activeInput then
					return
				end
				local curPos = Vector2.new(input.Position.X, input.Position.Y)
				local delta = curPos - startPos
				if not dragging and delta.Magnitude >= threshold then
					dragging = true
					if opts.OnDragStart then
						Core.SafeCall("TouchInputManager.OnDragStart", opts.OnDragStart, startPos)
					end
				end
				if dragging and opts.OnDragMove then
					Core.SafeCall("TouchInputManager.OnDragMove", opts.OnDragMove, delta, curPos)
				end
			end)

			local function handleEnd(input: InputObject)
				if activeInput == nil or input ~= activeInput then
					return
				end
				local endPos = Vector2.new(input.Position.X, input.Position.Y)
				local wasDragged = dragging
				resetState()

				if wasDragged then
					if opts.OnDragEnd then
						Core.SafeCall("TouchInputManager.OnDragEnd", opts.OnDragEnd, endPos, true)
					end
				else
					local now = os.clock()
					if (now - lastTapClock) >= debounceSec then
						lastTapClock = now
						if opts.OnTap then
							Core.SafeCall("TouchInputManager.OnTap", opts.OnTap)
						end
					end
					if opts.OnDragEnd then
						Core.SafeCall("TouchInputManager.OnDragEnd", opts.OnDragEnd, endPos, false)
					end
				end
			end

			addConn(UserInputService.InputEnded, handleEnd)
			addConn(UserInputService.TouchEnded, function(input: InputObject)
				handleEnd(input)
			end)

			local handle: TouchHandle = {
				Disconnect = function()
					resetState()
					for _, c in ipairs(conns) do
						Core.Disconnect(c)
					end
					table.clear(conns)
				end,
				Reset = resetState,
				IsActive = function(): boolean
					return activeInput ~= nil
				end,
			}
			table.insert(activeHandles, handle)
			return handle
		end

		function manager.AttachSliderTouch(track: GuiObject, opts: SliderTouchOptions): TouchHandle
			local activeInput: InputObject? = nil
			local conns: { RBXScriptConnection } = {}

			local function resetState()
				activeInput = nil
			end

			local function addConn(sig: RBXScriptSignal, fn: (...any) -> ())
				local c = Core.Connect(sig, fn)
				if c then
					table.insert(conns, c)
				end
			end

			addConn(track.InputBegan, function(input: InputObject)
				if cleanedUp or activeInput ~= nil then
					return
				end
				if not isValidTouch(input) then
					return
				end
				activeInput = input
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				Core.SafeCall("TouchInputManager.SliderBegin", opts.OnValuePosition, pos)
			end)

			addConn(UserInputService.InputChanged, function(input: InputObject)
				if cleanedUp or activeInput == nil or input ~= activeInput then
					return
				end
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				Core.SafeCall("TouchInputManager.SliderMove", opts.OnValuePosition, pos)
			end)

			local function handleEnd(input: InputObject)
				if activeInput == nil or input ~= activeInput then
					return
				end
				resetState()
				if opts.OnDragEnd then
					Core.SafeCall("TouchInputManager.SliderEnd", opts.OnDragEnd)
				end
			end

			addConn(UserInputService.InputEnded, handleEnd)
			addConn(UserInputService.TouchEnded, function(input: InputObject)
				handleEnd(input)
			end)

			local handle: TouchHandle = {
				Disconnect = function()
					resetState()
					for _, c in ipairs(conns) do
						Core.Disconnect(c)
					end
					table.clear(conns)
				end,
				Reset = resetState,
				IsActive = function(): boolean
					return activeInput ~= nil
				end,
			}
			table.insert(activeHandles, handle)
			return handle
		end

		function manager.AttachTapButton(button: GuiButton, debounceSec: number?, onTap: () -> ()): TouchHandle
			local cooldown = math.max(0.05, tonumber(debounceSec) or 0.16)
			local lastTap = 0
			local conn = Core.Connect(button.Activated, function()
				if cleanedUp then
					return
				end
				local now = os.clock()
				if (now - lastTap) < cooldown then
					return
				end
				lastTap = now
				Core.SafeCall("TouchInputManager.ButtonTap", onTap)
			end)

			local handle: TouchHandle = {
				Disconnect = function()
					Core.Disconnect(conn)
					conn = nil
				end,
				Reset = function()
					lastTap = 0
				end,
				IsActive = function(): boolean
					return conn ~= nil and conn.Connected
				end,
			}
			table.insert(activeHandles, handle)
			return handle
		end

		function manager.Cleanup()
			if cleanedUp then
				return
			end
			cleanedUp = true
			local snapshot = table.clone(activeHandles)
			table.clear(activeHandles)
			for _, h in ipairs(snapshot) do
				pcall(h.Disconnect)
			end
		end

		Core.OnCleanup(function()
			manager.Cleanup()
		end)

		return manager
	end

	return TouchInputManager

	-- [[MODULE_END:MobilePlatform/TouchInputManager]]
end

_MODULES["MobilePlatform/MobileInputAdapter"] = function(): any
	-- [[MODULE_START:MobilePlatform/MobileInputAdapter]]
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

	-- [[MODULE_END:MobilePlatform/MobileInputAdapter]]
end

_MODULES["MobilePlatform/ComboRunner"] = function(): any
	-- [[MODULE_START:MobilePlatform/ComboRunner]]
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

	-- [[MODULE_END:MobilePlatform/ComboRunner]]
end

_MODULES["MobilePlatform/MobileHUD"] = function(): any
	-- [[MODULE_START:MobilePlatform/MobileHUD]]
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

	-- [[MODULE_END:MobilePlatform/MobileHUD]]
end

_MODULES["MobilePlatform/MobileUI"] = function(): any
	-- [[MODULE_START:MobilePlatform/MobileUI]]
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

	-- [[MODULE_END:MobilePlatform/MobileUI]]
end

_MODULES["MobilePlatform/MobileComboBuilder"] = function(): any
	-- [[MODULE_START:MobilePlatform/MobileComboBuilder]]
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

	-- [[MODULE_END:MobilePlatform/MobileComboBuilder]]
end

_MODULES["MobilePlatform/MobileMain"] = function(): any
	-- [[MODULE_START:MobilePlatform/MobileMain]]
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

	-- [[MODULE_END:MobilePlatform/MobileMain]]
end

local MobileMain = _require("MobilePlatform/MobileMain")
return MobileMain.Bootstrap({
	Core = _require("SharedCore/Core"),
	Theme = _require("SharedCore/Theme"),
	ComboSequence = _require("SharedCore/ComboSequence"),
	ConfigStore = _require("SharedCore/ConfigStore"),
	TouchInputManager = _require("MobilePlatform/TouchInputManager"),
	MobileInputAdapter = _require("MobilePlatform/MobileInputAdapter"),
	ComboRunner = _require("MobilePlatform/ComboRunner"),
	MobileHUD = _require("MobilePlatform/MobileHUD"),
	MobileUI = _require("MobilePlatform/MobileUI"),
	MobileComboBuilder = _require("MobilePlatform/MobileComboBuilder"),
})
