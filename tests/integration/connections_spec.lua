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
