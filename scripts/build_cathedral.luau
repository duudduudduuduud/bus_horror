local rb = require("@lune/roblox")
local fs = require("@lune/fs")
local V, C = rb.Vector3.new, rb.CFrame
local root = rb.Instance.new("Model")
root.Name = "Cathedral"
local stone = rb.Color3.fromRGB(193,166,139)
local trim = rb.Color3.fromRGB(225,202,169)
local roof = rb.Color3.fromRGB(61,99,94)
local glass = rb.Color3.fromRGB(51,48,70)
local base = C.new(-127.5,2.9,302.5)
local function part(name,size,cf,color,class)
    local p = rb.Instance.new(class or "Part")
    p.Name, p.Anchored, p.Size, p.CFrame = name,true,size,base*cf
    p.Material = if color == roof then rb.Enum.Material.Metal else rb.Enum.Material.SmoothPlastic
    p.Color, p.Parent = color,root
    return p
end
local function box(name,x,y,z,w,h,d,color)
    return part(name,V(w,h,d),C.new(x,y,z),color)
end
local function beam(name,a,b,w,d,color)
    local mid = (a+b)/2
    return part(name,V(w,(a-b).Magnitude,d),C.lookAt(mid,b)*C.Angles(math.pi/2,0,0),color)
end
local function gable(cf,w,h,d)
    for _,s in {-1,1} do
        part("CopperPitch",V(d,h,w/2),cf*C.new(s*w/4,h/2,0)*C.Angles(0,-s*math.pi/2,0),roof,"WedgePart")
    end
end
local function lancet(cf,w,h)
    part("LancetGlass",V(w,h,.4),cf*C.new(0,h/2,0),glass)
    for _,s in {-1,1} do
        part("PointedLight",V(.45,w*.67,w/2),cf*C.new(s*w/4,h+w*.335,0)*C.Angles(0,-s*math.pi/2,0),glass,"WedgePart")
        part("StoneJamb",V(.55,h,.7),cf*C.new(s*(w/2+.22),h/2,0),trim)
    end
    part("Mullion",V(.33,h+w*.55,.55),cf*C.new(0,(h+w*.55)/2,.1),trim)
end
-- Hospital 2 lies toward negative Z. Anchor the facade and extend the choir by eleven bays.
local baySpacing = 11
local extraBays = 11
local extension = extraBays * baySpacing
box("ExtendedGround",0,-0.2,-62.5-extension/2,95,0.4,extension,rb.Color3.fromRGB(202,168,146))
box("Nave",0,14,-extension/2,30,28,95+extension,stone)
gable(C.new(0,28,-extension/2),32,12,97+extension)
box("Transept",0,12,-17,82,24,19,stone)
gable(C.new(0,24,-17)*C.Angles(0,math.pi/2,0),21,11,84)
for _,s in {-1,1} do
    box("SideAisle",s*22,8,-extension/2,14,16,91+extension,stone)
    part("AisleRoof",V(92+extension,6,15),C.new(s*22,19,-extension/2)*C.Angles(0,-s*math.pi/2,0),roof,"WedgePart")
    local bays = {-40,-30,-2,9,20,31}
    for i=1,extraBays do
        table.insert(bays,-40-i*baySpacing)
    end
    for _,z in bays do
        lancet(C.new(s*29.15,3,z)*C.Angles(0,s*math.pi/2,0),4.6,8)
        box("OuterPier",s*33,9,z-3.8,3,18,2.2,trim)
        beam("FlyingButtress",V(s*33,16,z-3.8),V(s*15,27,z-3.8),1.7,1.8,trim)
    end
    local x,z=s*21,45
    box("FacadeTower",x,19,z,13,38,15,stone)
    for _,y in {16,30,38} do box("TowerCornice",x,y,z,14,1,16,trim) end
    for _,dx in {-3,3} do lancet(C.new(x+dx,20,z+7.6),3.4,7) end
    local height=if s==1 then 27 else 34
    -- Each quadrant of the spire rises toward the common central apex.
    for i=0,3 do
        local angle=i*math.pi/2
        local cf=C.new(x,38+height/2,z)*C.Angles(0,angle,0)*C.new(-3.5,0,3.5)
        part("SpireFacet",V(7,height,7),cf,trim,"CornerWedgePart")
    end
    box("Finial",x,39+height,z,.45,4,.45,trim)
end
for _,x in {-9,0,9} do lancet(C.new(x,.1,47.65),6.7,7) end
local rose=C.new(0,21,47.9)
local function disk(name,r,z,color)
    local p=part(name,V(.5,r*2,r*2),rose*C.new(0,0,z)*C.Angles(0,math.pi/2,0),color)
    p.Shape=rb.Enum.PartType.Cylinder
end
disk("RoseSurround",6.8,0,trim)
disk("RoseGlass",6,.35,glass)
for i=0,7 do
    part("RoseTracery",V(.35,12,.4),rose*C.new(0,0,.65)*C.Angles(0,0,i*math.pi/8),trim)
end
for i=-2,2 do
    local angle=i*math.pi/6
    local cf=C.new(0,0,-46-extension)*C.Angles(0,angle,0)*C.new(0,0,-8)
    part("ApseChapel",V(8,15,10),cf*C.new(0,7.5,0),stone)
    gable(cf*C.new(0,15,0),9,5,11)
    lancet(cf*C.new(0,3,-5.2)*C.Angles(0,math.pi,0),3.5,7)
end
fs.writeFile("maps/Cathedral.rbxm",rb.serializeModel({root}))
print(#root:GetChildren())
