local connections = require "remote-sshfs.connections"

describe("connections hosts", function()
  local original_systemlist = vim.fn.systemlist
  local config_path, calls

  before_each(function()
    calls = 0
    config_path = vim.fn.tempname()
    vim.fn.writefile({ "Host alpha", "  User one", "Host beta" }, config_path)
    vim.fn.systemlist = function()
      calls = calls + 1
      return {}
    end
    connections.setup {
      connections = { ssh_configs = { config_path }, ssh_known_hosts = "", sshfs_args = {} },
      mounts = { base_dir = vim.fn.tempname() .. "/" },
    }
  end)

  after_each(function()
    vim.fn.systemlist = original_systemlist
    os.remove(config_path)
  end)

  it("does not ask ssh in setup", function()
    assert.are.equal(0, calls)
  end)

  it("reads the hosts once, on first use", function()
    assert.are.equal("one", connections.list_hosts().alpha.User)
    assert.is_not_nil(connections.list_hosts().beta)
    assert.are.equal(vim.fn.executable "ssh" == 1 and 2 or 0, calls)
  end)

  it("reads the hosts again after a reload", function()
    connections.list_hosts()
    vim.fn.writefile({ "Host gamma" }, config_path)
    connections.reload()
    assert.is_not_nil(connections.list_hosts().gamma)
  end)
end)

describe("connections mount", function()
  local original_path = vim.env.PATH
  local original_notify = vim.notify
  local original_cwd = vim.fn.getcwd()
  local sleep = vim.fn.exepath "sleep"
  local root

  local function add_command(name, body)
    local path = root .. "/bin/" .. name
    vim.fn.writefile({ "#!/bin/sh", body }, path)
    vim.fn.setfperm(path, "rwxr-xr-x")
  end

  local function calls()
    local path = root .. "/calls"
    return vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}
  end

  before_each(function()
    root = vim.fn.tempname()
    vim.fn.mkdir(root .. "/bin", "p")
    vim.fn.mkdir(root .. "/mnt", "p")
    vim.env.PATH = root .. "/bin"
    vim.notify = function() end
    add_command("sshfs", "exec " .. sleep .. " 30")
    add_command("ssh-keygen", "echo found")
    require("remote-sshfs").setup {
      connections = { ssh_configs = {}, ssh_known_hosts = root .. "/known_hosts", sshfs_args = {} },
      mounts = { base_dir = root .. "/mnt/" },
      ui = { confirm = { connect = false } },
    }
  end)

  after_each(function()
    pcall(connections.unmount_host)
    vim.cmd.cd(original_cwd)
    vim.env.PATH = original_path
    vim.notify = original_notify
    vim.fn.delete(root, "rf")
  end)

  it("disconnects with fusermount3 when fusermount is missing", function()
    add_command("fusermount3", 'echo "fusermount3 $*" >> ' .. root .. "/calls")
    connections.connect { Name = "box" }
    assert.is_true(connections.is_connected())
    connections.unmount_host()
    assert.are.same({ "fusermount3 -u " .. root .. "/mnt/box" }, calls())
    assert.is_false(connections.is_connected())
  end)

  it("disconnects with umount when no fusermount is installed", function()
    add_command("umount", 'echo "umount $*" >> ' .. root .. "/calls")
    connections.connect { Name = "box" }
    connections.unmount_host()
    assert.are.same({ "umount " .. root .. "/mnt/box" }, calls())
    assert.is_false(connections.is_connected())
  end)

  it("falls back to umount when fusermount fails", function()
    add_command("fusermount", "exit 1")
    add_command("umount", 'echo "umount $*" >> ' .. root .. "/calls")
    connections.connect { Name = "box" }
    connections.unmount_host()
    assert.are.same({ "umount " .. root .. "/mnt/box" }, calls())
  end)
end)
