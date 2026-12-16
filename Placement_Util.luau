
--[[ Services ]]--

local Services             = loadstring(game:HttpGetAsync("https://raw.githubusercontent.com/Aurora-2004/AuroraNew/refs/heads/main/Services.lua"))();

local Players              = Services.Players;
local Workspace            = Services.Workspace;
local RunService           = Services.RunService;
local UserInputService     = Services.UserInputService;
local ContextActionService = Services.ContextActionService;
local Player               = Players.LocalPlayer;

--[[ Settings ]]--

local Placement = {};

Placement.GridSize      = 1;
Placement.GridSizes     = { 0, 0.1, 0.5, 1, 2, 4 };
Placement.RotationStep  = 45;
Placement.RotationSteps = { 90, 45, 15, 5, 1 };
Placement.Snap          = true;
Placement.SnapDistance  = 1.25;
Placement.SnapTypes     = { "Structure", "Furniture", "Blueprint", "Vehicle Spot" };
Placement.NudgeStep     = 0.5;
Placement.FineStep      = 0.1;
Placement.Locked        = false;

Placement.Keys = {
  Place   = Enum.KeyCode.E,
  Cancel  = Enum.KeyCode.B,
  Lock    = Enum.KeyCode.L,
  Rotate  = Enum.KeyCode.R,
  Tilt    = Enum.KeyCode.T,
  Raise   = Enum.KeyCode.PageUp,
  Lower   = Enum.KeyCode.PageDown,
  Step    = Enum.KeyCode.F,
  Grid    = Enum.KeyCode.G,
  Snap    = Enum.KeyCode.X,
  Reset   = Enum.KeyCode.Z,
  Forward = Enum.KeyCode.Up,
  Back    = Enum.KeyCode.Down,
  Left    = Enum.KeyCode.Left,
  Right   = Enum.KeyCode.Right,
};

Placement.Theme = {
  Accent   = Color3.fromRGB(42, 160, 150),
  Panel    = Color3.fromRGB(255, 255, 255),
  Text     = Color3.fromRGB(70, 90, 95),
  Muted    = Color3.fromRGB(150, 165, 168),
  Track    = Color3.fromRGB(215, 232, 230),
  Danger   = Color3.fromRGB(220, 70, 70),
  OnAccent = Color3.fromRGB(255, 255, 255),
};

local Axes      = { "X", "Y", "Z" };
local Held      = { Raise = true, Lower = true, Forward = true, Back = true, Left = true, Right = true };
local ItemBoxes = setmetatable({}, { __mode = "k" });
local Rotations = setmetatable({}, { __mode = "k" });

--[[ Maths ]]--

local function GetExtents(Rotation, Half)
  return (Rotation.XVector * Half.X):Abs() + (Rotation.YVector * Half.Y):Abs() + (Rotation.ZVector * Half.Z):Abs();
end;

local function GetDominantAxis(Vector)
  local Size = Vector:Abs();
  local Axis = (Size.Y >= Size.X and Size.Y >= Size.Z and "Y") or (Size.X >= Size.Z and "X") or "Z";

  return Axis, Vector[Axis] < 0 and -1 or 1;
end;

local function IsSameRotation(A, B)
  return (A.XVector - B.XVector).Magnitude < 0.002 and (A.YVector - B.YVector).Magnitude < 0.002;
end;

-- Same directions as Rotation, but relabelled so Y is the most upright axis and
-- X the closest to world X. A wall turned 90 degrees still counts as straight.
local function GetFrame(Rotation)
  local Directions = { Rotation.XVector, Rotation.YVector, Rotation.ZVector };
  local Picked     = {};

  for _, World in next, { Vector3.yAxis, Vector3.xAxis } do
    local Best, Index = -1, 1;

    for Current, Direction in next, Directions do
      local Amount = math.abs(Direction:Dot(World));
      if Amount > Best + 0.001 then Best, Index = Amount, Current end;
    end;

    local Direction = table.remove(Directions, Index);
    table.insert(Picked, Direction:Dot(World) < 0 and -Direction or Direction);
  end;

  local Frame = CFrame.fromMatrix(Vector3.zero, Picked[2], Picked[1], Picked[2]:Cross(Picked[1])):Orthonormalize();

  return IsSameRotation(Frame, CFrame.identity) and CFrame.identity or Frame;
end;

