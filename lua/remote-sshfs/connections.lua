local utils = require "remote-sshfs.utils"
local ui = require "remote-sshfs.ui"
local handler = require "remote-sshfs.handler"

local config = {}
local hosts = nil
local ssh_configs = {}
local ssh_known_hosts = nil
local sshfs_args = {}

-- Current connection
local sshfs_job_id = nil
local mount_point = nil
local current_host = nil
local previous_device = nil
local previous_dir = nil
local mount_path = nil
local attempt = 0
local is_ready = false
local stopped_jobs = {}

local M = { mount_timeout = 5000 }

M.setup = function(opts)
  config = opts
  utils.setup_sshfs(config)
  ssh_configs = config.connections.ssh_configs
  ssh_known_hosts = config.connections.ssh_known_hosts
  sshfs_args = config.connections.sshfs_args
  hosts = nil
end

M.is_connected = function()
  if is_ready and mount_point and current_host then
    return true
  end
  return false
end

M.list_hosts = function()
  -- One `ssh -G` per host: only on first use, not in setup()
  hosts = hosts or utils.parse_hosts_from_configs(ssh_configs)
  return hosts
end

M.list_ssh_configs = function()
  return ssh_configs
end

M.get_current_host = function()
  return current_host
end

M.get_current_mount_point = function()
  return mount_point
end

M.reload = function()
  hosts = utils.parse_hosts_from_configs(ssh_configs)
  vim.notify "Reloaded!"
end

M.connect = function(host)
  -- Initialize host variables
  local remote_host = host["Name"]
  if config.ui.confirm.connect then
    local prompt = "Connect to remote host (" .. remote_host .. ")?"
    ui.prompt_yes_no(prompt, function(item_short)
      ui.clear_prompt()
      if item_short == "y" then
        M.init_host(host)
      end
    end)
  else
    M.init_host(host)
  end
end

local function stop_job()
  stopped_jobs[sshfs_job_id] = true
  vim.fn.jobstop(sshfs_job_id)
end

local function is_in_mount(dir)
  dir = utils.normalize(dir)
  return dir == "" or dir == mount_path or vim.startswith(dir, mount_path .. "/")
end

local function leave_mount()
  if not mount_path or not is_in_mount(vim.fn.getcwd()) then
    return
  end
  if is_in_mount(previous_dir) or vim.fn.isdirectory(previous_dir) == 0 then
    previous_dir = vim.loop.os_homedir()
  end
  utils.change_directory(previous_dir)
end

local function unmount(target)
  local commands = { { "fusermount", "-u", target }, { "fusermount3", "-u", target }, { "umount", target } }
  local output = ""
  for _, command in ipairs(commands) do
    if vim.fn.executable(command[1]) == 1 then
      output = output .. vim.fn.system(command)
      if vim.v.shell_error == 0 then
        return true
      end
    end
  end
  return false, output
end

local function is_mounted(target)
  local done, stat
  vim.loop.fs_stat(target, function(_, result)
    done, stat = true, result
  end)
  vim.wait(1000, function()
    return done
  end)
  return not done or (stat ~= nil and stat.dev ~= previous_device)
end

local function unmount_background(target)
  local unmounted, output = unmount(target)
  if unmounted or not is_mounted(target) then
    return true
  end
  vim.notify("Could not unmount " .. target .. ": " .. vim.trim(output), vim.log.levels.ERROR)
  return false
end

M.init_host = function(host, ask_pass)
  attempt = attempt + 1
  leave_mount()
  -- If already connected, disconnect
  if sshfs_job_id then
    -- Kill the SSHFS process
    stop_job()
    if not ask_pass then
      vim.fn.jobwait({ sshfs_job_id }, 2000)
    end
  end

  -- Create/confirm mount directory
  local remote_host = host["Name"]
  local mount_dir = utils.normalize(config.mounts.base_dir .. remote_host)

  if not ask_pass then
    if mount_point == mount_dir .. "/" and not unmount_background(mount_dir) then
      return
    end
    utils.setup_mount_dir(mount_dir, function()
      local stat = vim.loop.fs_stat(mount_dir)
      previous_device = stat and stat.dev
      previous_dir = vim.fn.getcwd()
      mount_path = utils.normalize(vim.loop.fs_realpath(mount_dir) or mount_dir)
      M.mount_host(host, mount_dir, ask_pass)
    end)
  else
    M.mount_host(host, mount_dir, ask_pass)
  end
end

local function ssh_command(host, options)
  local command = { "ssh" }
  if host["Config"] then
    vim.list_extend(command, { "-F", vim.fn.expand(host["Config"]) })
  end
  if host["Port"] then
    vim.list_extend(command, { "-p", host["Port"] })
  end
  vim.list_extend(command, options)
  table.insert(command, host["Name"])
  return command
end

