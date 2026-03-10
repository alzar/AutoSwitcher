local _, NS = ...
local AutoSwitcher = NS.AutoSwitcher
local L = NS.L
local ADDON_NAME = AutoSwitcher.NAME

local DROPDOWN_ROW_WIDTH = 300
local DROPDOWN_WIDTH = 280
local DROPDOWN_COLUMN_GAP = 24

local function CreateLabel(parent, text, template)
	local label = parent:CreateFontString(nil, "ARTWORK", template or "GameFontNormal")
	label:SetText(text)
	label:SetJustifyH("LEFT")
	return label
end

local function SetDropdownText(dropdown, text)
	if type(dropdown.OverrideText) == "function" then
		dropdown:OverrideText(text)
	elseif type(dropdown.SetDefaultText) == "function" then
		dropdown:SetDefaultText(text)
	elseif type(dropdown.SetText) == "function" then
		dropdown:SetText(text)
	end
end

local function CreateCheckbox(parent, text, tooltipText)
	local button = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	button.text = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	button.text:SetPoint("LEFT", button, "RIGHT", 4, 0)
	button.text:SetText(text)
	button.tooltipText = tooltipText

	button:SetScript("OnEnter", function(self)
		if not self.tooltipText then
			return
		end

		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tooltipText)
		GameTooltip:Show()
	end)

	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	return button
end

local function CreateTabButton(parent, id, text)
	local button = CreateFrame("Button", nil, parent, "PanelTopTabButtonTemplate")
	button:SetID(id)
	button:SetText(text)
	PanelTemplates_TabResize(button, 15, nil, 70)
	PanelTemplates_DeselectTab(button)
	return button
end

local function SetTabSelected(button, selected)
	if not button then
		return
	end

	if selected then
		PanelTemplates_SelectTab(button)
	else
		PanelTemplates_DeselectTab(button)
	end
end

local function CreateDropdownRow(parent, titleText, bucket)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(DROPDOWN_ROW_WIDTH, 56)

	row.label = CreateLabel(row, titleText, "GameFontNormal")
	row.label:SetPoint("TOPLEFT", 0, 0)

	row.dropdown = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
	row.dropdown:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -6)
	row.dropdown:SetWidth(DROPDOWN_WIDTH)
	row.dropdown.bucket = bucket

	SetDropdownText(row.dropdown, L["label_none"])

	row.dropdown:SetupMenu(function(_, rootDescription)
		local layouts = AutoSwitcher:GetAvailableLayouts()
		local mode, specID = parent:GetEditingContext()

		local function IsSelected(layoutID)
			local current = AutoSwitcher:GetStoredMapping(bucket, mode, specID)
			if layoutID == 0 then
				return current == nil
			end

			return current and current.layoutID == layoutID
		end

		local function SetSelected(layoutID)
			if layoutID == 0 then
				AutoSwitcher:SetStoredMapping(bucket, nil, mode, specID)
				SetDropdownText(row.dropdown, L["label_none"])
			else
				for _, layout in ipairs(layouts) do
					if layout.layoutID == layoutID then
						AutoSwitcher:SetStoredMapping(bucket, {
							layoutID = layout.layoutID,
							layoutName = layout.layoutName,
						}, mode, specID)
						SetDropdownText(row.dropdown, layout.layoutName)
						break
					end
				end
			end

			parent:Refresh()
			if MenuResponse then
				return MenuResponse.Close
			end
		end

		rootDescription:CreateRadio(L["label_none"], IsSelected, SetSelected, 0)

		for _, layout in ipairs(layouts) do
			rootDescription:CreateRadio(layout.layoutName, IsSelected, SetSelected, layout.layoutID)
		end
	end)

	return row
end

