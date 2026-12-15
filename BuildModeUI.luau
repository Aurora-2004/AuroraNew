--[[
  BuildModeUI
  A small docked UI library for build tools (Lumber Tycoon 2 build mode).

  Layout
    Window  - bottom toolbar with your buttons and a page switcher.
    Page    - one per tool (Grid, Wire Art, ...). Has a Left and Right column.
    Panel   - card in a column. Elements stack top to bottom.
              Page:CreatePanel shows on that page; Window:CreatePanel on every page
              (below the page's panels).

  Theme
    Window:SetTheme('Light' / 'Dark' / 'Cotton Candy' / 'Carrot' / 'Sky' / 'Christmas' / 'Halloween' / 'Star' / 'Hot Pink')
    recolours live.
    Palettes are in Library.Themes, names in menu order in Library.ThemeNames.
    Window:SetThemeColor('Accent', Color3) changes one colour of the current palette.

  Toolbar
    Window:CreateButton({ Name, Filled, Callback })
    Window:CreateIconButton({ Name, Icon, Toggle, Default, Danger, Callback }) -> :Set(bool) :Get()
    Window:CreateInput({ Name, Type, Default, Width, Callback })        -> :Set(value) :Get()
    Window:CreateSeparator()
    Window:Notify({ Title, Text, ConfirmText, DeclineText, Callback })   -> Callback(confirmed)
    Window:CreatePicker({ Title, Items or Tabs, Callback })             -> :Open() :Close() :SetItems(items) :SetTabs(tabs) :Get()
    Window:CreateSwatchPicker({ Title, Items, ConfirmText, Callback })  -> :Open() :Close() :SetItems(items) :Get()

  Elements
    Panel:CreateTabs('Wire Art', 'Text To Wire')                    -> one sub-panel per tab
    Panel:CreateHeader(text)
    Panel:CreateLabel(text)                                         -> :Set(text)
    Panel:CreateToggle({ Name, Default, Callback })                 -> :Set(bool)  :Get()
    Panel:CreateInput({ Name, Default, Type, Half, Min, Max, ... }) -> :Set(value) :Get()
    Panel:CreateSlider({ Name, Min, Max, Step, Default, Callback }) -> :Set(value) :Get()
    Panel:CreateColorPicker({ Name, Default, Callback })            -> :Set(Color3) :Get()
    Panel:CreateKeybind({ Name, Default, Modifier, Callback, Pressed }) -> :Set(KeyCode / MouseButton) :Get()
    Panel:CreateDropdown({ Name, Options, Default, Callback })      -> :Set(value) :Get() :Refresh(options)
    Panel:CreatePicker({ Name, Title, Items or Tabs, Default, Callback }) -> :Set(name) :Get() :SetItems(items) :SetTabs(tabs) :Open()
    Panel:CreateModes({ Options, Default, Keybinds, Callback })     -> :Set(index) :Get()
    Panel:CreateButton({ Name, Callback })

  Flags: give any element Flag = 'Name' and its value is kept in Library.Flags.Name
  (set at creation and on every change), like UmbraUI. Modes store the mode name,
  pickers the item name, icon buttons only when Toggle = true.
  Dropdown Options = 'Players' lists the server's players and updates itself; its
  value is the Player (shown by name), starting on you.

  Mobile: the UI scales itself to the screen, columns scroll when too tall and move
  above the toolbar on narrow screens, and hover effects reset when a touch ends.

  Input Types: 'Text' (default), 'Number', 'Integer' (whole numbers), 'Vector3' ("1, 2, 3").
  Two inputs in a row with Half = true sit side by side.
  Lines = 3 makes a multi-line text box.
  Icon = a Builder Icons name (see Library.Icons, e.g. 'cursor') or an image id.
  Modes take strings ('Select') or tables ({ Name = 'Select', Icon = Library.Icons.Select }).
  Picker items are strings or { Name, Model, Image, Icon, Description } tables.
  Cards and the preview show Image (any image id / rbxthumb); without one, Model in 3D,
  then Icon.
  Picker tabs are { { Name = 'Wires', Items = {...} }, ... }.
  Dropdowns have a search bar while open; Search = false hides it.
  Picker options: ConfirmText = 'Fill Blueprint(s)' renames the button, Search = false hides search.
  Style = 'Swatches' (or Window:CreateSwatchPicker) gives the compact square-swatch picker;
  swatch items use Image and/or Color.
]]

local Players          = game:GetService('Players');
local GuiService       = game:GetService('GuiService');
local TextService      = game:GetService('TextService');
local TweenService     = game:GetService('TweenService');
local UserInputService = game:GetService('UserInputService');

local Library = {};
local Window  = {};
local Page    = {};
local Panel   = {};

-- Element values by Flag name, like UmbraUI's Library.Flags.
Library.Flags = {};

Window.__index = Window;
Page.__index   = Page;
Panel.__index  = Panel;

-- Colour palettes. Window:SetTheme('Dark') recolours everything live.
Library.Themes = {
  Light = {
    Accent   = Color3.fromRGB(42, 160, 150),
    Panel    = Color3.fromRGB(255, 255, 255),
    Text     = Color3.fromRGB(70, 90, 95),
    Muted    = Color3.fromRGB(150, 165, 168),
    Track    = Color3.fromRGB(215, 232, 230),
    Danger   = Color3.fromRGB(220, 70, 70),
    Swatch   = Color3.fromRGB(255, 255, 255), -- swatch outline
    Hover    = Color3.fromRGB(70, 200, 110),  -- swatch outline on hover / selected
    Surface  = Color3.fromRGB(244, 249, 248),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 255, 255),
  },

  -- Navy panels with white text and the same green accent.
  -- Keep every colour distinct: SetTheme maps colours back by value.
  Dark = {
    Accent   = Color3.fromRGB(42, 160, 150),
    Panel    = Color3.fromRGB(34, 33, 57),
    Text     = Color3.fromRGB(228, 228, 238),
    Muted    = Color3.fromRGB(150, 148, 180),
    Track    = Color3.fromRGB(58, 57, 88),
    Danger   = Color3.fromRGB(220, 70, 70),
    Swatch   = Color3.fromRGB(255, 255, 255),
    Hover    = Color3.fromRGB(70, 200, 110),
    Surface  = Color3.fromRGB(27, 26, 45),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 255, 255),
  },

  -- Soft pink panels with a hot pink accent and baby blue highlights.
  ['Cotton Candy'] = {
    Accent   = Color3.fromRGB(236, 112, 170),
    Panel    = Color3.fromRGB(255, 247, 252),
    Text     = Color3.fromRGB(110, 80, 120),
    Muted    = Color3.fromRGB(180, 150, 185),
    Track    = Color3.fromRGB(250, 215, 235),
    Danger   = Color3.fromRGB(220, 70, 90),
    Swatch   = Color3.fromRGB(255, 255, 255),
    Hover    = Color3.fromRGB(120, 190, 240),
    Surface  = Color3.fromRGB(245, 236, 250),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 255, 255),
  },

  -- Warm cream panels with a carrot orange accent and leafy green highlights.
  Carrot = {
    Accent   = Color3.fromRGB(240, 125, 40),
    Panel    = Color3.fromRGB(255, 250, 243),
    Text     = Color3.fromRGB(95, 70, 50),
    Muted    = Color3.fromRGB(170, 145, 120),
    Track    = Color3.fromRGB(250, 222, 195),
    Danger   = Color3.fromRGB(205, 55, 55),
    Swatch   = Color3.fromRGB(255, 255, 255),
    Hover    = Color3.fromRGB(90, 170, 80),
    Surface  = Color3.fromRGB(250, 240, 228),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 255, 255),
  },

  -- Pale blue panels with a sky blue accent and sunny yellow highlights.
  Sky = {
    Accent   = Color3.fromRGB(60, 150, 230),
    Panel    = Color3.fromRGB(245, 250, 255),
    Text     = Color3.fromRGB(50, 80, 115),
    Muted    = Color3.fromRGB(140, 165, 190),
    Track    = Color3.fromRGB(205, 228, 248),
    Danger   = Color3.fromRGB(220, 70, 70),
    Swatch   = Color3.fromRGB(255, 255, 255),
    Hover    = Color3.fromRGB(255, 200, 70),
    Surface  = Color3.fromRGB(232, 243, 253),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 255, 255),
  },

  -- Snowy panels with a festive red accent and evergreen highlights.
  Christmas = {
    Accent   = Color3.fromRGB(205, 40, 50),
    Panel    = Color3.fromRGB(255, 253, 248),
    Text     = Color3.fromRGB(70, 50, 45),
    Muted    = Color3.fromRGB(160, 145, 135),
    Track    = Color3.fromRGB(245, 215, 215),
    Danger   = Color3.fromRGB(150, 25, 30),
    Swatch   = Color3.fromRGB(255, 255, 255),
    Hover    = Color3.fromRGB(40, 150, 80),
    Surface  = Color3.fromRGB(246, 242, 234),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 255, 255),
  },

  -- Black panels with a pumpkin orange accent and purple highlights.
  Halloween = {
    Accent   = Color3.fromRGB(245, 130, 20),
    Panel    = Color3.fromRGB(24, 22, 26),
    Text     = Color3.fromRGB(245, 235, 225),
    Muted    = Color3.fromRGB(150, 135, 125),
    Track    = Color3.fromRGB(55, 48, 50),
    Danger   = Color3.fromRGB(200, 40, 40),
    Swatch   = Color3.fromRGB(255, 255, 255),
    Hover    = Color3.fromRGB(140, 80, 200),
    Surface  = Color3.fromRGB(14, 13, 16),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(20, 18, 22),
  },

  -- White panels with a starlight yellow accent and golden orange highlights.
  Star = {
    Accent   = Color3.fromRGB(240, 190, 30),
    Panel    = Color3.fromRGB(255, 255, 255),
    Text     = Color3.fromRGB(85, 75, 45),
    Muted    = Color3.fromRGB(175, 165, 130),
    Track    = Color3.fromRGB(252, 238, 190),
    Danger   = Color3.fromRGB(220, 70, 70),
    Swatch   = Color3.fromRGB(250, 250, 250),
    Hover    = Color3.fromRGB(255, 150, 40),
    Surface  = Color3.fromRGB(252, 250, 240),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(70, 55, 15),
  },

  -- Hot pink (#FF69B4) panels with white text and a deep pink accent, dark
  -- enough that the white toggle knob still shows on it.
  ['Hot Pink'] = {
    Accent   = Color3.fromRGB(200, 20, 110),
    Panel    = Color3.fromRGB(255, 105, 180),
    Text     = Color3.fromRGB(255, 255, 255),
    Muted    = Color3.fromRGB(255, 220, 238),
    Track    = Color3.fromRGB(255, 165, 210),
    Danger   = Color3.fromRGB(150, 15, 40),
    Swatch   = Color3.fromRGB(250, 250, 250),
    Hover    = Color3.fromRGB(255, 235, 245),
    Surface  = Color3.fromRGB(240, 80, 160),
    Dim      = Color3.fromRGB(0, 0, 0),
    OnAccent = Color3.fromRGB(255, 248, 255),
  },
};

-- Theme names in menu order, for a theme dropdown.
Library.ThemeNames = { 'Light', 'Dark', 'Cotton Candy', 'Carrot', 'Sky', 'Christmas', 'Halloween', 'Star', 'Hot Pink' };

-- The active colours (a copy of a palette) plus fonts.
Library.Theme = table.clone(Library.Themes.Light);
Library.Theme.Font     = Enum.Font.MontserratMedium;
Library.Theme.FontBold = Enum.Font.MontserratBold;

-- Which theme colours each colour property can hold, for live recolouring.
local ThemedProperties = {
  BackgroundColor3     = { 'Panel', 'Surface', 'Track', 'Accent', 'Danger', 'Dim' },
  TextColor3           = { 'Text', 'Muted', 'Accent', 'OnAccent' },
  ImageColor3          = { 'Accent', 'OnAccent' },
  PlaceholderColor3    = { 'Muted' },
  ScrollBarImageColor3 = { 'Accent' },
  Color                = { 'Accent', 'Track', 'Swatch', 'Hover', 'Danger', 'Text' }, -- UIStroke
};