local function run(command, callback)
  local output = ""
  vim.fn.jobstart(command, {
    stdout_buffered = true,
    on_stdout = function(_, data)
      output = table.concat(data, "\n")
    end,
    on_exit = function(_, code)
      if vim.v.exiting == vim.NIL then
        callback((output:gsub("\r", "")), code)
      end
    end,
  })
end

local function scan_through_proxy(host, callback)
  local known_hosts = vim.fn.tempname()
  local command = ssh_command(host, {
    "-o",
    "BatchMode=yes",
    "-o",
    "ConnectTimeout=5",
    "-o",
    "ControlPath=none",
    "-o",
    "GlobalKnownHostsFile=/dev/null",
    "-o",
    "PreferredAuthentications=none",
    "-o",
    "StrictHostKeyChecking=accept-new",
    "-o",
    "UserKnownHostsFile=" .. known_hosts,
  })
  table.insert(command, "exit")
  run(command, function()
    if vim.fn.filereadable(known_hosts) == 0 then
      callback ""
      return
    end
    local keys = table.concat(vim.fn.readfile(known_hosts), "\n")
    vim.fn.delete(known_hosts)
    callback(keys)
  end)
end

local function scan_host_keys(host, hostname, callback)
  run(ssh_command(host, { "-G" }), function(output)
    local settings = "\n" .. output
    if settings:find "\nproxyjump " or settings:find "\nproxycommand " then
      scan_through_proxy(host, callback)
      return
    end
    local command = { "ssh-keyscan" }
    if host["Port"] then
      vim.list_extend(command, { "-p", host["Port"] })
    end
    table.insert(command, hostname)
    run(command, function(keys, code)
      callback(code == 0 and keys or "")
    end)
  end)
end

