local connections = require "remote-sshfs.connections"
local utils = require "remote-sshfs.utils"

local label = "%{v:lua.require'remote-sshfs.statusline'.status()}"

local M = {}

local function is_remote(buf)
  local directory = require("oil").get_current_dir(buf)
  local mount_point = connections.get_current_mount_point()
  return directory and mount_point and connections.is_connected() and utils.relative_path(mount_point, directory)
end

M.attach_winbar = function(opts)
  if vim.fn.exists "+winbar" == 0 then
    return
  end
  local winbar = "%#" .. (opts and opts.hl or "DiagnosticHint") .. "#" .. label .. "%*"
  local function update(args)
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(args.buf) then
        return
      end
      local value = is_remote(args.buf) and winbar or ""
      for _, win in ipairs(vim.fn.win_findbuf(args.buf)) do
        local current = vim.api.nvim_get_option_value("winbar", { scope = "local", win = win })
        if value ~= "" or current:find(label, 1, true) then
          vim.api.nvim_set_option_value("winbar", value, { scope = "local", win = win })
        end
      end
    end)
  end
  local group = vim.api.nvim_create_augroup("RemoteSSHFSOilWinbar", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter" }, { group = group, pattern = "oil://*", callback = update })
  vim.api.nvim_create_autocmd("FileType", { group = group, pattern = "oil", callback = update })
end

return M
