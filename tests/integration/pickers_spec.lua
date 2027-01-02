require "remote-sshfs"

describe("remote pickers", function()
  local connections = require "remote-sshfs.connections"
  local search = require "remote-sshfs.search"
  local names = { "is_connected", "get_current_host", "get_current_mount_point" }
  local modules = { "telescope._extensions.remote-sshfs" }
  local original = { directory = vim.fn.getcwd(), find_files = search.find_files }
  local host = { Name = "box", Path = "/srv" }
  local scoped = { Name = "box", Path = "/srv/src" }
  local root, mount, captured

  local function stub(name, module)
    table.insert(modules, name)
    package.loaded[name] = module
  end

  before_each(function()
    root = vim.loop.fs_realpath(vim.fn.fnamemodify(vim.fn.tempname(), ":h")) .. "/pickers"
    mount = root .. "/box/"
    vim.fn.mkdir(mount .. "src", "p")
    for _, name in ipairs(names) do
      original[name] = connections[name]
    end
    connections.is_connected = function()
      return true
    end
    connections.get_current_host = function()
      return host
    end
    connections.get_current_mount_point = function()
      return mount
    end
    search.find_files = function(target)
      return { "find", target["Path"] }
    end
  end)

  after_each(function()
    vim.cmd "silent! %bwipeout!"
    vim.api.nvim_set_current_dir(original.directory)
    vim.fn.delete(root, "rf")
    search.find_files = original.find_files
    for _, name in ipairs(names) do
      connections[name] = original[name]
    end
    for _, name in ipairs(modules) do
      package.loaded[name] = nil
    end
  end)

  it("search the current directory with fzf-lua", function()
    local function capture(contents, opts)
      captured = { contents = contents, open = opts.actions.default }
    end
    local utils = {
      strip_ansi_coloring = function(line)
        return line
      end,
    }
    stub("fzf-lua", { fzf_exec = capture, fzf_live = capture, utils = utils })
    local picker = require "remote-sshfs.pickers.fzf-lua"
    vim.api.nvim_set_current_dir(mount .. "src")
    picker.find_files()
    assert.are.equal("find /srv/src", captured.contents)
    captured.open { "./a.txt" }
    assert.are.equal(mount .. "src/a.txt", vim.api.nvim_buf_get_name(0))
    picker.live_grep()
    assert.are.equal(search.to_shell(search.live_grep(scoped, "needle", {}, "always")), captured.contents "needle")
    captured.open { "./b.txt:1:1:needle" }
    assert.are.equal(mount .. "src/b.txt", vim.api.nvim_buf_get_name(0))
  end)

  it("search the current directory with snacks", function()
    stub("snacks", {
      picker = {
        pick = function(opts)
          captured = opts
        end,
      },
    })
    stub("snacks.picker.source.proc", {
      proc = function(opts)
        return opts
      end,
    })
    local picker = require "remote-sshfs.pickers.snacks"
    vim.api.nvim_set_current_dir(mount .. "src")
    picker.find_files()
    local job = captured.finder()
    assert.are.same({ "/srv/src" }, job.args)
    assert.are.equal(mount .. "src/a.txt", job.transform({ text = "./a.txt" }).file)
    picker.live_grep()
    job = captured.finder(nil, { filter = { search = "needle" } })
    assert.are.same(vim.list_slice(search.live_grep(scoped, "needle", {}), 2), job.args)
    assert.are.equal(mount .. "src/b.txt", job.transform({ text = "./b.txt:1:1:needle" }).file)
  end)

  it("search the current directory with telescope", function()
    local nothing = function() end
    stub("telescope", {
      register_extension = function(extension)
        return extension
      end,
    })
    stub("telescope.actions", {})
    stub("telescope.actions.state", {})
    stub("telescope.from_entry", { path = nothing })
    stub("telescope.make_entry", { gen_from_file = nothing, gen_from_vimgrep = nothing })
    stub("telescope.config", { values = { file_sorter = nothing } })
    stub("telescope.sorters", { highlighter_only = nothing })
    stub("telescope.previewers", {
      new_buffer_previewer = function(opts)
        return opts
      end,
    })
    stub("telescope.finders", {
      new_oneshot_job = function(command)
        return command
      end,
      new_job = function(get_command)
        return get_command "needle"
      end,
    })
    stub("telescope.pickers", {
      new = function(opts, picker)
        captured = { opts = opts, picker = picker }
        return { find = nothing }
      end,
    })
    local picker = require("telescope._extensions.remote-sshfs").exports
    vim.api.nvim_set_current_dir(mount .. "src")
    local opts = {}
    local commands = { find_files = { "find", "/srv/src" }, live_grep = search.live_grep(scoped, "needle", {}) }
    for name, command in pairs(commands) do
      picker[name](opts)
      local entry = { filename = "a.txt" }
      captured.picker.previewer.define_preview({ state = {} }, entry)
      assert.are.same(command, captured.picker.finder)
      assert.are.equal(mount .. "src", captured.opts.cwd)
      assert.are.equal(mount .. "src/a.txt", entry.path)
    end
    assert.are.same({}, opts)
  end)
end)
