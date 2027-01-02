local search = require "remote-sshfs.search"

local M = {}

-- Build virtualized host file from parsed hosts
local function build_host_preview(hosts, name)
  if name == "" or name == nil then
    return {}
  end

  local lines = {}
  local host = hosts[name]
  if not host then
    return {}
  end

  table.insert(lines, "# Config: " .. host["Config"])
  table.insert(lines, "Host " .. host["Name"])
  for key, value in pairs(host) do
    if key ~= "Name" and key ~= "Config" then
      table.insert(lines, string.format("\t%s %s", key, value))
    end
  end
  table.insert(lines, "")

  return lines
end

--- Picker: connect to a remote host
function M.connect(opts)
  local Snacks = require "snacks"
  local connections = require "remote-sshfs.connections"
  local hosts = connections.list_hosts()
  local host_names = vim.tbl_keys(hosts)

  local items = {}
  for i, name in ipairs(host_names) do
    items[i] = {
      idx = i,
      text = name,
      name = name,
    }
  end

  Snacks.picker.pick(vim.tbl_deep_extend("force", {
    title = "Connect to remote host",
    items = items,
    format = "text",
    preview = function(ctx)
      if not ctx.item then
        return
      end
      local lines = build_host_preview(hosts, ctx.item.name)
      vim.bo[ctx.buf].modifiable = true -- avoid Snacks.nvim tossing an error due to the buffer being readonly
      vim.api.nvim_buf_set_lines(ctx.buf, 0, -1, false, lines)
      vim.bo[ctx.buf].filetype = "sshconfig"
      return true
    end,
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      local host = hosts[item.name]
      connections.connect(host)
    end,
    layout = "vertical",
  }, opts or {}))
end

--- Picker: edit SSH config file
function M.edit(opts)
  local Snacks = require "snacks"
  local connections = require "remote-sshfs.connections"
  local ssh_configs = connections.list_ssh_configs()

  local items = {}
  for i, config_path in ipairs(ssh_configs) do
    items[i] = {
      idx = i,
      text = config_path,
      file = config_path,
    }
  end

  Snacks.picker.pick(vim.tbl_deep_extend("force", {
    title = "Choose SSH config file to edit",
    items = items,
    format = "text",
    preview = function(ctx)
      if not ctx.item or not ctx.item.file then
        return
      end

      local file_path = ctx.item.file
      local ok, lines = pcall(vim.fn.readfile, file_path)
      if not ok or not lines then
        return
      end

      vim.bo[ctx.buf].modifiable = true -- avoid Snacks.nvim tossing an error due to the buffer being readonly
      vim.api.nvim_buf_set_lines(ctx.buf, 0, -1, false, lines)
      vim.bo[ctx.buf].filetype = "sshconfig"
      return true
    end,
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      vim.cmd("edit " .. vim.fn.fnameescape(item.file))
    end,
    layout = "vertical",
  }, opts or {}))
end

--- Picker: remote find_files
function M.find_files(opts)
  local Snacks = require "snacks"
  local connections = require "remote-sshfs.connections"

  -- Check that a connection exists
  if not connections.is_connected() then
    vim.notify "You are not currently connected to a remote host."
    return
  end

  opts = opts or {}
  local mount_point = opts.mount_point or connections.get_current_mount_point()
  local host, directory = search.scope(connections.get_current_host(), mount_point, opts)

  local find_command = search.find_files(host, opts)
  if not find_command then
    vim.notify "Remote host does not support any available find commands (rg, fd, fdfind, where)."
    return
  end

  -- Extract cmd and args from the find_command table
  local cmd = find_command[1]
  local args = {}
  for i = 2, #find_command do
    args[#args + 1] = find_command[i]
  end

  Snacks.picker.pick(vim.tbl_deep_extend("force", {
    title = "Remote Find Files",
    finder = function(_, ctx)
      local proc = require "snacks.picker.source.proc"
      return proc.proc({
        cmd = cmd,
        args = args,
        ---@param item snacks.picker.finder.Item
        transform = function(item)
          local filename = item.text
          if not filename or filename == "" then
            return false
          end
          -- Strip leading ./ if present
          if filename:sub(1, 2) == "./" then
            filename = filename:sub(3)
          end
          item.file = directory .. filename
          item.text = filename
          return item
        end,
      }, ctx)
    end,
    format = function(item)
      local ret = {}
      ret[#ret + 1] = { item.text .. "\n", "Normal" }
      return ret
    end,
    preview = "file",
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      vim.cmd("edit " .. vim.fn.fnameescape(item.file))
    end,
    layout = "telescope",
  }, opts or {}))
end

--- Picker: remote live_grep
function M.live_grep(opts)
  local Snacks = require "snacks"
  local connections = require "remote-sshfs.connections"

  -- Check that a connection exists
  if not connections.is_connected() then
    vim.notify "You are not currently connected to a remote host."
    return
  end

  opts = opts or {}
  local mount_point = opts.mount_point or connections.get_current_mount_point()
  local host, directory = search.scope(connections.get_current_host(), mount_point, opts)

  Snacks.picker.pick(vim.tbl_deep_extend("force", {
    title = "Remote Live Grep",
    live = true,
    finder = function(_, ctx)
      local query = ctx.filter.search
      if not query or query == "" then
        return function() end
      end

      local command = search.live_grep(host, query, opts)
      local proc = require "snacks.picker.source.proc"
      return proc.proc({
        cmd = command[1],
        args = vim.list_slice(command, 2),
        ---@param item snacks.picker.finder.Item
        transform = function(item)
          local line = item.text
          if not line or line == "" then
            return false
          end

          -- Parse rg output: filename:line:col:text
          local filename, lnum, col, text = line:match "^(.+):(%d+):(%d+):(.*)$"
          if not filename then
            return false
          end

          -- Strip leading ./ if present
          if filename:sub(1, 2) == "./" then
            filename = filename:sub(3)
          end

          item.file = directory .. filename
          item.text = line
          item.pos = { tonumber(lnum), tonumber(col) - 1 }
          item.line = text
          item.filename = filename

          return item
        end,
      }, ctx)
    end,
    format = function(item)
      local ret = {}
      local filename = item.filename or ""
      local lnum = item.pos and item.pos[1] or ""
      local col = item.pos and (item.pos[2] + 1) or ""
      local text = item.line or ""

      ret[#ret + 1] = { filename, "SnacksPickerFile" }
      ret[#ret + 1] = { ":", "SnacksPickerDelim" }
      ret[#ret + 1] = { tostring(lnum), "SnacksPickerRow" }
      ret[#ret + 1] = { ":", "SnacksPickerDelim" }
      ret[#ret + 1] = { tostring(col), "SnacksPickerCol" }
      ret[#ret + 1] = { ":", "SnacksPickerDelim" }
      ret[#ret + 1] = { text .. "\n", "Normal" }
      return ret
    end,
    preview = "file",
    confirm = function(picker, item)
      picker:close()
      if not item then
        return
      end
      vim.cmd("edit " .. vim.fn.fnameescape(item.file))
      if item.pos then
        pcall(vim.api.nvim_win_set_cursor, 0, { item.pos[1], item.pos[2] })
        vim.cmd "normal! zz"
      end
    end,
    layout = "telescope",
  }, opts or {}))
end

return M
