local _G = _G
local pairs = pairs
local string = string
local table = table
local type = type

local MovAny = _G.MovAny
local MOVANY = _G.MOVANY

StaticPopupDialogs["MOVEANYTHING_PROFILE_RESET_CONFIRM"] = {
	text = MOVANY.PROFILE_RESET_CONFIRM,
	button1 = YES,
	button2 = NO,
	OnShow = function(self)
		self.profileFrames = MovAny.userData
	end,
	OnAccept = function(self)
		if self.profileFrames == MovAny.userData then MovAny:ResetProfile() end
	end,
	timeout = 0,
	exclusive = 0,
	showAlert = 1,
	whileDead = 1,
	hideOnEscape = 1
}

StaticPopupDialogs["MOVEANYTHING_PROFILE_ADD"] = {
	text = MOVANY.PROFILE_ADD_TEXT,
	button1 = MOVANY.ADD,
	button2 = CANCEL,
	OnShow = function(self)
		self.editBox:SetScript("OnEnterPressed", function()
			if MovAny:AddProfile(self.editBox:GetText()) then
				StaticPopup_Hide("MOVEANYTHING_PROFILE_ADD")
			end
		end)
		self.editBox:SetScript("OnEscapePressed", function()
			StaticPopup_Hide("MOVEANYTHING_PROFILE_ADD")
		end)
	end,
	OnAccept = function(self)
		if not MovAny:AddProfile(self.editBox:GetText()) then
			StaticPopup_Show("MOVEANYTHING_PROFILE_ADD")
		end
	end,
	hasEditBox = true,
	timeout = 0,
	exclusive = 0,
	showAlert = 1,
	whileDead = 1,
	hideOnEscape = 1
}

StaticPopupDialogs["MOVEANYTHING_PROFILE_RENAME"] = {
	text = MOVANY.PROFILE_RENAME_TEXT,
	button1 = MOVANY.RENAME,
	button2 = CANCEL,
	OnShow = function(self)
		self.pn = MovAny:GetProfileName()
		self.editBox:SetScript("OnEnterPressed", function()
			if self.pn == self.editBox:GetText() or MovAny:RenameProfile(self.pn, self.editBox:GetText()) then
				StaticPopup_Hide("MOVEANYTHING_PROFILE_RENAME")
			end
		end)
		self.editBox:SetScript("OnEscapePressed", function()
			StaticPopup_Hide("MOVEANYTHING_PROFILE_RENAME")
		end)
	end,
	OnAccept = function(self)
		if self.pn ~= self.editBox:GetText() and not MovAny:RenameProfile(self.pn, self.editBox:GetText()) then
			StaticPopup_Show("MOVEANYTHING_PROFILE_RENAME")
		end
	end,
	hasEditBox = true,
	timeout = 0,
	exclusive = 0,
	showAlert = 1,
	whileDead = 1,
	hideOnEscape = 1
}

StaticPopupDialogs["MOVEANYTHING_PROFILE_SAVE_AS"] = {
	text = MOVANY.PROFILE_SAVE_AS_TEXT,
	button1 = MOVANY.SAVE,
	button2 = CANCEL,
	OnShow = function(self)
		self.pn = MovAny:GetProfileName()
		self.editBox:SetScript("OnEnterPressed", function()
			if MovAny:CopyProfile(self.pn, self.editBox:GetText()) then
				StaticPopup_Hide("MOVEANYTHING_PROFILE_SAVE_AS")
			end
		end)
		self.editBox:SetScript("OnEscapePressed", function()
			StaticPopup_Hide("MOVEANYTHING_PROFILE_SAVE_AS")
		end)
	end,
	OnAccept = function(self)
		if not MovAny:CopyProfile(self.pn, self.editBox:GetText()) then
			StaticPopup_Show("MOVEANYTHING_PROFILE_SAVE_AS")
		end
	end,
	hasEditBox = true,
	timeout = 0,
	exclusive = 0,
	showAlert = 1,
	whileDead = 1,
	hideOnEscape = 1
}

