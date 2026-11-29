local CoreGui     = game:GetService("CoreGui");
local Players     = game:GetService("Players");
local TextService = game:GetService("TextService");

local Util    = {};
local Objects = {};
local Cuts    = setmetatable({}, { __mode = "k" });
local Drawing = { Fonts = { UI = 0; System = 1; Plex = 2; Monospace = 3; }; };
local Fonts   = { [0] = Enum.Font.Gotham; [1] = Enum.Font.SourceSans; [2] = Enum.Font.Roboto; [3] = Enum.Font.Code; };
local Cut     = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0); NumberSequenceKeypoint.new(0.5, 0); NumberSequenceKeypoint.new(0.501, 1); NumberSequenceKeypoint.new(1, 1); });
local Center  = Vector2.new(0.5, 0.5);
local Images  = 0;
local GetId   = getthreadidentity or (syn and syn.get_thread_identity);
local SetId   = setthreadidentity or (syn and syn.set_thread_identity);

-- Our GUI instances are created by the executor's thread, so threads without its capabilities
-- (game callbacks; HyperShot runs at identity 2) get "lacking capability Plugin" touching them.
-- 1) try the call as-is  2) retry at identity 8  3) if that fails too (Delta: RenderStepped
-- callbacks lack the capability whatever identity they report), queue it for a worker thread
-- spawned at load time, which keeps the loading thread's capabilities.
local NeedsElevation = false;
local Deferred       = false;
local Queue          = {};
local Dirty          = {};

local function IsCapabilityError(Message)
  Message = tostring(Message);
  return Message:find("capabilit") ~= nil or Message:find("cannot access") ~= nil or Message:find("permission") ~= nil;
end;

local function Elevated(Fn, ...)
  if Deferred then table.insert(Queue, table.pack(Fn, ...)); return; end;
  if not NeedsElevation then
    local Result = table.pack(pcall(Fn, ...));
    if Result[1] then return table.unpack(Result, 2, Result.n); end;
    if not IsCapabilityError(Result[2]) then error(Result[2], 0); end;
  end;
  local Old = GetId and SetId and GetId();
  if Old then
    SetId(8);
    local Result = table.pack(pcall(Fn, ...));
    SetId(Old);
    if Result[1] then NeedsElevation = true; return table.unpack(Result, 2, Result.n); end;
    if not IsCapabilityError(Result[2]) then error(Result[2], 0); end;
  end;
  Deferred = true;
  table.insert(Queue, table.pack(Fn, ...));
end;

local Defaults = {
  Line     = { From = Vector2.zero; To = Vector2.zero; Thickness = 1; };
  Text     = { Text = ""; Size = 16; Center = false; Outline = false; OutlineColor = Color3.new(); Position = Vector2.zero; Font = 0; TextBounds = Vector2.zero; };
  Image    = { Data = ""; Size = Vector2.zero; Position = Vector2.zero; Rounding = 0; };
  Circle   = { Position = Vector2.zero; Radius = 0; Thickness = 1; Filled = false; NumSides = 0; };
  Square   = { Position = Vector2.zero; Size = Vector2.zero; Thickness = 1; Filled = false; };
  Quad     = { PointA = Vector2.zero; PointB = Vector2.zero; PointC = Vector2.zero; PointD = Vector2.zero; Thickness = 1; Filled = false; };
  Triangle = { PointA = Vector2.zero; PointB = Vector2.zero; PointC = Vector2.zero; Thickness = 1; Filled = false; };
};

local Screen = Instance.new("ScreenGui");
Screen.Name, Screen.IgnoreGuiInset, Screen.ResetOnSpawn, Screen.DisplayOrder, Screen.ZIndexBehavior = "Drawing", true, false, 999999, Enum.ZIndexBehavior.Global;

function Util:Mount()
  local Ok, Hui = pcall(function() return gethui(); end);
  if Ok and typeof(Hui) == "Instance" then Screen.Parent = Hui; return; end;
  if pcall(function() Screen.Parent = CoreGui; end) then return; end;
  Screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui");
end;

function Util:Frame(Class, Anchor)
  local Object = Instance.new(Class or "Frame");
  Object.BorderSizePixel, Object.BackgroundTransparency, Object.Visible = 0, 1, false;
  Object.AnchorPoint = Anchor or Vector2.zero;
  Object.Parent = Screen;
  return Object;
