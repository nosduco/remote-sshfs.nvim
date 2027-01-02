local log = require "remote-sshfs.log"

describe("log", function()
  local original = { path = log.path, types = log.types }

  before_each(function()
    log.path = vim.fn.tempname()
    log.types = { sshfs = true }
  end)

  after_each(function()
    os.remove(log.path)
    log.path, log.types = original.path, original.types
  end)

  local function logged()
    return vim.tbl_map(function(line)
      return (line:gsub("^%[[^%]]+%] ", ""))
    end, vim.fn.readfile(log.path))
  end

  it("writes text that contains a percent sign", function()
    log.line("sshfs", "disk 100% full")
    log.line("sshfs", "%s and %d")
    assert.are.same({ "[sshfs] disk 100% full", "[sshfs] %s and %d" }, logged())
  end)

  it("fills in the values that are passed", function()
    log.line("sshfs", "%s is %d%% full", "disk", 90)
    assert.are.same({ "[sshfs] disk is 90% full" }, logged())
  end)

  it("keeps the default output open", function()
    local output = io.output()
    log.line("sshfs", "text")
    local changed = io.output() ~= output
    io.output(output)
    assert.is_false(changed)
  end)

  it("writes nothing for a type that is not enabled", function()
    log.line("util", "text")
    assert.are.equal(0, vim.fn.filereadable(log.path))
  end)
end)
