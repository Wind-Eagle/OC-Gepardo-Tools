local textures = {}

local string = require('string')
local strs = require('g.core.strs')

function textures.parse(s)
  checkArg(1, s, 'string')
  local pos = s:find('@', 1, true)
  if pos == nil then
    return {name = s}
  end
  return {
    name = s:sub(1, pos-1),
    tint = tonumber(s:sub(pos+1), 16),
  }
end

function textures.format(t)
  t = textures.expand(t)
  if t.tint == nil then return t.name end
  return string.format('%s@%06X', t.name, t.tint)
end

function textures.expand(t)
  checkArg(1, t, 'table', 'string')
  if type(t) == 'table' then
    if type(t.name) ~= 'string' then
      error('not a texture')
    end
    return t
  elseif type(t) == 'string' then
    return {name = t}
  else
    error('must not happen')
  end
end

return textures
