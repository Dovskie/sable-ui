-- Sable · core/Creator.lua
-- Instance factory with token binding. Supports props.Theme = { Prop = "tokenName" }.

local Theme = Sable.Theme
local Icons = Sable.Icons
local Creator = {}

-- Creator.New(className, props, children)
function Creator.New(className, props, children)
	local inst = Instance.new(className)
	local themeMap
	local parent
	if props then
		for key, value in pairs(props) do
			if key == "Theme" then
				themeMap = value
			elseif key == "Parent" then
				parent = value
			else
				inst[key] = value
			end
		end
	end
	if themeMap then
		Theme:Bind(inst, themeMap)
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Creator.corner(parent, radius)
	return Creator.New("UICorner", {
		CornerRadius = UDim.new(0, radius or 8),
		Parent = parent,
	})
end

function Creator.pill(parent)
	return Creator.New("UICorner", {
		CornerRadius = UDim.new(1, 0),
		Parent = parent,
	})
end

-- Creator.stroke(parent, thickness, colorToken, transparencyToken)
function Creator.stroke(parent, thickness, colorToken, transparencyToken, mode)
	return Creator.New("UIStroke", {
		Thickness = thickness or 1,
		ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border,
		Theme = {
			Color = colorToken or "line",
			Transparency = transparencyToken or "lineT",
		},
		Parent = parent,
	})
end

-- Creator.icon(parent, iconName, size, colorToken, extraProps)
function Creator.icon(parent, name, size, colorToken, extraProps)
	local props = {
		Image = Icons.get(name),
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size or 16, size or 16),
		ImageTransparency = 0,
		Theme = { ImageColor3 = colorToken or "text2" },
		Parent = parent,
	}
	if extraProps then
		for k, v in pairs(extraProps) do
			props[k] = v
		end
	end
	return Creator.New("ImageLabel", props)
end

function Creator.pad(parent, top, right, bottom, left)
	return Creator.New("UIPadding", {
		PaddingTop = UDim.new(0, top or 0),
		PaddingRight = UDim.new(0, right or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
		PaddingLeft = UDim.new(0, left or 0),
		Parent = parent,
	})
end

function Creator.list(parent, horizontal, padding, halign, valign)
	return Creator.New("UIListLayout", {
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, padding or 0),
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

function Creator.hairline(parent, yScale, yOffset, colorToken, transparencyToken)
	return Creator.New("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, yScale or 1, yOffset or -1),
		Theme = {
			BackgroundColor3 = colorToken or "lineSoft",
			BackgroundTransparency = transparencyToken or "lineSoftT",
		},
		Parent = parent,
	})
end

Sable.Creator = Creator
