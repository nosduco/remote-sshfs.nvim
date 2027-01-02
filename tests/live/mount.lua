local root = vim.env.LIVE_ROOT
local connections = require "remote-sshfs.connections"
local search = require "remote-sshfs.search"
local utils = require "remote-sshfs.utils"
local messages, connected = {}, 0

local function check(name, actual, expected)
  if not vim.deep_equal(actual, expected) then
    local values = { name, vim.inspect(actual), vim.inspect(expected), table.concat(messages, "\n") }
    io.stderr:write(("FAILED %s\ngot: %s\nexpected: %s\nmessages:\n%s\n"):format(unpack(values)))
    vim.cmd "cquit! 1"
  end
  io.stdout:write("ok " .. name .. "\n")
end

vim.notify = function(message)
  table.insert(messages, message)
end
require("remote-sshfs").setup {
  connections = { ssh_configs = { root .. "/config" }, ssh_known_hosts = root .. "/known_hosts" },
  mounts = { base_dir = root .. "/mnt/" },
  ui = { confirm = { connect = false } },
}
require("remote-sshfs").callback.on_connect_success:set(function()
  connected = connected + 1
end)

local start = vim.fn.getcwd()
local mount = root .. "/mnt/box/"
for attempt = 1, 2 do
  local name = "file" .. attempt .. ".txt"
  connections.connect(connections.list_hosts().box)
  vim.wait(20000, function()
    return connected == attempt
  end)
  check("connects", connected, attempt)
  check("enters the mount", utils.relative_path(mount, vim.fn.getcwd()), "")
  check("reads a file", vim.fn.readfile "file.txt", { "remote" })
  vim.cmd("edit " .. name)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "local" })
  vim.cmd "silent write"
  check("writes to the server", vim.fn.readfile(root .. "/remote/" .. name), { "local" })
  vim.cmd "bwipeout"
  if not utils.is_windows then
    vim.cmd.cd "src"
    local host = search.scope(connections.get_current_host(), connections.get_current_mount_point(), {})
    check("finds files", vim.fn.systemlist(search.find_files(host, {})), { "found.txt" })
    check("greps files", vim.fn.systemlist(search.live_grep(host, "needle", {})), { "./found.txt:1:1:needle" })
  end
  connections.unmount_host()
  check("disconnects", connections.is_connected(), false)
  check("returns to the previous directory", vim.fn.getcwd(), start)
  vim.wait(5000, function()
    return vim.fn.filereadable(mount .. "file.txt") == 0
  end)
  check("unmounts", vim.fn.filereadable(mount .. "file.txt"), 0)
end
vim.cmd "qall!"