StaticPopupDialogs["MOVEANYTHING_PROFILE_DELETE"] = {
	text = MOVANY.PROFILE_DELETE_TEXT,
	button1 = MOVANY.DELETE,
	button2 = CANCEL,
	OnShow = function(self)
		self.profileFrames = MovAny.userData
	end,
	OnAccept = function(self)
		if self.profileFrames == MovAny.userData then MovAny:DeleteProfile(MovAny:GetProfileName()) end
	end,
	timeout = 0,
	exclusive = 0,
	showAlert = 1,
	whileDead = 1,
	hideOnEscape = 1
}

function MovAny:ResetProfile(readOnly, expected)
	if expected and expected ~= self.userData then return end
	if self:DeferChange("ResetProfile", readOnly or false, self.userData) then return end
	for _, editor in pairs(self.frameEditors) do editor:CloseDialog(true) end
	if self.portDlg then self.portDlg:Hide() end
	for i, v in pairs(self.userData) do
		local f = _G[i]
		if type(f) == "table" and f.MAHooked then
			self:ResetFrame(i, true, true)
		elseif type(f) == "table" then
			self:ResetEditedFrame(i, f, v)
		end
		v.orgAlpha, v.orgBackdropAlpha, v.orgFrameStrata = nil, nil, nil
		v.orgMovable, v.orgEnableMouse, v.orgClampToScreen = nil, nil, nil
		v.orgPos, v.orgScale, v.orgWidth, v.orgHeight = nil, nil, nil, nil
	end
	self.API:ClearElementsUserData()
	table.wipe(self.pendingActions)
	table.wipe(self.pendingFrames)
	self:ReanchorRelatives()
	if not readOnly then
		table.wipe(self.userData)
		MADB.profiles[self:GetProfileName()].frames = self.userData
	end
	self:UpdateGUIIfShown(true)
end

function MovAny:GetProfileName()
	local char = MADB.characters[self:GetCharacterIndex()]
	if char and char.profile then
		return char.profile
	else
		return "default"
	end
end

function MovAny:CopyFrameSettings(source, name)
	if type(source) ~= "table" then return end
	local settings, skipped = self:ValidateFrameSettings(name or source.name, source)
	if skipped then maPrint(MOVANY.UNSERIALIZE_EVENTS_SKIPPED) end
	return settings
end

function MovAny:CopyProfile(fromName, toName, expectedSource, expectedTarget)
	local source, target = MADB.profiles[fromName], MADB.profiles[toName]
	if not source or type(toName) ~= "string" or not toName:find("%S") or fromName == toName then return end
	if expectedSource and (source ~= expectedSource or (target or false) ~= expectedTarget) then return end
	if self:DeferChange("CopyProfile", fromName, toName, source, target or false) then return end
	local incoming, skipped = {}, false
	for name, val in pairs(source.frames) do
		local settings, events = self:ValidateFrameSettings(name, val)
		if not settings then return end
		if self:IsModified(name, nil, settings) then incoming[name] = settings end
		skipped = skipped or events
	end
	if not self:ValidateFrameLinks(incoming, target and target.frames) then return end
	if skipped then maPrint(MOVANY.UNSERIALIZE_EVENTS_SKIPPED) end
	if not target and not self:AddProfile(toName, true) then return end
	local current = self:GetProfileName() == toName
	if current then self:ResetProfile(true) end
	local frames = MADB.profiles[toName].frames
	for name, settings in pairs(incoming) do
		local data = self.lVirtualMovers[name]
		if data and data.excludes then frames[data.excludes] = nil end
		if data and data.excludes2 then frames[data.excludes2] = nil end
		frames[name] = settings
	end
	if current then
		for name, opt in pairs(frames) do
			self.API:AddElementIfNew(name):SetUserData(opt)
		end
		self:SyncAllFrames(true)
		self:UpdateGUIIfShown(true)
	end
	return true
end

function MovAny:AddProfile(pn, silent, dontUpdate)
	if MADB.profiles[pn] then
		if not silent then
			maPrint(string.format(MOVANY.PROFILE_ALREADY_EXISTS, pn))
		end
		return
	end
	MADB.profiles[pn] = {name = pn, frames = {}}
	
	if not dontUpdate then
		MovAny_OptionsOnShow()
	end
	return true
