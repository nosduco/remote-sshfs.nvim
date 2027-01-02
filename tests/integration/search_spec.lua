local search = require "remote-sshfs.search"

describe("remote search", function()
  local original_path = vim.env.PATH
  local original_shell = vim.o.shell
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
    vim.o.shell = "/bin/sh"
    root = vim.fn.tempname()
    vim.fn.mkdir(root .. "/bin", "p")
    vim.fn.mkdir(root .. "/home", "p")
    vim.env.PATH = root .. "/bin"
    local options = 'PORT=22; while [ $# -gt 1 ]; do [ "$1" = -p ] && PORT=$2; shift; done; export PORT; '
    add_command("ssh", (options .. 'cd %s/home && eval "$1"'):format(root))
    add_command("which", ('[ "$1 $PORT" != "rg 2200" ] && [ -f %s/bin/$1 ]'):format(root))
    for _, name in ipairs { "rg", "fd" } do
      add_command(name, ('echo "%s in ${PWD##*/}"; for arg; do echo "$arg"; done'):format(name))
    end
    search.clear_cache()
  end)

  after_each(function()
    vim.env.PATH = original_path
    vim.o.shell = original_shell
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

  it("sends the search text as a single argument", function()
    for _, text in ipairs { "hello world", "it's $HOME", 'a "b" `c` $(d) \\d+', "x; touch pwned", "* ~ # | & <>" } do
      local result = run(search.live_grep(host, text, {}))
      assert.are.same({ "--", text, "." }, vim.list_slice(result, #result - 2))
    end
    assert.is_nil(vim.loop.fs_stat(root .. "/home/pwned"))
  end)

  it("sends file options as single arguments", function()
    local result = run(search.find_files(host, { search_file = "my file", search_dirs = { "a dir" } }))
    assert.are.same({ "-g", "*my file*", "a dir" }, vim.list_slice(result, #result - 2))
  end)

  it("keeps its arguments when it runs through a shell", function()
    local text = "it's; $HOME"
    local result = run(search.to_shell(search.live_grep(host, text, {})))
    assert.are.same({ "--", text, "." }, vim.list_slice(result, #result - 2))
  end)

  it("leaves the wildcard of the where command unquoted", function()
    vim.fn.delete(root .. "/bin/rg")
    vim.fn.delete(root .. "/bin/fd")
    add_command("where", "exit 0")
    assert.are.equal("where /r . *", search.find_files(host, {})[4])
  end)

  it("searches the mounted folder when the host has a path", function()
    for _, path in ipairs { "projects", root .. "/home/my projects", "it's" } do
      vim.fn.mkdir(vim.startswith(path, "/") and path or root .. "/home/" .. path, "p")
      local mounted = { Name = "box", Path = path }
      local expected = "rg in " .. vim.fn.fnamemodify(path, ":t")
      assert.are.equal(expected, run(search.find_files(mounted, {}))[1])
      assert.are.equal(expected, run(search.live_grep(mounted, "needle", {}))[1])
    end
  end)

  it("does not search elsewhere when the mounted folder is missing", function()
    vim.fn.system(search.find_files({ Name = "box", Path = "gone" }, {}))
    assert.are_not.equal(0, vim.v.shell_error)
  end)

  it("uses the user and port of the connection", function()
    local typed = { Name = "box", User = "me", Port = "2222" }
    local target = { "ssh", "-C", "-p", "2222", "me@box" }
    assert.are.same(target, vim.list_slice(search.find_files(typed, {}), 1, 5))
    assert.are.same(target, vim.list_slice(search.live_grep(typed, "needle", {}), 1, 5))
    assert.are.same({ "ssh", "-C", "box" }, vim.list_slice(search.find_files(host, {}), 1, 3))
  end)

  it("looks up the search command for each port", function()
    assert.are.equal("rg in home", run(search.find_files({ Name = "box", Port = "2222" }, {}))[1])
    assert.are.equal("fd in home", run(search.find_files({ Name = "box", Port = "2200" }, {}))[1])
  end)
end)