-- Models are often 4.0003 studs wide instead of 4, which leaves gaps when snapping.
local function Tidy(Vector)
  local Rounded = Vector3.new(math.round(Vector.X * 20), math.round(Vector.Y * 20), math.round(Vector.Z * 20)) / 20;
  local Offset  = (Vector - Rounded):Abs();

  return Vector3.new(Offset.X < 0.005 and Rounded.X or Vector.X, Offset.Y < 0.005 and Rounded.Y or Vector.Y, Offset.Z < 0.005 and Rounded.Z or Vector.Z);
end;

-- Returns the size of Model measured along Pivot, and the offset from Pivot to its centre.
local function GetBounds(Model, Pivot)
  for _, IncludeHidden in next, { false, true } do
    local Min, Max = Vector3.one * math.huge, Vector3.one * -math.huge;

    for _, Part in next, Model:GetDescendants() do
      if not Part:IsA("BasePart") or (Part.Transparency >= 1 and not IncludeHidden) then continue; end;

      local Relative = Pivot:ToObjectSpace(Part.CFrame);
      local Extents  = GetExtents(Relative, Part.Size / 2);

      Min = Min:Min(Relative.Position - Extents);
      Max = Max:Max(Relative.Position + Extents);
    end;

    if Min.X <= Max.X then
      Min, Max = Tidy(Min), Tidy(Max);
      return Max - Min, (Min + Max) / 2;
    end;
  end;

  return Vector3.zero, Vector3.zero;
end;

--[[ Targeting ]]--

function Placement:IsMobile()
  return UserInputService.TouchEnabled and not UserInputService.MouseEnabled;
end;

-- First visible thing under Ray. Aiming past the property lands on its floor.
function Placement:GetHit(State, Ray)
  local Ignore = { State.Model };
  local Params = RaycastParams.new();
  local Hit;

  for _, Other in next, Players:GetPlayers() do
    if Other.Character then table.insert(Ignore, Other.Character) end;
  end;

  for _ = 1, 20 do
    Params.FilterDescendantsInstances = Ignore;
    Hit = Workspace:Raycast(Ray.Origin, Ray.Direction * 2000, Params);
    if not Hit or Hit.Instance.Transparency < 1 then break; end;
    table.insert(Ignore, Hit.Instance);
  end;

  if State.Property then
    local Position = Hit and State.PropertyCFrame:PointToObjectSpace(Hit.Position);
    local Half     = State.PropertySize / 2;

    if Position and math.abs(Position.X) <= Half.X and math.abs(Position.Z) <= Half.Z then return Hit; end;
    if Hit then return { Position = Vector3.new(Hit.Position.X, State.Floor, Hit.Position.Z), Normal = Vector3.yAxis }; end;

    local Distance = (State.Floor - Ray.Origin.Y) / Ray.Direction.Y;
    if Distance ~= Distance or Distance <= 0 or Distance > 2000 then Distance = 200 end;

    local Landing = Ray.Origin + Ray.Direction * Distance;
    return { Position = Vector3.new(Landing.X, State.Floor, Landing.Z), Normal = Vector3.yAxis };
  end;

  return Hit or { Position = Ray.Origin + Ray.Direction * 50, Normal = Vector3.yAxis };
end;

function Placement:GetItem(Part)
  local Container = self.SnapContainer or Workspace:FindFirstChild("PlayerModels");
  if not Part or not Container or not Part:IsDescendantOf(Container) then return; end;

  local Item = Part;
  while Item.Parent ~= Container do Item = Item.Parent end;

  local Type = Item:FindFirstChild("Type");
  return Item:IsA("Model") and Type and table.find(self.SnapTypes, Type.Value) and Item or nil;
end;

-- Most placed items have no PrimaryPart, so their pivot doesn't say which way they
-- are turned. Main or the biggest part does.
function Placement:GetItemBox(Item)
  local Box = ItemBoxes[Item];
  if Box and Box.Part:IsDescendantOf(Item) and Box.Part.CFrame == Box.Pivot then return Box; end;

  local Main    = Item:FindFirstChild("Main");
  local Part    = Main and Main:IsA("BasePart") and Main or Item.PrimaryPart;
  local Largest = 0;

  if not Part then
    for _, Child in next, Item:GetDescendants() do
      local Volume = Child:IsA("BasePart") and Child.Size.X * Child.Size.Y * Child.Size.Z or 0;
      if Volume > Largest then Part, Largest = Child, Volume end;
    end;
  end;

  local Pivot        = Part.CFrame;
  local Size, Offset = GetBounds(Item, Pivot);
  local Frame        = GetFrame(Pivot.Rotation);

  Box = {
    Item   = Item,
    Part   = Part,
    Pivot  = Pivot,
    Frame  = Frame,
    World  = Pivot:PointToWorldSpace(Offset),
    Half   = GetExtents(Frame:Inverse() * Pivot.Rotation, Size / 2),
  };
  ItemBoxes[Item] = Box;

  return Box;
