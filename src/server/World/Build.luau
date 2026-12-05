-- Helpers shared by the generators so every part is created the same way.
local Build = {}

-- Props for purely decorative geometry: no collisions, queries or shadows.
Build.DECOR = { CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false }
-- Multiply a CFrame by this to stand a cylinder upright (cylinders run along their X axis).
Build.UP = CFrame.Angles(0, 0, math.pi / 2)

-- `paint` tags a part so VaultService can recolour it for cosmetics (Wall, Floor, Trim, Light, MachineBody...).
function Build.Part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, props: { [string]: any }?, paint: string?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in props do
			(part :: any)[key] = value
		end
	end
	if paint then
		part:SetAttribute("Paint", paint)
	end
	part.Parent = parent
	return part
end

function Build.Cylinder(parent: Instance, name: string, length: number, diameter: number, cframe: CFrame, color: Color3, material: Enum.Material, props: { [string]: any }?, paint: string?): Part
	local part = Build.Part(parent, name, Vector3.new(length, diameter, diameter), cframe, color, material, props, paint)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- A self-lit text surface on one face of a part.
function Build.Label(part: BasePart, face: Enum.NormalId, text: string, textColor: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = textColor
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

function Build.Light(parent: Instance, className: string, color: Color3, brightness: number, range: number, props: { [string]: any }?)
	local light = (Instance.new :: any)(className)
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	if props then
		for key, value in props do
			light[key] = value
		end
	end
	light.Parent = parent
	return light
end

function Build.Prompt(parent: Instance, action: string, object: string, hold: number, distance: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

return Build