end

function MovAny:DeleteProfile(pn, expected)
	if not MADB.profiles[pn] or (expected and expected ~= MADB.profiles[pn]) then return end
	if self:DeferChange("DeleteProfile", pn, MADB.profiles[pn]) then return end
	if pn == "default" then
		maPrint(string.format(MOVANY.PROFILE_CANT_DELETE_DEFAULT, pn))
		return
	end
	local current
	if self:GetProfileName() == pn then
		self:ResetProfile()
		current = true
	end
	
	MADB.profiles[pn] = nil
	for name, char in pairs(MADB.characters) do
		if char and char.profile == pn then
			char.profile = nil
		end
	end
	if current then
		self.userData = MADB.profiles[self:GetProfileName()].frames
		
		for i, v in pairs(self.userData) do
			self.API:AddElementIfNew(i):SetUserData(v)
		end
		
		self:SyncAllFrames(true)
		self:UpdateGUIIfShown(true)
	end
	MovAny_OptionsOnShow()
	return true
end

function MovAny:RenameProfile(pn, nn)
	if pn == nn or pn == "default" or nn == "" or MADB.profiles[nn] then
		return
	end
	local p = MADB.profiles[pn]
	if type(p) ~= "table" then
		return
	end
	p.name = nn
	MADB.profiles[nn] = p
	MADB.profiles[pn] = nil
	for i, v in pairs(MADB.characters) do
		if v.profile == pn then
			v.profile = nn
		end
	end
	MovAny_OptionsOnShow()
	return true
end

function MovAny:UpdateProfile()
	if self:DeferChange("UpdateProfile") then return end
	if self.userData then
		self:ResetProfile(true)
	end
	self.userData = MADB.profiles[self:GetProfileName()].frames
	
	local e
	for i, v in pairs(self.userData) do
		e = self.API:GetElement(i)
		if not e then e = self.API:AddElementIfNew(i) end
		e:SetUserData(v)
	end
	self:SyncAllFrames(true)
	self:UpdateGUIIfShown(true)
end

function MovAny:ChangeProfile(profile, expected)
	if not MADB.profiles[profile] or (expected and expected ~= MADB.profiles[profile]) then return end
	if self:DeferChange("ChangeProfile", profile, MADB.profiles[profile]) then return end
	self:ResetProfile(true)
	local char = MADB.characters[self:GetCharacterIndex()]
	if not char then
		char = {}
		MADB.characters[self:GetCharacterIndex()] = char
	end

	char.profile = profile ~= "default" and profile or nil
	self.userData = MADB.profiles[self:GetProfileName()].frames

	local e, f
	for i, v in pairs(self.userData) do
		e = self.API:GetElement(i)
		if e then
			e:SetUserData(v)
		else
			e = self.API:AddElementIfNew(i)
			e:SetUserData(v)
		end
	end

	self:SyncAllFrames(true)
	self:UpdateGUIIfShown(true)
end

function MovAny:CleanProfile(pn)
	local p = MADB.profiles[pn]
	if type(p) == "table" and type(p.frames) == "table" then
		local f
		for i, v in pairs(p.frames) do
			f = _G[i]
			if f and f.IsUserPlaced and f:IsUserPlaced() and (f:IsMovable() or f:IsResizable()) then
				if f:IsUserPlaced() then
					if not f.MAWasUserPlaced then
						f:SetUserPlaced(nil)
					else
						f.MAWasUserPlaced = nil
					end
				end
				if f:IsMovable() then
					if not f.MAWasMovable then
						f:SetMovable(nil)
					else
						f.MAWasMovable = nil
					end
				end
				if f:IsResizable() then
					if not f.MAWasResizable then
						f:SetResizable(nil)
					else
						f.MAWasResizable = nil
					end
				end
			end
			v.ignoreFramePositionManager = nil
			v.cat = nil
			v.orgScale = nil
			v.orgAlpha = nil
			v.orgPos = nil
			v.MANAGED_FRAME = nil
			v.UIPanelWindows = nil
		end
	end
end
