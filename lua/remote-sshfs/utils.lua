local log = require "remote-sshfs.log"

local M = { is_windows = package.config:sub(1, 1) == "\\" }

M.normalize = function(path)
  return M.is_windows and (path:gsub("\\", "/")) or path
end

M.find_sshfs = function()
  if vim.fn.executable "sshfs" == 1 then
    return M.is_windows and vim.fn.exepath "sshfs" or "sshfs"
  end
  local path = "C:/Program Files/SSHFS-Win/bin/sshfs.exe"
  return M.is_windows and vim.fn.executable(path) == 1 and path or nil
end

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
  if M.is_windows then
    local stat, parent = vim.loop.fs_stat(mount_dir), vim.loop.fs_stat(vim.fn.fnamemodify(mount_dir, ":h"))
    if stat and parent and stat.dev == parent.dev then
      vim.loop.fs_rmdir(mount_dir)
    end
    callback()
    return
  end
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

M.wait_for_mount = function(mount_dir, previous_device, is_pending, callback)
  local function check()
    vim.loop.fs_stat(mount_dir, function(_, stat)
      vim.schedule(function()
        if not is_pending() then
          return
        end
        if stat and stat.dev ~= previous_device then
          callback()
        else
          vim.defer_fn(check, 50)
        end
      end)
    end)
  end
  check()
end

local setting_names = { hostname = "HostName", identityfile = "IdentityFile", port = "Port", user = "User" }

local function split_arguments(value)
  local arguments = {}
  value = value:match "^%s*(.-)%s*$"
  while value ~= "" and value:sub(1, 1) ~= "#" do
    local argument, rest = value:match '^"([^"]*)"%s*(.*)$'
    if not argument then
      argument, rest = value:match "^(%S+)%s*(.*)$"
    end
    table.insert(arguments, argument)
    value = rest
  end
  return arguments
end

local function find_included_files(value, is_system_config)
  local files = {}
  for _, pattern in ipairs(split_arguments(value)) do
    if not pattern:match "^[/~]" then
      pattern = (is_system_config and "/etc/ssh/" or "~/.ssh/") .. pattern
    end
    vim.list_extend(files, vim.fn.glob(vim.fn.escape(pattern, "`"), true, true))
  end
  return files
end

local function parse_config(hosts, config, path, current_hosts, depth)
  if depth > 16 or vim.fn.filereadable(path) == 0 then
    return
  end
  for line in io.lines(path) do
    -- Check for our custom Path comment
    local path_value = line:match "^%s*#%s*Path=(.-)%s*$"
    if path_value and path_value ~= "" then
      for _, host in ipairs(current_hosts) do
        hosts[host]["Path"] = path_value
      end
    end
    local key, value = line:match "^%s*(%w+)%s*=?%s*(.-)%s*$"
    local keyword = key and key:lower()
    if keyword == "host" then
      current_hosts = {}
      for _, name in ipairs(split_arguments(value)) do
        if not name:find "[*?!]" then
          table.insert(current_hosts, name)
          hosts[name] = hosts[name] or { ["Config"] = config, ["Name"] = name }
        end
      end
    elseif keyword == "match" then
      current_hosts = {}
    elseif keyword == "include" then
      for _, file in ipairs(find_included_files(value, vim.startswith(config, "/etc/ssh/"))) do
        parse_config(hosts, config, file, current_hosts, depth + 1)
      end
    elseif keyword and value ~= "" then
      local name = setting_names[keyword]
      for _, host in ipairs(current_hosts) do
        if hosts[host][name or key] == nil then
          hosts[host][name or key] = name and split_arguments(value)[1] or value
        end
      end
    end
  end
end

M.parse_hosts_from_configs = function(ssh_configs)
  local hosts = {}

  -- Iterate through all ssh config files in config
  for _, path in ipairs(ssh_configs) do
    parse_config(hosts, path, vim.fn.expand(path), {}, 0)
  end
  -- Resolve configured hostnames via `ssh -G` to honor Include/Match/HostName
  -- directives. We purposely restrict the lookup to the *same* config file that
  -- originally declared the host so that values coming from the user's global
  -- SSH configuration do not overwrite attributes we already parsed.
  if vim.fn.executable "ssh" == 1 then
    local has_account, account = pcall(vim.loop.os_get_passwd)
    local function is_configured(key, value, alias)
      if key == "hostname" then
        return value:lower() ~= alias:lower()
      elseif key == "port" then
        return value ~= "22"
      elseif key == "user" then
        return has_account and value ~= account.username
      end
      return false
    end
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
          local key, value = line:match "^%s*(%S+)%s+(.-)\r?$"
          if key and value then
            local k = key:lower()
            local name = setting_names[k]
            if name and (host[name] == nil or is_configured(k, value, alias)) then
              host[name] = value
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

M.relative_path = function(root, path)
  root = M.normalize(root):gsub("/+$", "")
  path = M.normalize(vim.fn.simplify(vim.fn.fnamemodify(path, ":p"))):gsub("/+$", "") .. "/"
  local parent = M.normalize(vim.loop.fs_realpath(vim.fn.fnamemodify(root, ":h")) or "")
  for _, base in ipairs { root .. "/", parent .. "/" .. vim.fn.fnamemodify(root, ":t") .. "/" } do
    if vim.startswith(path, base) then
      return path:sub(#base + 1, -2)
    end
  end
end

M.change_directory = function(path)
  -- Change the working directory of the Vim instance
  vim.fn.execute("cd " .. vim.fn.fnameescape(path))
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
