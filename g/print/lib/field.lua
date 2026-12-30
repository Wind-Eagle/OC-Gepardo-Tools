local Field = {}

local mathx = require('g.core.mathx')
local serialization = require('serialization')
local string = require('string')
local table = require('table')

function Field.new(sx, sy, sz, field, blockNames)
  checkArg(1, sx, 'number', 'nil')
  if sx ~= nil then
    checkArg(2, sy, 'number')
    checkArg(3, sz, 'number')
    checkArg(4, field, 'table', 'nil')
    checkArg(5, blockNames, 'table', 'nil')

    if field ~= nil and #field ~= sx*sy*sz then
      error(string.format('field size mismatch: expected %d, got %d', sx*sy*sz, #field))
    end
  else
    sx, sy, sz, field, blockNames = 0, 0, 0, nil, nil
  end

  if field == nil then
    field = {}
    for i = 1, sx*sy*sz do field[i] = 0 end
  end
  if blockNames == nil then blockNames = {} end

  return setmetatable({
    sx = sx,
    sy = sy,
    sz = sz,
    field = field,
    blockNames = blockNames,
  }, {__index = Field})
end

function Field:getNumFast(x, y, z)
  local idx = 1 + (z-1) + (y-1)*self.sz + (x-1)*self.sz*self.sy
  return self.field[idx]
end

function Field:getNum(x, y, z)
  checkArg(1, x, 'number')
  checkArg(2, y, 'number')
  checkArg(3, z, 'number')
  if not (1 <= x and x <= self.sx and 1 <= y and y <= self.sy and 1 <= z and z <= self.sz) then return nil end
  return self:getNumFast(x, y, z)
end

function Field:setNumFast(x, y, z, val)
  local idx = 1 + (z-1) + (y-1)*self.sz + (x-1)*self.sz*self.sy
  self.field[idx] = val
end

function Field:setNum(x, y, z, val)
  checkArg(1, x, 'number')
  checkArg(2, y, 'number')
  checkArg(3, z, 'number')
  if not (1 <= x and x <= self.sx and 1 <= y and y <= self.sy and 1 <= z and z <= self.sz) then return end
  self:setNumFast(x, y, z, val)
end

function Field:getBlock(x, y, z)
  checkArg(1, x, 'number')
  checkArg(2, y, 'number')
  checkArg(3, z, 'number')
  local num = self:getNum(x, y, z)
  if num == nil then return nil end
  if num == -1 then return {unknown = true} end
  if num == 0 then return {name = 'minecraft:air', props = {}} end
  return self.blockNames[num]
end

function Field:encode()
  local mx = 0
  for i = 1, self.sx*self.sy*self.sz do
    mx = mathx.max(mx, self.field[i])
  end
  local b
  if mx <= 0xfe then
    b = 1
  elseif mx <= 0xfffe then
    b = 2
  elseif mx <= 0xfffffffe then
    b = 4
  else
    error(string.format('field values greater than %d cannot be encoded', 0xfffffffe))
  end
  local header = serialization.serialize({
    x = self.sx,
    y = self.sy,
    z = self.sz,
    bn = self.blockNames,
    b = b,
  })
  header = string.pack('<s4', header)
  local data
  if b == 1 then
    for i = 1, self.sx*self.sy*self.sz do
      local v = self.f[i]
      if v == -1 then v = 0xfe end
      data[#data] = v
    end
  elseif b == 2 then
    for i = 1, self.sx*self.sy*self.sz do
      local v = self.f[i]
      if v == -1 then v = 0xfffe end
      data[#data] = v % 0x100
      data[#data] = v // 0x100
    end
  elseif b == 4 then
    for i = 1, self.sx*self.sy*self.sz do
      local v = self.f[i]
      if v == -1 then v = 0xfffffffe end
      data[#data] = v % 0x100
      data[#data] = (v // 0x100) % 0x100
      data[#data] = (v // 0x10000) % 0x100
      data[#data] = v // 0x1000000
    end
  else
    error('must not happen')
  end
  return header .. string.char(table.unpack(data))
end

function Field.decode(s, pos)
  checkArg(1, s, 'string')
  checkArg(2, pos, 'number', 'nil')

  if pos == nil then pos = 1 end
  local header
  header, pos = string.unpack('<s4', s, pos)
  header = serialization.unserialize(header)
  if type(header) ~= 'table' or
     type(header.x) ~= 'number' or type(header.y) ~= 'number' or type(header.z) ~= 'number' or
     type(header.b) ~= 'number' or type(header.bn) ~= 'table' or
     (header.b ~= 1 and header.b ~= 2 and header.b ~= 4) then
    error('bad field header')
  end
  local b = header.b
  local res = setmetatable({
    sx = header.x,
    sy = header.y,
    sz = header.z,
    blockNames = header.bn,
    field = {}
  }, {__index = Field})
  for i = 1, res.sx*res.sy*res.sz do
    local v
    if b == 1 then
      v = u:byte(pos)
      if v == 0xfe then v = -1 end
    elseif b == 2 then
      v = u:byte(pos) + 0x100 * u:byte(pos+1)
      if v == 0xfffe then v = -1 end
    elseif b == 4 then
      v = u:byte(pos) + 0x100 * u:byte(pos+1) + 0x10000 * u:byte(pos+2) + 0x1000000 * u:byte(pos+3)
      if v == 0xfffffffe then v = -1 end
    else
      error('must not happen')
    end
    field[i] = val
    pos = pos + b
  end
  return res, pos
end

function Field:clone(opts)
  checkArg(1, opts, 'table', 'nil')

  if opts == nil then opts = {} end
  local withBlockNames = opts.withBlockNames or false

  local res = setmetatable({
    sx = self.sx,
    sy = self.sy,
    sz = self.sz,
    field = {},
    blockNames = self.blockNames,
  }, {__index = Field})
  for i = 1, #self.field do res.field[i] = self.field[i] end
  if withBlockNames then
    res.blockNames = {}
    for k, v in pairs(self.blockNames) do res.blockNames[k] = v end
  end
  return res
end

return Field
