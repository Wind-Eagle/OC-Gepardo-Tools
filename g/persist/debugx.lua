local debugx = {}

function debugx.minifyTraceback(tb)
  checkArg(1, tb, 'string')
  tb = tb:match("^(.-\n.-\n.-\n.-\n.-)\r?\n") or tb
  return tb
end

function debugx.attachTraceback(err, tb)
  if tb == '' or tb == nil then return err end
  return err .. '\n' .. debugx.minifyTraceback(tb)
end

function debugx.withTraceback(err)
  return debugx.attachTraceback(err, debug.traceback())
end

return debugx
