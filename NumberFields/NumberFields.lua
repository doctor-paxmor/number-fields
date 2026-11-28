local fields = {}
local measure = UIParent:CreateFontString(nil, "BACKGROUND", "NumberFont_Normal_Med")
measure:Hide()

local function NumberIn(text)
	if type(text) == "number" then return tostring(text) end
	return type(text) == "string" and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("%-?%d*%.?%d+") or nil
end

local function Shown(formatter, value)
	return tonumber(NumberIn(formatter(value)) or "")
end

local function FitWidth(box)
	measure:SetText(box:GetText())
	local width = math.max(60, measure:GetStringWidth() + 28)
	local row = box.slider:GetParent()
	local left, right = box.label and box.label:GetLeft(), row and row:GetRight()
	if left and right then
		width = math.max(measure:GetStringWidth() + 20, math.min(width, right - left - 1))
	end
	box:SetWidth(width)
end

local function ToValue(box, typed)
	local minValue, maxValue = box.slider.Slider:GetMinMaxValues()
	local step, f, value = box.slider.Slider:GetValueStep(), box.formatter, nil
	local low, high, middle = Shown(f, minValue), Shown(f, maxValue), Shown(f, (minValue + maxValue) / 2)
	if low and high and middle and low ~= high and math.abs(middle - (low + high) / 2) <= math.abs(high - low) * 0.02 + 1 then
		value = minValue + (typed - low) * (maxValue - minValue) / (high - low)
	else
		local best
		for i = 0, step > 0 and math.min(math.floor((maxValue - minValue) / step + 0.5), 2000) or 0 do
			local shown = Shown(f, minValue + i * step)
			if shown and (not best or math.abs(shown - typed) < best) then
				best, value = math.abs(shown - typed), minValue + i * step
			end
		end
	end
	value = value and math.max(minValue, math.min(maxValue, value))
	return value and step >= 1 and minValue % 1 == 0 and math.floor(value + 0.5) or value
end

local function Refresh(slider)
	local box = fields[slider]
	if not box or box:HasFocus() then return end
	if box.label then box.label:SetAlpha(1) end
	box.label, box.formatter = nil, nil
	for _, key in ipairs({ "RightText", "TopText", "LeftText" }) do
		local label = slider[key]
		if label and label:IsShown() and NumberIn(label:GetText()) then
			box.label = label
			box.formatter = slider.formatters and slider.formatters[MinimalSliderWithSteppersMixin.Label[key:gsub("Text$", "")]]
			break
		end
	end
	if not box.formatter then return box:Hide() end

	local minValue, maxValue = slider.Slider:GetMinMaxValues()
	box:SetMaxLetters(math.min(math.max(#(NumberIn(box.formatter(minValue)) or ""), #(NumberIn(box.formatter(maxValue)) or "")) + 3, 8))
	box.label:SetAlpha(0)
	box:SetText(NumberIn(box.label:GetText()))
	box:ClearAllPoints()
	box:SetPoint("LEFT", box.label, "LEFT", -7, 0)
	FitWidth(box)
	box:SetEnabled(slider:IsSliderEnabled())
	box:SetTextColor((box:IsEnabled() and HIGHLIGHT_FONT_COLOR or GRAY_FONT_COLOR):GetRGB())
	box:Show()
end

local function NewBox(slider)
	local parent = slider:GetParent()
	while parent do
		if parent == EditModeManagerFrame or parent == EditModeSystemSettingsDialog then return false end
		parent = parent:GetParent()
	end
	local box = CreateFrame("EditBox", nil, slider)
	box.slider = slider
	for _, part in ipairs({ "Left", "Right", "Middle" }) do
		box[part] = box:CreateTexture(nil, "BACKGROUND")
		box[part]:SetAtlas("auctionhouse-ui-inputfield-" .. part:lower())
		if part ~= "Middle" then box[part]:SetSize(8, 28); box[part]:SetPoint(part:upper()) end
	end
	box.Middle:SetPoint("TOPLEFT", box.Left, "TOPRIGHT")
	box.Middle:SetPoint("BOTTOMRIGHT", box.Right, "BOTTOMLEFT")
	box:SetFontObject(NumberFont_Normal_Med)
	box:SetAutoFocus(false)
	box:SetHeight(28)
	box:SetTextInsets(10, 10, 0, 0)
	box:SetFrameLevel(slider:GetFrameLevel() + 5)
	box:Hide()

	box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEscapePressed", function(self) self.cancel = true; self:ClearFocus() end)
	box:SetScript("OnEditFocusLost", function(self)
		self:HighlightText(0, 0)
		local typed = not self.cancel and self.formatter and tonumber((self:GetText():gsub(",", ".")))
		local value = typed and ToValue(self, typed)
		if value and value ~= slider.Slider:GetValue() then slider:SetValue(value) end
		self.cancel = nil
		Refresh(slider)
	end)
	box:SetScript("OnTextChanged", function(self, userInput)
		local text = self:GetText()
		local clean = (text:match("^%s*%-") and "-" or "") .. text:gsub(",", "."):gsub("[^%d%.]", "")
		local point = clean:find("%.")
		clean = point and clean:sub(1, point) .. clean:sub(point + 1):gsub("%.", "") or clean
		if userInput and clean ~= text then
			self:SetText(clean)
			self:SetCursorPosition(#clean)
		end
		FitWidth(self)
	end)
	hooksecurefunc(slider, "SetEnabled", Refresh)
	return box
end

local function Hooked(slider)
	if fields[slider] == nil then fields[slider] = NewBox(slider) end
	Refresh(slider)
end

hooksecurefunc(MinimalSliderWithSteppersMixin, "FormatValue", Hooked)

local frame = EnumerateFrames()
while frame do
	if frame.Slider and frame.Labels and frame.FormatValue and frame.FormatValue ~= MinimalSliderWithSteppersMixin.FormatValue then
		hooksecurefunc(frame, "FormatValue", Hooked)
		if frame.formatters then Hooked(frame) end
	end
	frame = EnumerateFrames(frame)
end
