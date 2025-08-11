local resourceName = GetCurrentResourceName()
local GetResourceState = GetResourceState
local nnsql = nil
local _ready = false

local function ready()
  if _ready then return end

  while GetResourceState('nnsql') ~= 'started' do
    Wait(50)
  end

  while not nnsql or not nnsql.IsLoaded do
    nnsql = exports.nnsql
  end

  while not nnsql:IsLoaded() do
    Wait(50)
  end
  _ready = true
end

NNSQL = {
  addMigration = function(migration_id, migration_name, sql, value)
    ready()
    nnsql:AddMigration(resourceName, migration_id, migration_name, sql, value)
  end,
  doMigration = function()
    ready()
    nnsql:Migrate(resourceName)
  end,
}