-- Names from Roblox's built-in Builder Icons font. Any of its icon names works,
-- and so does an image id ('rbxassetid://...').
Library.Icons = {
  Grid      = 'rbxassetid://6034333276',
  ArrowUp   = 'chevron-small-up',
  ArrowDown = 'chevron-small-down',
  Select    = 'cursor',
  Move      = 'arrows-small-directional',
  Rotate    = 'arrow-rotate-right',
  Scale     = 'square-dual-arrows-to-corner',
  Check     = 'check',
  Cross     = 'x',
  Search    = 'magnifying-glass',
  Item      = 'cube',
  Exit      = 'rbxassetid://6031094678',
  Sort      = 'rbxassetid://6035030083',
  Unbox     = 'rbxassetid://6034467808',
  Delete    = 'rbxassetid://6022668885',
};

local Theme = Library.Theme;
local Icons = Library.Icons;

local IconFont = Font.new('rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json');

local NumberKeys = {
  Enum.KeyCode.One, Enum.KeyCode.Two,   Enum.KeyCode.Three,
  Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
  Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
};

----------------------------------------------------------------
-- Internal helpers
----------------------------------------------------------------

local function Create(className, properties, children)
  local instance = Instance.new(className);

  -- Roblox gives every GuiObject a 1px black border by default.
  if instance:IsA('GuiObject') then
    instance.BorderSizePixel = 0;
  end;

  for property, value in properties do
    if property ~= 'Parent' then
      instance[property] = value;
    end;
  end;

  for _, child in children or {} do
    child.Parent = instance;
  end;

  instance.Parent = properties.Parent;
  return instance;
end;

local function Label(properties, children)
  local defaults = {
    BackgroundTransparency = 1,
    Font                   = Theme.Font,
    TextColor3             = Theme.Text,
    TextSize               = 14,
    TextXAlignment         = Enum.TextXAlignment.Left,
  };

  for property, value in properties do
    defaults[property] = value;
  end;

  return Create('TextLabel', defaults, children);
end;

-- Centred icon: a Builder Icons name renders as text, an image id as an ImageLabel.
local function Icon(icon, size, properties)
  local isImage  = string.find(icon, '://', 1, true) ~= nil;
  local defaults = {
    AnchorPoint            = Vector2.new(0.5, 0.5),
    Position               = UDim2.fromScale(0.5, 0.5),
    Size                   = UDim2.fromOffset(size, size),
    BackgroundTransparency = 1,
  };

  if isImage then
    defaults.Image = icon;
  else
    defaults.FontFace = IconFont;
    defaults.TextSize = size;
    defaults.Text     = icon;
  end;

  for property, value in properties or {} do
    defaults[property] = value;
  end;

  local instance = Create(isImage and 'ImageLabel' or 'TextLabel', defaults);

  -- Marks image icons for recolouring when the theme changes.
  if isImage then
    instance:SetAttribute('Tinted', true);
  end;

  return instance;
end;

local function Tint(icon, color)
  if icon:IsA('ImageLabel') then
    icon.ImageColor3 = color;
  else
    icon.TextColor3 = color;
  end;
end;

local function Corner(radius)
  return Create('UICorner', { CornerRadius = UDim.new(0, radius) });
end;

local function Stroke()
  return Create('UIStroke', {
    Color           = Theme.Accent,
    Thickness       = 2,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
  });
end;

local function Padding(x, y)
  return Create('UIPadding', {
    PaddingLeft   = UDim.new(0, x),
    PaddingRight  = UDim.new(0, x),
    PaddingTop    = UDim.new(0, y),
    PaddingBottom = UDim.new(0, y),
  });
end;

local function List(direction, padding, verticalAlignment)
  return Create('UIListLayout', {
    FillDirection     = direction,
    Padding           = UDim.new(0, padding),
    SortOrder         = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = verticalAlignment or Enum.VerticalAlignment.Top,
  });
end;

local function Tween(instance, properties)
  TweenService:Create(instance, TweenInfo.new(0.15, Enum.EasingStyle.Quad), properties):Play();
end;

local function Ease(instance, properties, duration)
  local info = TweenInfo.new(duration or 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out);
  TweenService:Create(instance, info, properties):Play();
end;

-- Scale up from `from` to full size. Pops around the instance's AnchorPoint,
-- so only use it on things a layout doesn't place.
local function Pop(instance, from)
  local scale = instance:FindFirstChildOfClass('UIScale') or Create('UIScale', { Parent = instance });

  scale.Scale = from or 0.92;
  Ease(scale, { Scale = 1 });
end;

-- Hover in / out. On touch screens a tap fires MouseEnter but often no
-- MouseLeave, so the touch ending counts as leaving.
local function OnHover(button, callback)
  button.MouseEnter:Connect(function()
    callback(true);
  end);

  button.MouseLeave:Connect(function()
    callback(false);
  end);

  button.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
      callback(false);
    end;
  end);
end;

-- Hover / press feedback: a shade over the button that fades in.
local function Feedback(button)
  local padding = button:FindFirstChildOfClass('UIPadding');
  local left    = padding and padding.PaddingLeft.Offset or 0;
  local right   = padding and padding.PaddingRight.Offset or 0;
  local top     = padding and padding.PaddingTop.Offset or 0;
  local bottom  = padding and padding.PaddingBottom.Offset or 0;
  local corner  = button:FindFirstChildOfClass('UICorner');

  -- Undo the button's own padding so the shade covers all of it.
  local shade = Create('Frame', {
    Position               = UDim2.fromOffset(-left, -top),
    Size                   = UDim2.new(1, left + right, 1, top + bottom),
    BackgroundColor3       = Color3.new(0, 0, 0),
    BackgroundTransparency = 1,
    ZIndex                 = 0,
    Parent                 = button,
  }, { Create('UICorner', { CornerRadius = corner and corner.CornerRadius or UDim.new(0, 4) }) });

  shade:SetAttribute('KeepColor', true);

  -- Roblox's own hover darkening would double up with the shade.
  button.AutoButtonColor = false;

  local hovered = false;

  local function Shade(transparency)
    Tween(shade, { BackgroundTransparency = transparency });
  end;

  OnHover(button, function(isHovered)
    hovered = isHovered;
    Shade(isHovered and 0.9 or 1);
  end);

  button.MouseButton1Down:Connect(function()
    Shade(0.78);
  end);

  button.MouseButton1Up:Connect(function()
    Shade(hovered and 0.9 or 1);
  end);
end;

local function Fire(callback, ...)
  if callback then
    task.spawn(callback, ...);
  end;
end;

-- Store an element's value under its Flag, if it has one.
local function SetFlag(config, value)
  if config.Flag then
    Library.Flags[config.Flag] = value;
  end;
end;

-- Stop the column scrolling while a slider or colour is dragged, or a touch
-- drag would move both.
local function LockScroll(instance, locked)
  local scroller = instance:FindFirstAncestorWhichIsA('ScrollingFrame');

  if scroller then
    scroller.ScrollingEnabled = not locked;
  end;
end;

-- Sorted players, for Options = 'Players' dropdowns.
local function PlayerList()
  local list = Players:GetPlayers();

  table.sort(list, function(a, b)
    return a.Name:lower() < b.Name:lower();
  end);

  return list;
end;

local function GuiParent()
  if gethui then
    return gethui();
  end;

  local canUseCore = pcall(function()
    return game:GetService('CoreGui'):GetChildren();
  end);

  return canUseCore and game:GetService('CoreGui') or Players.LocalPlayer:WaitForChild('PlayerGui');
end;

local Parsers = {
  Text = function(text)
    return text;
  end,

  Number = function(text)
    return tonumber(text);
  end,

  -- Whole numbers only (counts); 2.6 rounds to 3.
  Integer = function(text)
    local number = tonumber(text);
    return number and math.round(number);
  end,

  Vector3 = function(text)
    local numbers = {};

    for part in string.gmatch(text, '[^,]+') do
      local number = tonumber(part);
      if not number then
        return nil;
      end;
      table.insert(numbers, number);
    end;

    if #numbers == 3 then
      return Vector3.new(numbers[1], numbers[2], numbers[3]);
    end;
  end,
};

local function Format(value)
  if typeof(value) == 'Vector3' then
    return string.format('%g, %g, %g', value.X, value.Y, value.Z);
  elseif type(value) == 'number' then
    return string.format('%g', value);
  end;

  return value ~= nil and tostring(value) or '';
end;

-- Outlined text box with its name sitting on the top border.
-- Shared by panel inputs and toolbar inputs. boxHeight (toolbar) keeps the box
-- vertically centred in its field so it lines up with the toolbar buttons.
local function BuildInput(parent, config, size, boxHeight)
  local valueType = config.Type or 'Text';
  local multiLine = (config.Lines or 1) > 1;
  local value     = config.Default;

  -- Empty text boxes hold '' (not nil), like UmbraUI's.
  if value == nil and valueType == 'Text' then
    value = '';
  end;

  local field = Create('Frame', {
    Size                   = size,
    BackgroundTransparency = 1,
    Parent                 = parent,
  });

  local box = Create('Frame', {
    Position         = UDim2.fromOffset(0, 8),
    Size             = boxHeight and UDim2.new(1, 0, 0, boxHeight) or UDim2.new(1, 0, 1, -8),
    BackgroundColor3 = Theme.Panel,
    Parent           = field,
  }, { Corner(4), Stroke() });

  Label({
    Position               = UDim2.fromOffset(8, 0),
    Size                   = UDim2.fromOffset(0, 16),
    AutomaticSize          = Enum.AutomaticSize.X,
    BackgroundTransparency = 0,
    BackgroundColor3       = Theme.Panel,
    TextColor3             = Theme.Accent,
    TextSize               = 13,
    Text                   = config.Name,
    ZIndex                 = 2,
    Parent                 = field,
  }, { Padding(4, 0) });

  local textBox = Create('TextBox', {
    Size                   = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ClearTextOnFocus       = false,
    ClipsDescendants       = true,
    MultiLine              = multiLine,
    TextWrapped            = multiLine,
    Font                   = Theme.Font,
    TextSize               = 14,
    TextColor3             = Theme.Text,
    TextXAlignment         = Enum.TextXAlignment.Left,
    TextYAlignment         = multiLine and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
    PlaceholderColor3      = Theme.Muted,
    PlaceholderText        = config.Placeholder or '',
    Text                   = Format(value),
    Parent                 = box,
  }, { Padding(10, multiLine and 8 or 0) });

  local element = {};

  function element:Set(newValue)
    value        = newValue;
    textBox.Text = Format(value);
    SetFlag(config, value);
    Fire(config.Callback, value);
  end;

  function element:Get()
    return value;
  end;

  textBox.FocusLost:Connect(function()
    local parsed = Parsers[valueType](textBox.Text);

    if parsed == nil then
      textBox.Text = Format(value);
      return;
    end;

    if valueType == 'Number' or valueType == 'Integer' then
      parsed = math.clamp(parsed, config.Min or -math.huge, config.Max or math.huge);
    end;

    element:Set(parsed);
  end);

  SetFlag(config, value);
  return element, field;
end;

-- "Name ........ [ value  v ]" row. Shared by dropdowns and pickers.
-- Width of a panel's contents: the 280px column minus 14px padding each side.
local PanelWidth = 252;

-- True if every value fits in a value row's narrow 124px button.
local function ValuesFit(values)
  for _, value in values do
    if TextService:GetTextSize(tostring(value), 13, Theme.FontBold, Vector2.new(1000, 26)).X > 94 then
      return false;
    end;
  end;

  return true;
end;