end;

function Util:Stroke(Parent, Join)
  local Stroke = Instance.new("UIStroke");
  Stroke.ApplyStrokeMode, Stroke.LineJoinMode = Enum.ApplyStrokeMode.Border, Join;
  pcall(function() Stroke.BorderStrokePosition = Enum.BorderStrokePosition.Center; end);
  Stroke.Parent = Parent;
  return Stroke;
end;

function Util:Corner(Parent, Radius)
  local Corner = Instance.new("UICorner");
  Corner.CornerRadius, Corner.Parent = Radius, Parent;
  return Corner;
end;

function Util:Wedge()
  local Frame    = self:Frame("Frame", Center);
  local Gradient = Instance.new("UIGradient");
  Gradient.Rotation, Gradient.Transparency, Gradient.Parent = 45, Cut, Frame;
  Cuts[Frame] = Gradient;
  return Frame;
end;

function Util:Asset(Data)
  if Data == "" or Data:match("^rbxasset") or Data:match("^rbxthumb") or Data:match("^https?://") then return Data; end;
  if tonumber(Data) then return "rbxassetid://" .. Data; end;
  if not (writefile and getcustomasset) then warn("[Drawing] raw Image.Data needs writefile + getcustomasset"); return ""; end;
  Images += 1;
  local Path = "DrawingImage" .. Images .. ".png";
  local Ok, Asset = pcall(function() writefile(Path, Data); return getcustomasset(Path); end);
  return Ok and Asset or "";
end;

function Util:SetLine(Frame, From, To, P, Z, Show)
  local Delta  = To - From;
  local Length = Delta.Magnitude;
  Frame.Visible = Show and Length > 0;
  if not Frame.Visible then return; end;
  Frame.Position, Frame.Size = UDim2.fromOffset((From.X + To.X) / 2, (From.Y + To.Y) / 2), UDim2.fromOffset(Length, P.Thickness);
  Frame.Rotation, Frame.ZIndex = math.deg(math.atan2(Delta.Y, Delta.X)), Z;
  Frame.BackgroundColor3, Frame.BackgroundTransparency = P.Color, 1 - P.Transparency;
end;

function Util:SetWedge(Frame, Corner, A, B, P, Z, Show)
  local LegA, LegB = A - Corner, B - Corner;
  if LegA.X * LegB.Y - LegA.Y * LegB.X < 0 then LegA, LegB = LegB, LegA; end;
  local Width, Height = LegA.Magnitude, LegB.Magnitude;
  Frame.Visible = Show and Width > 0.01 and Height > 0.01;
  if not Frame.Visible then return; end;
  local Middle = Corner + (LegA + LegB) / 2;
  Frame.Position, Frame.Size = UDim2.fromOffset(Middle.X, Middle.Y), UDim2.fromOffset(Width + 1, Height + 1);
  Frame.Rotation, Frame.ZIndex = math.deg(math.atan2(LegA.Y, LegA.X)), Z;
  Frame.BackgroundColor3, Frame.BackgroundTransparency = P.Color, 1 - P.Transparency;
  Cuts[Frame].Rotation = math.deg(math.atan2(Width, Height));
end;

function Util:SetTriangle(Wedges, Index, A, B, C, P, Z, Show)
  local AB, BC, CA = (B - A).Magnitude, (C - B).Magnitude, (A - C).Magnitude;
  if BC >= AB and BC >= CA then A, B, C = B, C, A; elseif CA >= AB and CA >= BC then A, B, C = C, A, B; end;
  local Base = B - A;
  local Foot = Base.Magnitude > 0 and A + Base * ((C - A):Dot(Base) / Base:Dot(Base)) or A;
  self:SetWedge(Wedges[Index], Foot, A, C, P, Z, Show);
  self:SetWedge(Wedges[Index + 1], Foot, B, C, P, Z, Show);
end;

