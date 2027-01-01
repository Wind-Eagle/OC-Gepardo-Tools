local run = require('g.core.run')

run.main(function(...)
  local shell = require('shell')
  local string = require('string')
  local serialization = require('serialization')
  local filesystem = require('g.core.filesystem')
  local ioutils = require('g.core.ioutils')
  local Field = require('g.print.lib.field')
  local textures = require('g.print.lib.textures')

  local _, options = shell.parse(...)
  if options.help then
    print('texture updater')
    print('usage: ./texture_updater.lua --textures=<texture map file> --model=<model file>')
    return
  end
  if options.textures == nil then
    print('texture file not specified')
    return
  end
  if options.model == nil then
    print('model file not specified')
    return
  end

  local txMap
  if not filesystem.exists(options.textures) then
    while true do
      io.stdout:write(string.format('texture map file "%s" doesn\'t exist yet, create it? [y/n]: ', options.textures))
      local rsp = io.read()
      if rsp == 'y' or rsp == 'Y' then break end
      if rsp == 'n' or rsp == 'N' then
        print('aborted.')
        return
      end
    end
    txMap = textures.Map:new()
  else
    local data, err = ioutils.read(options.textures)
    if err ~= nil then
      error(string.format('could not read texture map file "%s": %s', options.textures, err))
    end
    txMap = textures.Map.decode(data)
    local ok, err = filesystem.copy(options.textures, options.textures .. '.bak')
    if not ok then
      error(string.format('could not back up texture map file into "%s.bak": %s', options.textures, err))
    end
  end

  local blocks = Field.decode(ioutils.read(options.model, 'rb')).blockNames
  local hinted = false
  for _, b in ipairs(blocks) do
    local name, props = b.name, b.props
    if txMap:get(name, props) == nil then
      if not hinted then
        print('hint: use <name>@<tint> form to specify tint, e.g. "minecraft:blocks/stone@123ABC"')
        hinted = true
      end
      print(string.format('texture for block "%s"%s?', name, serialization.serialize(props)))
      local tx = io.read()
      txMap:put(name, props, textures.parse(tx))
    end
  end

  local err = ioutils.write(options.textures, txMap:encode())
  if err ~= nil then
    error(string.format('could not save texture map file "%s": %s', options.textures, err))
  end
end, ...)
