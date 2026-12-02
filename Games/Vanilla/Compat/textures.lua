---@class GW2
local GW = select(2, ...)

-- Texture paths.
-- GW2 UI ships its art as PNG/JPG, which the 1.12 client cannot decode (BLP and uncompressed TGA only).
-- tools\vanilla_textures.py writes a TGA next to every PNG/JPG, which the client picks up for the PNG path.

local type, gsub, find, lower, sub = type, string.gsub, string.find, string.lower, string.sub

local function fixPath(path)
    if type(path) ~= "string" then
        return path
    end
    local ext = lower(sub(path, -4))
    if ext == ".png" or ext == ".jpg" then
        path = sub(path, 1, -5)
    end
    if find(path, "/", 1, true) and find(lower(path), "^interface") then
        path = gsub(path, "/", "\\")
    end
    return path
end
GW.VanillaTexturePath = fixPath

-- inline |T...|t texture escapes inside strings
local function fixMarkup(text)
    if type(text) == "string" and find(text, "|T", 1, true) then
        text = gsub(text, "(|T[^:|]-)%.[pPjJ][nNpP][gG]([:|])", "%1%2")
    end
    return text
end
GW.VanillaTextureMarkup = fixMarkup

-- Widget setters need no rewrite: the client resolves "x.png" to the converted x.tga by itself (checked
-- in game with /gwv tex, which loads the same 1024x1024 texture via a .png, an extension-less and a .tga path).

-- markup helpers used all over the shared code
if CreateTextureMarkup then
    local original = CreateTextureMarkup
    CreateTextureMarkup = function(file, ...)
        return original(fixPath(file), ...)
    end
end
