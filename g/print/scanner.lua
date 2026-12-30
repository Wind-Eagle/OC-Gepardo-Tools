local run = require('g.core.run')

run.main(function(...)
  local close = require('g.core.close')
  local scanner = require('g.print.lib.scanner')
  local shell = require('shell')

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
  local f, err = io.open(options.out, 'w')
  if f == nil then error('opening "' .. options.out .. '": ' .. err) end
  local ok, err = pcall(function()
    f:write(res:encode())
  end)
  f:close()
  if not ok then error('writing to "' .. options.out .. '": ' .. err) end
end)
