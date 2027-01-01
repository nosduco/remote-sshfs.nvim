local log = require "remote-sshfs.log"

local M = {}

M.setup_sshfs = function(config)
  local sshfs_folder = config.mounts.base_dir
  if not vim.loop.fs_stat(sshfs_folder) then
    local ok, err = vim.loop.fs_mkdir(sshfs_folder, tonumber("700", 8))
    if not ok then
      vim.notify("Error creating mount base dir (" .. sshfs_folder .. "): " .. tostring(err), vim.log.levels.ERROR)
    end
  end
end

M.file_exists = function(path)
  local _, error = vim.loop.fs_stat(path)
  return error == nil
end

M.setup_mount_dir = function(mount_dir, callback)
  log.line("util", "Setting up mount directory " .. mount_dir)
  if not M.file_exists(mount_dir) then
    log.line("util", "Creating mount directory " .. mount_dir)
    local ok, err = vim.loop.fs_mkdir(mount_dir, tonumber("700", 8))
    if not ok then
      vim.notify("Error creating mount directory (" .. mount_dir .. "): " .. tostring(err), vim.log.levels.ERROR)
      return
    end
  end
  callback()
end

M.cleanup_mount_dir = function(mount_dir, callback)
  log.line("util", "Cleaning up mount directory " .. mount_dir)
  if M.file_exists(mount_dir) then
    log.line("util", "Removing mount directory " .. mount_dir)
    local success = vim.loop.fs_rmdir(mount_dir)
    if not success then
      vim.notify("Error cleaning up mount directory (" .. mount_dir .. ").")
    else
      callback()
    end
  else
    callback()
  end
end

M.wait_for_mount = function(mount_dir, is_pending, callback)
  local parent = vim.loop.fs_stat(vim.fn.fnamemodify(mount_dir, ":h"))
  local function check()
    vim.loop.fs_stat(mount_dir, function(_, stat)
      vim.schedule(function()
        if not is_pending() then
          return
        end
        if parent and stat and stat.dev ~= parent.dev then
          callback()
        else
          vim.defer_fn(check, 200)
        end
      end)
    end)
  end
  check()
end

M.parse_hosts_from_configs = function(ssh_configs)
  local hosts = {}
  local current_hosts = {}

  -- Iterate through all ssh config files in config
  for _, path in ipairs(ssh_configs) do
    -- Open the SSH config file
    local current_config = vim.fn.expand(path)
    if vim.fn.filereadable(current_config) == 1 then
      for line in io.lines(current_config) do
        -- Check for our custom Path comment
        local path_value = line:match "^%s*#%s*Path=(.+)$"
        if path_value and #current_hosts > 0 then
          for _, host in ipairs(current_hosts) do
            hosts[host]["Path"] = path_value
          end
        end
        -- Ignore comments and empty lines
        if line:sub(1, 1) ~= "#" and line:match "%S" then
          -- Check if the line is a Host entry
          local host_names = line:match "^%s*Host%s+(.+)$"
          if host_names then
            current_hosts = {}
            for host_name in host_names:gmatch "%S+" do
              table.insert(current_hosts, host_name)
              hosts[host_name] = { ["Config"] = path, ["Name"] = host_name }
            end
          else
            -- If the line is not a Host entry, but there are current hosts, add the line to their attributes
            if #current_hosts > 0 then
              local key, value = line:match "^%s*(%S+)%s+(.-)%s*$"
              if key and value then
                for _, host in ipairs(current_hosts) do
                  hosts[host][key] = value
                end
              end
            end
          end
        end
      end
    end
  end
  -- Resolve configured hostnames via `ssh -G` to honor Include/Match/HostName
  -- directives. We purposely restrict the lookup to the *same* config file that
  -- originally declared the host so that values coming from the user's global
  -- SSH configuration do not overwrite attributes we already parsed.
  if vim.fn.executable "ssh" == 1 then
    for alias, host in pairs(hosts) do
      local ssh_cmd = { "ssh" }

      -- Limit evaluation to the specific config that contained this host
      if host["Config"] then
        table.insert(ssh_cmd, "-F")
        table.insert(ssh_cmd, host["Config"])
      end

      table.insert(ssh_cmd, "-G")
      table.insert(ssh_cmd, alias)

      local lines = vim.fn.systemlist(ssh_cmd)
      if vim.v.shell_error == 0 then
        for _, line in ipairs(lines) do
          local key, value = line:match "^%s*(%S+)%s+(.*)$"
          if key and value then
            local k = key:lower()
            if k == "hostname" and host["HostName"] == nil then
              host["HostName"] = value
            elseif k == "user" and host["User"] == nil then
              host["User"] = value
            elseif k == "port" and host["Port"] == nil then
              host["Port"] = value
            elseif k == "identityfile" and host["IdentityFile"] == nil then
              host["IdentityFile"] = value
            end
          end
        end
      end
    end
  end
  return hosts
end

M.parse_host_from_command = function(command)
  local host = {}

  local port = command:match "%-p (%d+)"
  host["Port"] = port

  command = command:gsub("%s*%-p %d+%s*", "")

  local user, hostname, path = command:match "^([^@]+)@([^:]+):?(.*)$"
  if not user then
    hostname, path = command:match "^([^:]+):?(.*)$"
  end

  if not path or path == "" then
    path = nil
  end

  host["Name"] = hostname
  host["User"] = user
  host["Path"] = path

  return host
end

M.change_directory = function(path)
  -- Change the working directory of the Vim instance
  vim.fn.execute("cd " .. path)
  vim.notify("Directory changed to " .. path)
end

-- CallbackList class
M.CallbackList = {}
M.CallbackList.__index = M.CallbackList

function M.CallbackList:new()
  return setmetatable({ _list = {} }, self)
end

function M.CallbackList:add(fn)
  table.insert(self._list, fn)
end

function M.CallbackList:set(fn)
  self._list = { fn }
end

function M.CallbackList:trigger(...)
  for _, fn in ipairs(self._list) do
    fn(...)
  end
end

return M