-- A name too long to sit beside the 124px button goes above it instead, and
-- the button takes the full width. wide = true does the same for long values.
local function BuildValueRow(parent, name, icon, wide)
  local nameWidth = TextService:GetTextSize(name, 15, Theme.Font, Vector2.new(1000, 26)).X;
  local stacked   = wide or nameWidth > PanelWidth - 130;

  local row = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, stacked and 48 or 26),
    BackgroundTransparency = 1,
    LayoutOrder            = 1,
    Parent                 = parent,
  });

  Label({
    Size     = stacked and UDim2.new(1, 0, 0, 18) or UDim2.new(1, -130, 1, 0),
    TextSize = 15,
    Text     = name,
    Parent   = row,
  });

  local button = Create('TextButton', {
    AnchorPoint      = stacked and Vector2.zero or Vector2.new(1, 0),
    Position         = stacked and UDim2.fromOffset(0, 22) or UDim2.fromScale(1, 0),
    Size             = stacked and UDim2.new(1, 0, 0, 26) or UDim2.new(0, 124, 1, 0),
    BackgroundColor3 = Theme.Panel,
    Text             = '',
    AutoButtonColor  = false,
    Parent           = row,
  }, { Corner(4), Stroke() });
  Feedback(button);

  local shown = Label({
    Position     = UDim2.fromOffset(8, 0),
    Size         = UDim2.new(1, -30, 1, 0),
    Font         = Theme.FontBold,
    TextColor3   = Theme.Accent,
    TextSize     = 13,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Parent       = button,
  });

  Icon(icon, 18, {
    Position   = UDim2.new(1, -12, 0.5, 0),
    TextColor3 = Theme.Accent,
    Parent     = button,
  });

  return button, shown, row;
end;

-- item.Image, else a 3D view of item.Model, else item.Icon.
local function ItemPreview(item, parent, size, position)
  if item.Image then
    return Create('ImageLabel', {
      AnchorPoint            = Vector2.new(0.5, 0.5),
      Position               = position,
      Size                   = UDim2.fromOffset(size, size),
      BackgroundTransparency = 1,
      ScaleType              = Enum.ScaleType.Fit,
      Image                  = item.Image,
      Parent                 = parent,
    });
  end;

  if not item.Model then
    return Icon(item.Icon or Icons.Item, math.floor(size * 0.5), {
      Position   = position,
      TextColor3 = Theme.Accent,
      Parent     = parent,
    });
  end;

  local viewport = Create('ViewportFrame', {
    AnchorPoint            = Vector2.new(0.5, 0.5),
    Position               = position,
    Size                   = UDim2.fromOffset(size, size),
    BackgroundTransparency = 1,
    Ambient                = Color3.fromRGB(170, 170, 170),
    LightDirection         = Vector3.new(-1, -2, -1),
    Parent                 = parent,
  });

  local model = item.Model:Clone();
  if not model then
    return viewport;
  end;

  -- GetBoundingBox needs a Model, so wrap single parts.
  if model:IsA('BasePart') then
    local wrapper = Instance.new('Model');
    model.Parent  = wrapper;
    model         = wrapper;
  end;

  model.Parent = viewport;

  local centre, extents = model:GetBoundingBox();
  local distance        = (extents.Magnitude / 2) / math.tan(math.rad(20));

  local camera = Create('Camera', {
    FieldOfView = 40,
    CFrame      = CFrame.lookAt(centre.Position + Vector3.new(1, 0.7, 1).Unit * distance, centre.Position),
    Parent      = viewport,
  });

  viewport.CurrentCamera = camera;
  return viewport;
end;

local function ToItem(item)
  return type(item) == 'table' and item or { Name = tostring(item) };
end;

-- Dimmed full-screen overlay with a centred card, a title and a close (X) button.
-- Leave height out and the card grows to fit its contents.
local function BuildModal(gui, title, width, height)
  local modal = {};

  -- A blank button, not a Frame: it swallows clicks so nothing behind it
  -- (like the toolbar) can be pressed while the window is open.
  local overlay = Create('TextButton', {
    Size                   = UDim2.fromScale(1, 1),
    BackgroundColor3       = Theme.Dim,
    BackgroundTransparency = 0.5,
    Text                   = '',
    AutoButtonColor        = false,
    Visible                = false,
    ZIndex                 = 10,
    Parent                 = gui,
  });

  -- A CanvasGroup so the whole card (text, images, strokes) fades as one.
  modal.Main = Create('CanvasGroup', {
    AnchorPoint      = Vector2.new(0.5, 0.5),
    Position         = UDim2.fromScale(0.5, 0.5),
    Size             = UDim2.fromOffset(width, height or 0),
    AutomaticSize    = height and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
    BackgroundColor3 = Theme.Panel,
    Active           = true,
    Parent           = overlay,
  }, { Corner(10), Padding(14, 14) });

  -- Shrinks the card when the screen is too small for it (phones).
  modal.Scale = Create('UIScale', { Parent = modal.Main });

  Label({
    Size       = UDim2.new(1, -40, 0, 28),
    Font       = Theme.FontBold,
    TextColor3 = Theme.Accent,
    TextSize   = 20,
    Text       = title,
    Parent     = modal.Main,
  });

  local close = Create('TextButton', {
    AnchorPoint      = Vector2.new(1, 0),
    Position         = UDim2.fromScale(1, 0),
    Size             = UDim2.fromOffset(28, 28),
    BackgroundColor3 = Theme.Panel,
    Text             = '',
    AutoButtonColor  = false,
    Parent           = modal.Main,
  }, { Corner(4), Stroke() });

  local closeIcon   = Icon(Icons.Cross, 18, { TextColor3 = Theme.Accent, Parent = close });
  local closeStroke = close:FindFirstChildOfClass('UIStroke');

  -- Turn red on hover so it's clear the button closes the window.
  local function SetCloseHover(hovered)
    Tween(close, { BackgroundColor3 = hovered and Theme.Danger or Theme.Panel });
    Tween(closeIcon, { TextColor3 = hovered and Theme.OnAccent or Theme.Accent });
    Tween(closeStroke, { Color = hovered and Theme.Danger or Theme.Accent });
  end;

  -- Fade the backdrop and glide the card up into place; reverse when closing.
  -- Sliding instead of scaling keeps AbsoluteSize true, so layouts measured on
  -- open (the picker's columns) don't jump when the animation ends.
  local centre    = UDim2.fromScale(0.5, 0.5);
  local lowered   = UDim2.new(0.5, 0, 0.5, 30);
  local openCount = 0;

  function modal:Open()
    openCount += 1;

    local screen = gui.AbsoluteSize;
    local fit    = (screen.X - 24) / width;

    if height then
      fit = math.min(fit, (screen.Y - 24) / height);
    end;

    modal.Scale.Scale = math.clamp(fit, 0.4, 1);

    overlay.BackgroundTransparency = 1;
    overlay.Visible                = true;
    modal.Main.Position            = lowered;
    modal.Main.GroupTransparency   = 1;

    Ease(overlay, { BackgroundTransparency = 0.5 }, 0.3);
    Ease(modal.Main, { Position = centre, GroupTransparency = 0 }, 0.45);
  end;

  function modal:Close()
    local closing = openCount;
    local info    = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In);

    SetCloseHover(false); -- MouseLeave never fires once hidden
    TweenService:Create(overlay, info, { BackgroundTransparency = 1 }):Play();
    TweenService:Create(modal.Main, info, { Position = lowered, GroupTransparency = 1 }):Play();

    -- Hide after the fade, unless it was reopened meanwhile.
    task.delay(0.2, function()
      if openCount == closing then
        overlay.Visible = false;
      end;
    end);
  end;

  OnHover(close, SetCloseHover);

  close.MouseButton1Click:Connect(function()
    modal:Close();
  end);

  modal.Overlay     = overlay;
  modal.CloseButton = close;
  return modal;
end;

----------------------------------------------------------------
-- Window
----------------------------------------------------------------

function Library:CreateWindow(config)
  config = config or {};

  local window = setmetatable({
    Pages       = {},
    Connections = {},
    ModeGroups  = {},
    Columns     = {},
    PanelCount  = 0,
    Order       = 0,
    Visible     = true,
    -- Keybind = false: no show/hide key (another script opens and closes it).
    Keybind     = config.Keybind == nil and Enum.KeyCode.RightControl or config.Keybind or nil,
  }, Window);

  window.Gui = Create('ScreenGui', {
    Name           = config.Name or 'BuildModeUI',
    ResetOnSpawn   = false,
    IgnoreGuiInset = true,
    DisplayOrder   = 50,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Parent         = GuiParent(),
  });

  window.Root = Create('Frame', {
    Size                   = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Parent                 = window.Gui,
  }, { Padding(14, 14) });

  -- Shrinks the docked UI on small screens (phones); see Window:Fit.
  window.Scale = Create('UIScale', { Parent = window.Root });

  -- Side columns. Panels stack from the bottom of the screen inside a
  -- scroller that grows with them up to the column's height, then scrolls.
  -- The empty space above the panels stays click-through to the game.
  window.ColumnAreas = {};

  for _, side in { 'Left', 'Right' } do
    local area = Create('Frame', {
      AnchorPoint            = Vector2.new(side == 'Left' and 0 or 1, 1),
      Position               = UDim2.fromScale(side == 'Left' and 0 or 1, 1),
      Size                   = UDim2.new(0, 280, 1, 0),
      BackgroundTransparency = 1,
      Parent                 = window.Root,
    });

    local layout = List(Enum.FillDirection.Vertical, 10, Enum.VerticalAlignment.Bottom);

    local scroller = Create('ScrollingFrame', {
      AnchorPoint            = Vector2.new(0, 1),
      Position               = UDim2.fromScale(0, 1),
      Size                   = UDim2.fromScale(1, 0),
      BackgroundTransparency = 1,
      CanvasSize             = UDim2.new(),
      AutomaticCanvasSize    = Enum.AutomaticSize.Y,
      ScrollingDirection     = Enum.ScrollingDirection.Y,
      ScrollBarThickness     = 3,
      ScrollBarImageColor3   = Theme.Accent,
      Parent                 = area,
    }, { layout });

    -- As tall as the panels, but never taller than the column. Heights are
    -- measured on screen (scaled) and divided back to unscaled pixels.
    local function Resize()
      local scale        = window.Scale.Scale;
      local total, shown = 0, 0;

      for _, child in scroller:GetChildren() do
        if child:IsA('GuiObject') and child.Visible then
          total += child.AbsoluteSize.Y;
          shown += 1;
        end;
      end;

      local content = total / scale + math.max(shown - 1, 0) * layout.Padding.Offset;
      local room    = area.AbsoluteSize.Y / scale;

      scroller.Size = UDim2.new(1, 0, 0, math.min(content, room));
    end;

    layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(Resize);
    area:GetPropertyChangedSignal('AbsoluteSize'):Connect(Resize);
    Resize();

    window.Columns[side] = scroller;

    window.ColumnAreas[side] = area;
  end;

  window.Toolbar = Create('Frame', {
    AnchorPoint      = Vector2.new(0.5, 1),
    Position         = UDim2.fromScale(0.5, 1),
    Size             = UDim2.fromOffset(0, 56),
    AutomaticSize    = Enum.AutomaticSize.X,
    BackgroundColor3 = Theme.Panel,
    Parent           = window.Root,
  }, {
    Corner(10),
    Padding(10, 0),
    List(Enum.FillDirection.Horizontal, 10, Enum.VerticalAlignment.Center),
  });

  -- Page switcher: always the last item in the toolbar.
  local switcher = Create('TextButton', {
    Size             = UDim2.fromOffset(160, 34),
    BackgroundColor3 = Theme.Panel,
    Text             = '',
    AutoButtonColor  = false,
    LayoutOrder      = 10000,
    Parent           = window.Toolbar,
  }, { Corner(4), Stroke() });
  Feedback(switcher);

  window.PageLabel = Label({
    Position   = UDim2.fromOffset(10, 0),
    Size       = UDim2.new(1, -46, 1, 0),
    Font       = Theme.FontBold,
    TextColor3 = Theme.Accent,
    Text       = 'Pages',
    Parent     = switcher,
  });

  Create('Frame', {
    Position         = UDim2.new(1, -34, 0, 0),
    Size             = UDim2.new(0, 2, 1, 0),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel  = 0,
    Parent           = switcher,
  });

  Icon(Icons.ArrowUp, 20, {
    Position   = UDim2.new(1, -16, 0.5, 0),
    TextColor3 = Theme.Accent,
    Parent     = switcher,
  });

  window.PageList = Create('Frame', {
    AnchorPoint      = Vector2.new(0, 1),
    Position         = UDim2.fromOffset(0, -8),
    Size             = UDim2.fromScale(1, 0),
    AutomaticSize    = Enum.AutomaticSize.Y,
    BackgroundColor3 = Theme.Panel,
    Visible          = false,
    Parent           = switcher,
  }, { Corner(6), Stroke(), Padding(4, 4), List(Enum.FillDirection.Vertical, 2) });

  switcher.MouseButton1Click:Connect(function()
    window.PageList.Visible = not window.PageList.Visible;

    if window.PageList.Visible then
      Pop(window.PageList, 0.85); -- grows up from the bottom bar
    end;
  end);

  table.insert(window.Connections, UserInputService.InputBegan:Connect(function(input, processed)
    if not processed then
      window:HandleKey(input.KeyCode);
    end;
  end));

  -- Refit when the screen turns or resizes, or the toolbar gains buttons.
  window.Gui:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
    window:Fit();
  end);

  window.Toolbar:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
    window:Fit();
  end);

  window:Fit();
  return window;
