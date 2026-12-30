local component = require('component')
local sides = require('sides')
local os = require('os')
local string = require('string')
local math = require('math')
local serialization = require('serialization')
local computer = require('computer')

local Field = {}

function Field.new(sx, sy, sz, field, blockNames)
  checkArg(1, sx, 'number', 'nil')
  if sx ~= nil then
    checkArg(2, sy, 'number')
    checkArg(3, sz, 'number')
    checkArg(4, field, 'table', 'nil')
    checkArg(5, blockNames, 'table', 'nil')

    if field ~= nil and #field ~= sx*sy*sz then
      error(string.format('field size mismatch: expected %d, got %d', sx*sy*sz, #field))
    end
  else
    sx, sy, sz, field, blockNames = 0, 0, 0, nil, nil
  end

  if field == nil then
    field = {}
    for i = 1, sx*sy*sz do field[i] = 0 end
  end
  if blockNames == nil then blockNames = {} end

  return setmetatable({
    sx = sx,
    sy = sy,
    sz = sz,
    field = field,
    blockNames = blockNames,
  }, {__index = Field})
end

function Field:getNumFast(x, y, z)
  local idx = 1 + (z-1) + (y-1)*self.sz + (x-1)*self.sz*self.sy
  return self.field[idx]
end

function Field:getNum(x, y, z)
  checkArg(1, x, 'number')
  checkArg(2, y, 'number')
  checkArg(3, z, 'number')
  if not (1 <= x and x <= self.sx and 1 <= y and y <= self.sy and 1 <= z and z <= self.sz) then return nil end
  return self:getNumFast(x, y, z)
end

function Field:setNumFast(x, y, z, val)
  local idx = 1 + (z-1) + (y-1)*self.sz + (x-1)*self.sz*self.sy
  self.field[idx] = val
end

function Field:setNum(x, y, z, val)
  checkArg(1, x, 'number')
  checkArg(2, y, 'number')
  checkArg(3, z, 'number')
  if not (1 <= x and x <= self.sx and 1 <= y and y <= self.sy and 1 <= z and z <= self.sz) then return end
  self:setNumFast(x, y, z, val)
end

function Field:getBlock(x, y, z)
  checkArg(1, x, 'number')
  checkArg(2, y, 'number')
  checkArg(3, z, 'number')
  local num = self:getNum(x, y, z)
  if num == nil then return nil end
  if num == -1 then return {unknown = true} end
  if num == 0 then return {name = 'minecraft:air', props = {}} end
  return self.blockNames[num]
end

do
  local members = {'sx', 'sy', 'sz', 'field', 'blockNames'}

  function Field:encode()
    local data = {}
    for _, m in ipairs(members) do data[m] = self[m] end
    return serialization.serialize(data)
  end

  function Field.decode(s)
    checkArg(1, s, 'string')
    local data = serialization.unserialize(s)
    local res = setmetatable({}, {__index = Field})
    for _, m in ipairs(members) do res[m] = data[m] end
    return res
  end
end

function Field:clone(opts)
  checkArg(1, opts, 'table', 'nil')

  if opts == nil then opts = {} end
  local withBlockNames = opts.withBlockNames or false

  local res = setmetatable({
    sx = self.sx,
    sy = self.sy,
    sz = self.sz,
    field = {},
    blockNames = self.blockNames,
  }, {__index = Field})
  for i = 1, #self.field do res.field[i] = self.field[i] end
  if withBlockNames then
    res.blockNames = {}
    for k, v in pairs(self.blockNames) do res.blockNames[k] = v end
  end
  return res
end

local function divCeil(a, b)
  return (a + b - 1) // b
end

local function min(a, b)
  if a < b then return a else return b end
end

local function chopField(f, chunkSz)
  checkArg(1, f, 'table')
  checkArg(2, chunkSz, 'number')

  local sx, sy, sz = f.sx, f.sy, f.sz
  local cx, cy, cz = divCeil(sx, chunkSz), divCeil(sy, chunkSz), divCeil(sz, chunkSz)

  local res = {}
  for ox = 1, cx do
    for oy = 1, cy do
      for oz = 1, cz do
        local dx, dy, dz = chunkSz*(ox-1), chunkSz*(oy-1), chunkSz*(oz-1)
        local csx, csy, csz = min(chunkSz, sx-dx), min(chunkSz, sy-dy), min(chunkSz, sz-dz)
        local cf = Field.new(csx, csy, csz)
        for x = 1, csx do
          for y = 1, csy do
            for z = 1, csz do
              cf:setNumFast(x, y, z, f:getNumFast(x+dx, y+dy, z+dz))
            end
          end
        end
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

local function canon(v)
  if type(v) == 'string' then return v:gsub("'", "''") end
  if type(v) ~= 'table' then return tostring(v) end
  local ks = {}
  for k in pairs(v) do ks[#ks+1] = k end
  table.sort(ks, function(a, b)
    return tostring(a) < tostring(b)
  end)
  local cs = {}
  for _, k in ipairs(ks) do
    cs[#cs+1] = canon(k) .. "=" .. canon(v[k])
  end
  return "{" .. table.concat(cs, ",") .. "}"
end

local function niceTime(t)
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

local function scanMap(sx, sy, sz, opts)
  checkArg(1, sx, 'number')
  checkArg(2, sy, 'number')
  checkArg(3, sz, 'number')
  checkArg(4, opts, 'table', 'nil')

  if opts == nil then opts = {} end
  local progressFreq = opts.progressFreq or 50
  local peaceful = opts.peaceful or false
  local maxMoveTries = opts.maxMoveTries or 5
  local moveWaitTime = opts.moveWaitTime or 1.0
  local attackBatch = opts.attackBatch or 3
  local attackWaitTime = opts.attackWaitTime or 0.1

  local robot = require('robot')
  local geolyzer = component.geolyzer

  local dx = { 1,  0, -1,  0,  0,  0}
  local dy = { 0,  0,  0,  0,  1, -1}
  local dz = { 0,  1,  0, -1,  0,  0}

  local cx, cy, cz, crot = 1, 1, 1, 0

  local function inside(x, y, z)
    return 1 <= x and x <= sx and 1 <= y and y <= sy and 1 <= z and z <= sz
  end

  local function dir2side(dir)
    if dir == 5 then return sides.top end
    if dir == 6 then return sides.bottom end
    if dir - 1 == crot then return sides.front end
    if dir - 1 == (crot + 1) % 4 then return sides.right end
    if dir - 1 == (crot + 2) % 4 then return sides.back end
    if dir - 1 == (crot + 3) % 4 then return sides.left end
    error(string.format('bad dir %d', dir))
  end

  local function rotateTo(dir)
    local ok, err
    if dir - 1 == crot then
      ok, err = true, nil
    elseif dir - 1 == (crot + 1) % 4 then
      ok, err = robot.turnRight()
    elseif dir - 1 == (crot + 2) % 4 then
      ok, err = robot.turnAround()
    elseif dir - 1 == (crot + 3) % 4 then
      ok, err = robot.turnLeft()
    else
      error(string.format('bad dir %d', dir))
    end
    if ok then crot = dir - 1 end
    return ok, err
  end

  local function rawMove(dir)
    local nx, ny, nz = cx + dx[dir], cy + dy[dir], cz + dz[dir]
    if not inside(nx, ny, nz) then
      error(string.format('cannot move out of bounds [cx = %d, cy = %d, cz = %d, dir = %d]',
                          cx, cy, cz, dir))
    end
    local ok, err
    if dir == 5 then
      ok, err = robot.up()
    elseif dir == 6 then
      ok, err = robot.down()
    elseif dir - 1 == crot then
      ok, err = robot.forward()
    elseif dir - 1 == (crot + 2) % 4 then
      ok, err = robot.back()
    else
      if dir - 1 == (crot + 1) % 4 then
        ok, err = robot.turnRight()
      elseif dir - 1 == (crot + 3) % 4 then
        ok, err = robot.turnLeft()
      else
        error(string.format('bad dir %d', dir))
      end
      if not ok then return nil, err end
      crot = dir - 1
      ok, err = robot.forward()
    end
    if not ok then return nil, err end
    cx, cy, cz = nx, ny, nz
    return true
  end

  local function attack(dir)
    for _ = 1, attackBatch do
      if dir == 5 then
        robot.swingUp()
      elseif dir == 6 then
        robot.swingDown()
      else
        if not rotateTo(dir) then break end
        robot.swing(sides.front)
      end
      os.sleep(attackWaitTime)
    end
  end

  local function move(dir)
    local ok, err
    local tries = maxMoveTries
    while tries ~= 0 do
      ok, err = rawMove(dir)
      if ok then return true end
      if err == 'solid' then return ok, err end
      if err == 'entity' and not peaceful then
        attack(dir)
      else
        tries = tries - 1
        os.sleep(moveWaitTime)
      end
    end
    error(string.format('cannot move [cx = %d, cy = %d, cz = %d, crot = %d, dir = %d]: %s',
                        cx, cy, cz, crot, dir, err))
  end

  local blockDict, blockDictSz, blockRdict = {}, 0, {}
  blockRdict[0] = {name = 'minecraft:air', props = {}}

  local function decode(block)
    if block.name == 'minecraft:air' then return 0 end
    local data = {name = block.name, props = block.properties}
    local cd = canon(data)
    local val = blockDict[cd]
    if val ~= nil then return val.num end
    blockDictSz = blockDictSz + 1
    val = {num = blockDictSz, data = data}
    blockDict[cd] = val
    blockRdict[blockDictSz] = data
    return val.num
  end

  local function analyze(dir)
    local s = dir2side(dir)
    return decode(geolyzer.analyze(s))
  end

  local rawField = {}
  local scanned, maxTotal = 0, sx*sy*sz
  local distBase, maxDist = -2, 0
  for i = 1, sx*sy*sz do
    rawField[i] = -1
  end

  local start = computer.uptime()
  local function elapsed() return computer.uptime() - start end

  local function speedStr(e)
    if e <= 0 then return '?/s' end
    return string.format('%.2f/s', scanned/e)
  end

  local function onScan()
    scanned = scanned + 1
    if progressFreq > 0 and scanned > 0 and scanned % progressFreq == 0 then
      local e = elapsed()
      print(string.format('blocks = %d/%d (%.2f%%), time = %s/%s (%s)',
                          scanned, maxTotal, scanned/maxTotal*100,
                          niceTime(e), niceTime(e/scanned*maxTotal), speedStr(e)))
    end
  end

  local function rawIdx(x, y, z)
    return 1 + (z-1) + (y-1)*sz + (x-1)*sz*sy
  end

  local function get(x, y, z)
    local val = rawField[rawIdx(x, y, z)]
    if val >= -1 then return val end
    return 0
  end

  local function dist(x, y, z)
    local val = rawField[rawIdx(x, y, z)]
    if val > distBase then return math.huge end
    return distBase - val
  end

  local function setDist(x, y, z, d)
    if d < 0 then error(string.format('negative dist: %d', d)) end
    if d > maxDist then maxDist = d end
    local idx = rawIdx(x, y, z)
    local val = rawField[idx]
    if val > 0 or val == -1 then
      error(string.format('can set dist only on empty cells, got %d [x = %d, y = %d, z = %d, d = %d]',
                          val, x, y, z, d))
    end
    rawField[idx] = distBase - d
  end

  local function resetDists()
    distBase = distBase - maxDist - 1
    maxDist = 0
  end

  local function accept(x, y, z)
    if x == nil then
      x, y, z = cx, cy, cz
    end
    local idx = rawIdx(x, y, z)
    local val = rawField[idx]
    if val == 0 or val < -1 then return end
    if val > 0 then
      error(string.format('cannot accept since a block is already recorded ' ..
                          '[x = %d, y = %d, z = %d, id = %d, block = %s]',
                          x, y, z, val, canon(blockRdict[val])))
    end
    rawField[idx] = 0
    onScan()
  end

  local function discover(dir)
    local nx, ny, nz = cx + dx[dir], cy + dy[dir], cz + dz[dir]
    if not inside(nx, ny, nz) then
      error(string.format('cannot discover outside bounds [cx = %d, cy = %d, cz = %d, dir = %d]',
                          cx, cy, cz, dir))
    end
    local idx = rawIdx(nx, ny, nz)
    local oval = rawField[idx]
    if oval < -1 then oval = 0 end
    local nval = analyze(dir)
    if oval == nval then return end
    if oval ~= -1 then
      error(string.format('already a different discovered block on the same place ' ..
                          '[nx = %d, ny = %d, oid = %d, nid = %d, oblock = %s, nblock = %s]',
                          nx, ny, oval, nval, canon(blockRdict[oval]), canon(blockRdict[nval])))
    end
    rawField[idx] = nval
    onScan()
  end

  local function lookAround()
    for dir = 1, 6 do
      local nx, ny, nz = cx + dx[dir], cy + dy[dir], cz + dz[dir]
      if inside(nx, ny, nz) and get(nx, ny, nz) == -1 then
        for _ = 1, 3 do
          local found, reason = geolyzer.detect(dir2side(dir))
          local stop = true
          if not found then
            accept(nx, ny, nz)
          elseif reason == 'solid' then
            discover(dir)
          elseif reason == 'entity' and not peaceful then
            attack(dir)
            stop = false
          end
          if stop then break end
        end
      end
    end
  end

  local function seek(tx, ty, tz)
    local q, qb, qe = {}, 1, 0
    resetDists()
    setDist(cx, cy, cz, 0)
    qe = qe + 1
    q[qe] = {cx, cy, cz}
    local found, dd = false, nil
    while not found do
      if qb > qe then return false end
      local x, y, z = table.unpack(q[qb])
      q[qb] = nil
      qb = qb + 1
      local d = dist(x, y, z)
      if x == tx and y == ty and z == tz then
        dd = d
        break
      end
      for dir = 1, 6 do
        local nx, ny, nz = x + dx[dir], y + dy[dir], z + dz[dir]
        if inside(nx, ny, nz) and dist(nx, ny, nz) == math.huge then
          local val = get(nx, ny, nz)
          if tx == nil and val == -1 then
            tx, ty, tz, dd, found = nx, ny, nz, d+1, true
            break
          elseif val == 0 then
            setDist(nx, ny, nz, d+1)
            qe = qe + 1
            q[qe] = {nx, ny, nz}
          end
        end
        if found then break end
      end
    end
    local res = {}
    for i = 1, dd do res[i] = -1 end
    while dd ~= 0 do
      local ok = false
      for dir = 1, 6 do
        local px, py, pz = tx - dx[dir], ty - dy[dir], tz - dz[dir]
        if inside(px, py, pz) and dist(px, py, pz) == dd-1 then
          ok = true
          res[dd] = dir
          dd = dd-1
          tx, ty, tz = px, py, pz
          break
        end
      end
      if not ok then
        error(string.format('bug: unable to reverse track ' ..
                            '[cx = %d, cy = %d, cz = %d, tx = %d, ty = %d, tz = %d, dd = %d]',
                            cx, cy, cz, tx, ty, tz, dd))
      end
    end
    if cx ~= tx or cy ~= ty or cz ~= tz then
      error(string.format('bug: reverse path has not taken us to start ' ..
                          '[cx = %d, cy = %d, cz = %d, tx = %d, ty = %d, tz = %d]',
                          cx, cy, cz, tx, ty, tz))
    end
    return true, res
  end

  -- mark the current block as air
  accept()
  lookAround()

  -- seek reachable blocks not reached yet, one by one
  while true do
    local found, way = seek()
    if not found then break end
    if #way == 0 then
      error(string.format('bug: way is empty! [cx = %d, cy = %d, cz = %d]', cx, cy, cz))
    end
    for i = 1, #way-1 do
      local dir = way[i]
      local ok, err = move(dir)
      if not ok then
        error(string.format('cannot move to target [cx = %d, cy = %d, cz = %d, dir = %d]: %s', cx, cy, cz, dir, err))
      end
      lookAround()
    end
    local dir = way[#way]
    local nx, ny, nz = cx + dx[dir], cy + dy[dir], cz + dz[dir]
    if get(nx, ny, nz) == -1 then
      local ok, err = move(dir)
      if not ok and err ~= 'solid' then
        error(string.format('cannot move to target [cx = %d, cy = %d, cz = %d, dir = %d]: %s', cx, cy, cz, dir, err))
      end
      if ok then
        accept()
        lookAround()
      else
        discover(dir)
      end
    end
  end

  -- return back
  local found, way = seek(1, 1, 1)
  if not found then
    error(string.format('cannot find way back home! [cx = %d, cy = %d, cz = %d]', cx, cy, cz))
  end
  for _, dir in ipairs(way) do
    local ok, err = move(dir)
    if not ok then
      error(string.format('cannot move back [cx = %d, cy = %d, cz = %d, dir = %d]: %s', cx, cy, cz, dir, err))
    end
  end
  local ok, err = rotateTo(1)
  if not ok then error('unspin: ' .. err) end

  if progressFreq >= 0 then
    local e = elapsed()
    print(string.format('blocks = %d/%d (%.2f%%), time = %s (%s)',
                        scanned, maxTotal, scanned/maxTotal*100, niceTime(e), speedStr(e)))
  end

  -- mold the final result
  for i = 1, sx*sy*sz do
    if rawField[i] < -1 then rawField[i] = 0 end
  end
  blockRdict[0] = nil
  return Field.new(sx, sy, sz, rawField, blockRdict)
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

  f = f:clone({withBlockNames = false})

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
local res = scanMap(sx, sy, sz)
local f = io.open('res.model', 'w')
f:write(res:encode())
f:close()
