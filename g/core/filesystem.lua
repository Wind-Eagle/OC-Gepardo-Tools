local orig = require('filesystem')

local filesystem = setmetatable({}, {__index=orig})

local shell = require('shell')

function filesystem.exists(f)
  checkArg(1, f, 'string')
  return orig.exists(shell.resolve(f))
end

return filesystem