end;

-- Fit the docked UI to the screen. Small screens get a smaller scale, and
-- when the columns can't sit either side of the toolbar they move up above it.
function Window:Fit()
  local screen = self.Gui.AbsoluteSize;

  if screen.X <= 0 or screen.Y <= 0 then
    return;
  end;

  local toolbar      = self.Toolbar.AbsoluteSize.X / self.Scale.Scale;
  local besideWidth  = 2 * (280 + 10) + toolbar + 28;
  local stackedWidth = math.max(2 * 280 + 10, toolbar) + 28;
  local minHeight    = 460;

  local beside  = math.min(1, screen.X / besideWidth, screen.Y / minHeight);
  local stacked = math.min(1, screen.X / stackedWidth, screen.Y / minHeight);

  -- Side by side unless that would shrink everything noticeably more.
  local stack = beside < stacked * 0.9;
  local scale = math.max(0.5, stack and stacked or beside);

  self.Scale.Scale = scale;
  self.Root.Size   = UDim2.fromScale(1 / scale, 1 / scale);
  self.Stacked     = stack;

  -- Stacked: the columns end 10px above the 56px toolbar instead of beside it.
  local lift = stack and 56 + 10 or 0;

  for side, area in self.ColumnAreas do
    area.Position = UDim2.new(side == 'Left' and 0 or 1, 0, 1, -lift);
    area.Size     = UDim2.new(0, 280, 1, -lift);
  end;
end;

function Window:NextOrder()
  self.Order += 1;
  return self.Order;
end;

function Window:CreateButton(config)
  local button = Create('TextButton', {
    Size             = UDim2.fromOffset(0, 34),
    AutomaticSize    = Enum.AutomaticSize.X,
    BackgroundColor3 = config.Filled and Theme.Accent or Theme.Panel,
    TextColor3       = config.Filled and Theme.OnAccent or Theme.Accent,
    Font             = Theme.FontBold,
    TextSize         = 15,
    Text             = config.Name,
    LayoutOrder      = self:NextOrder(),
    Parent           = self.Toolbar,
  }, { Corner(4), Stroke(), Padding(18, 0) });
  Feedback(button);

  button.MouseButton1Click:Connect(function()
    Fire(config.Callback);
  end);

  return button;
end;

function Window:CreateIconButton(config)
  local active = config.Default == true;

  local button = Create('ImageButton', {
    Size             = UDim2.fromOffset(34, 34),
    BackgroundColor3 = Theme.Panel,
    AutoButtonColor  = false,
    LayoutOrder      = self:NextOrder(),
    Parent           = self.Toolbar,
  }, { Corner(4), Stroke() });
  Feedback(button);

  local icon = Icon(config.Icon, 22, { Parent = button });

  local tooltip = Label({
    AnchorPoint            = Vector2.new(0.5, 1),
    Position               = UDim2.new(0.5, 0, 0, -10),
    Size                   = UDim2.fromOffset(0, 22),
    AutomaticSize          = Enum.AutomaticSize.X,
    BackgroundTransparency = 0,
    BackgroundColor3       = Theme.Accent,
    TextColor3             = Theme.OnAccent,
    Font                   = Theme.FontBold,
    TextSize               = 12,
    Text                   = config.Name or '',
    Visible                = false,
    Parent                 = button,
  }, { Corner(4), Padding(8, 0) });

  local stroke = button:FindFirstChildOfClass('UIStroke');

  -- Danger buttons (e.g. delete) turn red on hover.
  local function Render(hovered)
    local danger = config.Danger and hovered;
    local filled = config.Toggle and active;

    button.BackgroundColor3 = danger and Theme.Danger or filled and Theme.Accent or Theme.Panel;
    stroke.Color            = danger and Theme.Danger or Theme.Accent;
    Tint(icon, (danger or filled) and Theme.OnAccent or Theme.Accent);
  end;

  local element = {};

  function element:Set(newValue)
    active = newValue == true;
    Render();
    SetFlag(config, active);
    Fire(config.Callback, active);
  end;

  function element:Get()
    return active;
  end;

  button.MouseButton1Click:Connect(function()
    if config.Toggle then
      element:Set(not active);
    else
      Fire(config.Callback);
    end;
  end);

  OnHover(button, function(hovered)
    -- Sit 8px above the toolbar's top edge, not the button's. Screen pixels
    -- are divided by the UI scale to get the tooltip's own (unscaled) offset.
    local toolbarTop = (self.Toolbar.AbsolutePosition.Y - button.AbsolutePosition.Y) / self.Scale.Scale;

    tooltip.Position = UDim2.new(0.5, 0, 0, toolbarTop - 8);
    tooltip.Visible  = hovered and config.Name ~= nil;
    Render(hovered);
  end);

  Render(false);

  if config.Toggle then
    SetFlag(config, active);
  end;

  return element;
end;

function Window:CreateInput(config)
  -- Field is 8px taller above and below the 34px box, so the box centres on the buttons.
  local element, field = BuildInput(self.Toolbar, config, UDim2.fromOffset(config.Width or 90, 50), 34);

  field.LayoutOrder = self:NextOrder();
  return element;
end;