function AutoSwitcher:InitializeOptions()
	if self.optionsPanel then
		return
	end

	local panel = CreateFrame("Frame", nil, UIParent)
	panel.name = self.DISPLAY_NAME
	self.optionsPanel = panel

	function panel:GetEditingSpecID()
		if AutoSwitcher:GetMode() ~= AutoSwitcher.MODES.SPEC_AWARE then
			return nil
		end

		if self.activeTab then
			local activeSpecID = tonumber(string.match(self.activeTab, "^spec:(%d+)$"))
			if activeSpecID then
				self.selectedSpecID = activeSpecID
				return activeSpecID
			end
		end

		if self.selectedSpecID then
			return self.selectedSpecID
		end

		local currentSpecID = AutoSwitcher:GetCurrentSpecID()
		if currentSpecID then
			self.selectedSpecID = currentSpecID
			return currentSpecID
		end

		local specs = AutoSwitcher:GetAvailableSpecs()
		if specs[1] then
			self.selectedSpecID = specs[1].specID
			return self.selectedSpecID
		end

		return nil
	end

	function panel:GetEditingContext()
		local mode = AutoSwitcher:GetMode()
		local specID = nil

		if mode == AutoSwitcher.MODES.SPEC_AWARE then
			specID = self:GetEditingSpecID()
		end

		return mode, specID
	end

	function panel:GetResolvedActiveTab()
		local mode = AutoSwitcher:GetMode()
		if mode == AutoSwitcher.MODES.SPEC_AWARE then
			if self.activeTab == "development" then
				return "development"
			end

			if self.activeTab then
				local activeSpecID = tonumber(string.match(self.activeTab, "^spec:(%d+)$"))
				if activeSpecID then
					for _, specInfo in ipairs(AutoSwitcher:GetAvailableSpecs()) do
						if specInfo.specID == activeSpecID then
							self.selectedSpecID = activeSpecID
							return self.activeTab
						end
					end
				end
			end

			local selectedSpecID = self:GetEditingSpecID()
			if selectedSpecID then
				return "spec:" .. selectedSpecID
			end

			return "development"
		end

		if self.activeTab == "development" then
			return "development"
		end

		return "general"
	end

	function panel:IsProfileTab(tabKey)
		if tabKey == "general" then
			return true
		end

		return type(tabKey) == "string" and string.match(tabKey, "^spec:%d+$") ~= nil
	end

	function panel:LayoutTabs()
		local mode = AutoSwitcher:GetMode()
		local previousTab = nil

		if mode == AutoSwitcher.MODES.SPEC_AWARE then
			self.generalTab:Hide()

			for _, specTab in ipairs(self.specTabs) do
				specTab:ClearAllPoints()
				specTab:Show()
				if previousTab then
					specTab:SetPoint("LEFT", previousTab, "RIGHT", 6, 0)
				else
					specTab:SetPoint("BOTTOMLEFT", self.tabContainer, "BOTTOMLEFT", 8, 0)
				end
				previousTab = specTab
			end
		else
			self.generalTab:ClearAllPoints()
			self.generalTab:SetPoint("BOTTOMLEFT", self.tabContainer, "BOTTOMLEFT", 8, 0)
			self.generalTab:Show()
			previousTab = self.generalTab

			for _, specTab in ipairs(self.specTabs) do
				specTab:Hide()
			end
		end

		self.developmentTab:ClearAllPoints()
		if previousTab then
			self.developmentTab:SetPoint("LEFT", previousTab, "RIGHT", 6, 0)
		else
			self.developmentTab:SetPoint("BOTTOMLEFT", self.tabContainer, "BOTTOMLEFT", 8, 0)
		end
		self.developmentTab:Show()
	end

	local scrollFrame =
		CreateFrame("ScrollFrame", ADDON_NAME .. "OptionsScrollFrame", panel, "UIPanelScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -6)
	scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -28, 6)
	panel.scrollFrame = scrollFrame

	local content = CreateFrame("Frame", nil, scrollFrame)
	content:SetPoint("TOPLEFT", 0, 0)
	content:SetWidth(720)
	content:SetHeight(760)
	scrollFrame:SetScrollChild(content)
	panel.content = content

	local title = CreateLabel(content, self.DISPLAY_NAME, "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", content, 15, -10)

	local version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
	local subtitle = CreateLabel(content, string.format(L["version_label"], version), "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	subtitle:SetWidth(700)

	local enabled =
		CreateCheckbox(content, L["option_enable_autoswitcher"], L["tooltip_enable_autoswitcher"])
	enabled:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", -4, -16)
	enabled:SetScript("OnClick", function(selfButton)
		AutoSwitcher.db.enabled = selfButton:GetChecked() and true or false
		if AutoSwitcher.db.enabled then
			AutoSwitcher:ScheduleEvaluate("enabled_toggle", 0)
		else
			AutoSwitcher.pending = nil
		end
		panel:Refresh()
	end)
	panel.enabledCheckbox = enabled

	local notifications =
		CreateCheckbox(content, L["option_show_notifications"], L["tooltip_show_notifications"])
	notifications:SetPoint("LEFT", enabled.text, "RIGHT", 40, 0)
	notifications:SetScript("OnClick", function(selfButton)
		AutoSwitcher.db.showNotifications = selfButton:GetChecked() and true or false
		panel:Refresh()
	end)
	panel.notificationsCheckbox = notifications

	local specProfiles = CreateCheckbox(
		content,
		L["option_enable_spec_profiles"],
		L["tooltip_enable_spec_profiles"]
	)
	specProfiles:SetPoint("LEFT", notifications.text, "RIGHT", 32, 0)
	specProfiles:SetScript("OnClick", function(selfButton)
		local targetMode = selfButton:GetChecked() and AutoSwitcher.MODES.SPEC_AWARE or AutoSwitcher.MODES.SPEC_UNAWARE
		local changed = AutoSwitcher:SetMode(targetMode)
		if not changed then
			selfButton:SetChecked(AutoSwitcher:GetMode() == AutoSwitcher.MODES.SPEC_AWARE)
		else
			AutoSwitcher:ScheduleEvaluate("mode_toggle", 0)
		end
		panel:Refresh()
	end)
	panel.specProfilesCheckbox = specProfiles

	local tabContainer = CreateFrame("Frame", nil, content)
	tabContainer:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 0, -12)
	tabContainer:SetSize(640, 28)
	panel.tabContainer = tabContainer

	local generalTab = CreateTabButton(tabContainer, 1, L["tab_general"])
	generalTab:SetPoint("BOTTOMLEFT", tabContainer, "BOTTOMLEFT", 8, 0)
	panel.generalTab = generalTab

	local developmentTab = CreateTabButton(tabContainer, 2, L["tab_development"])
	developmentTab:SetPoint("LEFT", generalTab, "RIGHT", 6, 0)
	panel.developmentTab = developmentTab

	panel.specTabs = {}
	for _, specInfo in ipairs(AutoSwitcher:GetAvailableSpecs()) do
		local specTab = CreateTabButton(tabContainer, 100 + #panel.specTabs + 1, specInfo.name)
		specTab.specID = specInfo.specID
		specTab:SetScript("OnClick", function()
			panel.selectedSpecID = specInfo.specID
			AutoSwitcher.selectedSpecID = specInfo.specID
			AutoSwitcher:EnsureSpecMappings(specInfo.specID)
			panel:SetActiveTab("spec:" .. specInfo.specID)
		end)
		specTab:Hide()
		panel.specTabs[#panel.specTabs + 1] = specTab
	end

	local contentFrame = CreateFrame("Frame", nil, content, "InsetFrameTemplate4")
	contentFrame:SetPoint("TOPLEFT", tabContainer, "BOTTOMLEFT", 0, 4)
	contentFrame:SetPoint("TOPRIGHT", content, "TOPRIGHT", -44, 4)
	contentFrame:SetHeight(420)
	panel.contentFrame = contentFrame

	local insetParent = contentFrame

	local generalPage = CreateFrame("Frame", nil, insetParent)
	generalPage:SetPoint("TOPLEFT", insetParent, "TOPLEFT", 12, -12)
	generalPage:SetPoint("TOPRIGHT", insetParent, "TOPRIGHT", -12, -12)
	generalPage:SetPoint("BOTTOMLEFT", insetParent, "BOTTOMLEFT", 12, 12)
	generalPage.GetEditingContext = function()
		return panel:GetEditingContext()
	end
	generalPage.Refresh = function()
		panel:Refresh()
	end
	panel.generalPage = generalPage

	local developmentPage = CreateFrame("Frame", nil, insetParent)
	developmentPage:SetPoint("TOPLEFT", insetParent, "TOPLEFT", 12, -12)
	developmentPage:SetPoint("TOPRIGHT", insetParent, "TOPRIGHT", -12, -12)
	developmentPage:SetPoint("BOTTOMLEFT", insetParent, "BOTTOMLEFT", 12, 12)
	panel.developmentPage = developmentPage

	panel.dropdownRows = {}

	local dungeonRow =
		CreateDropdownRow(generalPage, string.format(L["bucket_layout_label"], self:GetBucketLabel("dungeon")), "dungeon")
	dungeonRow:SetPoint("TOPLEFT", generalPage, "TOPLEFT", 0, -4)
	panel.dropdownRows.dungeon = dungeonRow

	local raidRow = CreateDropdownRow(generalPage, string.format(L["bucket_layout_label"], self:GetBucketLabel("raid")), "raid")
	raidRow:SetPoint("TOPLEFT", dungeonRow, "TOPRIGHT", DROPDOWN_COLUMN_GAP, 0)
	panel.dropdownRows.raid = raidRow

	local arenaRow =
		CreateDropdownRow(generalPage, string.format(L["bucket_layout_label"], self:GetBucketLabel("arena")), "arena")
	arenaRow:SetPoint("TOPLEFT", dungeonRow, "BOTTOMLEFT", 0, -18)
	panel.dropdownRows.arena = arenaRow

	local battlegroundRow = CreateDropdownRow(
		generalPage,
		string.format(L["bucket_layout_label"], self:GetBucketLabel("battleground")),
		"battleground"
	)
	battlegroundRow:SetPoint("TOPLEFT", raidRow, "BOTTOMLEFT", 0, -18)
	panel.dropdownRows.battleground = battlegroundRow

	local delveRow =
		CreateDropdownRow(generalPage, string.format(L["bucket_layout_label"], self:GetBucketLabel("delve")), "delve")
	delveRow:SetPoint("TOPLEFT", arenaRow, "BOTTOMLEFT", 0, -18)
	panel.dropdownRows.delve = delveRow

	local defaultRow =
		CreateDropdownRow(generalPage, string.format(L["bucket_layout_label"], self:GetBucketLabel("default")), "default")
	defaultRow:SetPoint("TOPLEFT", battlegroundRow, "BOTTOMLEFT", 0, -18)
	panel.dropdownRows.default = defaultRow

	local refreshButton = CreateFrame("Button", nil, generalPage, "UIPanelButtonTemplate")
	refreshButton:SetSize(140, 24)
	refreshButton:SetPoint("TOPLEFT", delveRow, "BOTTOMLEFT", 0, -16)
	refreshButton:SetText(L["action_refresh_layouts"])
	refreshButton:SetScript("OnClick", function()
		panel:Refresh()
	end)
	panel.refreshButton = refreshButton

	local applyButton = CreateFrame("Button", nil, generalPage, "UIPanelButtonTemplate")
	applyButton:SetSize(100, 24)
	applyButton:SetPoint("LEFT", refreshButton, "RIGHT", 10, 0)
	applyButton:SetText(L["action_apply_now"])
	applyButton:SetScript("OnClick", function()
		AutoSwitcher:Evaluate("settings_apply", true)
	end)
	panel.applyButton = applyButton

	local debug = CreateCheckbox(
		developmentPage,
		L["option_enable_debugging"],
		L["tooltip_enable_debugging"]
	)
	debug:SetPoint("TOPLEFT", developmentPage, "TOPLEFT", 0, 0)
	debug:SetScript("OnClick", function(selfButton)
		AutoSwitcher.db.debug = selfButton:GetChecked() and true or false
		panel:Refresh()
	end)
	panel.debugCheckbox = debug

	local statusTitle = CreateLabel(developmentPage, L["status_title"], "GameFontNormal")
	statusTitle:SetPoint("TOPLEFT", debug, "BOTTOMLEFT", 4, -18)

	local statusText = CreateLabel(developmentPage, "", "GameFontHighlightSmall")
	statusText:SetPoint("TOPLEFT", statusTitle, "BOTTOMLEFT", 0, -8)
	statusText:SetWidth(420)
	statusText:SetJustifyV("TOP")
	panel.statusText = statusText

	function panel:SetActiveTab(tabKey)
		self.activeTab = tabKey
		self.generalPage:SetShown(self:IsProfileTab(tabKey))
		self.developmentPage:SetShown(tabKey == "development")
		SetTabSelected(self.generalTab, tabKey == "general")
		SetTabSelected(self.developmentTab, tabKey == "development")
		for _, specTab in ipairs(self.specTabs) do
			SetTabSelected(specTab, tabKey == ("spec:" .. specTab.specID))
		end
		C_Timer.After(0, function()
			if self.Refresh then
				self:Refresh()
			end
		end)
	end

	generalTab:SetScript("OnClick", function()
		panel:SetActiveTab("general")
	end)

	developmentTab:SetScript("OnClick", function()
		panel:SetActiveTab("development")
	end)

	local function UpdateContentHeight(retriesRemaining)
		local bottom
		if panel.activeTab == "development" then
			bottom = statusText:GetBottom() or debug:GetBottom()
		else
			bottom = refreshButton:GetBottom() or defaultRow:GetBottom()
		end

		local frameTop = contentFrame:GetTop()
		local contentTop = content:GetTop()
		if not bottom or not frameTop or not contentTop then
			if (retriesRemaining or 0) > 0 then
				C_Timer.After(0, function()
					UpdateContentHeight(retriesRemaining - 1)
				end)
			end
			return
		end

		local frameHeight = math.max(140, math.ceil(frameTop - bottom + 24))
		contentFrame:SetHeight(frameHeight)

		local contentHeight = math.max(360, math.ceil(contentTop - frameTop + frameHeight + 24))
		content:SetHeight(contentHeight)
	end

	function panel:Refresh()
		if not AutoSwitcher.db then
			return
		end

		local mode = AutoSwitcher:GetMode()
		local editingSpecID = self:GetEditingSpecID()
		local currentSpecID = AutoSwitcher:GetCurrentSpecID()
		local desiredTab = self:GetResolvedActiveTab()

		if desiredTab ~= self.activeTab then
			self:SetActiveTab(desiredTab)
			return
		end

		self:LayoutTabs()

		self.enabledCheckbox:SetChecked(AutoSwitcher.db.enabled)
		self.notificationsCheckbox:SetChecked(AutoSwitcher.db.showNotifications)
		self.debugCheckbox:SetChecked(AutoSwitcher.db.debug)
		self.specProfilesCheckbox:SetChecked(mode == AutoSwitcher.MODES.SPEC_AWARE)

		if mode == AutoSwitcher.MODES.SPEC_AWARE and editingSpecID then
			AutoSwitcher:EnsureSpecMappings(editingSpecID)
		end

		for _, bucket in ipairs(AutoSwitcher.BUCKETS) do
			local mapping = AutoSwitcher:GetStoredMapping(bucket, mode, editingSpecID)
			local row = self.dropdownRows[bucket]

			if not mapping then
				SetDropdownText(row.dropdown, L["label_none"])
			else
				local resolvedLayout = AutoSwitcher:ResolveMappedLayout(bucket, mode, editingSpecID)
				if resolvedLayout then
					SetDropdownText(row.dropdown, resolvedLayout.layoutName)
				elseif mapping.layoutName then
					SetDropdownText(row.dropdown, string.format(L["missing_layout_named"], mapping.layoutName))
				else
					SetDropdownText(row.dropdown, L["missing_layout"])
				end
			end
		end

		local currentBucket = AutoSwitcher.currentBucket or AutoSwitcher:GetCurrentBucket()
		local lastApplied = AutoSwitcher.db.lastApplied and AutoSwitcher.db.lastApplied.layoutName or L["label_none"]
		local activeLayout = AutoSwitcher:GetActiveLayoutName() or L["label_unknown"]
		local pendingText = L["label_none"]
		local activeSpecText = currentSpecID and AutoSwitcher:GetSpecName(currentSpecID) or L["label_unknown"]

		if AutoSwitcher.pending then
			local pendingContext = AutoSwitcher:GetContextLabel(AutoSwitcher.pending.mode, AutoSwitcher.pending.specID)
			pendingText = string.format(
				"%s (%s, %s)",
				AutoSwitcher.pending.layoutName or AutoSwitcher.pending.layoutID or L["label_unknown"],
				AutoSwitcher:GetBucketLabel(AutoSwitcher.pending.bucket),
				pendingContext
			)
		end

		local lastContext =
			AutoSwitcher:GetContextLabel(AutoSwitcher.db.lastApplied.mode, AutoSwitcher.db.lastApplied.specID)
		self.statusText:SetText(table.concat({
			string.format(L["status_mode"], AutoSwitcher:GetModeLabel(mode)),
			string.format(L["status_active_spec"], activeSpecText),
			string.format(L["status_current_bucket"], AutoSwitcher:GetBucketLabel(currentBucket)),
			string.format(L["status_active_layout"], activeLayout),
			string.format(L["status_last_applied"], lastApplied, lastContext),
			string.format(L["status_pending_switch"], pendingText),
		}, "\n"))

		C_Timer.After(0, function()
			UpdateContentHeight(3)
		end)
	end

	panel:SetScript("OnShow", function(selfPanel)
		if not selfPanel.activeTab then
			selfPanel:SetActiveTab(selfPanel:GetResolvedActiveTab())
			return
		end

		selfPanel:Refresh()
	end)

	panel:SetScript("OnSizeChanged", function(_, width)
		local contentWidth = math.max(680, math.floor(width) - 48)
		content:SetWidth(contentWidth)
		subtitle:SetWidth(contentWidth - 20)
	end)

	if Settings and Settings.RegisterCanvasLayoutCategory then
		self.settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, self.DISPLAY_NAME)
		Settings.RegisterAddOnCategory(self.settingsCategory)
	end
end
