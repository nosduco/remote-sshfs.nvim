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
  local sleep, ln = vim.fn.exepath "sleep", vim.fn.exepath "ln"
  local rm = vim.fn.fnamemodify(sleep, ":h") .. "/rm"
  local original_timeout = connections.mount_timeout
  local root, connected

  local function add_command(name, body)
    local path = root .. "/bin/" .. name
    vim.fn.writefile({ "#!/bin/sh", body }, path)
    vim.fn.setfperm(path, "rwxr-xr-x")
  end

  local function calls()
    local path = root .. "/calls"
    return vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}
  end

  local function link_mount_dir(target)
    vim.fn.system { ln, "-sfn", target, root .. "/mnt/box" }
  end

  local function mounting(before, after)
    link_mount_dir(root .. "/bin")
    add_command("sshfs", ("%s%s -sfn /dev %s/mnt/box; %s"):format(before, ln, root, after))
  end

  before_each(function()
    root = vim.fn.tempname()
    connected = 0
    vim.fn.mkdir(root .. "/bin", "p")
    vim.fn.mkdir(root .. "/mnt", "p")
    vim.env.PATH = root .. "/bin"
    vim.notify = function() end
    connections.mount_timeout = 0
    add_command("sshfs", "exec " .. sleep .. " 30")
    add_command("ssh-keygen", "echo found")
    require("remote-sshfs").setup {
      connections = { ssh_configs = {}, ssh_known_hosts = root .. "/known_hosts", sshfs_args = {} },
      mounts = { base_dir = root .. "/mnt/" },
      ui = { confirm = { connect = false } },
    }
    require("remote-sshfs").callback.on_connect_success:set(function()
      connected = connected + 1
    end)
  end)

  after_each(function()
    pcall(connections.unmount_host)
    vim.cmd.cd(original_cwd)
    vim.env.PATH = original_path
    vim.notify = original_notify
    connections.mount_timeout = original_timeout
    vim.fn.delete(root, "rf")
  end)

  it("disconnects with fusermount3 when fusermount is missing", function()
    add_command("fusermount3", 'echo "fusermount3 $*" >> ' .. root .. "/calls")
    add_command("sshfs", "echo Authenticated to box; exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(3000, connections.is_connected)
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

  it("changes directory when sshfs mounts without printing anything", function()
    mounting("", "exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(3000, function()
      return connected > 0
    end)
    assert.are.equal(1, connected)
    assert.are.equal("/dev", vim.fn.getcwd())
  end)

  it("reports a connection once when sshfs also prints Authenticated", function()
    mounting("echo Authenticated to box; ", "exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(1000, function()
      return connected > 1
    end)
    assert.are.equal(1, connected)
  end)

  it("waits for the mount after the login", function()
    connections.mount_timeout = 5000
    mounting(("echo Authenticated to box; %s 0.5; "):format(sleep), "exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(3000, function()
      return connected > 0
    end)
    assert.are.equal(1, connected)
    assert.are.equal("/dev", vim.fn.getcwd())
  end)

  it("stops waiting for a mount that it can not see", function()
    connections.mount_timeout = 400
    add_command("sshfs", "echo Authenticated to box; exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(200)
    assert.are.equal(0, connected)
    vim.wait(2000, function()
      return connected > 0
    end)
    assert.are.equal(1, connected)
  end)

  it("does not report a connection before the mount is ready", function()
    connections.connect { Name = "box" }
    vim.wait(1000, function()
      return connected > 0
    end)
    assert.are.equal(0, connected)
    assert.is_false(connections.is_connected())
    assert.are.equal(original_cwd, vim.fn.getcwd())
  end)

  it("is connected when the connection is reported", function()
    local reported
    require("remote-sshfs").callback.on_connect_success:set(function(host)
      reported = { connections.is_connected(), connections.get_current_host() == host }
    end)
    mounting("", "exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(3000, function()
      return reported ~= nil
    end)
    assert.are.same({ true, true }, reported)
  end)

  it("is not connected while it connects again", function()
    add_command("sshfs", "echo Authenticated to box; exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(3000, connections.is_connected)
    assert.is_true(connections.is_connected())
    add_command("sshfs", "exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(300)
    assert.is_false(connections.is_connected())
  end)

  it("does not mistake the mount of another session for a new connection", function()
    link_mount_dir "/dev"
    connections.connect { Name = "box" }
    vim.wait(1000, function()
      return connected > 0
    end)
    assert.are.equal(0, connected)
  end)

  it("does not mistake the previous mount for a new connection", function()
    local unmount = ("%s 0.5; %s -sfn %s/bin %s/mnt/box"):format(sleep, ln, root, root)
    mounting(("trap '%s; exit' TERM; "):format(unmount), ("echo > %s/ready; %s 30 & wait"):format(root, sleep))
    connections.connect { Name = "box" }
    vim.wait(3000, function()
      return connected > 0 and vim.fn.filereadable(root .. "/ready") == 1
    end)
    assert.are.equal(1, connected)
    add_command("sshfs", "exec " .. sleep .. " 30")
    connections.connect { Name = "box" }
    vim.wait(1500, function()
      return connected > 1
    end)
    assert.are.equal(1, connected)
  end)

  describe("output", function()
    local messages

    local function failures()
      return vim.tbl_filter(function(message)
        return vim.startswith(message, "Connection failed")
      end, messages)
    end

    local function connect()
      local expected = connected + 1
      connections.connect { Name = "box" }
      vim.wait(3000, function()
        return connected == expected and vim.fn.filereadable(root .. "/ready") == 1
      end)
      assert.are.equal(expected, connected)
    end

    before_each(function()
      messages = {}
      vim.notify = function(message)
        table.insert(messages, message)
      end
      local trap = "trap 'echo Killed by signal 15.; echo > %s/stopped; exit 1' TERM; echo Authenticated to box; "
      add_command("sshfs", (trap .. "echo > %s/ready; %s 30 & wait"):format(root, root, sleep))
    end)

    it("is not a failure after a disconnect", function()
      connect()
      connections.unmount_host()
      vim.wait(2000, function()
        return vim.fn.filereadable(root .. "/stopped") == 1
      end)
      vim.wait(200)
      assert.are.equal(1, vim.fn.filereadable(root .. "/stopped"))
      assert.are.same({}, failures())
    end)

    it("is not a failure after connecting again", function()
      connect()
      vim.fn.delete(root .. "/ready")
      connect()
      assert.are.equal(1, vim.fn.filereadable(root .. "/stopped"))
      assert.are.same({}, failures())
    end)

    it("is a failure when sshfs stops by itself", function()
      add_command("sshfs", "echo Permission denied; exit 1")
      connections.connect { Name = "box" }
      vim.wait(2000, function()
        return #failures() > 0
      end)
      assert.are.equal(1, #failures())
      assert.is_truthy(failures()[1]:find("Permission denied", 1, true))
    end)

    local function connect_with(body)
      add_command("sshfs", body)
      connections.connect { Name = "box" }
      vim.wait(1500, function()
        return #failures() > 0
      end)
    end

    it("is a failure when the reason arrives together with a read error", function()
      connect_with "printf 'Permission denied\\nread: Connection reset by peer\\n'; exit 1"
      assert.are.same({ "Connection failed: Permission denied" }, failures())
    end)

    it("is one failure with everything that was printed", function()
      connect_with(("echo Authorized users only; %s 0.2; echo Permission denied; exit 1"):format(sleep))
      assert.are.same({ "Connection failed: Authorized users only\nPermission denied" }, failures())
    end)

    it("is a failure when sshfs stops without printing anything", function()
      connect_with "exit 3"
      assert.are.same({ "Connection failed: sshfs exited with code 3" }, failures())
    end)

    it("is not a failure when the connection succeeds", function()
      local notice = "echo Warning: Permanently added box to the list of known hosts."
      connect_with(("%s; %s 0.2; echo Authenticated to box; exec %s 30"):format(notice, sleep, sleep))
      assert.are.equal(1, connected)
      assert.are.same({}, failures())
    end)

    it("is a failure when the connection drops later", function()
      connect_with(("echo Authenticated to box; %s 0.2; echo Timeout; exec %s 30"):format(sleep, sleep))
      assert.are.same({ "Connection failed: Timeout" }, failures())
    end)

    it("asks for the password when the request arrives together with a read error", function()
      local events = {}
      local data = { "ssh_askpass: exec: No such file", "read: Connection reset by peer", "" }
      require("remote-sshfs.handler").sshfs_wrapper(data, function(event)
        table.insert(events, event)
      end)
      assert.are.same({ "ask_pass" }, events)
    end)
  end)

  describe("directory", function()
    local start

    before_each(function()
      start = root .. "/start #1 %"
      vim.fn.mkdir(start)
      vim.cmd.cd(vim.fn.fnameescape(start))
      start = vim.fn.getcwd()
      local run = ("while [ ! -f %s/stop ]; do %s 0.1; done"):format(root, sleep)
      add_command("sshfs", "echo Authenticated to box; " .. run)
      connections.connect { Name = "box" }
      vim.wait(3000, function()
        return connected > 0
      end)
      assert.is_truthy(vim.endswith(vim.fn.getcwd(), "/mnt/box"))
    end)

    it("returns to the previous one after a disconnect", function()
      connections.unmount_host()
      assert.are.equal(start, vim.fn.getcwd())
    end)

    it("returns to the previous one from inside the mount", function()
      vim.fn.mkdir(root .. "/mnt/box/sub")
      vim.cmd.cd(root .. "/mnt/box/sub")
      connections.unmount_host()
      assert.are.equal(start, vim.fn.getcwd())
    end)

    it("returns to the previous one when sshfs dies", function()
      vim.fn.writefile({}, root .. "/stop")
      vim.wait(3000, function()
        return not connections.is_connected()
      end)
      assert.are.equal(start, vim.fn.getcwd())
    end)

    it("returns to the first one after connecting twice", function()
      connections.connect { Name = "box" }
      vim.wait(3000, function()
        return connected > 1
      end)
      connections.unmount_host()
      assert.are.equal(start, vim.fn.getcwd())
    end)

    it("falls back to home when the previous one is gone", function()
      vim.fn.delete(start, "d")
      connections.unmount_host()
      assert.are.equal(vim.loop.fs_realpath(vim.loop.os_homedir()), vim.fn.getcwd())
    end)

    it("stays the same when it is outside the mount", function()
      vim.cmd.cd(root .. "/bin")
      local outside = vim.fn.getcwd()
      connections.unmount_host()
      assert.are.equal(outside, vim.fn.getcwd())
    end)
  end)

  describe("background", function()
    before_each(function()
      require("remote-sshfs").config.mounts.unmount_on_exit = false
      add_command("sshfs", "exit 0")
      add_command("fusermount3", 'echo "fusermount3 $*" >> ' .. root .. "/calls")
      connections.connect { Name = "box" }
      vim.wait(1000, function()
        return connected > 0
      end)
      vim.wait(100)
    end)

    it("stays connected after sshfs detaches", function()
      assert.are.equal(1, connected)
      assert.is_true(connections.is_connected())
      assert.is_truthy(vim.endswith(vim.fn.getcwd(), "/mnt/box"))
    end)

    it("unmounts on disconnect", function()
      connections.unmount_host()
      assert.are.same({ "fusermount3 -u " .. root .. "/mnt/box" }, calls())
      assert.is_false(connections.is_connected())
      assert.are.equal(original_cwd, vim.fn.getcwd())
    end)

    it("stays connected when the unmount fails", function()
      local message
      vim.notify = function(text, level)
        message = level == vim.log.levels.ERROR and text or message
      end
      connections.unmount_host()
      vim.fn.delete(root .. "/mnt/box", "d")
      mounting("", "exit 0")
      connections.connect { Name = "box" }
      vim.wait(1000, function()
        return connected > 1
      end)
      vim.wait(100)
      add_command("fusermount3", "echo target is busy; exit 1")
      connections.unmount_host()
      assert.is_true(connections.is_connected())
      assert.is_truthy(message:find("target is busy", 1, true))
    end)

    it("disconnects when the mount is already gone", function()
      add_command("fusermount3", "exit 1")
      connections.unmount_host()
      assert.is_false(connections.is_connected())
    end)

    it("unmounts before connecting to the same host again", function()
      connections.connect { Name = "box" }
      assert.are.same({ "fusermount3 -u " .. root .. "/mnt/box" }, calls())
    end)

    it("keeps the mount when connecting to another host", function()
      connections.connect { Name = "other" }
      assert.are.same({}, calls())
    end)
  end)

  describe("mount folder", function()
    local handler = require "remote-sshfs.handler"
    local folder, used

    local function connect()
      local expected = connected + 1
      connections.connect { Name = "box" }
      vim.wait(3000, function()
        return connected == expected and vim.fn.filereadable(used) == 1
      end)
      vim.wait(100)
      assert.are.equal(expected, connected)
    end

    before_each(function()
      handler.clean_mount_folders = true
      folder = root .. "/mnt/box"
      used = folder .. "/used"
      local release = ("%s 0.3; %s %s"):format(sleep, rm, used)
      local run = "trap '%s; exit' TERM; echo > %s; echo Authenticated to box; %s 30 & wait"
      add_command("sshfs", run:format(release, used, sleep))
    end)

    it("is removed on disconnect", function()
      connect()
      connections.unmount_host()
      assert.are.equal(0, vim.fn.isdirectory(folder))
      assert.is_false(connections.is_connected())
    end)

    it("is created again for the next connection", function()
      connect()
      connections.unmount_host()
      connect()
      assert.are.equal(1, vim.fn.isdirectory(folder))
      assert.is_true(connections.is_connected())
    end)

    it("is removed on disconnect from a background mount", function()
      require("remote-sshfs").config.mounts.unmount_on_exit = false
      add_command("sshfs", "echo > " .. used)
      add_command("fusermount3", rm .. " " .. used)
      connect()
      connections.unmount_host()
      assert.are.equal(0, vim.fn.isdirectory(folder))
      assert.is_false(connections.is_connected())
    end)

    it("is kept when it has other files", function()
      connect()
      vim.fn.writefile({ "text" }, folder .. "/other")
      connections.unmount_host()
      assert.are.same({ "text" }, vim.fn.readfile(folder .. "/other"))
      assert.is_false(connections.is_connected())
    end)

    it("is kept by default", function()
      handler.clean_mount_folders = false
      connect()
      connections.unmount_host()
      vim.wait(600)
      assert.are.equal(1, vim.fn.isdirectory(folder))
    end)
  end)

  describe("host key", function()
    local original_input = vim.ui.input
    local answer

    before_each(function()
      answer = "y"
      vim.ui.input = function(_, callback)
        callback(answer)
      end
      add_command("sshfs", "echo Authenticated to box; exec " .. sleep .. " 30")
      add_command("ssh-keygen", '[ "$1" = -lf ] && echo "256 SHA256:fingerprint"')
      add_command("ssh", "exit 0")
    end)

    after_each(function()
      vim.ui.input = original_input
    end)

    local function connect()
      connections.connect { Name = "box" }
      vim.wait(1000, connections.is_connected)
    end

    local function known_hosts()
      local path = root .. "/known_hosts"
      return vim.fn.filereadable(path) == 1 and vim.fn.readfile(path) or {}
    end

    local function add_proxied_ssh(setting)
      local settings = ('case "$*" in *-G*) echo user me; echo "%s"; exit;; esac'):format(setting)
      local store = 'case "$arg" in UserKnownHostsFile=*) echo "box ssh-ed25519 KEY" > "${arg#*=}";; esac'
      add_command("ssh", ("%s; for arg; do %s; done; exit 255"):format(settings, store))
    end

    it("is read through ssh when the host is behind a ProxyJump", function()
      add_command("ssh-keyscan", "exit 1")
      add_proxied_ssh "proxyjump gateway"
      connect()
      assert.are.same({ "box ssh-ed25519 KEY" }, known_hosts())
      assert.is_true(connections.is_connected())
    end)

    it("is read through ssh when the host is behind a ProxyCommand", function()
      add_command("ssh-keyscan", "exit 1")
      add_proxied_ssh "proxycommand nc box 22"
      connect()
      assert.are.same({ "box ssh-ed25519 KEY" }, known_hosts())
      assert.is_true(connections.is_connected())
    end)

    it("is not stored when it is declined", function()
      answer = "n"
      add_proxied_ssh "proxyjump gateway"
      connect()
      assert.are.same({}, known_hosts())
      assert.is_false(connections.is_connected())
    end)

    it("is stored exactly as it was confirmed", function()
      local scanned = root .. "/scanned"
      local scan = "key=KEY; [ -f %s ] && key=OTHER; echo > %s; echo box ssh-ed25519 $key"
      add_command("ssh-keyscan", scan:format(scanned, scanned))
      connect()
      assert.are.same({ "box ssh-ed25519 KEY" }, known_hosts())
    end)

    describe("of a slow host", function()
      local function answer_scan(name)
        vim.fn.writefile({}, root .. "/answer-" .. name)
      end

      before_each(function()
        local wait = "i=0; while [ ! -f %s/answer-$1 ] && [ $i -lt 30 ]; do %s 0.1; i=$((i+1)); done"
        add_command("ssh-keyscan", (wait .. "; [ $i -lt 30 ] && echo $1 ssh-ed25519 KEY"):format(root, sleep))
      end)

      it("does not block the editor", function()
        connections.connect { Name = "box" }
        answer_scan "box"
        vim.wait(2000, connections.is_connected)
        assert.are.same({ "box ssh-ed25519 KEY" }, known_hosts())
        assert.is_true(connections.is_connected())
      end)

      it("is not read while the editor quits", function()
        local plugin = vim.api.nvim_get_runtime_file("lua/remote-sshfs/init.lua", false)[1]
        local script = ([[
          vim.opt.rtp:prepend %q
          require("remote-sshfs").setup {
            connections = { ssh_configs = {}, ssh_known_hosts = %q, sshfs_args = {} },
            mounts = { base_dir = %q },
            ui = { confirm = { connect = false } },
          }
          require("remote-sshfs.connections").connect { Name = "box" }
          vim.cmd "qa!"
        ]]):format(vim.fn.fnamemodify(plugin, ":p:h:h:h"), root .. "/known_hosts", root .. "/mnt/")
        vim.fn.writefile(vim.split(script, "\n"), root .. "/quit.lua")
        add_command("ssh", ("echo > %s/asked; exec %s 1"):format(root, sleep))
        add_command("ssh-keyscan", ("echo > %s/scanned"):format(root))
        local command = { vim.v.progpath, "--headless", "-u", "NONE", "-i", "NONE", "-c" }
        local output = vim.fn.system(vim.list_extend(command, { "luafile " .. root .. "/quit.lua" }))
        assert.are.equal(0, vim.v.shell_error, output)
        assert.is_truthy(output:find("Reading the host key", 1, true))
        assert.are.equal(0, vim.fn.filereadable(root .. "/scanned"))
      end)

      it("is ignored after a disconnect", function()
        connections.connect { Name = "box" }
        connections.unmount_host()
        answer_scan "box"
        vim.wait(600, connections.is_connected)
        assert.are.same({}, known_hosts())
        assert.is_false(connections.is_connected())
      end)

      it("is ignored after connecting to another host", function()
        connections.connect { Name = "box" }
        connections.connect { Name = "other" }
        answer_scan "other"
        vim.wait(2000, connections.is_connected)
        answer_scan "box"
        vim.wait(600, function()
          return #known_hosts() > 1
        end)
        assert.are.same({ "other ssh-ed25519 KEY" }, known_hosts())
        assert.are.equal("other", connections.get_current_host().Name)
      end)
    end)
  end)

  describe("command", function()
    local function connect(arguments)
      local config = root .. "/config"
      vim.fn.writefile({ "Host box", "  HostName box.example", "  Port 2222", "  User me", "  # Path=/srv" }, config)
      add_command("ssh", "exit 0")
      add_command("ssh-keygen", ('echo "$2" > %s/lookup; echo found'):format(root))
      add_command("sshfs", ('echo "$*" > %s/calls; exec %s 30'):format(root, sleep))
      require("remote-sshfs").setup {
        connections = { ssh_configs = { config }, ssh_known_hosts = root .. "/known_hosts", sshfs_args = {} },
        mounts = { base_dir = root .. "/mnt/" },
        ui = { confirm = { connect = false } },
      }
      vim.cmd("RemoteSSHFSConnect " .. arguments)
      vim.wait(2000, function()
        return #calls() > 0
      end, 20)
      return calls()[1]:match "%-p .*", vim.fn.readfile(root .. "/lookup")[1]
    end

    it("uses the ssh config of a typed host", function()
      local arguments, lookup = connect "box"
      assert.are.equal("-p 2222 me@box:/srv " .. root .. "/mnt/box", arguments)
      assert.are.equal("[box.example]:2222", lookup)
    end)

    it("prefers what was typed over the ssh config", function()
      local arguments = connect "you@box:/tmp -p 2200"
      assert.are.equal("-p 2200 you@box:/tmp " .. root .. "/mnt/box", arguments)
    end)

    it("does not change the ssh config of the host", function()
      connect "you@box:/tmp -p 2200"
      local host = connections.list_hosts().box
      assert.are.same({ "me", "2222", "/srv" }, { host["User"], host["Port"], host["Path"] })
    end)

    it("connects to a host that is not in the ssh config", function()
      local arguments, lookup = connect "you@other -p 2200"
      assert.are.equal("-p 2200 you@other: " .. root .. "/mnt/other", arguments)
      assert.are.equal("[other]:2200", lookup)
    end)
  end)
end)