-- Centred item browser: tabs, search bar, grid of item cards and a preview pane.
-- Items: strings, or { Name, Model, Icon, Description, ... } tables.
-- Tabs:  { { Name = 'Blueprints', Items = {...} }, ... }  (or pass Items for no tabs).
function Window:CreatePicker(config)
  local cards      = {}; -- card -> { Item, Tab }
  local tabButtons = {}; -- tab name -> button
  local currentTab = nil;
  local selected   = nil;

  local modal = BuildModal(self.Gui, config.Title or 'Select', config.Width or 620, config.Height or 460);
  local main  = modal.Main;

  local tabBar = Create('Frame', {
    AnchorPoint            = Vector2.new(1, 0),
    Position               = UDim2.new(1, -38, 0, 0),
    Size                   = UDim2.fromOffset(0, 28),
    AutomaticSize          = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Parent                 = main,
  }, { List(Enum.FillDirection.Horizontal, 6) });

  -- Search (Search = false hides it and moves the body up)
  local hasSearch = config.Search ~= false;
  local top       = hasSearch and 86 or 40;

  local searchBox = Create('Frame', {
    Position         = UDim2.fromOffset(0, 40),
    Size             = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Theme.Panel,
    Visible          = hasSearch,
    Parent           = main,
  }, { Corner(4), Stroke() });

  Icon(Icons.Search, 18, {
    Position   = UDim2.fromOffset(18, 17),
    TextColor3 = Theme.Accent,
    Parent     = searchBox,
  });

  local search = Create('TextBox', {
    Position               = UDim2.fromOffset(34, 0),
    Size                   = UDim2.new(1, -44, 1, 0),
    BackgroundTransparency = 1,
    ClearTextOnFocus       = false,
    Font                   = Theme.Font,
    TextSize               = 14,
    TextColor3             = Theme.Text,
    TextXAlignment         = Enum.TextXAlignment.Left,
    PlaceholderColor3      = Theme.Muted,
    PlaceholderText        = 'Search...',
    Text                   = '',
    Parent                 = searchBox,
  });

  -- Item grid (left)
  local grid = Create('ScrollingFrame', {
    Position               = UDim2.fromOffset(0, top),
    Size                   = UDim2.new(1, -206, 1, -top),
    BackgroundColor3       = Theme.Surface,
    CanvasSize             = UDim2.new(),
    AutomaticCanvasSize    = Enum.AutomaticSize.Y,
    ScrollBarThickness     = 4,
    ScrollBarImageColor3   = Theme.Accent,
    VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
    Parent                 = main,
  }, { Corner(8), Padding(8, 8) });

  local gridLayout = Create('UIGridLayout', {
    CellPadding = UDim2.fromOffset(8, 8),
    SortOrder   = Enum.SortOrder.LayoutOrder,
    Parent      = grid,
  });

  -- Stretch the cards so the columns always fill the grid's width.
  local function FitColumns()
    -- Unscaled width: cell sizes are scaled again by the card's UIScale.
    -- Always leaves room for the scrollbar; AbsoluteWindowSize changes when it
    -- shows or hides, which resizes the cards and toggles it again every frame.
    local width   = grid.AbsoluteSize.X / modal.Scale.Scale - grid.ScrollBarThickness - 16;
    local columns = math.max(1, math.floor((width + 8) / 108));

    gridLayout.CellSize = UDim2.fromOffset(math.floor((width - 8 * (columns - 1)) / columns), 118);
  end;

  grid:GetPropertyChangedSignal('AbsoluteSize'):Connect(FitColumns);

  -- Preview pane (right)
  local pane = Create('Frame', {
    AnchorPoint      = Vector2.new(1, 0),
    Position         = UDim2.new(1, 0, 0, top),
    Size             = UDim2.new(0, 196, 1, -top),
    BackgroundColor3 = Theme.Surface,
    Parent           = main,
  }, { Corner(8), Padding(10, 10) });

  local previewHolder = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, 120),
    BackgroundTransparency = 1,
    Parent                 = pane,
  });

  local previewName = Label({
    Position       = UDim2.fromOffset(0, 128),
    Size           = UDim2.new(1, 0, 0, 20),
    Font           = Theme.FontBold,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextTruncate   = Enum.TextTruncate.AtEnd,
    Text           = 'Nothing selected',
    Parent         = pane,
  });

  local previewInfo = Label({
    Position       = UDim2.fromOffset(0, 152),
    Size           = UDim2.new(1, 0, 1, -196),
    TextColor3     = Theme.Muted,
    TextSize       = 12,
    TextWrapped    = true,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Top,
    Text           = '',
    Parent         = pane,
  });

  local confirm = Create('TextButton', {
    AnchorPoint      = Vector2.new(0, 1),
    Position         = UDim2.fromScale(0, 1),
    Size             = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Theme.Accent,
    TextColor3       = Theme.OnAccent,
    Font             = Theme.FontBold,
    TextSize         = 15,
    Text             = config.ConfirmText or 'Select',
    Parent           = pane,
  }, { Corner(4) });
  Feedback(confirm);

  local picker = {};

  local function Highlight(item)
    selected = item;

    for card, entry in cards do
      local stroke = card:FindFirstChildOfClass('UIStroke');
      stroke.Color     = entry.Item == item and Theme.Accent or Theme.Track;
      stroke.Thickness = entry.Item == item and 2 or 1;
    end;

    previewHolder:ClearAllChildren();
    ItemPreview(item, previewHolder, 110, UDim2.fromScale(0.5, 0.5));

    previewName.Text = item.Name;
    previewInfo.Text = item.Description or '';
  end;

  -- Show only cards in the current tab that match the search.
  local function Filter()
    local query = string.lower(search.Text);

    for card, entry in cards do
      local matches = string.find(string.lower(entry.Item.Name), query, 1, true) ~= nil;
      card.Visible  = entry.Tab == currentTab and matches;
    end;
  end;

  local function SelectTab(name)
    currentTab = name;

    for tabName, button in tabButtons do
      button.BackgroundColor3 = tabName == name and Theme.Accent or Theme.Panel;
      button.TextColor3       = tabName == name and Theme.OnAccent or Theme.Accent;
    end;

    grid.CanvasPosition = Vector2.zero;
    Filter();
  end;

  local function CreateCard(item, tabName, order)
    local card = Create('TextButton', {
      BackgroundColor3 = Theme.Panel,
      Text             = '',
      AutoButtonColor  = false,
      LayoutOrder      = order,
      Parent           = grid,
    }, {
      Corner(6),
      Create('UIStroke', { Color = Theme.Track, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
    });
    Feedback(card);

    ItemPreview(item, card, 72, UDim2.new(0.5, 0, 0, 44));

    Label({
      AnchorPoint    = Vector2.new(0, 1),
      Position       = UDim2.new(0, 4, 1, -4),
      Size           = UDim2.new(1, -8, 0, 30),
      Font           = Theme.FontBold,
      TextSize       = 12,
      TextWrapped    = true,
      TextXAlignment = Enum.TextXAlignment.Center,
      Text           = item.Name,
      Parent         = card,
    });

    card.MouseButton1Click:Connect(function()
      Highlight(item);
    end);

    cards[card] = { Item = item, Tab = tabName };
  end;

  function picker:SetTabs(tabs)
    for card in cards do
      card:Destroy();
    end;

    for _, button in tabButtons do
      button:Destroy();
    end;

    table.clear(cards);
    table.clear(tabButtons);

    local order = 0;

    for index, tab in tabs do
      -- A single tab needs no tab bar.
      if #tabs > 1 then
        local button = Create('TextButton', {
          Size            = UDim2.fromOffset(0, 28),
          AutomaticSize   = Enum.AutomaticSize.X,
          Font            = Theme.FontBold,
          TextSize        = 13,
          Text            = tab.Name,
          AutoButtonColor = false,
          LayoutOrder     = index,
          Parent          = tabBar,
        }, { Corner(4), Stroke(), Padding(12, 0) });
        Feedback(button);

        button.MouseButton1Click:Connect(function()
          SelectTab(tab.Name);
        end);

        tabButtons[tab.Name] = button;
      end;

      for _, item in tab.Items do
        order += 1;
        CreateCard(ToItem(item), tab.Name, order);
      end;
    end;

    SelectTab(tabs[1] and tabs[1].Name);
  end;

  function picker:SetItems(items)
    self:SetTabs({ { Name = 'All', Items = items } });
  end;

  function picker:Open()
    search.Text = '';
    modal:Open();
    FitColumns();
  end;

  function picker:Close()
    modal:Close();
  end;

  function picker:Get()
    return selected;
  end;

  search:GetPropertyChangedSignal('Text'):Connect(Filter);

  confirm.MouseButton1Click:Connect(function()
    if selected then
      picker:Close();
      Fire(config.Callback, selected.Name, selected);
    end;
  end);

  if config.Tabs then
    picker:SetTabs(config.Tabs);
  else
    picker:SetItems(config.Items or {});
  end;

  FitColumns();
  return picker;
end;

-- Compact picker: a grid of square image/colour swatches and a preview.
-- Items: { Name, Image, Color, ... } tables (or strings).
function Window:CreateSwatchPicker(config)
  local swatches = {}; -- button -> item
  local selected = nil;

  local modal = BuildModal(self.Gui, config.Title or 'Select', config.Width or 520, config.Height or 330);
  local main  = modal.Main;

  -- Swatch grid (left). Padding keeps the outlines from being clipped.
  local grid = Create('ScrollingFrame', {
    Position               = UDim2.fromOffset(0, 40),
    Size                   = UDim2.new(1, -188, 1, -40),
    BackgroundTransparency = 1,
    CanvasSize             = UDim2.new(),
    AutomaticCanvasSize    = Enum.AutomaticSize.Y,
    ScrollBarThickness     = 4,
    ScrollBarImageColor3   = Theme.Accent,
    VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
    Parent                 = main,
  }, {
    Padding(3, 3),
    Create('UIGridLayout', {
      CellSize    = UDim2.fromOffset(44, 44),
      CellPadding = UDim2.fromOffset(6, 6),
      SortOrder   = Enum.SortOrder.LayoutOrder,
    }),
  });

  Create('Frame', {
    Position         = UDim2.new(1, -176, 0, 40),
    Size             = UDim2.new(0, 2, 1, -40),
    BackgroundColor3 = Theme.Track,
    Parent           = main,
  });

  -- Preview (right)
  Label({
    Position   = UDim2.new(1, -162, 0, 0),
    Size       = UDim2.fromOffset(100, 28),
    Font       = Theme.FontBold,
    TextColor3 = Theme.Accent,
    TextSize   = 20,
    Text       = config.PreviewTitle or 'Preview',
    Parent     = main,
  });

  local preview = Create('ImageLabel', {
    Position         = UDim2.new(1, -162, 0, 40),
    Size             = UDim2.fromOffset(162, 92),
    BackgroundColor3 = Theme.Surface,
    ScaleType        = Enum.ScaleType.Crop,
    Image            = '',
    Parent           = main,
  }, { Corner(6), Stroke() });

  local previewName = Label({
    Position       = UDim2.new(1, -162, 0, 138),
    Size           = UDim2.fromOffset(162, 20),
    Font           = Theme.FontBold,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextTruncate   = Enum.TextTruncate.AtEnd,
    Text           = 'Nothing selected',
    Parent         = main,
  });

  local confirm = Create('TextButton', {
    Position         = UDim2.new(1, -162, 0, 164),
    Size             = UDim2.fromOffset(162, 32),
    BackgroundColor3 = Theme.Accent,
    TextColor3       = Theme.OnAccent,
    Font             = Theme.FontBold,
    TextSize         = 14,
    Text             = config.ConfirmText or 'Select',
    Parent           = main,
  }, { Corner(4) });
  Feedback(confirm);

  local picker = {};

  local function Outline(button, active)
    Tween(button:FindFirstChildOfClass('UIStroke'), { Color = active and Theme.Hover or Theme.Swatch });
  end;

  local function Select(item)
    selected = item;

    for button, swatchItem in swatches do
      Outline(button, swatchItem == item);
    end;

    preview.Image            = item.Image or '';
    preview.BackgroundColor3 = item.Color or Theme.Surface;
    previewName.Text         = item.Name;
  end;

  function picker:SetItems(items)
    for button in swatches do
      button:Destroy();
    end;
    table.clear(swatches);

    for index, item in items do
      item = ToItem(item);

      local button = Create('ImageButton', {
        BackgroundColor3 = item.Color or Theme.Surface,
        Image            = item.Image or '',
        ScaleType        = Enum.ScaleType.Crop,
        AutoButtonColor  = false,
        LayoutOrder      = index,
        Parent           = grid,
      }, {
        Corner(4),
        Create('UIStroke', { Color = Theme.Swatch, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
      });

      -- A colour swatch keeps its colour when the theme changes.
      button:SetAttribute('KeepColor', item.Color ~= nil);

      OnHover(button, function(hovered)
        Outline(button, hovered or item == selected);
      end);

      button.MouseButton1Click:Connect(function()
        Select(item);
      end);

      swatches[button] = item;
    end;
  end;

  function picker:Open()
    modal:Open();
  end;

  function picker:Close()
    modal:Close();
  end;

  function picker:Get()
    return selected;
  end;

  confirm.MouseButton1Click:Connect(function()
    if selected then
      picker:Close();
      Fire(config.Callback, selected.Name, selected);
    end;
  end);

  picker:SetItems(config.Items or {});
  return picker;
end;

-- Builds and opens one notice; Window:Notify queues them.
local function ShowNotice(window, config, onDone)
  local modal = BuildModal(window.Gui, config.Title or 'Notice', config.Width or 440);

  -- The buttons answer instead of the X.
  modal.CloseButton.Visible = false;

  local body = Create('Frame', {
    Position               = UDim2.fromOffset(0, 38),
    Size                   = UDim2.fromScale(1, 0),
    AutomaticSize          = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    Parent                 = modal.Main,
  }, { List(Enum.FillDirection.Vertical, 18) });

  Label({
    Size           = UDim2.fromScale(1, 0),
    AutomaticSize  = Enum.AutomaticSize.Y,
    TextWrapped    = true,
    TextYAlignment = Enum.TextYAlignment.Top,
    LineHeight     = 1.15,
    Text           = config.Text or '',
    LayoutOrder    = 1,
    Parent         = body,
  });

  local row = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    LayoutOrder            = 2,
    Parent                 = body,
  }, { List(Enum.FillDirection.Horizontal, 10) });

  local choices = { { Text = config.ConfirmText or 'Confirm', Color = Theme.Accent, Answer = true } };

  if config.DeclineText ~= false then
    table.insert(choices, { Text = config.DeclineText or 'Decline', Color = Theme.Danger, Answer = false });
  end;

  local answered = false;

  local function Answer(confirmed)
    if answered then
      return;
    end;
    answered = true;

    modal:Close();
    task.delay(0.3, function()
      modal.Overlay:Destroy(); -- one-off: nothing reopens it
      onDone();
    end);

    Fire(config.Callback, confirmed);
  end;

  -- Buttons share the row equally, minus the 10px gaps.
  local gaps = (#choices - 1) * 10;

  for index, choice in choices do
    local button = Create('TextButton', {
      Size             = UDim2.new(1 / #choices, -gaps / #choices, 1, 0),
      BackgroundColor3 = choice.Color,
      TextColor3       = Theme.OnAccent,
      Font             = Theme.FontBold,
      TextSize         = 15,
      Text             = choice.Text,
      LayoutOrder      = index,
      Parent           = row,
    }, { Corner(4) });
    Feedback(button);

    button.MouseButton1Click:Connect(function()
      Answer(choice.Answer);
    end);
  end;

  modal:Open();
end;

-- Centred message with Confirm / Decline buttons, like a purchase prompt.
-- Callback gets true for Confirm, false for Decline. DeclineText = false
-- leaves a single button (a plain "OK" message).
-- One shows at a time; others wait their turn. A notice identical to one
-- already showing or waiting is dropped, so spamming a button can't stack them.
function Window:Notify(config)
  self.Notices = self.Notices or {};

  local key = tostring(config.Title) .. '\n' .. tostring(config.Text);

  for _, notice in self.Notices do
    if notice.Key == key then
      return;
    end;
  end;

  table.insert(self.Notices, { Key = key, Config = config });

  local function ShowNext()
    local notice = self.Notices[1];

    if notice then
      ShowNotice(self, notice.Config, function()
        table.remove(self.Notices, 1);
        ShowNext();
      end);
    end;
  end;

  -- Only start if this is the only one; otherwise the open one shows it next.
  if #self.Notices == 1 then
    ShowNext();
  end;
end;

function Window:CreateSeparator()
  Create('Frame', {
    Size             = UDim2.fromOffset(2, 30),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel  = 0,
    LayoutOrder      = self:NextOrder(),
    Parent           = self.Toolbar,
  });
end;

function Window:CreatePage(config)
  if type(config) == 'string' then
    config = { Name = config };
  end;

  local page = setmetatable({
    Window     = self,
    Name       = config.Name,
    ModeGroups = {},
    PanelCount = 0,
  }, Page);

  -- A page's panels sit in a group at the top of each side column, above
  -- the window's always-visible panels.
  for _, side in { 'Left', 'Right' } do
    page[side] = Create('Frame', {
      Size                   = UDim2.fromScale(1, 0),
      AutomaticSize          = Enum.AutomaticSize.Y,
      BackgroundTransparency = 1,
      Visible                = false,
      LayoutOrder            = 0,
      Parent                 = self.Columns[side],
    }, { List(Enum.FillDirection.Vertical, 10), Create('UIPadding', {}) });
  end;

  page.Option = Create('TextButton', {
    Size             = UDim2.new(1, 0, 0, 28),
    BackgroundColor3 = Theme.Panel,
    TextColor3       = Theme.Text,
    Font             = Theme.Font,
    TextSize         = 14,
    Text             = page.Name,
    AutoButtonColor  = false,
    LayoutOrder      = #self.Pages + 1,
    Parent           = self.PageList,
  }, { Corner(4) });
  Feedback(page.Option);

  page.Option.MouseButton1Click:Connect(function()
    self.PageList.Visible = false;
    self:SelectPage(page.Name);
  end);

  table.insert(self.Pages, page);

  if not self.Page then
    self:SelectPage(page.Name);
  end;

  return page;
end;

-- Slide a page's panels in from the screen edge. Padding moves the panels
-- without changing their width (negative on one side, positive on the other).
local function SlideIn(group, fromLeft)
  local padding  = group:FindFirstChildOfClass('UIPadding');
  local distance = fromLeft and -320 or 320;

  padding.PaddingLeft  = UDim.new(0, distance);
  padding.PaddingRight = UDim.new(0, -distance);

  Ease(padding, { PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 0) }, 0.35);
end;

function Window:SelectPage(name)
  for _, page in self.Pages do
    local selected = page.Name == name;
    local opening  = selected and self.Page ~= page;

    page.Left.Visible  = selected;
    page.Right.Visible = selected;

    if opening then
      SlideIn(page.Left, true);
      SlideIn(page.Right, false);
    end;

    page.Option.BackgroundColor3 = selected and Theme.Accent or Theme.Panel;
    page.Option.TextColor3       = selected and Theme.OnAccent or Theme.Text;

    if selected then
      self.Page           = page;
      self.PageLabel.Text = page.Name;
    end;
  end;
end;

function Window:HandleKey(keyCode)
  if self.Keybind and keyCode == self.Keybind then
    self:SetVisible(not self.Visible);
    return;
  end;

  local index = table.find(NumberKeys, keyCode);
  if not (index and self.Visible and self.Page) then
    return;
  end;

  for _, groups in { self.Page.ModeGroups, self.ModeGroups } do
    for _, group in groups do
      if group.Keybinds and index <= group.Count then
        group:Set(index);
      end;
    end;
  end;
end;

function Window:SetVisible(visible)
  self.Visible     = visible;
  self.Gui.Enabled = visible;
end;

-- Colour properties an instance has, from ThemedProperties.
local function ColorProperties(instance)
  local properties = {};

  if instance:IsA('UIStroke') then
    table.insert(properties, 'Color');
  end;

  if instance:IsA('GuiObject') then
    table.insert(properties, 'BackgroundColor3');
  end;

  if instance:IsA('TextLabel') or instance:IsA('TextButton') or instance:IsA('TextBox') then
    table.insert(properties, 'TextColor3');
  end;

  if instance:IsA('TextBox') then
    table.insert(properties, 'PlaceholderColor3');
  end;

  -- Only tinted icons; item pictures keep their real colours.
  if instance:GetAttribute('Tinted') then
    table.insert(properties, 'ImageColor3');
  end;

  if instance:IsA('ScrollingFrame') then
    table.insert(properties, 'ScrollBarImageColor3');
  end;

  return properties;
end;

-- Switch palette ('Light' / 'Dark'). Every colour that came from the old
-- palette is swapped for the same key in the new one; elements marked
-- KeepColor (custom colours like the colour picker) are left alone.
-- Also takes a palette table instead of a name.
function Window:SetTheme(name)
  local new = type(name) == 'table' and name or Library.Themes[name];
  local old = table.clone(Theme);

  if not new then
    return;
  end;

  for _, instance in self.Gui:GetDescendants() do
    if instance:GetAttribute('KeepColor') then
      continue;
    end;

    for _, property in ColorProperties(instance) do
      local hex = instance[property]:ToHex();

      for _, key in ThemedProperties[property] do
        if old[key]:ToHex() == hex then
          instance[property] = new[key];
          break;
        end;
      end;
    end;
  end;

  for key, color in new do
    Theme[key] = color;
  end;
end;

-- Change one colour of the current palette ('Accent', 'Panel', ...) live.
function Window:SetThemeColor(key, color)
  if Theme[key] == nil or typeof(color) ~= 'Color3' or Theme[key]:ToHex() == color:ToHex() then
    return;
  end;

  -- SetTheme tells colours apart by value, so never let two keys share one:
  -- nudge a clashing pick by a shade.
  local function Clashes(candidate)
    for other, value in Theme do
      if other ~= key and typeof(value) == 'Color3' and value:ToHex() == candidate:ToHex() then
        return true;
      end;
    end;

    return false;
  end;

  local r, g, b = math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255);

  while Clashes(color) do
    r = (r + 1) % 256;
    color = Color3.fromRGB(r, g, b);
  end;

  local palette = table.clone(Theme);
  palette[key]  = color;
  self:SetTheme(palette);
end;

function Window:Destroy()
  for _, connection in self.Connections do
    connection:Disconnect();
  end;

  self.Gui:Destroy();
end;

----------------------------------------------------------------
-- Page
----------------------------------------------------------------

-- Shared by Page:CreatePanel and Window:CreatePanel.
-- owner is the page or window; its PanelCount orders the panels.
local function BuildPanel(owner, window, parent, config)
  if type(config) == 'string' then
    config = { Title = config };
  end;

  owner.PanelCount += 1;

  local frame = Create('Frame', {
    Size             = UDim2.fromScale(1, 0),
    AutomaticSize    = Enum.AutomaticSize.Y,
    BackgroundColor3 = Theme.Panel,
    LayoutOrder      = owner.PanelCount,
    Parent           = parent,
  }, { Corner(10), Padding(14, 12), List(Enum.FillDirection.Vertical, 8) });

  local panel = setmetatable({
    Window     = window,
    ModeGroups = owner.ModeGroups,
    Frame      = frame,
    Order      = 0,
  }, Panel);

  if config.Title then
    panel:CreateHeader(config.Title);
  end;

  return panel;
end;

function Page:CreatePanel(config)
  local side = type(config) == 'table' and config.Side == 'Right' and 'Right' or 'Left';
  return BuildPanel(self, self.Window, self[side], config);
end;

-- A panel that stays visible on every page, below the page's own panels.
function Window:CreatePanel(config)
  local side = type(config) == 'table' and config.Side == 'Right' and 'Right' or 'Left';
  return BuildPanel(self, self, self.Columns[side], config);
end;

----------------------------------------------------------------
-- Panel elements
----------------------------------------------------------------

function Panel:Next()
  self.Order  += 1;
  self.HalfRow = nil;
  return self.Order;
end;

function Panel:CreateHeader(text)
  return Label({
    Size        = UDim2.new(1, 0, 0, 24),
    Font        = Theme.FontBold,
    TextColor3  = Theme.Accent,
    TextSize    = 19,
    Text        = text,
    LayoutOrder = self:Next(),
    Parent      = self.Frame,
  });
end;

-- Tab bar inside a panel. Returns one sub-panel per tab name; add elements
-- to those as normal. Only the selected tab's elements are shown.
function Panel:CreateTabs(...)
  local names   = { ... };
  local count   = #names;
  local buttons = {};
  local tabs    = {};

  local bar = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, 28),
    BackgroundTransparency = 1,
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  }, { List(Enum.FillDirection.Horizontal, 6) });

  local function SelectTab(index)
    for i, button in buttons do
      Tween(button, { BackgroundColor3 = i == index and Theme.Accent or Theme.Panel });
      button.TextColor3     = i == index and Theme.OnAccent or Theme.Accent;
      tabs[i].Frame.Visible = i == index;
    end;

    -- Nudge the new tab's content in from the left.
    local padding = tabs[index].Frame:FindFirstChildOfClass('UIPadding');

    padding.PaddingLeft  = UDim.new(0, -14);
    padding.PaddingRight = UDim.new(0, 14);
    Ease(padding, { PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 0) });
  end;

  for index, name in names do
    local button = Create('TextButton', {
      Size            = UDim2.new(1 / count, -6 * (count - 1) / count, 1, 0),
      Font            = Theme.FontBold,
      TextSize        = 13,
      Text            = name,
      AutoButtonColor = false,
      LayoutOrder     = index,
      Parent          = bar,
    }, { Corner(4), Stroke() });
    Feedback(button);

    local content = Create('Frame', {
      Size                   = UDim2.fromScale(1, 0),
      AutomaticSize          = Enum.AutomaticSize.Y,
      BackgroundTransparency = 1,
      LayoutOrder            = self.Order + index,
      Parent                 = self.Frame,
    }, { List(Enum.FillDirection.Vertical, 8), Create('UIPadding', {}) });

    button.MouseButton1Click:Connect(function()
      SelectTab(index);
    end);

    buttons[index] = button;
    tabs[index]    = setmetatable({ Window = self.Window, ModeGroups = self.ModeGroups, Frame = content, Order = 0 }, Panel);
  end;

  -- Reserve layout slots for the tab contents.
  self.Order += count;

  SelectTab(1);
  return table.unpack(tabs);
