-- Which language Buffy's own texts are in. One file per language fills ns.LocaleTables (they stand before
-- this file in the TOC). ns.L reads from the language in force (Locale.Use): the client's while the files
-- load, the saved choice from ADDON_LOADED on (Core/Init.lua). A text missing in a language reads in
-- English, a key nobody has reads as the key name.
local _, ns = ...
ns.LocaleTables = ns.LocaleTables or {}
local TABLES = ns.LocaleTables

local Locale = {}
ns.Locale = Locale

Locale.ORDER = { "enUS", "deDE", "frFR", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
-- each in its own language, never translated
Locale.NAMES = {
  enUS = "English", deDE = "Deutsch", frFR = "Français", esES = "Español", itIT = "Italiano", ptBR = "Português",
  ruRU = "Русский", koKR = "한국어", zhCN = "简体中文", zhTW = "繁體中文",
}
local SAME = { enGB = "enUS", esMX = "esES", ptPT = "ptBR" } -- client locales that share another one's texts

local function Known(code)
  if type(code) ~= "string" then return nil end
  code = SAME[code] or code
  return TABLES[code] and code or nil
end

-- setting: the saved choice (nil: automatic), clientLocale: GetLocale()
function Locale.Resolve(setting, clientLocale)
  return Known(setting) or Known(clientLocale) or "enUS"
end

-- The languages there are texts for, in order
function Locale.Languages()
  local list = {}
  for _, code in ipairs(Locale.ORDER) do
    if TABLES[code] then list[#list + 1] = code end
  end
  return list
end

function Locale.Use(code)
  Locale.current = Known(code) or "enUS"
end

-- The game's own font files for the scripts its Latin font lacks (Blizzard_Fonts_Shared, Fonts.xml)
local FONTS = {
  ruRU = "Fonts\\FRIZQT___CYR.TTF", koKR = "Fonts\\2002.TTF",
  zhCN = "Fonts\\ARKai_T.ttf", zhTW = "Fonts\\blei00d.TTF",
}
-- The font file for texts in the language in force: the client's own file, except where the player chose a language
-- in another script than the client's
function Locale.FontFile(file)
  local font, client = FONTS[Locale.current], rawget(_G, "GetLocale")
  if font and Known(client and client() or nil) ~= Locale.current then return font end
  return file
end

ns.L = setmetatable({}, {
  __index = function(_, key)
    local own = TABLES[Locale.current or "enUS"]
    local text = own and own[key]
    if text == nil then text = TABLES.enUS and TABLES.enUS[key] end
    if text == nil then return key end
    return text
  end,
})

local getLocale = rawget(_G, "GetLocale")
Locale.Use(Locale.Resolve(nil, getLocale and getLocale() or nil))