end;

-- Placed items around the preview, closest first.
function Placement:GetNearbyBoxes(State, Frame, Center, Half)
  local World  = Frame:VectorToWorldSpace(Center);
  local Params = OverlapParams.new();
  local Seen   = {};
  local Boxes  = {};

  Params.FilterDescendantsInstances = { State.Model, Player.Character };
  Params.MaxParts                   = 200;

  for _, Part in next, Workspace:GetPartBoundsInBox(Frame + World, (Half + Vector3.one * self.SnapDistance) * 2, Params) do
    local Item = self:GetItem(Part);
    if not Item or Seen[Item] then continue; end;

    Seen[Item] = true;
    local Box  = self:GetItemBox(Item);
    local Gap  = (Box.Frame:VectorToObjectSpace(World - Box.World):Abs() - Box.Half):Max(Vector3.zero).Magnitude;
    table.insert(Boxes, { Box = Box, Gap = Gap });
  end;

  table.sort(Boxes, function(A, B) return A.Gap < B.Gap end);

  return Boxes;
end;

--[[ Snapping ]]--

-- Turns what is being aimed at into the final pivot of the preview.
-- Positions are handled per axis inside Frame, the rotation of the item being
-- snapped to, so it works the same on items that are turned or tilted.
function Placement:Resolve(State, Hit)
  local Half      = GetExtents(State.Rotation, State.Size / 2);
  local Snapping  = self.Snap and not UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt);
  local Aimed     = Snapping and self:GetItem(Hit.Instance) or nil;
  local Box       = Aimed and self:GetItemBox(Aimed) or nil;
  local Frame     = Box and Box.Frame or State.Base;
  local Boxes     = {};
  local Fixed     = {};
  local LockedTo  = Aimed;
  local Raised    = not Aimed and State.Height ~= 0;
  local Middle    = Box and Frame:VectorToObjectSpace(Box.World);
  local Center, Rest;

  for Pass = 1, 2 do
    local Point     = Frame:VectorToObjectSpace(Hit.Position);
    local Normal    = Frame:VectorToObjectSpace(Hit.Normal);
    local Axis, Way = GetDominantAxis(Normal);
    local Surface   = Point[Axis];

    if Box then
      local Sunken = math.abs(Middle[Axis] + Box.Half[Axis] * Way - Point[Axis]) > 0.25;
      local Shelf  = Sunken and Axis == "Y" and Way == 1 and Normal.Y > 0.9 and Half.X < Box.Half.X - 0.01 and Half.Z < Box.Half.Z - 0.01;

      -- Slopes and inner edges count as the closest outer side, unless it fits on them like a shelf.
      if not Shelf then
        if Sunken or math.abs(Normal[Axis]) < 0.9 then Axis, Way = GetDominantAxis((Point - Middle) / Box.Half:Max(Vector3.one * 0.01)) end;
        Surface = Middle[Axis] + Box.Half[Axis] * Way;
      end;
    end;

    Rest         = Axis;
    Center       = { X = Point.X, Y = Point.Y, Z = Point.Z };
    Center[Axis] = Surface + Half[Axis] * Way;
    Center.Y    += Raised and State.Height or 0;

    if not Snapping then break; end;

    Boxes = self:GetNearbyBoxes(State, Frame, Vector3.new(Center.X, Center.Y, Center.Z), Half);

    if Box or Pass == 2 or not Boxes[1] or IsSameRotation(Boxes[1].Box.Frame, Frame) then break; end;
    Frame = Boxes[1].Box.Frame;
  end;

  local Free = { X = Center.X, Y = Center.Y, Z = Center.Z };
  Fixed[Rest] = not Raised;

  -- Lines the remaining axes up with one item.
  local function Align(Other)
    for _, Axis in next, Axes do
      if Fixed[Axis] then continue; end;

      local Flush      = Other.Half[Axis] - Half[Axis];
      local Beside     = Other.Half[Axis] + Half[Axis];
      local Candidates = { Flush, -Flush, Beside, -Beside };
      local Closest    = self.SnapDistance;

      if Axis == "Y" then Closest = Raised and self.NudgeStep * 0.9 or math.max(Closest, math.min(Other.Half.Y, Half.Y)) end;
      if Other.Item == Aimed and Axis ~= "Y" then table.insert(Candidates, 0) end;

      for _, Candidate in next, Candidates do
        local Distance = math.abs(Free[Axis] - Other.Center[Axis] - Candidate);
        if Distance <= Closest + 0.001 then Center[Axis], Closest, Fixed[Axis] = Other.Center[Axis] + Candidate, Distance - 0.002, true end;
      end;
    end;
  end;

  -- Puts the preview against an item it overlaps or almost touches, on the side
  -- the aim is at.
  local function Join(Other, Overlapping)
    local Widest, Furthest = -math.huge, -math.huge;
    local Side;

    for _, Axis in next, Axes do
      local Outside = math.abs(Free[Axis] - Other.Center[Axis]) - Other.Half[Axis];
      local Gap     = math.abs(Center[Axis] - Other.Center[Axis]) - Other.Half[Axis] - Half[Axis];

      if Axis == Rest then
        if Gap > -0.05 then return; end;
        continue;
      end;

      Widest = math.max(Widest, Gap);
      if Outside > Furthest then Side, Furthest = Axis, Outside end;
    end;

    if Fixed[Side] or Widest > (Overlapping and -0.05 or self.SnapDistance) then return; end;

    local Target = Other.Center[Side] + (Other.Half[Side] + Half[Side]) * (Free[Side] < Other.Center[Side] and -1 or 1);
    if math.abs(Target - Free[Side]) > math.max(self.SnapDistance * 2, Half[Side]) then return; end;
    if Box and math.abs(Target - Middle[Side]) > Box.Half[Side] + Half[Side] - 0.05 then return; end;

    Center[Side] = Target;
    Fixed[Side]  = true;
    LockedTo     = LockedTo or Other.Item;

    if not Aimed then Align(Other) end;
  end;

  -- The item being aimed at decides. Others only stop overlaps and fill gaps, and
  -- never push the preview off it.
  local Guides = {};
  for _, Entry in next, Boxes do
    if #Guides < 10 and Entry.Box ~= Box and IsSameRotation(Entry.Box.Frame, Frame) then table.insert(Guides, { Item = Entry.Box.Item, Center = Frame:VectorToObjectSpace(Entry.Box.World), Half = Entry.Box.Half }) end;
  end;

  if Box then
    for _, Other in next, Guides do Join(Other, true) end;
    Align({ Item = Aimed, Center = Middle, Half = Box.Half });
  end;
  for _, Other in next, Guides do Join(Other) end;

  if State.Grid > 0.01 then
    local Guide  = Box or (Boxes[1] and not IsSameRotation(Frame, State.Base) and Boxes[1].Box);
    local Anchor = Guide and Frame:VectorToObjectSpace(Guide.World) - Guide.Half or State.Anchor;

    for _, Axis in next, Axes do
      if not Fixed[Axis] and Axis ~= Rest then Center[Axis] = Anchor[Axis] + math.round((Center[Axis] - Half[Axis] - Anchor[Axis]) / State.Grid) * State.Grid + Half[Axis] end;
    end;
  end;

  State.Frame = Frame;
  State.Aimed = Aimed;

  local Rotation = Frame * State.Rotation;
  local Position = Frame:VectorToWorldSpace(Vector3.new(Center.X, Center.Y, Center.Z));

  if State.Property then
    local Bottom = Position.Y - GetExtents(Rotation, State.Size / 2).Y;
    Position     = self:ClampToProperty(State, Position + Vector3.new(0, math.max(State.Floor + math.min(State.Height, 0) - Bottom, 0), 0) + State.Nudge, Rotation);
  else
    Position += State.Nudge;
  end;

  return Rotation + Position - Rotation:VectorToWorldSpace(State.Center), LockedTo;
