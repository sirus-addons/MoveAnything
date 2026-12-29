local pairs = pairs

local MovAny = _G.MovAny

local children = setmetatable({}, {__mode = "k"})

local function apply(f, opt, original)
	if opt.clampToScreen ~= nil and f.IsClampedToScreen and f.SetClampedToScreen then
		if original.orgClampToScreen == nil then original.orgClampToScreen = not not f:IsClampedToScreen() end
		f:SetClampedToScreen(opt.clampToScreen)
	end
	if opt.enableMouse ~= nil and f.EnableMouse and f.IsMouseEnabled then
		if original.orgEnableMouse == nil then original.orgEnableMouse = not not f:IsMouseEnabled() end
		f:EnableMouse(opt.enableMouse)
	end
	if opt.movable ~= nil and f.SetMovable and f.IsMovable and not MovAny:IsEditModeFrame(f) then
		if original.orgMovable == nil then original.orgMovable = not not f:IsMovable() end
		f:SetMovable(opt.movable)
	end
end

local function applyChildren(f, opt, saved, seen)
	for _, child in pairs(f.attachedChildren) do
		if not seen[child] then
			seen[child] = true
			saved[child] = saved[child] or {}
			apply(child, opt, saved[child])
			if child.attachedChildren then applyChildren(child, opt, saved, seen) end
		end
	end
end

local function restore(f, original)
	if original.orgClampToScreen ~= nil and f.SetClampedToScreen then
		f:SetClampedToScreen(original.orgClampToScreen)
	end
	if original.orgEnableMouse ~= nil and f.EnableMouse then
		f:EnableMouse(original.orgEnableMouse)
	end
	if original.orgMovable ~= nil and f.SetMovable and not MovAny:IsEditModeFrame(f) then
		f:SetMovable(original.orgMovable)
	end
end

local m = {
	vars = {"frameStrata", "clampToScreen", "enableMouse", "movable", "unregisterAllEvents"},
	orgVars = {"orgFrameStrata", "orgClampToScreen", "orgEnableMouse", "orgMovable"},
	Apply = function(self, e, f, opt)
		opt = opt or e.userData
		if not opt then return end
		if opt.frameStrata and f.SetFrameStrata and f.GetFrameStrata then
			if not opt.orgFrameStrata then opt.orgFrameStrata = f:GetFrameStrata() end
			f:SetFrameStrata(opt.frameStrata)
		end
		apply(f, opt, opt)
		if opt.unregisterAllEvents == true and f.UnregisterAllEvents then
			f:UnregisterAllEvents()
		end
		if f.attachedChildren and (opt.enableMouse ~= nil or opt.clampToScreen ~= nil or opt.movable ~= nil) then
			children[f] = children[f] or {}
			applyChildren(f, opt, children[f], {[f] = true})
		end
	end,
	ReleaseChild = function(self, f, child)
		local saved = children[f]
		if saved and saved[child] then
			restore(child, saved[child])
			saved[child] = nil
		end
	end,
	Reset = function(self, e, f, readOnly, opt)
		opt = opt or e.userData
		if not opt then return end
		if opt.orgFrameStrata and f.SetFrameStrata then f:SetFrameStrata(opt.orgFrameStrata) end
		restore(f, opt)
		if children[f] then
			for child in pairs(children[f]) do self:ReleaseChild(f, child) end
			children[f] = nil
		end
		if not readOnly then
			for _, key in ipairs(self.vars) do opt[key] = nil end
			for _, key in ipairs(self.orgVars) do opt[key] = nil end
		end
	end
}

MovAny:AddModule("Misc", m)