M.mount_host = function(host, mount_dir, ask_pass)
  -- Ensure sshfs is available
  local sshfs = utils.find_sshfs()
  if not sshfs then
    vim.api.nvim_err_writeln "[remote-sshfs] 'sshfs' not found. Please install sshfs to use remote-sshfs."
    return
  end
  -- Setup new connection
  -- Use SSH config alias name to ensure SSH config resolution works
  local target_host = host["Name"] or host["HostName"]

  -- Build SSHFS command as argument list to avoid shell quoting issues
  local cmd = { sshfs }
  if utils.is_windows then
    vim.list_extend(cmd, { "-o", "idmap=user,uid=-1,gid=-1,umask=000,create_umask=000" })
  end
  -- Verbose logging
  table.insert(cmd, "-o")
  table.insert(cmd, "LOGLEVEL=VERBOSE")
  -- Custom SSHFS args
  for _, value in ipairs(sshfs_args) do
    for _, part in ipairs(vim.split(value, "%s+")) do
      table.insert(cmd, part)
    end
  end
  -- Run in foreground to allow graceful unmount if configured
  if config.mounts.unmount_on_exit then
    table.insert(cmd, "-f")
  end
  -- Remote port
  if host["Port"] then
    table.insert(cmd, "-p")
    table.insert(cmd, host["Port"])
  end
  -- Password via stdin support
  if ask_pass then
    table.insert(cmd, "-o")
    table.insert(cmd, "password_stdin")
  end
  -- Build remote spec: [user@]host[:path]
  local spec = target_host
  if host["User"] then
    spec = host["User"] .. "@" .. spec
  end
  spec = spec .. ":" .. (host["Path"] or "")
  table.insert(cmd, spec)
  -- Mount point
  table.insert(cmd, mount_dir)

  local current_attempt = attempt

  local function ensure_ssh_host_key(callback)
    assert(ssh_known_hosts, "ssh_known_hosts is required")

    local hostname = host["HostName"] or host["Name"]

    -- Build the hostname string for known_hosts lookup
    local lookup_host = hostname
    if host["Port"] and host["Port"] ~= "22" then
      lookup_host = "[" .. hostname .. "]:" .. host["Port"]
    end

    -- Check if host is known
    local known_info = vim.fn.system { "ssh-keygen", "-F", lookup_host, "-f", ssh_known_hosts }
    if known_info:find "found" then
      callback()
      return
    end

    -- Get all available key types from the host
    vim.notify("Reading the host key of " .. hostname .. "...")
    scan_host_keys(host, hostname, function(scan_result)
      if attempt ~= current_attempt then
        return
      end
      if scan_result == "" then
        vim.notify("Could not retrieve host keys for " .. hostname, vim.log.levels.ERROR)
        return
      end

      -- Parse the first non-comment, non-empty key line to get its fingerprint.
      -- ssh-keyscan emits "# host:port SSH-version" banner lines to stdout,
      -- so we skip them rather than feeding them to ssh-keygen -lf.
      local first_key_line
      for _, line in ipairs(vim.split(scan_result, "\n")) do
        if line ~= "" and line:sub(1, 1) ~= "#" then
          first_key_line = line
          break
        end
      end
      if not first_key_line then
        vim.notify("No valid host keys found for " .. hostname, vim.log.levels.ERROR)
        return
      end

      -- Create temporary file to get fingerprint
      local temp_file = vim.fn.tempname()
      local temp_handle = io.open(temp_file, "w")
      if not temp_handle then
        vim.notify("Could not create temporary file for fingerprint verification", vim.log.levels.ERROR)
        return
      end
      temp_handle:write(first_key_line .. "\n")
      temp_handle:close()

      local fingerprint = vim.fn.system { "ssh-keygen", "-lf", temp_file }
      vim.fn.delete(temp_file)

      if vim.v.shell_error ~= 0 or fingerprint == "" then
        vim.notify("Could not parse fingerprint for " .. hostname, vim.log.levels.ERROR)
        return
      end
      fingerprint = fingerprint:gsub("\n", "")

      local prompt = string.format(
        "The authenticity of host '%s' can't be established.\n%s\nAdd this host key to %s? (y/n)",
        hostname,
        fingerprint,
        ssh_known_hosts
      )
      vim.schedule(function()
        ui.prompt_yes_no(prompt, function(item_short)
          ui.clear_prompt()
          if item_short == "y" then
            local file_handle = io.open(ssh_known_hosts, "a")
            if file_handle then
              file_handle:write(scan_result)
              if not scan_result:match "\n$" then
                file_handle:write "\n"
              end
              file_handle:close()
              vim.notify("Host key added for " .. hostname, vim.log.levels.INFO)
              callback()
            else
              vim.notify("Failed to write to " .. ssh_known_hosts, vim.log.levels.ERROR)
            end
          else
            vim.notify("Aborted adding host key for " .. hostname, vim.log.levels.WARN)
          end
        end)
      end)
    end)
  end

  local function start_job()
    vim.notify("Connecting to host (" .. (host["Name"] or target_host) .. ")...")
    local skip_clean = false
    local spec_mount_point = mount_dir .. "/"
    local spec_host = host
    local connected = false
    local messages = {}
    local function on_connected()
      if not connected then
        connected = true
        is_ready = true
        handler.authenticated_handler(host, mount_dir)
      end
    end
    local function on_output(jid, data)
      handler.sshfs_wrapper(data, function(event, output)
        if event == "ask_pass" then
          skip_clean = true
          M.init_host(host, true)
        elseif event == "authenticated" then
          vim.defer_fn(function()
            if sshfs_job_id == jid then
              on_connected()
            end
          end, M.mount_timeout)
        elseif connected then
          vim.notify("Connection failed: " .. output)
        else
          table.insert(messages, output)
        end
      end, stopped_jobs[jid])
    end
    local id = vim.fn.jobstart(cmd, {
      env = utils.is_windows and { PATH = vim.fn.fnamemodify(sshfs, ":h") .. ";" .. vim.env.PATH } or nil,
      on_stdout = on_output,
      on_stderr = on_output,
      on_exit = function(jid, code, data)
        if jid ~= sshfs_job_id then
          return
        end
        if code == 0 and not config.mounts.unmount_on_exit then
          on_connected()
          sshfs_job_id = nil
          return
        end
        if not connected and not stopped_jobs[jid] and vim.v.exiting == vim.NIL then
          local reason = #messages > 0 and table.concat(messages, "\n") or "sshfs exited with code " .. code
          vim.notify("Connection failed: " .. reason)
        end
        leave_mount()
        handler.on_exit_handler(data, mount_dir, skip_clean, function()
          sshfs_job_id = nil
          mount_point = nil
          current_host = nil
        end)
      end,
    })
    if id <= 0 then
      vim.notify("[remote-sshfs] failed to start sshfs (code " .. tostring(id) .. ")", vim.log.levels.ERROR)
      return
    end
    sshfs_job_id = id
    is_ready = false
    mount_point = spec_mount_point
    current_host = spec_host
    utils.wait_for_mount(mount_dir, previous_device, function()
      return sshfs_job_id == id and not connected
    end, on_connected)
    if ask_pass then
      local password = vim.fn.inputsecret "Enter password for host: "
      vim.fn.chansend(id, password .. "\n")
    end
  end
  ensure_ssh_host_key(function()
    if attempt == current_attempt then
      start_job()
    end
  end)
end

M.unmount_host = function()
  attempt = attempt + 1
  leave_mount()
  -- Stop the SSHFS job if running
  if sshfs_job_id then
    stop_job()
  end
  -- Ensure the mount is unmounted on disk
  if mount_point then
    local target = mount_point:gsub("/$", "")
    if sshfs_job_id then
      unmount(target)
      if handler.clean_mount_folders then
        vim.fn.jobwait({ sshfs_job_id }, 2000)
      end
    elseif unmount_background(target) then
      handler.on_exit_handler(nil, target, false, function() end)
    else
      return
    end
    sshfs_job_id = nil
    mount_point = nil
    current_host = nil
    -- Clear cached remote-find commands for all picker backends
    require("remote-sshfs.search").clear_cache()
  end
end

return M
