local connections = require "remote-sshfs.connections"
local utils = require "remote-sshfs.utils"

describe("on windows", function()
  local original = { path = vim.env.PATH, notify = vim.notify, cwd = vim.fn.getcwd(), is_windows = utils.is_windows }
  local root

  local function add_command(name, body)
    local path = root .. "/bin/" .. name
    vim.fn.writefile({ "#!/bin/sh", body }, path)
    vim.fn.setfperm(path, "rwxr-xr-x")
  end

  before_each(function()
    root = vim.fn.tempname()
    vim.fn.mkdir(root .. "/bin", "p")
    vim.fn.mkdir(root .. "/mnt", "p")
    vim.notify = function() end
    utils.is_windows = true
  end)

  after_each(function()
    pcall(connections.unmount_host)
    vim.cmd.cd(original.cwd)
    utils.is_windows = original.is_windows
    vim.env.PATH = original.path
    vim.notify = original.notify
    vim.fn.delete(root, "rf")
  end)

  it("finds the directory inside the mount", function()
    assert.are.equal("src/my app", utils.relative_path("/mnt/box/", "/mnt\\box\\src\\my app"))
    assert.are.equal("", utils.relative_path("/mnt\\box/", "/mnt\\box"))
    assert.is_nil(utils.relative_path("/mnt/box/", "/mnt\\box-old\\src"))
  end)

  it("leaves creating the mount directory to sshfs", function()
    local ready = 0
    local function setup(directory)
      utils.setup_mount_dir(directory, function()
        ready = ready + 1
      end)
      return vim.fn.isdirectory(directory)
    end
    vim.fn.mkdir(root .. "/mnt/empty")
    vim.fn.mkdir(root .. "/mnt/used/file", "p")
    assert.are.equal(0, setup(root .. "/mnt/box"))
    assert.are.equal(0, setup(root .. "/mnt/empty"))
    assert.are.equal(1, setup(root .. "/mnt/used"))
    assert.are.equal(3, ready)
  end)

  it("reads the settings that ssh prints", function()
    add_command("ssh", [[printf 'hostname box.example\r\nport 2222\r\n']])
    vim.env.PATH = root .. "/bin"
    vim.fn.writefile({ "Host box" }, root .. "/config")
    local host = utils.parse_hosts_from_configs({ root .. "/config" }).box
    assert.are.same({ "box.example", "2222" }, { host.HostName, host.Port })
  end)

  it("starts sshfs with its own ssh and access for the user", function()
    add_command("ssh-keygen", '[ "$1" = -lf ] && echo "256 SHA256:fingerprint"')
    add_command("ssh", "exit 0")
    add_command("ssh-keyscan", [[printf 'box ssh-ed25519 key\r\n']])
    add_command("sshfs", ('echo "$PATH" > %s/path; for arg; do echo "$arg"; done > %s/args'):format(root, root))
    vim.env.PATH = root .. "/bin"
    require("remote-sshfs").setup {
      connections = { ssh_configs = {}, ssh_known_hosts = root .. "/known_hosts", sshfs_args = { "-o umask=022" } },
      mounts = { base_dir = root .. "/mnt\\" },
      ui = { confirm = { connect = false } },
    }
    local original_input = vim.ui.input
    vim.ui.input = function(_, callback)
      callback "y"
    end
    connections.connect { Name = "box" }
    vim.wait(3000, function()
      return vim.fn.getfsize(root .. "/args") > 0
    end)
    vim.ui.input = original_input
    local args = vim.fn.readfile(root .. "/args")
    assert.are.equal(root .. "/mnt/box", args[#args])
    local options = table.concat(args, " ")
    assert.is_truthy(options:match "%-o idmap=user,uid=%-1,gid=%-1,umask=000,create_umask=000 .*%-o umask=022 ")
    assert.are.equal(root .. "/bin;" .. root .. "/bin", vim.fn.readfile(root .. "/path")[1])
    assert.are.same({ "box ssh-ed25519 key" }, vim.fn.readfile(root .. "/known_hosts"))
  end)
end)
