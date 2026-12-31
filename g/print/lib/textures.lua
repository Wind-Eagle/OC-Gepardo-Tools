local textures = {}

local string = require('string')
local serialization = require('serialization')
local canon = require('g.core.canon')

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

textures.Map = {}

local function cloneTx(tx)
  return {name = tx.name, tint = tx.tint}
end

local function cloneAny(v)
  return serialization.unserialize(serialization.serialize(v))
end

function textures.Map.new()
  return setmetatable({map = {}}, {__index = textures.Map})
end

function textures.Map:get(name, props)
  checkArg(1, name, 'string')
  checkArg(2, props, 'table')

  local k = canon.canon({name = name, props = props})
  local val = self.map[k]
  if val == nil then return nil end
  return val[2]
end

function textures.Map:put(name, props, tx)
  checkArg(1, name, 'string')
  checkArg(2, props, 'table')
  checkArg(3, tx, 'string', 'table')

  local b = {name = name, props = cloneAny(props)}
  local k = canon.canon(b)
  self.map[k] = {b, cloneTx(textures.expand(tx))}
end

function textures.Map:encode()
  local data = {}
  for k, v in pairs(self.map) do
    data[#data+1] = {_key = k, b = v[1], t = v[2]}
  end
  table.sort(data, function(a, b)
    return a._key < b._key
  end)
  for _, v in ipairs(data) do
    v._key = nil
  end
  return serialization.serialize(data)
end

function textures.Map.decode(s)
  checkArg(1, s, 'string')

  local res = textures.Map.new()
  local data = serialization.unserialize(s)
  for _, v in ipairs(data) do
    local b = {name = v.b.name, props = v.b.props}
    res.map[canon.canon(b)] = {b, cloneTx(v.t)}
  end
  return res
end

return textures
