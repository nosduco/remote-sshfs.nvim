describe("telescope connect", function()
  local connections = require "remote-sshfs.connections"
  local original = { connect = connections.connect, list_hosts = connections.list_hosts }
  local modules = { "telescope", "telescope._extensions.remote-sshfs" }
  local selection, select, connected, closed

  local function stub(name, module)
    table.insert(modules, name)
    package.loaded[name] = module
  end

  before_each(function()
    connected, closed = {}, false
    connections.list_hosts = function()
      return { box = { Name = "box" } }
    end
    connections.connect = function(host)
      table.insert(connected, host["Name"])
    end
    stub("telescope", {
      register_extension = function(extension)
        return extension
      end,
    })
    stub("telescope.sorters", { get_fzy_sorter = function() end })
    stub("telescope.finders", { new_table = function() end })
    stub("telescope.previewers", { new_buffer_previewer = function() end })
    stub("telescope.actions.state", {
      get_selected_entry = function()
        return selection
      end,
    })
    stub("telescope.actions", {
      close = function()
        closed = true
      end,
      select_default = {
        replace = function(_, action)
          select = action
        end,
      },
    })
    stub("telescope.pickers", {
      new = function(_, picker)
        picker.attach_mappings(1)
        return { find = function() end }
      end,
    })
    require("telescope._extensions.remote-sshfs").exports.connect {}
  end)

  after_each(function()
    connections.connect, connections.list_hosts = original.connect, original.list_hosts
    for _, name in ipairs(modules) do
      package.loaded[name] = nil
    end
  end)

  it("connects to the selected host", function()
    selection = { "box" }
    select()
    assert.are.same({ "box" }, connected)
    assert.is_true(closed)
  end)

  it("stays open when no host matches", function()
    selection = nil
    select()
    assert.are.same({}, connected)
    assert.is_false(closed)
  end)
end)
