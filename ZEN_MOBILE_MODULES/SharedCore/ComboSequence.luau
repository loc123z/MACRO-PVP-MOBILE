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
