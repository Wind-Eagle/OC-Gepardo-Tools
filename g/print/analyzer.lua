local string = require('string')
local math = require('math')
local mathx = require('g.core.mathx')
local scanner = require('g.print.lib.scanner')

local function chopField(f, chunkSz)
  checkArg(1, f, 'table')
  checkArg(2, chunkSz, 'number')

  local sx, sy, sz = f.sx, f.sy, f.sz
  local cx, cy, cz = mathx.divCeil(sx, chunkSz), mathx.divCeil(sy, chunkSz), mathx.divCeil(sz, chunkSz)

  local res = {}
  for ox = 1, cx do
    for oy = 1, cy do
      for oz = 1, cz do
        local px, py, pz = chunkSz*(ox-1)+1, chunkSz*(oy-1)+1, chunkSz*(oz-1)+1
        local cf = f:crop(px, py, pz, chunkSz, chunkSz, chunkSz, {cutBounds = true, strict = true})
        res[#res+1] = {
          x = ox,
          y = oy,
          z = oz,
          field = cf,
        }
      end
    end
  end
  return res
end

local function prepare(f, textures, fallback)
  checkArg(1, f, 'table')
  checkArg(2, textures, 'table')
  checkArg(3, fallback, 'number', 'nil')

  -- prune blocks that need to be invisible
  for x = 1, f.sx do
    for y = 1, f.sy do
      for z = 1, f.sz do
        local val = f:getNumFast(x, y, z)
        if val > 0 then
          local texture = textures[val]
          if texture == nil then
            error(string.format('missing texture for block %d', val))
          elseif texture == '' then
            f:setNumFast(x, y, z, 0)
          end
        end
      end
    end
  end

  -- set fallback instead of visible unknown blocks
  for x = 1, f.sx do
    for y = 1, f.sy do
      for z = 1, f.sz do
        local val = f:getNumFast(x, y, z)
        if val == -1 then
          local visible =
            (1 == x or x == f.sx or 1 == y or y == f.sy or 1 == z or z == f.sz) or
            f:getNumFast(x+1, y, z) == 0 or f:getNumFast(x, y+1, z) == 0 or f:getNumFast(x, y, z+1) == 0 or
            f:getNumFast(x-1, y, z) == 0 or f:getNumFast(x, y-1, z) == 0 or f:getNumFast(x, y, z-1) == 0
          if visible then
            if fallback == nil then
              error(string.format('fallback required but not provided [x = %d, y = %d, z = %d]', x, y, z))
            end
            f:setNumFast(x, y, z, fallback)
          end
        end
      end
    end
  end
end

local function shapify(f, textures, tints, opts)
  checkArg(1, f, 'table')
  checkArg(2, textures, 'table')
  checkArg(3, tints, 'table', 'nil')
  checkArg(4, opts, 'table', 'nil')

  if tints == nil then tints = {} end
  if opts == nil then opts = {} end

  local allowIntersect = opts.allowIntersect or false
  local scale = opts.scale or 1

  if allowIntersect and allowIntersect ~= 'inside' and allowIntersect ~= 'all' then
    error("allowIntersect must be one of: nil, false, 'inside', 'all'")
  end
  if math.type(scale) ~= 'integer' or scale <= 0 or scale > 16 then
    error('scale must be integer in [1; 16]')
  end
  if f.sx*scale > 16 or f.sy*scale > 16 or f.sz*scale > 16 then
    error(string.format('field too large [x = %d, y = %d, z = %d, bound = %d]', f.sx, f.sy, f.sz, 16 // scale))
  end

  f = f:clone({cloneBlockNames = false})

  local function nearEdge(x, y, z)
    return 1 == x or x == f.sx or 1 == y or y == f.sy or 1 == z or z == f.sz
  end

  local function canIntersect(x, y, z)
    if not allowIntersect then return false end
    if allowIntersect == 'inside' then return not nearEdge(x, y, z) end
    if allowIntersect == 'all' then return true end
    error(string.format('bad allowIntersect: %s', allowIntersect))
  end

  local shapes = {}

  for ix = 1, f.sx do
    for iy = 1, f.sy do
      for iz = 1, f.sz do
        local cx, cy, cz = ix, iy, iz
        local val = f:getNumFast(cx, cy, cz)
        if val > 0 then

          local function match(x, y, z)
            local v2 = f:getNumFast(x, y, z)
            return v2 == -1 or v2 == val
          end

          local function match1(x1, y, z, x2)
            for x = x1, x2 do
              if not match(x, y, z) then return false end
            end
            return true
          end

          local function match2(x1, y1, z, x2, y2)
            for x = x1, x2 do
              for y = y1, y2 do
                if not match(x, y, z) then return false end
              end
            end
            return true
          end

          local ex, ey, ez = cx, cy, cz
          while ex < f.sx and match(ex+1, cy, cz) do ex = ex+1 end
          while ey < f.sy and match1(cx, ey+1, cz, ex) do ey = ey+1 end
          while ez < f.sz and match2(cx, cy, ez+1, ex, ey) do ez = ez+1 end

          local shape = {
            16 - ex * scale,     (cy-1) * scale, (cz-1) * scale,
            16 - (cx-1) * scale, ey * scale,     ez * scale,
            texture = textures[val],
            tint = tints[val],
          }
          if shape.texture == nil or shape.texture == '' then
            error(string.format('missing texture: [x = %d, y = %d, z = %d, val = %d]', cx, cy, cz, val))
          end
          shapes[#shapes+1] = shape

          for x = cx, ex do
            for y = cy, ey do
              for z = cz, ez do
                if not canIntersect(x, y, z) or f:getNumFast(x, y, z) > 0 then
                  f:setNumFast(x, y, z, 0)
                end
              end
            end
          end
        end
      end
    end
  end

  return shapes
end

local _
_, _, _ = chopField, shapify, prepare
local sx, sy, sz = ...
sx, sy, sz = tonumber(sx), tonumber(sy), tonumber(sz)
local res = scanner.scanMap(sx, sy, sz)
local f = io.open('res.model', 'w')
f:write(res:encode())
f:close()