local Build = {
  Line   = function(S) S.Main = Util:Frame("Frame", Center); end;
  Square = function(S) S.Main = Util:Frame(); S.Stroke = Util:Stroke(S.Main, Enum.LineJoinMode.Miter); end;
  Circle = function(S) S.Main = Util:Frame("Frame", Center); S.Stroke = Util:Stroke(S.Main, Enum.LineJoinMode.Round); Util:Corner(S.Main, UDim.new(0.5, 0)); end;
  Image  = function(S) S.Main = Util:Frame("ImageLabel"); S.Corner = Util:Corner(S.Main, UDim.new()); end;
  Text   = function(S)
    S.Main = Util:Frame("TextLabel");
    S.Main.RichText, S.Main.TextYAlignment, S.Main.TextWrapped = false, Enum.TextYAlignment.Top, false;
  end;
  Quad     = function(S) S.Lines, S.Wedges = {}, {}; for I = 1, 4 do S.Lines[I], S.Wedges[I] = Util:Frame("Frame", Center), Util:Wedge(); end; end;
  Triangle = function(S) S.Lines, S.Wedges = {}, {}; for I = 1, 3 do S.Lines[I] = Util:Frame("Frame", Center); end; for I = 1, 2 do S.Wedges[I] = Util:Wedge(); end; end;
};

local Render = {
  Line = function(S, P, Z) Util:SetLine(S.Main, P.From, P.To, P, Z, P.Visible); end;

  Square = function(S, P, Z)
    local Main, Pos, Size = S.Main, P.Position, P.Size;
    Main.Visible, Main.ZIndex = P.Visible, Z;
    Main.Position = UDim2.fromOffset(math.min(Pos.X, Pos.X + Size.X), math.min(Pos.Y, Pos.Y + Size.Y));
    Main.Size     = UDim2.fromOffset(math.abs(Size.X), math.abs(Size.Y));
    Main.BackgroundColor3, Main.BackgroundTransparency = P.Color, P.Filled and 1 - P.Transparency or 1;
    S.Stroke.Enabled, S.Stroke.Color, S.Stroke.Thickness, S.Stroke.Transparency = not P.Filled, P.Color, P.Thickness, 1 - P.Transparency;
  end;

  Circle = function(S, P, Z)
    local Main = S.Main;
    Main.Visible, Main.ZIndex = P.Visible and P.Radius > 0, Z;
    Main.Position, Main.Size = UDim2.fromOffset(P.Position.X, P.Position.Y), UDim2.fromOffset(P.Radius * 2, P.Radius * 2);
    Main.BackgroundColor3, Main.BackgroundTransparency = P.Color, P.Filled and 1 - P.Transparency or 1;
    S.Stroke.Enabled, S.Stroke.Color, S.Stroke.Thickness, S.Stroke.Transparency = not P.Filled, P.Color, P.Thickness, 1 - P.Transparency;
  end;

  Image = function(S, P, Z)
    local Main = S.Main;
    if S.Data ~= P.Data then S.Data, Main.Image = P.Data, Util:Asset(tostring(P.Data)); end;
    Main.Visible, Main.ZIndex = P.Visible, Z;
    Main.Position, Main.Size = UDim2.fromOffset(P.Position.X, P.Position.Y), UDim2.fromOffset(P.Size.X, P.Size.Y);
    Main.ImageColor3, Main.ImageTransparency, S.Corner.CornerRadius = P.Color, 1 - P.Transparency, UDim.new(0, P.Rounding);
  end;

  Text = function(S, P, Z)
    local Main = S.Main;
    local Font = typeof(P.Font) == "EnumItem" and P.Font or Fonts[P.Font] or Fonts[0];
    local Key  = P.Text .. "\0" .. P.Size .. "\0" .. tostring(Font);
    if S.Key ~= Key then
      S.Key, P.TextBounds = Key, TextService:GetTextSize(P.Text, P.Size, Font, Vector2.new(1e6, 1e6));
      Main.Text, Main.TextSize, Main.Font = P.Text, P.Size, Font;
      Main.Size = UDim2.fromOffset(P.TextBounds.X, P.TextBounds.Y);
    end;
    Main.Visible, Main.ZIndex = P.Visible, Z;
    Main.AnchorPoint, Main.TextXAlignment = Vector2.new(P.Center and 0.5 or 0, 0), P.Center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left;
    Main.Position = UDim2.fromOffset(P.Position.X, P.Position.Y);
    Main.TextColor3, Main.TextTransparency = P.Color, 1 - P.Transparency;
    Main.TextStrokeColor3, Main.TextStrokeTransparency = P.OutlineColor, P.Outline and 1 - P.Transparency or 1;
  end;

  Quad = function(S, P, Z)
    local Points = { P.PointA; P.PointB; P.PointC; P.PointD; };
    for I, Line in S.Lines do Util:SetLine(Line, Points[I], Points[I % 4 + 1], P, Z, P.Visible and not P.Filled); end;
    Util:SetTriangle(S.Wedges, 1, Points[1], Points[2], Points[3], P, Z, P.Visible and P.Filled);
    Util:SetTriangle(S.Wedges, 3, Points[1], Points[3], Points[4], P, Z, P.Visible and P.Filled);
  end;

  Triangle = function(S, P, Z)
    local Points = { P.PointA; P.PointB; P.PointC; };
    for I, Line in S.Lines do Util:SetLine(Line, Points[I], Points[I % 3 + 1], P, Z, P.Visible and not P.Filled); end;
    Util:SetTriangle(S.Wedges, 1, Points[1], Points[2], Points[3], P, Z, P.Visible and P.Filled);
  end;
};