end;

function Panel:CreateLabel(text)
  local label = Label({
    Size          = UDim2.fromScale(1, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    TextColor3    = Theme.Muted,
    TextSize      = 13,
    TextWrapped   = true,
    Text          = text,
    LayoutOrder   = self:Next(),
    Parent        = self.Frame,
  });

  local element = {};

  function element:Set(newText)
    label.Text = newText;
  end;

  return element;
end;

function Panel:CreateToggle(config)
  local value = config.Default == true;

  local row = Create('TextButton', {
    Size                   = UDim2.new(1, 0, 0, 28),
    BackgroundTransparency = 1,
    Text                   = '',
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  });

  Label({
    Size     = UDim2.new(1, -76, 1, 0),
    TextSize = 15,
    Text     = config.Name,
    Parent   = row,
  });

  -- Green track with a check on the left half and a cross on the right half.
  -- A white block slides over one of them: covering the check shows the
  -- cross (off), covering the cross shows the check (on).
  local switch = Create('Frame', {
    AnchorPoint      = Vector2.new(1, 0.5),
    Position         = UDim2.fromScale(1, 0.5),
    Size             = UDim2.fromOffset(66, 26),
    BackgroundColor3 = Theme.Accent,
    Parent           = row,
  }, { Corner(4), Stroke() });

  Icon(Icons.Check, 18, {
    Position   = UDim2.fromScale(0.25, 0.5),
    TextColor3 = Theme.OnAccent,
    Parent     = switch,
  });

  Icon(Icons.Cross, 18, {
    Position   = UDim2.fromScale(0.75, 0.5),
    TextColor3 = Theme.OnAccent,
    Parent     = switch,
  });

  local knob = Create('Frame', {
    Size             = UDim2.fromScale(0.5, 1),
    BackgroundColor3 = Color3.new(1, 1, 1),
    ZIndex           = 2,
    Parent           = switch,
  }, { Corner(3) });

  -- Stays white in every theme.
  knob:SetAttribute('KeepColor', true);

  local function Render()
    Tween(knob, { Position = UDim2.fromScale(value and 0.5 or 0, 0) });
  end;

  local element = {};

  function element:Set(newValue)
    value = newValue == true;
    Render();
    SetFlag(config, value);
    Fire(config.Callback, value);
  end;

  function element:Get()
    return value;
  end;

  row.MouseButton1Click:Connect(function()
    element:Set(not value);
  end);

  Render();
  SetFlag(config, value);
  return element;
end;

function Panel:CreateInput(config)
  local height = 46 + ((config.Lines or 1) - 1) * 16;
  local row;

  -- Half inputs share a row with the next Half input.
  if config.Half and self.HalfRow then
    row          = self.HalfRow;
    self.HalfRow = nil;
  else
    row = Create('Frame', {
      Size                   = UDim2.new(1, 0, 0, height),
      BackgroundTransparency = 1,
      LayoutOrder            = self:Next(),
      Parent                 = self.Frame,
    }, { List(Enum.FillDirection.Horizontal, 10) });

    self.HalfRow = config.Half and row or nil;
  end;

  local size = config.Half and UDim2.new(0.5, -5, 1, 0) or UDim2.fromScale(1, 1);
  return (BuildInput(row, config, size));
end;

function Panel:CreateSlider(config)
  local min   = config.Min or 0;
  local max   = config.Max or 100;
  local step  = config.Step or 1;
  local value = config.Default or min;

  local holder = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  });

  Label({
    Size     = UDim2.new(1, -60, 0, 20),
    TextSize = 15,
    Text     = config.Name,
    Parent   = holder,
  });

  local valueLabel = Label({
    Position       = UDim2.new(1, -60, 0, 0),
    Size           = UDim2.fromOffset(60, 20),
    Font           = Theme.FontBold,
    TextColor3     = Theme.Accent,
    TextXAlignment = Enum.TextXAlignment.Right,
    Parent         = holder,
  });

  local bar = Create('TextButton', {
    Position         = UDim2.fromOffset(0, 28),
    Size             = UDim2.new(1, 0, 0, 6),
    BackgroundColor3 = Theme.Track,
    Text             = '',
    AutoButtonColor  = false,
    Parent           = holder,
  }, { Corner(3) });

  local fill = Create('Frame', {
    BackgroundColor3 = Theme.Accent,
    Parent           = bar,
  }, { Corner(3) });

  local knob = Create('Frame', {
    AnchorPoint      = Vector2.new(0.5, 0.5),
    Size             = UDim2.fromOffset(16, 16),
    BackgroundColor3 = Theme.Panel,
    Parent           = bar,
  }, { Corner(8), Stroke() });

  local function Render()
    local alpha = (value - min) / (max - min);

    fill.Size       = UDim2.fromScale(alpha, 1);
    knob.Position   = UDim2.fromScale(alpha, 0.5);
    valueLabel.Text = Format(value);
  end;

  local element = {};

  function element:Set(newValue)
    value = math.clamp(min + math.round((newValue - min) / step) * step, min, max);
    Render();
    SetFlag(config, value);
    Fire(config.Callback, value);
  end;

  function element:Get()
    return value;
  end;

  local dragging = false;

  local function DragTo(x)
    local alpha    = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1);
    local newValue = math.clamp(min + math.round(alpha * (max - min) / step) * step, min, max);

    if newValue ~= value then
      element:Set(newValue);
    end;
  end;

  local function IsPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch;
  end;

  bar.InputBegan:Connect(function(input)
    if IsPress(input) then
      dragging = true;
      LockScroll(bar, true);
      DragTo(input.Position.X);
    end;
  end);

  local connections = self.Window.Connections;

  table.insert(connections, UserInputService.InputChanged:Connect(function(input)
    local moved = input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch;

    if dragging and moved then
      DragTo(input.Position.X);
    end;
  end));

  table.insert(connections, UserInputService.InputEnded:Connect(function(input)
    if IsPress(input) and dragging then
      dragging = false;
      LockScroll(bar, false);
    end;
  end));

  Render();
  SetFlag(config, value);
  return element;
