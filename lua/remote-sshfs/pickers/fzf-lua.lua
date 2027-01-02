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
  local fzf_lua = require "fzf-lua"
  local builtin = require "fzf-lua.previewer.builtin"
  local connections = require "remote-sshfs.connections"
  local hosts = connections.list_hosts()
  local host_names = vim.tbl_keys(hosts)

  -- Custom previewer for SSH host config
  local HostPreviewer = builtin.base:extend()

  function HostPreviewer:new(o, fzf_opts, fzf_win)
    HostPreviewer.super.new(self, o, fzf_opts, fzf_win)
    setmetatable(self, HostPreviewer)
    return self
  end

  function HostPreviewer:populate_preview_buf(entry_str)
    local tmpbuf = self:get_tmp_buffer()
    local name = entry_str:match "^%s*(.-)%s*$"
    local lines = build_host_preview(hosts, name)
    vim.api.nvim_buf_set_lines(tmpbuf, 0, -1, false, lines)
    vim.bo[tmpbuf].filetype = "sshconfig"
    self:set_preview_buf(tmpbuf)
    self.win:update_preview_scrollbar()
  end

  fzf_lua.fzf_exec(
    host_names,
    vim.tbl_deep_extend("force", {
      prompt = "Remote Host> ",
      previewer = HostPreviewer,
      actions = {
        ["default"] = function(selected)
          if not selected or #selected == 0 then
            return
          end
          local name = selected[1]:match "^%s*(.-)%s*$"
          local host = hosts[name]
          if host then
            connections.connect(host)
          end
        end,
      },
    }, opts or {})
  )
end

--- Picker: edit SSH config file
function M.edit(opts)
  local fzf_lua = require "fzf-lua"
  local connections = require "remote-sshfs.connections"
  local ssh_configs = connections.list_ssh_configs()

  fzf_lua.fzf_exec(
    ssh_configs,
    vim.tbl_deep_extend("force", {
      prompt = "SSH Config> ",
      preview = "bat --style=default --color=always -- {}",
      actions = {
        ["default"] = function(selected)
          if not selected or #selected == 0 then
            return
          end
          vim.cmd("edit " .. vim.fn.fnameescape(selected[1]))
        end,
      },
    }, opts or {})
  )
end

--- Picker: remote find_files
function M.find_files(opts)
  local fzf_lua = require "fzf-lua"
  local connections = require "remote-sshfs.connections"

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

  local cmd_str = search.to_shell(find_command)

  fzf_lua.fzf_exec(
    cmd_str,
    vim.tbl_deep_extend("force", {
      prompt = "Remote Files> ",
      previewer = "builtin",
      fn_transform = function(x)
        if x:sub(1, 2) == "./" then
          x = x:sub(3)
        end
        return x
      end,
      actions = {
        ["default"] = function(selected)
          if not selected or #selected == 0 then
            return
          end
          local filename = selected[1]
          if filename:sub(1, 2) == "./" then
            filename = filename:sub(3)
          end
          vim.cmd("edit " .. vim.fn.fnameescape(directory .. filename))
        end,
      },
    }, opts or {})
  )
end

--- Picker: remote live_grep
function M.live_grep(opts)
  local fzf_lua = require "fzf-lua"
  local connections = require "remote-sshfs.connections"

  if not connections.is_connected() then
    vim.notify "You are not currently connected to a remote host."
    return
  end

  opts = opts or {}
  local mount_point = opts.mount_point or connections.get_current_mount_point()
  local host, directory = search.scope(connections.get_current_host(), mount_point, opts)

  fzf_lua.fzf_live(
    function(input)
      local query = type(input) == "table" and input[1] or input
      if type(query) ~= "string" or query == "" then
        return "true"
      end
      return search.to_shell(search.live_grep(host, query, opts, "always"))
    end,
    vim.tbl_deep_extend("force", {
      prompt = "Remote Grep> ",
      previewer = "builtin",
      exec_empty_query = false,
      fn_transform = function(x)
        if x:sub(1, 2) == "./" then
          x = x:sub(3)
        end
        return x
      end,
      actions = {
        ["default"] = function(selected)
          if not selected or #selected == 0 then
            return
          end
          local line = fzf_lua.utils.strip_ansi_coloring(selected[1])
          local filename, lnum, col = line:match "^(.+):(%d+):(%d+):"
          if not filename then
            return
          end
          if filename:sub(1, 2) == "./" then
            filename = filename:sub(3)
          end
          vim.cmd("edit " .. vim.fn.fnameescape(directory .. filename))
          pcall(vim.api.nvim_win_set_cursor, 0, { tonumber(lnum), tonumber(col) - 1 })
          vim.cmd "normal! zz"
        end,
      },
    }, opts or {})
  )
end

return M
