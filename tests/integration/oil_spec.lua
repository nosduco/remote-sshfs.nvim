describe("oil winbar", function()
  local connections = require "remote-sshfs.connections"
  local adapter = require "remote-sshfs.filebrowser.oil"
  local names = { "is_connected", "get_current_host", "get_current_mount_point" }
  local original = {}
  local connected

  local function open(name, filetype)
    vim.cmd("edit " .. vim.fn.fnameescape(name))
    vim.bo.filetype = filetype or ""
    vim.wait(20)
  end

  local function shown()
    return vim.api.nvim_eval_statusline(vim.wo.winbar, { use_winbar = true }).str
  end

  before_each(function()
    for _, name in ipairs(names) do
      original[name] = connections[name]
    end
    connected = true
    connections.is_connected = function()
      return connected
    end
    connections.get_current_host = function()
      return connected and { Name = "my%box" } or nil
    end
    connections.get_current_mount_point = function()
      return connected and "/mnt/box/" or nil
    end
    package.loaded["oil"] = {
      get_current_dir = function(buf)
        return vim.api.nvim_buf_get_name(buf):match "^oil://(.*)"
      end,
    }
    adapter.attach_winbar()
  end)

  after_each(function()
    vim.cmd "silent! %bwipeout!"
    vim.api.nvim_del_augroup_by_name "RemoteSSHFSOilWinbar"
    package.loaded["oil"] = nil
    vim.go.winbar = ""
    for _, name in ipairs(names) do
      connections[name] = original[name]
    end
  end)

  it("shows the host in directories of the mount", function()
    for _, directory in ipairs { "/mnt/box/", "/mnt/box/my src/" } do
      open("oil://" .. directory, "oil")
      assert.is_truthy(shown():find("my%box", 1, true))
    end
  end)

  it("stays hidden everywhere else", function()
    open("oil:///mnt/box/", "oil")
    open("oil:///mnt/box-old/", "oil")
    assert.are.equal("", vim.wo.winbar)
    open "/mnt/box/file"
    assert.are.equal("", vim.wo.winbar)
  end)

  it("disappears after disconnecting", function()
    open("oil:///mnt/box/", "oil")
    connected = false
    assert.are.equal("", shown())
    open("oil:///home/", "oil")
    open("oil:///mnt/box/", "oil")
    assert.are.equal("", vim.wo.winbar)
  end)

  it("keeps the winbar of the user", function()
    vim.go.winbar = "mine"
    open("oil:///home/", "oil")
    assert.are.equal("mine", shown())
    open("oil:///mnt/box/", "oil")
    assert.is_truthy(shown():find("my%box", 1, true))
    connected = false
    open "/mnt/box/file"
    open("oil:///mnt/box/", "oil")
    assert.are.equal("mine", shown())
  end)

  it("uses the requested highlight", function()
    adapter.attach_winbar { hl = "WarningMsg" }
    open("oil:///mnt/box/", "oil")
    local result = vim.api.nvim_eval_statusline(vim.wo.winbar, { use_winbar = true, highlights = true })
    assert.are.equal("WarningMsg", result.highlights[1].group)
  end)
end)
