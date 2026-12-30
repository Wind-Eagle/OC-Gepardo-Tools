local times = {}

local os = require('os')
local string = require('string')

function times.ticksFromEpoch()
  return math.floor(os.time() / 60 / 60 * 1000 + 0.5)
end

function times.daysFromEpoch()
  return math.floor((times.ticksFromEpoch() - 6000) / 24000)
end

function times.fmtDuration(t)
  checkArg(1, t, 'number')
  local p = ''
  if t < 0 then
    p = '-'
    t = -t
  end
  if t < 1.0 then
    return p..string.format('%.3fs', t)
  elseif t < 10.0 then
    return p..string.format('%.2fs', t)
  elseif t < 60.0 then
    return p..string.format('%.1fs', t)
  elseif t < 3600.0 then
    return p..string.format('%dm%.0fs', t // 60, t % 60)
  else
    return p..string.format('%dh%dm%.0fs', t // 3600, (t // 60) % 60, t % 60)
  end
end

return times