end;

function Placement:ClampToProperty(State, Position, Rotation)
  local Relative = State.PropertyCFrame:PointToObjectSpace(Position);
  local Extents  = GetExtents(State.PropertyCFrame.Rotation:Inverse() * Rotation, State.Size / 2);
  local Limit    = (State.PropertySize / 2 - Extents):Max(Vector3.zero);

  return State.PropertyCFrame:PointToWorldSpace(Vector3.new(math.clamp(Relative.X, -Limit.X, Limit.X), Relative.Y, math.clamp(Relative.Z, -Limit.Z, Limit.Z)));
end;

--[[ Controls ]]--

-- Tilt uses the axis closest to the camera's right, so it always tips away from you.
function Placement:Turn(State, Kind, Reverse)
  local Camera = Workspace.CurrentCamera.CFrame;
  local Angle  = math.rad(self.RotationStep) * (Reverse and -1 or 1);
  local Axis   = Vector3.yAxis;

  if Kind == "Tilt" then
    local Facing     = State.Frame:VectorToObjectSpace(Camera.RightVector) * Vector3.new(1, 0, 1);
    local Name, Sign = GetDominantAxis(Facing + Vector3.new(0.001, 0, 0));
    Axis  = Vector3.FromAxis(Enum.Axis[Name]) * Sign;
    Angle = -Angle;
  end;

  State.Rotation = (CFrame.fromAxisAngle(Axis, Angle) * State.Rotation):Orthonormalize();
