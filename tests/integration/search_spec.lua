local search = require "remote-sshfs.search"

describe("remote search", function()
  local original_path = vim.env.PATH
  local root
  local host = { Name = "box" }

  local function add_command(name, body)
    local path = root .. "/bin/" .. name
    vim.fn.writefile({ "#!/bin/sh", body }, path)
    vim.fn.setfperm(path, "rwxr-xr-x")
  end

  local function run(command)
    return vim.fn.systemlist(command)
  end

  before_each(function()
    root = vim.fn.tempname()
    vim.fn.mkdir(root .. "/bin", "p")
    vim.fn.mkdir(root .. "/home", "p")
    vim.env.PATH = root .. "/bin"
    add_command("ssh", ('[ "$1" = -C ] && shift; shift; cd %s/home && eval "$*"'):format(root))
    add_command("which", ("[ -f %s/bin/$1 ]"):format(root))
    for _, name in ipairs { "rg", "fd" } do
      add_command(name, ('echo "%s in ${PWD##*/}"; for arg; do echo "$arg"; done'):format(name))
    end
    search.clear_cache()
  end)

  after_each(function()
    vim.env.PATH = original_path
    vim.fn.delete(root, "rf")
  end)

  it("lists files with ripgrep", function()
    assert.are.same({ "rg in home", "--files", "--color", "never" }, run(search.find_files(host, {})))
  end)

  it("lists files with fd when ripgrep is missing", function()
    vim.fn.delete(root .. "/bin/rg")
    assert.are.same({ "fd in home", "--type", "f", "--color", "never" }, run(search.find_files(host, {})))
  end)

  it("returns nothing when the host has no search command", function()
    vim.fn.delete(root .. "/bin/rg")
    vim.fn.delete(root .. "/bin/fd")
    assert.is_nil(search.find_files(host, {}))
  end)

  it("applies the file options to ripgrep", function()
    local opts = { hidden = true, no_ignore = true, follow = true, search_dirs = { "src" } }
    assert.are.same(
      { "rg in home", "--files", "--color", "never", "--hidden", "--no-ignore", "-L", "src" },
      run(search.find_files(host, opts))
    )
  end)

  it("does not carry file options over to the next search", function()
    search.find_files(host, { hidden = true })
    assert.are.same({ "rg in home", "--files", "--color", "never" }, run(search.find_files(host, {})))
  end)

  it("uses a custom find command as it is", function()
    local command = { "ssh", "box", "fd", "--type", "d" }
    assert.are.same({ "ssh", "box", "fd", "--type", "d", "--hidden" }, search.find_files(host, {
      hidden = true,
      find_command = function()
        return command
      end,
    }))
    assert.are.same({ "ssh", "box", "fd", "--type", "d" }, command)
  end)

  it("greps only the requested directories", function()
    local result = run(search.live_grep(host, "needle", { search_dirs = { "src", "doc" } }))
    assert.are.same({ "--", "needle", "src", "doc" }, vim.list_slice(result, #result - 3))
  end)

  it("does not change the grep options between searches", function()
    local opts = { additional_args = { "--hidden" }, type_filter = "lua" }
    search.live_grep(host, "one", opts)
    search.live_grep(host, "two", opts)
    assert.are.same({ additional_args = { "--hidden" }, type_filter = "lua" }, opts)
    assert.are.same({ "--hidden", "--type=lua" }, search.grep_options(opts))
  end)
end)
