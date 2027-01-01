local run = require('g.core.run')

run.main(function(...)
  local shell = require('shell')
  local ioutils = require('g.core.ioutils')
  local scanner = require('g.print.lib.scanner')

  local args, options = shell.parse(...)
  if options.help then
    print('terrain scanner')
    print('usage: ./scanner.lua <size x> <size y> <size z> --out=<out file>')
    return
  end
  if #args < 3 then
    print('not enough arguments')
    return
  end
  if options.out == nil then
    print('output file not specified')
    return
  end

  local sx, sy, sz = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
  local res = scanner.scanMap(sx, sy, sz)
  local err = ioutils.write(options.out, res:encode(), 'wb')
  if err ~= nil then error('error writing to "' .. options.out .. '": ' .. err) end
end, ...)
