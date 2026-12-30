local canon = {}

local table = require('table')

function canon.canon(v)
  if type(v) == 'string' then return v:gsub("'", "''") end
  if type(v) ~= 'table' then return tostring(v) end
  local ks = {}
  for k in pairs(v) do ks[#ks+1] = k end
  table.sort(ks, function(a, b)
    return tostring(a) < tostring(b)
  end)
  local cs = {}
  for _, k in ipairs(ks) do
    cs[#cs+1] = canon.canon(k) .. "=" .. canon.canon(v[k])
  end
  return "{" .. table.concat(cs, ",") .. "}"
end

return canon
