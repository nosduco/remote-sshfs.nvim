local M = {}

function M.check()
  local health = vim.health or require "vim.health"
  health.start "remote-sshfs"

  -- Check for sshfs binary
  local utils = require "remote-sshfs.utils"
  if utils.find_sshfs() then
    health.ok "sshfs executable found"
  else
    health.error "'sshfs' not found. Please install sshfs (e.g. 'brew install sshfs' or 'sudo apt install sshfs')."
  end

  if utils.is_windows then
    return
  end

  -- Check for unmount capability
  local unmount_tool = vim.tbl_filter(function(tool)
    return vim.fn.executable(tool) == 1
  end, { "fusermount", "fusermount3", "umount" })[1]
  if unmount_tool then
    health.ok("Unmount tool found: " .. unmount_tool)
  else
    health.warn "None of fusermount, fusermount3 or umount found. Unmounting may fail."
  end
end

return M
