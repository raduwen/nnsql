migrations = {}
loaded = false

--- schema_migrationsを作成する
local function createSchemaMigrations()
  local qs = {
    {
      query = [[
        CREATE TABLE IF NOT EXISTS schema_migrations (
          resource VARCHAR(128) NOT NULL,
          migration_id VARCHAR(256) NOT NULL,
          migration_name VARCHAR(256) NOT NULL,
          UNIQUE (resource, migration_id)
        )
        ]],
      value = nil
    },
  }
  assert(MySQL.transaction.await(qs), 'Failed to create schema_migrations table')
end

--- schema_migrationsをロードする
local function loadMigrations()
  local data = MySQL.query.await("SELECT resource, migration_id, migration_name FROM schema_migrations")
  for _, row in ipairs(data) do
    if not migrations[row.resource] then
      migrations[row.resource] = {}
    end
    migrations[row.resource][row.migration_id] = { name = row.migration_name, applied = true }
  end
  loaded = true
end

local flushQuery =
[[INSERT INTO schema_migrations (resource, migration_id, migration_name) VALUE (:resource, :migration_id, :migration_name) ON DUPLICATE KEY UPDATE resource = :resource, migration_id = :migration_id]]
--- migrationの結果をDBに反映する
---@param res string? リソース名
local function flushMigrations(res)
  if not res then
    for r, migration in pairs(migrations) do
      for id, mg in pairs(migration) do
        if mg.applied then
          MySQL.insert.await(flushQuery, {
            resource = r,
            migration_id = id,
            migration_name = mg.name,
          })
        end
      end
    end
  else
    for id, mg in pairs(migrations[res]) do
      if mg.applied then
        MySQL.insert.await(flushQuery, {
          resource = res,
          migration_id = id,
          migration_name = mg.name,
        })
      end
    end
  end
end

--- migrationを追加する
---@param res string リソース名
---@param migration_id string
---@param migration_name string
---@param sql string
---@param value table
local function AddMigration(res, migration_id, migration_name, sql, value)
  if not migrations[res] then migrations[res] = {} end
  if not migrations[res][migration_id] then
    migrations[res][migration_id] = {
      name = migration_name,
      applied = false,
      query = sql,
      value = value,
    }
  end
end

---@param res string リソース名
local function migrateByResource(res)
  for id, mg in pairs(migrations[res]) do
    if not mg.applied and mg.query then
      assert(MySQL.transaction.await({ { query = mg.query, value = mg.value } }),
        ('Failed migration [%s - %s] %s'):format(res, id, mg.name))
      migrations[res][id].applied = true
    end
  end
end

--- migration実行
---@param res string? リソース名。空の場合はすべてのリソースで実行。
local function Migrate(res)
  if not res then
    for r, _ in pairs(migrations) do
      migrateByResource(r)
    end
    flushMigrations()
  else
    migrateByResource(res)
    flushMigrations(res)
  end
end

local function IsLoaded()
  return loaded
end

exports('IsLoaded', IsLoaded)
exports('AddMigration', AddMigration)
exports('Migrate', Migrate)

createSchemaMigrations()
loadMigrations()
