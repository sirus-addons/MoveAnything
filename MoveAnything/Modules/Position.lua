local _G, type, pairs, unpack, table, tinsert, tremove, string = _G, type, pairs, unpack, table, tinsert, tremove, string

local MovAny = _G.MovAny

local panels = setmetatable({}, {__mode = "k"})
local watched = setmetatable({}, {__mode = "k"})

local releaseOnHide = setmetatable({}, {__mode = "k"})

local function removeSpecial(name)
	for i = #UISpecialFrames, 1, -1 do
		if UISpecialFrames[i] == name then
			tremove(UISpecialFrames, i)
			break
		end
	end
end

local function watchPanel(f)
	if watched[f] then return end
	f:HookScript("OnHide", function(frame)
		local fn = frame:GetName()
		if releaseOnHide[frame] then
			removeSpecial(fn)
			releaseOnHide[frame] = nil
		end
		if MovAny:IsModified(fn, "pos") then MovAny:QueueFrame(fn) end
	end)
	watched[f] = true
end

local function detachPanel(f, name, opt)
	if not UIPanelWindows[name] or f == GameMenuFrame or panels[f] then return end
	if f:IsShown() then
		watchPanel(f)
		return
	end
	local state = {
		window = UIPanelWindows[name],
		defined = f:GetAttribute("UIPanelLayout-defined"),
		enabled = f:GetAttribute("UIPanelLayout-enabled"),
	}
	panels[f] = state
	opt.UIPanelWindows = true
	UIPanelWindows[name] = nil
	local set = f.SetAttributeNoHandler or f.SetAttribute
	set(f, "UIPanelLayout-defined", nil)
	set(f, "UIPanelLayout-enabled", false)
	for _, entry in ipairs(UISpecialFrames) do
		if entry == name then return end
	end
	tinsert(UISpecialFrames, name)
	state.added = true
end

local function restorePanel(f, opt)
	local state = panels[f]
	if not state then return end
	local name = f:GetName()
	if state.added then
		if f:IsShown() then
			watchPanel(f)
			releaseOnHide[f] = true
		else
			removeSpecial(name)
		end
	end
	if not UIPanelWindows[name] then UIPanelWindows[name] = state.window end
	local set = f.SetAttributeNoHandler or f.SetAttribute
	set(f, "UIPanelLayout-defined", state.defined)
	set(f, "UIPanelLayout-enabled", state.enabled)
	panels[f] = nil
	opt.UIPanelWindows = nil
end

