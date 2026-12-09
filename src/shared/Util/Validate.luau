--!strict
-- Pure argument & boundary validation helpers used by RemoteRegistry and server services.

local Validate = {}

function Validate.isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

function Validate.number(value: unknown, min: number, max: number): number?
	if typeof(value) ~= "number" or not Validate.isFinite(value) then
		return nil
	end
	if value < min or value > max then
		return nil
	end
	return value
end

function Validate.integer(value: unknown, min: number, max: number): number?
	local n = Validate.number(value, min, max)
	if n == nil or n ~= math.floor(n) then
		return nil
	end
	return n
end

function Validate.string(value: unknown, minLength: number, maxLength: number): string?
	if typeof(value) ~= "string" then
		return nil
	end
	if #value < minLength or #value > maxLength or utf8.len(value) == nil then
		return nil
	end
	return value
end

function Validate.boolean(value: unknown): boolean?
	if typeof(value) ~= "boolean" then
		return nil
	end
	return value
end

function Validate.table(value: unknown): { [unknown]: unknown }?
	if typeof(value) ~= "table" then
		return nil
	end
	return value :: { [unknown]: unknown }
end

function Validate.enum<T>(value: unknown, allowed: { [T]: boolean }): T?
	if typeof(value) == "string" and allowed[value :: any] == true then
		return value :: any
	end
	return nil
end

-- Recursively validates a JSON-safe shallow table (prevents cyclic, NaN/inf, oversized, or deeply nested payloads).
function Validate.boundedPayloadTable(
	value: unknown,
	maxEntries: number,
	maxDepth: number,
	maxStringLength: number
): (boolean, { [string]: any }?)
	if typeof(value) ~= "table" then
		return false, nil
	end

	local count = 0
	local function sanitize(node: unknown, depth: number): (boolean, any)
		if depth > maxDepth then
			return false, nil
		end
		local nodeType = typeof(node)
		if nodeType == "boolean" then
			return true, node
		elseif nodeType == "number" then
			if not Validate.isFinite(node :: number) then
				return false, nil
			end
			return true, node
		elseif nodeType == "string" then
			local validStr = Validate.string(node, 0, maxStringLength)
			if validStr == nil then
				return false, nil
			end
			return true, validStr
		elseif nodeType == "table" then
			local out: { [any]: any } = {}
			for k, v in pairs(node :: { [unknown]: unknown }) do
				count += 1
				if count > maxEntries then
					return false, nil
				end
				local keyOk = false
				local cleanKey: any = k
				if typeof(k) == "string" then
					local s = Validate.string(k, 1, maxStringLength)
					if s ~= nil then
						keyOk = true
						cleanKey = s
					end
				elseif typeof(k) == "number" then
					local idx = Validate.integer(k, 1, maxEntries)
					if idx ~= nil then
						keyOk = true
						cleanKey = idx
					end
				end
				if not keyOk then
					return false, nil
				end
				local valOk, cleanVal = sanitize(v, depth + 1)
				if not valOk then
					return false, nil
				end
				out[cleanKey] = cleanVal
			end
			return true, out
		end
		return false, nil
	end

	local ok, sanitized = sanitize(value, 1)
	if not ok then
		return false, nil
	end
	return true, sanitized :: { [string]: any }
end

function Validate.roundToHalfStar(stars: number): number
	if not Validate.isFinite(stars) then
		return 0
	end
	local clamped = math.clamp(stars, 0, 5)
	return math.round(clamped * 2) / 2
end

return Validate
