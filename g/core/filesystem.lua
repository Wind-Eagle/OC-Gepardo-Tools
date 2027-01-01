local orig = require('filesystem')

local filesystem = setmetatable({}, {__index=orig})

local shell = require('shell')

function filesystem.exists(f)
  checkArg(1, f, 'string')
  return orig.exists(shell.resolve(f))
end

function filesystem.copy(fromPath, toPath)
  checkArg(1, fromPath, 'string')
  checkArg(2, toPath, 'string')
  return orig.copy(shell.resolve(fromPath), shell.resolve(toPath))
end

return filesystem