local m = {
	var = "pos",
	orgVar = "orgPos",
	IsValidObject = function(self, o)
		return (o.SetPoint)
	end,
	Enable = function(self)
		if self.lSafeRelatives then
			table.wipe(self.lSafeRelatives)
		else
			self.lSafeRelatives = {}
		end
	end,
	Disable = function()
	end,
	Apply = function(self, e, f, opt)
		opt = opt or e.userData or MovAny:GetUserData(e.name)
		if not f or not opt or e.noMove then
			return
		end
		if MovAny:ErrorNotInCombat(f, true) then
			MovAny:QueueFrame(e.name)
			return
		end
		if opt.pos then
			local relTo = opt.pos[2]
			if not relTo then
				return true
			else
				if not self.lSafeRelatives[relTo] then
					if type(relTo) == "table" and relTo.GetName then
						relTo = relTo:GetName()
					end
					if _G[relTo] then
						self.lSafeRelatives[relTo] = true
					else
						return true
					end
				end
			end

			local fn = f:GetName()
			if not opt.orgPos and not MovAny:IsContainer(fn) then
				self:StoreOrgPoints(f, opt)
			end

			if UIPARENT_MANAGED_FRAME_POSITIONS and UIPARENT_MANAGED_FRAME_POSITIONS[fn] then
				f.MALayoutState = f.MALayoutState or {ignore = f.ignoreFramePositionManager}
				f.ignoreFramePositionManager = true
			end
			MovAny:UnmanageFrame(f)

			MovAny:UnlockPoint(f)
			MovAny:ClearAllPoints(f)
			MovAny:SetPoint(f, unpack(opt.pos))

			MovAny:LockPoint(f, opt)

			if f.OnMAPosition then
				f.OnMAPosition(f)
			end

			if e.onPosition then
				e.onPosition(f)
			end

			if f.attachedChildren then
				for i, v in pairs(f.attachedChildren) do
					if not v.ignoreFramePositionManager and v.GetName and UIPARENT_MANAGED_FRAME_POSITIONS and UIPARENT_MANAGED_FRAME_POSITIONS[v:GetName()] and not MovAny:IsModified(v) and v.GetName and UIPARENT_MANAGED_FRAME_POSITIONS[v:GetName()] then
						v.UMFP = true
						v.ignoreFramePositionManager = true
					end
				end
			end

			detachPanel(f, fn, opt)
		end
	end,
	Reset = function(self, e, f, readOnly, opt)
		opt = opt or e.userData or MovAny:GetUserData(e.name)
		if not opt then return end
		local resync = readOnly and e.resync and opt.pos
		local layout = f.MALayoutState
		local umfp
		if not resync then
			restorePanel(f, opt)
			if f.MAOrgParent then
				if f:GetParent() ~= f.MAOrgParent then f:SetParent(f.MAOrgParent) end
				f.MAOrgParent = nil
			end
			if layout then
				f.ignoreFramePositionManager = layout.ignore
				f.MALayoutState = nil
				umfp = not layout.manager and not layout.ignore
			end
		end
		if e.noMove then return end
		MovAny:UnlockPoint(f)
		if MovAny:IsEditModeFrame(f) then
			if opt.pos and not resync then
				MovAny:ApplyEditModeAnchor(f)
			end
			if not readOnly then opt.orgPos = nil end
		elseif opt.orgPos then
			self:RestoreOrgPoints(f, opt, readOnly)
		end
		if layout and layout.manager and not resync and layout.manager.AddManagedFrame then
			layout.manager:AddManagedFrame(f)
		end
		if not resync then MovAny:RestoreRelatives(f) end
		if not opt.pos and not layout then return end
		if e.positionReset then
			e:positionReset(f, opt, readOnly)
		end
		if f.OnMAPositionReset then
			f.OnMAPositionReset(f, opt, readOnly)
		end
		if not readOnly then
			opt.pos = nil
		end

		if f.attachedChildren then
			for i, v in pairs(f.attachedChildren) do
				if v and not MovAny:IsModified(v) and v.GetName and v.UMFP then
					v.UMFP = nil
					v.ignoreFramePositionManager = nil
					umfp = true
				end
			end
		end

		if umfp and not InCombatLockdown() then
			UIParent_ManageFramePositions()
		end

	end,
	StoreOrgPoints = function(self, f, opt)
		local np = f:GetNumPoints()
		if np == 1 then
			opt.orgPos = MovAny:GetSerializedPoint(f)
		elseif np > 1 then
			opt.orgPos = {}
			for i = 1, np, 1 do
				opt.orgPos[i] = MovAny:GetSerializedPoint(f, i)
			end
		end
		if not opt.orgPos then
			local panel = UIPanelWindows[f:GetName()]
			if panel and (panel.area == "left" or panel.area == "doublewide") and UIParent.GetAttribute then
				local x = UIParent:GetAttribute("LEFT_OFFSET")
				local y = UIParent:GetAttribute("TOP_OFFSET")
				if x and y then
					y = y + (panel.yoffset or 0)
					if ClampUIPanelY then y = ClampUIPanelY(f, y, panel.minYOffset, panel.bottomClampOverride) end
					opt.orgPos = {"TOPLEFT", "UIParent", "TOPLEFT", x + (panel.xoffset or 0), y}
					return
				end
			end
			if f == TargetFrameSpellBar then
				opt.orgPos = {"BOTTOM", "TargetFrame", "BOTTOM", -15, 10}
			elseif f == FocusFrameSpellBar then
				opt.orgPos = {"BOTTOM", "FocusFrame", "BOTTOM", 0, 0}
			elseif f == VehicleMenuBarHealthBar then
				opt.orgPos = {"BOTTOMLEFT", "VehicleMenuBarArtFrame", "BOTTOMLEFT", 119, 3}
			elseif f == VehicleMenuBarPowerBar then
				opt.orgPos = {"BOTTOMRIGHT", "VehicleMenuBarArtFrame", "BOTTOMRIGHT", -119, 3}
			elseif f == VehicleMenuBarLeaveButton then
				opt.orgPos = {"BOTTOMRIGHT", "VehicleMenuBar", "BOTTOMRIGHT", 177, 15}
			--[[
			elseif f == LFDDungeonReadyDialog then
				opt.orgPos = {"TOP", "UIParent", "TOP", 0, -135}
			elseif f == LFDDungeonReadyPopup then
				opt.orgPos = {"TOP", "UIParent", "TOP", 0, -135}
			elseif f == LFDDungeonReadyStatus then
			--]]
			else
				--dbg("Unable to generate restore point for "..f:GetName()..". OrgPos set to default")
				opt.orgPos = {"TOP", "UIParent", "TOP", 0, -135}
			end
		end
	end,
	RestoreOrgPoints = function(self, f, opt, readOnly)
		if not opt or type(opt.orgPos) ~= "table" then return end
		MovAny:ClearAllPoints(f)
		if type(opt.orgPos[1]) == "table" then
			for i = 1, #opt.orgPos do
				MovAny:SetPoint(f, unpack(opt.orgPos[i]))
			end
		else
			MovAny:SetPoint(f, unpack(opt.orgPos))
		end
		if not readOnly then opt.orgPos = nil end
	end,
	GetFirstOrgPoint = function(self, opt)
		if opt then -- and not opt.UIPanelWindows
			if type(opt.orgPos) == "table" then
				if type(opt.orgPos[1]) == "table" then
					return opt.orgPos[1]
				else
					return opt.orgPos
				end
			end
		end
	end
}

MovAny:AddModule("Position", m)