end;

-- Short display names for inputs.
local InputNames = {
  [Enum.UserInputType.MouseButton1] = 'Mouse 1',
  [Enum.UserInputType.MouseButton2] = 'Mouse 2',
  [Enum.UserInputType.MouseButton3] = 'Mouse 3',
  [Enum.KeyCode.LeftControl]        = 'Ctrl',
  [Enum.KeyCode.RightControl]       = 'RCtrl',
  [Enum.KeyCode.LeftShift]          = 'Shift',
  [Enum.KeyCode.LeftAlt]            = 'Alt',
};

-- Row showing a key or mouse button. Click it, then press the new input to
-- rebind (Escape cancels). Pressed fires whenever the bound input is pressed.
-- Modifier (e.g. Enum.KeyCode.LeftControl) must be held too: "Ctrl + L".
function Panel:CreateKeybind(config)
  local bind      = config.Default;
  local modifier  = config.Modifier;
  local listening = false;

  local row = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, 28),
    BackgroundTransparency = 1,
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  });

  Label({
    Size     = UDim2.new(1, -130, 1, 0),
    TextSize = 15,
    Text     = config.Name,
    Parent   = row,
  });

  local button = Create('TextButton', {
    AnchorPoint      = Vector2.new(1, 0.5),
    Position         = UDim2.fromScale(1, 0.5),
    Size             = UDim2.fromOffset(120, 26),
    BackgroundColor3 = Theme.Panel,
    TextColor3       = Theme.Accent,
    Font             = Theme.FontBold,
    TextSize         = 13,
    AutoButtonColor  = false,
    Parent           = row,
  }, { Corner(4), Stroke() });
  Feedback(button);

  local function NameOf(input)
    return InputNames[input] or input.Name;
  end;

  local function Render()
    local prefix = modifier and (NameOf(modifier) .. ' + ') or '';

    if listening then
      button.Text = prefix .. '...';
    elseif bind then
      button.Text = prefix .. NameOf(bind);
    else
      button.Text = 'None';
    end;
  end;

  local element = {};

  function element:Set(newBind)
    bind = newBind;
    Render();
    SetFlag(config, bind);
    Fire(config.Callback, bind);
  end;

  function element:Get()
    return bind;
  end;

  -- Click fires on release, so the click itself is never taken as the new bind.
  button.MouseButton1Click:Connect(function()
    listening = true;
    Render();
  end);

  table.insert(self.Window.Connections, UserInputService.InputBegan:Connect(function(input, processed)
    local isMouse = input.UserInputType.Name:find('^MouseButton') ~= nil;
    local pressed = input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode
      or isMouse and input.UserInputType;

    -- The modifier on its own is never the bind.
    if not pressed or pressed == modifier then
      return;
    end;

    if listening then
      listening = false;

      if pressed == Enum.KeyCode.Escape then
        Render();
      else
        element:Set(pressed);
      end;

      return;
    end;

    local held = not modifier or UserInputService:IsKeyDown(modifier);

    if pressed == bind and held and not processed then
      Fire(config.Pressed);
    end;
  end));

  Render();
  SetFlag(config, bind);
  return element;
end;

-- Colour row that expands into a saturation/value square, a hue bar and a hex box.
function Panel:CreateColorPicker(config)
  local hue, sat, val = (config.Default or Color3.new(1, 1, 1)):ToHSV();

  local holder = Create('Frame', {
    Size                   = UDim2.fromScale(1, 0),
    AutomaticSize          = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  }, { List(Enum.FillDirection.Vertical, 6) });

  local button, shown = BuildValueRow(holder, config.Name, Icons.ArrowDown);

  -- Small colour chip before the hex text.
  local chip = Create('Frame', {
    AnchorPoint = Vector2.new(0, 0.5),
    Position    = UDim2.new(0, 6, 0.5, 0),
    Size        = UDim2.fromOffset(16, 14),
    Parent      = button,
  }, { Corner(3) });

  shown.Position = UDim2.fromOffset(28, 0);
  shown.Size     = UDim2.new(1, -50, 1, 0);

  local editor = Create('Frame', {
    Size                   = UDim2.new(1, 0, 0, 0),
    BackgroundTransparency = 1,
    ClipsDescendants       = true,
    Visible                = false,
    LayoutOrder            = 2,
    Parent                 = holder,
  });

  -- Saturation (left to right) / value (top to bottom) square.
  local square = Create('TextButton', {
    Size            = UDim2.new(1, -34, 0, 120),
    Text            = '',
    AutoButtonColor = false,
    Parent          = editor,
  }, { Corner(4) });

  Create('Frame', {
    Size             = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.new(1, 1, 1),
    Parent           = square,
  }, { Corner(4), Create('UIGradient', { Transparency = NumberSequence.new(0, 1) }) });

  Create('Frame', {
    Size             = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.new(0, 0, 0),
    Parent           = square,
  }, { Corner(4), Create('UIGradient', { Transparency = NumberSequence.new(1, 0), Rotation = 90 }) });

  local squareCursor = Create('Frame', {
    AnchorPoint            = Vector2.new(0.5, 0.5),
    Size                   = UDim2.fromOffset(10, 10),
    BackgroundTransparency = 1,
    ZIndex                 = 2,
    Parent                 = square,
  }, { Corner(5), Create('UIStroke', { Color = Color3.new(1, 1, 1), Thickness = 2 }) });

  -- Hue bar (top to bottom).
  local hueKeys = {};
  for i = 0, 6 do
    table.insert(hueKeys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 1, 1)));
  end;

  local hueBar = Create('TextButton', {
    Position         = UDim2.new(1, -24, 0, 0),
    Size             = UDim2.new(0, 24, 0, 120),
    BackgroundColor3 = Color3.new(1, 1, 1),
    Text             = '',
    AutoButtonColor  = false,
    Parent           = editor,
  }, { Corner(4), Create('UIGradient', { Color = ColorSequence.new(hueKeys), Rotation = 90 }) });

  local hueCursor = Create('Frame', {
    AnchorPoint      = Vector2.new(0.5, 0.5),
    Size             = UDim2.new(1, 4, 0, 4),
    BackgroundColor3 = Color3.new(1, 1, 1),
    Parent           = hueBar,
  }, { Corner(2), Create('UIStroke', { Color = Theme.Text, Thickness = 1 }) });

  -- Hex box.
  local hexFrame = Create('Frame', {
    Position         = UDim2.fromOffset(0, 128),
    Size             = UDim2.new(1, 0, 0, 26),
    BackgroundColor3 = Theme.Panel,
    Parent           = editor,
  }, { Corner(4), Stroke() });

  local hexBox = Create('TextBox', {
    Size                   = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ClearTextOnFocus       = false,
    Font                   = Theme.Font,
    TextSize               = 13,
    TextColor3             = Theme.Text,
    Text                   = '',
    Parent                 = hexFrame,
  });

  local element = {};

  local function Render()
    local color = Color3.fromHSV(hue, sat, val);
    local hex   = '#' .. string.upper(color:ToHex());

    square.BackgroundColor3 = Color3.fromHSV(hue, 1, 1);
    squareCursor.Position   = UDim2.fromScale(sat, 1 - val);
    hueCursor.Position      = UDim2.fromScale(0.5, hue);
    chip.BackgroundColor3   = color;
    shown.Text              = hex;

    if not hexBox:IsFocused() then
      hexBox.Text = hex;
    end;
  end;

  function element:Set(color)
    hue, sat, val = color:ToHSV();
    Render();
    SetFlag(config, color);
    Fire(config.Callback, color);
  end;

  function element:Get()
    return Color3.fromHSV(hue, sat, val);
  end;

  -- Dragging. AbsolutePosition is measured from below the topbar, but
  -- GetMouseLocation from the top of the screen, so remove the topbar inset.
  -- A touch's Position is already measured like AbsolutePosition.
  local dragging = nil;

  local function Fraction(frame, input)
    local point = input.UserInputType == Enum.UserInputType.Touch and Vector2.new(input.Position.X, input.Position.Y)
      or UserInputService:GetMouseLocation() - GuiService:GetGuiInset();
    local relative = (point - frame.AbsolutePosition) / frame.AbsoluteSize;

    return math.clamp(relative.X, 0, 1), math.clamp(relative.Y, 0, 1);
  end;

  local function DragUpdate(input)
    if dragging == square then
      local x, y = Fraction(square, input);
      sat, val = x, 1 - y;
    elseif dragging == hueBar then
      local _, y = Fraction(hueBar, input);
      hue = y;
    end;

    Render();
    SetFlag(config, element:Get());
    Fire(config.Callback, element:Get());
  end;

  local function IsPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch;
  end;

  for _, area in { square, hueBar } do
    area.InputBegan:Connect(function(input)
      if IsPress(input) then
        dragging = area;
        LockScroll(area, true);
        DragUpdate(input);
      end;
    end);
  end;

  local connections = self.Window.Connections;

  table.insert(connections, UserInputService.InputChanged:Connect(function(input)
    local moved = input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch;

    if dragging and moved then
      DragUpdate(input);
    end;
  end));

  table.insert(connections, UserInputService.InputEnded:Connect(function(input)
    if IsPress(input) and dragging then
      LockScroll(dragging, false);
      dragging = nil;
    end;
  end));

  -- The gradients and chip are real colours, not theme colours.
  for _, keep in { chip, square, hueBar } do
    keep:SetAttribute('KeepColor', true);

    for _, descendant in keep:GetDescendants() do
      descendant:SetAttribute('KeepColor', true);
    end;
  end;

  hexBox.FocusLost:Connect(function()
    local ok, color = pcall(Color3.fromHex, hexBox.Text);

    if ok then
      element:Set(color);
    else
      Render();
    end;
  end);

  -- Unfold / fold the editor. It only clips while animating: once open, the
  -- hue cursor and the hex box's outline poke a few pixels past its edges.
  local editorOpen  = false;
  local editorCount = 0;

  button.MouseButton1Click:Connect(function()
    editorOpen   = not editorOpen;
    editorCount += 1;

    local count = editorCount;

    editor.ClipsDescendants = true;

    if editorOpen then
      editor.Visible = true;
      Ease(editor, { Size = UDim2.new(1, 0, 0, 156) }); -- 154 + the hex outline

      task.delay(0.25, function()
        if editorCount == count then
          editor.ClipsDescendants = false;
        end;
      end);
    else
      Ease(editor, { Size = UDim2.new(1, 0, 0, 0) }, 0.18);

      task.delay(0.18, function()
        if editorCount == count then
          editor.Visible = false;
        end;
      end);
    end;
  end);

  Render();
  SetFlag(config, element:Get());
  return element;
