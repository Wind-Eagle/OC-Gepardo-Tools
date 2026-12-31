local ioutils = {}

local io = require('io')
local serialization = require('serialization')

function ioutils.read(fname)
  checkArg(1, fname, 'string')
  local f, err = io.open(fname, 'r')
  if f == nil then return nil, 'open: ' .. err end
  local data
  local ok, err = pcall(function()
    data = f:read('*all')
  end)
  f:close()
  if not ok then return nil, 'read: ' .. err end
  return data, nil
end

function ioutils.readAndDecode(fname)
  checkArg(1, fname, 'string')
  local f, err = io.open(fname, 'r')
  if f == nil then return nil, 'open: ' .. err end
  local res
  local ok, err = pcall(function()
    local data = f:read('*all')
    res = serialization.unserialize(data)
  end)
  f:close()
  if not ok then return nil, 'read: ' .. err end
  return res, nil
end

function ioutils.write(fname, data)
  checkArg(1, fname, 'string')
  checkArg(1, data, 'string')
  local f, err = io.open(fname, 'w')
  if f == nil then return 'open: ' .. err end
  local ok, err = pcall(function()
    f:write(data)
  end)
  f:close()
  if not ok then return 'write: ' .. err end
  return nil
end

function ioutils.writeAndEncode(fname, data)
  checkArg(1, fname, 'string')
  local f, err = io.open(fname, 'w')
  if f == nil then return 'open: ' .. err end
  local ok, err = pcall(function()
    f:write(serialization.serialize(data))
  end)
  f:close()
  if not ok then return 'write: ' .. err end
  return nil
end

return ioutils
