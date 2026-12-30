local mathx = {}

function mathx.divCeil(a, b)
  return (a + b - 1) // b
end

function mathx.min(a, b)
  if a < b then return a else return b end
end

function mathx.max(a, b)
  if a > b then return a else return b end
end

return mathx
