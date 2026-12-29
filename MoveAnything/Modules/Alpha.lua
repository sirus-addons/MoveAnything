local pairs = pairs

local MovAny = _G.MovAny
local children = setmetatable({}, {__mode = "k"})

local m = {
	var = "alpha",
	orgVar = "orgAlpha",
	IsValidObject = function(self, o)
		return (o.SetAlpha)
	end,
	Apply = function(self, e, f, opt)
		opt = opt or e.userData or MovAny:GetUserData(e.name)
		if not opt or e.noAlpha then
			return
		end
		local alpha = opt.alpha

		if type(alpha) == "number" and alpha >= 0 and alpha <= 1 then
			if opt.orgAlpha == nil then
				opt.orgAlpha = f:GetAlpha()
			end
			f:SetAlpha(alpha)

			if f.attachedChildren and not f.MADontAlphaChildren then
				local saved = children[f] or {}
				children[f] = saved
				for _, child in pairs(f.attachedChildren) do
					if child ~= f and child.GetAlpha and child.SetAlpha then
						if saved[child] == nil then saved[child] = child:GetAlpha() end
						child:SetAlpha(alpha)
					end
				end
			end
			if f.OnMAAlpha then
				f.OnMAAlpha(f, alpha)
			end
		end
	end,
	ReleaseChild = function(self, f, child)
		local saved = children[f]
		if saved and saved[child] ~= nil then
			child:SetAlpha(saved[child])
			saved[child] = nil
		end
	end,
	Reset = function(self, e, f, readOnly, opt)
		opt = opt or e.userData or MovAny:GetUserData(e.name)
		if not opt or e.noAlpha then
			return
		end
		local alpha = opt.orgAlpha
		if type(alpha) == "number" then
			alpha = math.max(0, math.min(1, alpha))
			f:SetAlpha(alpha)
		end
		if children[f] then
			for child in pairs(children[f]) do self:ReleaseChild(f, child) end
			children[f] = nil
		end
		if alpha ~= nil and f.OnMAAlpha then
			f.OnMAAlpha(f, alpha)
		end
		if not readOnly then
			opt.alpha = nil
			opt.orgAlpha = nil
		end
	end
}

MovAny:AddModule("Alpha", m)
