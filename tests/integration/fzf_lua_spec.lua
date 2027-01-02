describe("fzf-lua live grep", function()
  local connections = require "remote-sshfs.connections"
  local search = require "remote-sshfs.search"
  local names = { "is_connected", "get_current_host", "get_current_mount_point" }
  local original = {}
  local get_command

  before_each(function()
    for _, name in ipairs(names) do
      original[name] = connections[name]
    end
    connections.is_connected = function()
      return true
    end
    connections.get_current_host = function()
      return { Name = "box" }
    end
    connections.get_current_mount_point = function()
      return "/mnt/box/"
    end
    package.loaded["fzf-lua"] = {
      fzf_live = function(contents)
        get_command = contents
      end,
    }
    require("remote-sshfs.pickers.fzf-lua").live_grep {}
  end)

  after_each(function()
    package.loaded["fzf-lua"] = nil
    for _, name in ipairs(names) do
      connections[name] = original[name]
    end
  end)

  local function expected(query)
    return search.to_shell(search.live_grep({ Name = "box" }, query, {}, "always"))
  end

  it("accepts the query as text", function()
    assert.are.equal(expected "hello world", get_command "hello world")
    assert.are.equal("true", get_command "")
  end)

  it("accepts the query as a list", function()
    assert.are.equal(expected "hello world", get_command { "hello world" })
    assert.are.equal("true", get_command { "" })
    assert.are.equal("true", get_command {})
  end)
end)