end;

function Placement:Nudge(State, Kind, Fine)
  local Camera = Workspace.CurrentCamera.CFrame;
  local Step   = Fine and self.FineStep or self.NudgeStep;

  -- Off the ground the height is part of the aim, so it can still lock on up there.
  if (Kind == "Raise" or Kind == "Lower") and not State.Aimed then
    State.Height = math.round((State.Height + (Kind == "Raise" and Step or -Step)) * 1000) / 1000;
    return;
  end;

  local Right      = State.Frame:VectorToObjectSpace(Camera.RightVector) * Vector3.new(1, 0, 1);
  local Name, Sign = GetDominantAxis(Right + Vector3.new(0.001, 0, 0));
  local Across     = State.Frame:VectorToWorldSpace(Vector3.FromAxis(Enum.Axis[Name]) * Sign);
  local Ahead      = State.Frame.YVector:Cross(Across);
  local Directions = { Right = Across, Left = -Across, Forward = Ahead, Back = -Ahead, Raise = Vector3.yAxis, Lower = -Vector3.yAxis };

  State.Loose  = State.Loose or (State.Pin == nil and not self:IsMobile());
  State.Pin    = State.Pin or State.Hit;
  State.Nudge += Directions[Kind] * Step;
end;

function Placement:Run(State, Action, Alternate)
  if Action == "Place" or Action == "Cancel" then
    self[Action]();
  elseif Action == "Lock" then
    self.Locked  = not (self.Locked or State.Pin ~= nil);
    State.Pin    = self.Locked and State.Hit or nil;
    State.Nudge  = Vector3.zero;
    State.Loose  = false;
  elseif Action == "Rotate" or Action == "Tilt" then
    self:Turn(State, Action, Alternate);
  elseif Action == "Step" then
    self.RotationStep = self.RotationSteps[(table.find(self.RotationSteps, self.RotationStep) or 0) % #self.RotationSteps + 1];
  elseif Action == "Grid" then
    State.Grid = self.GridSizes[(table.find(self.GridSizes, State.Grid) or 0) % #self.GridSizes + 1];
  elseif Action == "Snap" then
    self.Snap = not self.Snap;
  elseif Action == "Reset" then
    State.Rotation, State.Nudge, State.Height = State.StartRotation, Vector3.zero, 0;
  else
    self:Nudge(State, Action, Alternate);
  end;
end;

-- Runs Action once, then keeps repeating it until Release is called.
function Placement:Hold(State, Action, Alternate)
  local Token = {};

  State.Holding = Token;
  self:Run(State, Action, Alternate);

  task.delay(0.35, function()
    while State.Holding == Token and self.State == State do
      self:Run(State, Action, Alternate);
      task.wait(0.06);
    end;
  end);
end;

function Placement:BindKeys(State)
  local Actions = {};
  local Codes   = {};

  for Action, Key in next, self.Keys do
    Actions[Key] = Action;
    table.insert(Codes, Key);
  end;

  ContextActionService:BindActionAtPriority("AuroraPlacement", function(_, InputState, Input)
    local Action = Actions[Input.KeyCode];

    if InputState ~= Enum.UserInputState.Begin then
      if Held[Action] then State.Holding = nil end;
      return Enum.ContextActionResult.Pass;
    end;

    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then return Enum.ContextActionResult.Pass; end;

    local Shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift);
    self[Held[Action] and "Hold" or "Run"](self, State, Action, Shift);

    return Enum.ContextActionResult.Sink;
  end, false, 3000, table.unpack(Codes));
end;

--[[ Interface ]]--

function Placement:CreateButton(State, Parent, Action, Label, Size, Order)
  local Theme  = self.Theme;
  local Filled = (Action == "Place" and Theme.Accent) or (Action == "Cancel" and Theme.Danger);
  local Button = Instance.new("TextButton");

  Button.Name             = Action;
  Button.LayoutOrder      = Order;
  Button.Size             = Size;
  Button.AutoButtonColor  = true;
  Button.BackgroundColor3 = Filled or Theme.Track;
  Button.TextColor3       = Filled and Theme.OnAccent or Theme.Text;
  Button.Font             = Enum.Font.GothamBold;
  Button.TextSize         = 12;
  Button.RichText         = true;
  Button.Text             = Label;
  Button.Parent           = Parent;

  Instance.new("UICorner", Button).CornerRadius = UDim.new(0, 8);

  if not Held[Action] then
    Button.Activated:Connect(function() self:Run(State, Action) end);
    return Button;
  end;

  Button.InputBegan:Connect(function(Input)
    if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then self:Hold(State, Action) end;
  end);
  Button.InputEnded:Connect(function(Input)
    if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then State.Holding = nil end;
  end);

  return Button;
end;

function Placement:CreatePanel(Parent, Size, Anchor, Position)
  local Panel  = Instance.new("Frame");
  local Stroke = Instance.new("UIStroke");

  Panel.Active           = true;
  Panel.Size             = Size;
  Panel.AnchorPoint      = Anchor;
  Panel.Position         = Position;
  Panel.BackgroundColor3 = self.Theme.Panel;
  Panel.BorderSizePixel  = 0;
  Panel.Parent           = Parent;
  Stroke.Color           = self.Theme.Track;
  Stroke.Parent          = Panel;

  Instance.new("UICorner", Panel).CornerRadius = UDim.new(0, 12);

  return Panel;
end;

function Placement:BuildInterface(State)
  local Mobile  = self:IsMobile();
  local Theme   = self.Theme;
  local Gui     = Instance.new("ScreenGui");
  local Scale   = Instance.new("UIScale");
  local Buttons = {};
  local Actions = Mobile and { "Place", "Cancel", "Lock", "Rotate", "Tilt", "Step", "Raise", "Lower", "Snap", "Grid", "Reset" }
    or { "Place", "Lock", "Rotate", "Tilt", "Step", "Raise", "Lower", "Snap", "Grid", "Reset", "Cancel" };

  local Cell    = Mobile and Vector2.new(62, 40) or Vector2.new(66, 38);
  local Columns = Mobile and 3 or #Actions;
  local Rows    = math.ceil(#Actions / Columns);
  local Width   = Columns * (Cell.X + 6) + 10;
  local Height  = Rows * (Cell.Y + 6) + 28;

  Gui.Name           = "AuroraPlacement";
  Gui.ResetOnSpawn   = false;
  Gui.DisplayOrder   = 60;
  Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling;

  local Panel = self:CreatePanel(Gui, UDim2.fromOffset(Width, Height), Vector2.new(Mobile and 1 or 0.5, 0), Mobile and UDim2.new(1, -8, 0, 8) or UDim2.new(0.5, 0, 0, 8));
  Scale.Parent = Panel;

  for Index, Action in next, Actions do
    local Button = self:CreateButton(State, Panel, Action, Action, UDim2.fromOffset(Cell.X, Cell.Y), Index);
    Button.Position = UDim2.fromOffset(8 + (Index - 1) % Columns * (Cell.X + 6), 8 + (Index - 1) // Columns * (Cell.Y + 6));
    Buttons[Action] = Button;
  end;

  -- The last button fills whatever is left of its row.
  local Spare = Rows * Columns - #Actions;
  Buttons[Actions[#Actions]].Size = UDim2.fromOffset(Cell.X + Spare * (Cell.X + 6), Cell.Y);

  local Status = Instance.new("TextLabel");
  Status.BackgroundTransparency = 1;
  Status.AnchorPoint            = Vector2.new(0, 1);
  Status.Position               = UDim2.new(0, 8, 1, -4);
  Status.Size                   = UDim2.new(1, -16, 0, 16);
  Status.Font                   = Enum.Font.GothamMedium;
  Status.TextSize               = 11;
  Status.TextColor3             = Theme.Muted;
  Status.TextTruncate           = Enum.TextTruncate.AtEnd;
  Status.Parent                 = Panel;

  local Hint = Mobile and "" or string.format("\n<font size=\"10\" transparency=\"0.35\">%s</font>", self.Keys.Step.Name);
  local Arrows, Aim, ArrowScale;

  if Mobile then
    Arrows     = self:CreatePanel(Gui, UDim2.fromOffset(142, 98), Vector2.new(1, 0), UDim2.new(1, -16 - Width, 0, 8));
    ArrowScale = Instance.new("UIScale", Arrows);

    for Action, Info in next, { Forward = { "▲", 1, 0 }, Left = { "◀", 0, 1 }, Back = { "▼", 1, 1 }, Right = { "▶", 2, 1 } } do
      local Button = self:CreateButton(State, Arrows, Action, Info[1], UDim2.fromOffset(38, 38), 0);
      Button.Position = UDim2.fromOffset(8 + Info[2] * 44, 8 + Info[3] * 44);
    end;

    Aim = Instance.new("Frame");
    Aim.AnchorPoint      = Vector2.new(0.5, 0.5);
    Aim.Size             = UDim2.fromOffset(8, 8);
    Aim.BackgroundColor3 = Theme.Accent;
    Aim.Parent           = Gui;
    Instance.new("UICorner", Aim).CornerRadius = UDim.new(1, 0);
    Instance.new("UIStroke", Aim).Color        = Theme.OnAccent;
  else
    for Action, Button in next, Buttons do
      local Key = self.Keys[Action].Name:gsub("Page", "Pg");
      Button.Text = string.format("%s\n<font size=\"10\" transparency=\"0.35\">%s</font>", Action, Key);
    end;

    Panel.MouseEnter:Connect(function() State.OverPanel = true end);
    Panel.MouseLeave:Connect(function() State.OverPanel = false end);
  end;

  local Outline = Instance.new("SelectionBox");
  Outline.Color3        = Theme.Accent;
  Outline.LineThickness = 0.05;
  Outline.Parent        = Gui;

  Gui.Parent = gethui and gethui() or Player:WaitForChild("PlayerGui");

  State.Gui     = Gui;
  State.Refresh = function(LockedTo)
    local Screen  = Gui.AbsoluteSize;
    local Name    = LockedTo and (LockedTo:FindFirstChild("ItemName") or LockedTo:FindFirstChild("BlueprintName") or LockedTo:FindFirstChild("Type"));
    local Frozen  = self.Locked or State.Pin ~= nil;
    local Toggles = { Lock = Frozen, Snap = self.Snap, Grid = State.Grid > 0.01 };

    Scale.Scale       = math.clamp(math.min((Screen.X - 16) / Width, Mobile and (Screen.Y - 115) / Height or 1), 0.5, 1);
    Outline.Adornee   = LockedTo;
    Buttons.Step.Text = string.format("Turn %d°%s", self.RotationStep, Hint);
    Status.Text       = string.format("Grid %s  |  Height %+.1f%s", State.Grid > 0.01 and tostring(State.Grid) or "off", State.Aimed and State.Nudge.Y or State.Height, Name and "  |  " .. tostring(Name.Value) or "");

    for Action, Active in next, Toggles do
      Buttons[Action].BackgroundColor3 = Active and Theme.Accent or Theme.Track;
      Buttons[Action].TextColor3       = Active and Theme.OnAccent or Theme.Text;
    end;

    if Mobile then
      ArrowScale.Scale = Scale.Scale;
      Arrows.Position  = UDim2.new(1, -16 - Width * Scale.Scale, 0, 8);
      Arrows.Visible   = Frozen;
      Aim.Visible      = not Frozen;
      Aim.Position     = UDim2.fromOffset(Workspace.CurrentCamera.ViewportSize.X / 2, Workspace.CurrentCamera.ViewportSize.Y / 2 - (Workspace.CurrentCamera.ViewportSize.Y - Screen.Y));
    end;
  end;
end;

--[[ Entry ]]--

function Placement:Choose(Model, Property)
  if self.State then
    self.Cancel();
    repeat task.wait() until not self.State;
  end;

  local Pivot        = Model:GetPivot();
  local Size, Center = GetBounds(Model, Pivot);
  local Remembered   = Rotations[Model];
  local Rotation     = Remembered and IsSameRotation(Remembered.World, Pivot) and Remembered.Rotation or Pivot.Rotation;
  local Finished     = false;
  local Mobile       = self:IsMobile();
  local Connections  = {};
  local Chosen;

  local State = {
    Model         = Model,
    Property      = Property,
    Size          = Size,
    Center        = Center,
    Rotation      = Rotation,
    StartRotation = Rotation,
    Nudge         = Vector3.zero,
    Height        = 0,
    Grid          = self.GridSize > 0.01 and self.GridSize or 0,
    Base          = CFrame.new(),
    Frame         = CFrame.new(),
    Anchor        = Vector3.zero,
  };

  if Property then
    State.PropertyCFrame, State.PropertySize = Property:GetBoundingBox();

    State.Floor  = State.PropertyCFrame.Position.Y + State.PropertySize.Y / 2;
    State.Base   = GetFrame(State.PropertyCFrame.Rotation);
    State.Frame  = State.Base;
    State.Anchor = State.Base:VectorToObjectSpace(State.PropertyCFrame:PointToWorldSpace(State.PropertySize * Vector3.new(-0.5, 0.5, -0.5)));
  end;

  self.State  = State;
  self.Locked = false;
  self.Place  = function() Chosen, Finished = Model:GetPivot(), true end;
  self.Cancel = function() Finished = true end;

  self:BuildInterface(State);

  if Mobile then
    table.insert(Connections, UserInputService.TouchTap:Connect(function(Positions, GameProcessed)
      if GameProcessed then return; end;

      State.Pin   = self:GetHit(State, Workspace.CurrentCamera:ScreenPointToRay(Positions[1].X, Positions[1].Y));
      State.Nudge = Vector3.zero;
    end));
  else
    self:BindKeys(State);
  end;

  table.insert(Connections, RunService.RenderStepped:Connect(function()
    if not Model.Parent then self.Cancel() return; end;
    if Finished then return; end;

    local Camera = Workspace.CurrentCamera;
    local Screen = Mobile and Camera.ViewportSize / 2 or UserInputService:GetMouseLocation();

    if (State.Loose or not State.Pin) and not (State.OverPanel and State.Hit) then State.Hit = self:GetHit(State, Camera:ViewportPointToRay(Screen.X, Screen.Y)) end;

    if State.Loose and (State.Hit.Position - State.Pin.Position).Magnitude > 1 then
      State.Pin, State.Nudge, State.Loose = nil, Vector3.zero, false;
    end;

    local Target, LockedTo = self:Resolve(State, State.Pin or State.Hit);

    if Target ~= State.Target then
      State.Target = Target;
      Model:PivotTo(Target);
    end;
    State.Refresh(LockedTo);
  end));

  repeat task.wait() until Finished;

  for _, Connection in next, Connections do Connection:Disconnect() end;
  if not Mobile then ContextActionService:UnbindAction("AuroraPlacement") end;

  Rotations[Model] = { World = Model:GetPivot().Rotation, Rotation = State.Rotation };
  State.Gui:Destroy();
  self.Locked = false;
  self.State  = nil;

  return Chosen;
end;

return Placement;

--[[ Documentation ]]--

--[[
  ADVANCED PLACEMENT

  Drop-in replacement for Placement_Util.luau. Moves any preview Model around a
  property and returns the CFrame the user chose, or nil if they cancelled. The
  Model must already be parented; destroying it cancels the placement.

    local Placement = loadstring(game:HttpGetAsync("<url>"))();
    local Chosen    = Placement:Choose(Model, Property);

  Property may be nil, which turns off the property limits.

  Locking on
    Aim at a placed item and the preview sits on that face, takes the item's
    rotation and lines up with its edges or centre. Aim at the ground next to one
    and the preview joins onto its side. The item locked on to is outlined.

  PC (change them in Placement.Keys)
    E place          B cancel            L lock / unlock
    R rotate         T tilt              Shift + either = reverse
    F turn amount    G grid size         X lock on        Z reset
    Arrows nudge     PgUp / PgDn height  Shift + either = fine step
    Hold Left Alt to turn locking on off for a moment.
    Height set over the ground is kept and still locks on to items up there.
    Nudging an item you are locked on to holds it there until you aim elsewhere.

  Mobile
    The preview follows the dot in the middle of the screen. Tap somewhere to put
    it there, then use the buttons and arrows to adjust it. Lock lets go again.

  Settings
    GridSize       Starting grid, 0.01 or less is off.               (1)
    RotationStep   Degrees per turn.                                 (45)
    Snap           Lock on to placed items.                          (true)
    SnapDistance   How close an edge has to be, in studs.            (1.25)
    SnapTypes      Item Type values that can be locked on to.
    SnapContainer  Folder holding the placed items.                  (workspace.PlayerModels)
    NudgeStep      Studs per nudge / height press.                   (0.5)
    FineStep       Same while holding Shift.                         (0.1)
    Theme          Colours of the controls.

  While placing
    Placement.Locked     true while locked with the Lock button.
    Placement.Place()    same as pressing Place.
    Placement.Cancel()   same as pressing Cancel.
]]
