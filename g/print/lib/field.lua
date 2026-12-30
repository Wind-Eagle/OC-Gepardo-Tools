local Field = {}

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

do
  local members = {'sx', 'sy', 'sz', 'field', 'blockNames'}

  function Field:encode()
    local data = {}
    for _, m in ipairs(members) do data[m] = self[m] end
    return serialization.serialize(data)
  end

  function Field.decode(s)
    checkArg(1, s, 'string')
    local data = serialization.unserialize(s)
    local res = setmetatable({}, {__index = Field})
    for _, m in ipairs(members) do res[m] = data[m] end
    return res
  end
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