function Util:Remove(Object)
  local S = Objects[Object];
  if not S then return; end;
  Objects[Object], Dirty[S] = nil, nil;
  if not S.Main then return; end;
  for _, Part in { S.Main; table.unpack(S.Lines or {}); } do Part:Destroy(); end;
  for _, Part in S.Wedges or {} do Part:Destroy(); end;
end;

local Meta = {
  __index = function(self, Key)
    if Key == "Remove" or Key == "Destroy" then return function(Object) Elevated(Util.Remove, Util, Object); end; end;
    local S = Objects[self];
    if Key == "__OBJECT_EXISTS" then return S ~= nil; end;
    if not S then return nil; end;
    local Value = S.Props[Key];
    if Value == nil then error(string.format("%s is not a valid member of Drawing %s", tostring(Key), S.Class), 2); end;
    return Value;
  end;

  __newindex = function(self, Key, Value)
    local S = Objects[self];
    if not S then return; end;
    if S.Props[Key] == nil or Key == "TextBounds" then error(string.format("%s is not a writable member of Drawing %s", tostring(Key), S.Class), 2); end;
    if S.Props[Key] == Value then return; end;
    S.Props[Key] = Value;
    if Deferred then Dirty[S] = true; return; end;
    Elevated(Render[S.Class], S, S.Props, math.floor(S.Props.ZIndex));
  end;

  __tostring = function(self) local S = Objects[self]; return "Drawing " .. (S and S.Class or "(removed)"); end;
};

local function New(Class)
  assert(Defaults[Class], string.format("invalid Drawing type '%s'", tostring(Class)));
  local Props = table.clone(Defaults[Class]);
  Props.Visible, Props.Color, Props.Transparency, Props.ZIndex = false, Color3.new(1, 1, 1), 1, 1;
  local S      = { Class = Class; Props = Props; };
  local Object = setmetatable({}, Meta);
  Objects[Object] = S;
  -- Instances may be built later by the worker (deferred mode); the object is usable right away
  Elevated(function()
    if Objects[Object] ~= S then return; end;
    Build[Class](S);
    Render[Class](S, S.Props, math.floor(S.Props.ZIndex));
  end);
  return Object;
end;

function Drawing.new(Class) return New(Class); end;
function Drawing.clear() Elevated(function() for Object in Objects do Util:Remove(Object); end; end); end;
function Drawing.isrenderobj(Object) return Objects[Object] ~= nil; end;
function Drawing.getrenderproperty(Object, Key) return Object[Key]; end;
function Drawing.setrenderproperty(Object, Key, Value) Object[Key] = Value; end;
Drawing.cleardrawcache = Drawing.clear;
local Alive = true;
function Drawing.Unload() Drawing.clear(); Elevated(function() Screen:Destroy(); end); Alive = false; end;

Elevated(Util.Mount, Util);

-- Spawned from the loading (executor) thread so it inherits that thread's capabilities
task.spawn(function()
  local RunService = game:GetService("RunService");
  while Alive or #Queue > 0 do
    RunService.RenderStepped:Wait();
    if not Deferred then continue; end;
    local Jobs = Queue;
    Queue = {};
    for _, Job in Jobs do
      local Ok, Error = pcall(Job[1], table.unpack(Job, 2, Job.n));
      if not Ok then warn("[Drawing] " .. tostring(Error)); end;
    end;
    for S in Dirty do
      Dirty[S] = nil;
      if S.Main then pcall(Render[S.Class], S, S.Props, math.floor(S.Props.ZIndex)); end;
    end;
  end;
end);

return Drawing;