end;

-- Options = 'Players' lists everyone in the server and keeps the list up to
-- date as players join and leave. Its value (and Flag) is the Player itself,
-- like UmbraUI; it starts on you, and falls back to you if your pick leaves.
function Panel:CreateDropdown(config)
  local players = config.Options == 'Players';
  local buttons = {};
  local value;

  if players then
    local default = config.Default;
    value = typeof(default) == 'Instance' and default or default and Players:FindFirstChild(default) or Players.LocalPlayer;
  else
    value = config.Default or config.Options[1];
  end;

  local holder = Create('Frame', {
    Size                   = UDim2.fromScale(1, 0),
    AutomaticSize          = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  }, { List(Enum.FillDirection.Vertical, 6) });

  -- Player names can be up to 20 characters, so they always get the wide button.
  local button, shown = BuildValueRow(holder, config.Name, Icons.ArrowDown, players or not ValuesFit(config.Options));

  -- Search bar, shown while the list is open (Search = false leaves it out).
  local hasSearch = config.Search ~= false;

  local searchBox = Create('Frame', {
    Size             = UDim2.new(1, 0, 0, 26),
    BackgroundColor3 = Theme.Panel,
    Visible          = false,
    LayoutOrder      = 2,
    Parent           = holder,
  }, { Corner(4), Stroke() });

  Icon(Icons.Search, 16, {
    Position   = UDim2.fromOffset(14, 13),
    TextColor3 = Theme.Accent,
    Parent     = searchBox,
  });

  local search = Create('TextBox', {
    Position               = UDim2.fromOffset(28, 0),
    Size                   = UDim2.new(1, -36, 1, 0),
    BackgroundTransparency = 1,
    ClearTextOnFocus       = false,
    ClipsDescendants       = true,
    Font                   = Theme.Font,
    TextSize               = 13,
    TextColor3             = Theme.Text,
    TextXAlignment         = Enum.TextXAlignment.Left,
    PlaceholderColor3      = Theme.Muted,
    PlaceholderText        = 'Search...',
    Text                   = '',
    Parent                 = searchBox,
  });

  -- Shows up to 6 options, then scrolls.
  local list = Create('ScrollingFrame', {
    BackgroundColor3       = Theme.Panel,
    CanvasSize             = UDim2.new(),
    AutomaticCanvasSize    = Enum.AutomaticSize.Y,
    ScrollBarThickness     = 4,
    ScrollBarImageColor3   = Theme.Accent,
    VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
    Visible                = false,
    LayoutOrder            = 3,
    Parent                 = holder,
  }, { Corner(4), Stroke(), Padding(4, 4), List(Enum.FillDirection.Vertical, 2) });

  -- Taller rows on touch screens so they're easy to tap.
  local rowHeight  = UserInputService.TouchEnabled and not UserInputService.MouseEnabled and 32 or 24;
  local open       = false;
  local listHeight = 0;
  local openCount  = 0;

  -- Shown in the list when there are no options, or none match the search.
  local emptyLabel = Label({
    Size           = UDim2.new(1, 0, 0, rowHeight),
    TextColor3     = Theme.Muted,
    TextSize       = 13,
    TextXAlignment = Enum.TextXAlignment.Center,
    Visible        = false,
    Parent         = list,
  });

  -- Show only the options that match the search, and fit the list to them.
  local function Filter()
    local query   = string.lower(search.Text);
    local matches = 0;

    for option, optionButton in buttons do
      optionButton.Visible = string.find(string.lower(tostring(option)), query, 1, true) ~= nil;
      matches += optionButton.Visible and 1 or 0;
    end;

    emptyLabel.Visible = matches == 0;
    emptyLabel.Text    = next(buttons) and 'No matches' or 'No options available';

    local shownRows = math.clamp(matches, 1, 6);
    listHeight = 8 + shownRows * rowHeight + (shownRows - 1) * 2;

    if open then
      Ease(list, { Size = UDim2.new(1, 0, 0, listHeight) }, 0.18);
    end;
  end;

  -- Unfold to full height when opening, fold to nothing and hide when closing.
  local function SetOpen(shouldOpen)
    open       = shouldOpen;
    openCount += 1;

    local count = openCount;

    searchBox.Visible = shouldOpen and hasSearch;

    if shouldOpen then
      search.Text         = '';
      list.CanvasPosition = Vector2.zero;
      Filter();

      list.Size    = UDim2.new(1, 0, 0, 0);
      list.Visible = true;
      Ease(list, { Size = UDim2.new(1, 0, 0, listHeight) }, 0.25);
    else
      Ease(list, { Size = UDim2.new(1, 0, 0, 0) }, 0.18);

      task.delay(0.18, function()
        if openCount == count then
          list.Visible = false;
        end;
      end);
    end;
  end;

  local function Render()
    -- Grey placeholder text when nothing is chosen (or there's nothing to choose).
    if value == nil then
      shown.Text       = next(buttons) and 'None' or 'No options available';
      shown.TextColor3 = Theme.Muted;
    else
      shown.Text       = tostring(value);
      shown.TextColor3 = Theme.Accent;
    end;

    for option, optionButton in buttons do
      optionButton.BackgroundColor3 = option == value and Theme.Accent or Theme.Panel;
      optionButton.TextColor3       = option == value and Theme.OnAccent or Theme.Text;
    end;
  end;

  local element = {};

  function element:Set(option)
    value = option;
    Render();
    SetFlag(config, value);
    Fire(config.Callback, value);
  end;

  function element:Get()
    return value;
  end;

  function element:Refresh(options)
    for _, optionButton in buttons do
      optionButton:Destroy();
    end;
    table.clear(buttons);

    for index, option in options do
      local optionButton = Create('TextButton', {
        Size            = UDim2.new(1, 0, 0, rowHeight),
        Font            = Theme.Font,
        TextSize        = 13,
        Text            = tostring(option),
        AutoButtonColor = false,
        LayoutOrder     = index,
        Parent          = list,
      }, { Corner(3) });
      Feedback(optionButton);

      optionButton.MouseButton1Click:Connect(function()
        SetOpen(false);
        element:Set(option);
      end);

      buttons[option] = optionButton;
    end;

    Filter();
    Render();
  end;

  button.MouseButton1Click:Connect(function()
    SetOpen(not open);
  end);

  search:GetPropertyChangedSignal('Text'):Connect(Filter);

  if players then
    local connections = self.Window.Connections;

    -- leaving: the player who is leaving (still in GetPlayers during PlayerRemoving).
    local function Sync(leaving)
      local current = PlayerList();

      local index = leaving and table.find(current, leaving);

      if index then
        table.remove(current, index);
      end;

      element:Refresh(current);

      if not table.find(current, value) then
        element:Set(Players.LocalPlayer);
      end;
    end;

    table.insert(connections, Players.PlayerAdded:Connect(function()
      Sync();
    end));

    table.insert(connections, Players.PlayerRemoving:Connect(Sync));

    element:Refresh(PlayerList());
  else
    element:Refresh(config.Options);
  end;

  SetFlag(config, value);
  return element;
end;

-- Row that opens a centred picker showing every item.
function Panel:CreatePicker(config)
  local value = config.Default;

  local names = {};

  for _, tab in config.Tabs or { { Items = config.Items or {} } } do
    for _, item in tab.Items do
      table.insert(names, ToItem(item).Name);
    end;
  end;

  local button, shown, row = BuildValueRow(self.Frame, config.Name, Icons.Search, not ValuesFit(names));
  row.LayoutOrder = self:Next();

  local element = {};

  local window = self.Window;
  local create = config.Style == 'Swatches' and window.CreateSwatchPicker or window.CreatePicker;

  local picker = create(window, {
    Title       = config.Title or config.Name,
    Items       = config.Items,
    Tabs        = config.Tabs,
    Search      = config.Search,
    ConfirmText = config.ConfirmText,
    Width       = config.Width,
    Height      = config.Height,
    Callback    = function(name, item)
      element:Set(name, item);
    end,
  });

  function element:Set(name, item)
    value      = name;
    shown.Text = tostring(name or 'None');
    SetFlag(config, name);
    Fire(config.Callback, name, item);
  end;

  function element:Get()
    return value;
  end;

  function element:SetItems(items)
    picker:SetItems(items);
  end;

  function element:SetTabs(tabs)
    picker:SetTabs(tabs);
  end;

  function element:Open()
    picker:Open();
  end;

  button.MouseButton1Click:Connect(function()
    picker:Open();
  end);

  shown.Text = tostring(value or 'None');
  SetFlag(config, value);
  return element;
end;

function Panel:CreateModes(config)
  local selected = config.Default or 1;
  local buttons  = {};

  local row = Create('Frame', {
    Size                   = UDim2.fromScale(1, 0),
    AutomaticSize          = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    LayoutOrder            = self:Next(),
    Parent                 = self.Frame,
  }, {
    Create('UIGridLayout', {
      CellSize    = UDim2.fromOffset(56, 56),
      CellPadding = UDim2.fromOffset(9, 9),
      SortOrder   = Enum.SortOrder.LayoutOrder,
    }),
  });

  local group = {
    Keybinds = config.Keybinds ~= false,
    Count    = #config.Options,
  };

  local function NameOf(index)
    local mode = config.Options[index];
    return type(mode) == 'table' and mode.Name or mode;
  end;

  local function Render()
    for index, button in buttons do
      local active = index == selected;
      local color  = active and Theme.OnAccent or Theme.Accent;

      Tween(button, { BackgroundColor3 = active and Theme.Accent or Theme.Panel });
      button.TextColor3 = color;

      for _, child in button:GetChildren() do
        if child:IsA('TextLabel') or child:IsA('ImageLabel') then
          Tint(child, color);
        end;
      end;
    end;
  end;

  function group:Set(index)
    selected = index;
    Render();
    SetFlag(config, NameOf(index));
    Fire(config.Callback, NameOf(index), index);
  end;

  function group:Get()
    return NameOf(selected), selected;
  end;

  for index, mode in config.Options do
    local icon = type(mode) == 'table' and mode.Icon;

    local button = Create('TextButton', {
      Font            = Theme.FontBold,
      TextSize        = 11,
      TextWrapped     = true,
      Text            = icon and '' or NameOf(index),
      AutoButtonColor = false,
      LayoutOrder     = index,
      Parent          = row,
    }, { Corner(4), Stroke() });
    Feedback(button);

    if group.Keybinds and index <= #NumberKeys then
      Label({
        Position = UDim2.fromOffset(4, 2),
        Size     = UDim2.fromOffset(20, 12),
        TextSize = 9,
        Text     = '[' .. index .. ']',
        Parent   = button,
      });
    end;

    if icon then
      Icon(icon, 26, {
        Position = UDim2.fromScale(0.5, 0.56),
        Parent   = button,
      });
    end;

    button.MouseButton1Click:Connect(function()
      group:Set(index);
    end);

    buttons[index] = button;
  end;

  table.insert(self.ModeGroups, group);
  Render();
  SetFlag(config, NameOf(selected));
  return group;
end;

function Panel:CreateButton(config)
  local button = Create('TextButton', {
    Size             = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Theme.Accent,
    TextColor3       = Theme.OnAccent,
    Font             = Theme.FontBold,
    TextSize         = 15,
    Text             = config.Name,
    LayoutOrder      = self:Next(),
    Parent           = self.Frame,
  }, { Corner(4) });
  Feedback(button);

  button.MouseButton1Click:Connect(function()
    Fire(config.Callback);
  end);

  return button;
end;

return Library;
