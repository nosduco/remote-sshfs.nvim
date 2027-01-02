local Path = require('plenary.path')
local utils = require('remote-sshfs.utils')
local assert = require('luassert')

describe('remote-sshfs.utils', function()
  describe('parse_host_from_command', function()
    it('parses user, host, path, port', function()
      local cmd = 'user@host:/path -p 2222'
      local h = utils.parse_host_from_command(cmd)
      assert.are.equal('host', h['Name'])
      assert.are.equal('user', h['User'])
      assert.are.equal('/path', h['Path'])
      assert.are.equal('2222', h['Port'])
    end)

    it('parses host:path without user', function()
      local cmd = 'host:/path'
      local h = utils.parse_host_from_command(cmd)
      assert.are.equal('host', h['Name'])
      assert.is_nil(h['User'])
      assert.are.equal('/path', h['Path'])
      assert.is_nil(h['Port'])
    end)

    it('parses host without path', function()
      local cmd = 'host'
      local h = utils.parse_host_from_command(cmd)
      assert.are.equal('host', h['Name'])
      assert.is_nil(h['User'])
      assert.is_nil(h['Path'])
      assert.is_nil(h['Port'])
    end)

    it('parses user@host without path or port', function()
      local cmd = 'user@host'
      local h = utils.parse_host_from_command(cmd)
      assert.are.equal('host', h['Name'])
      assert.are.equal('user', h['User'])
      assert.is_nil(h['Path'])
      assert.is_nil(h['Port'])
    end)

    it('parses host with port only', function()
      local cmd = 'host -p 2222'
      local h = utils.parse_host_from_command(cmd)
      assert.are.equal('host', h['Name'])
      assert.is_nil(h['User'])
      assert.is_nil(h['Path'])
      assert.are.equal('2222', h['Port'])
    end)
  end)

  describe('parse_hosts_from_configs', function()
    local tmpfile

    before_each(function()
      local lines = {
        '# test config',
        'Host a b',
        '  HostName host.example.com',
        '  User tony',
        'Host single',
      }
      tmpfile = Path:new(vim.loop.os_tmpdir(), 'ssh_config_test')
      tmpfile:write(table.concat(lines, '\n'), 'w')
    end)

    after_each(function()
      tmpfile:rm()
    end)

    it('parses hosts and attributes', function()
      local res = utils.parse_hosts_from_configs({ tmpfile.filename })
      -- multi-host entry
      assert.are.equal(tmpfile.filename, res['a']['Config'])
      assert.are.equal('a', res['a']['Name'])
      assert.are.equal('host.example.com', res['a']['HostName'])
      assert.are.equal('tony', res['a']['User'])
      assert.are.equal(tmpfile.filename, res['b']['Config'])
      assert.are.equal('b', res['b']['Name'])
      assert.are.equal('host.example.com', res['b']['HostName'])
      assert.are.equal('tony', res['b']['User'])
      -- single host entry
      assert.are.equal(tmpfile.filename, res['single']['Config'])
      assert.are.equal('single', res['single']['Name'])
    end)
  end)

  describe('parse_hosts_from_configs like ssh', function()
    local root

    before_each(function()
      root = vim.fn.tempname()
      vim.fn.mkdir(root, 'p')
    end)

    after_each(function()
      vim.fn.delete(root, 'rf')
    end)

    local function write(name, lines)
      vim.fn.writefile(lines, root .. '/' .. name)
      return root .. '/' .. name
    end

    local function parse(...)
      return utils.parse_hosts_from_configs { ... }
    end

    local function names(hosts)
      local result = vim.tbl_keys(hosts)
      table.sort(result)
      return result
    end

    it('accepts any case, an equals sign, quotes and comments', function()
      local hosts = parse(write('config', {
        'host lower',
        '  hostname lower.example',
        '  USER me',
        'Host=equal',
        '  HostName=equal.example',
        '  Port = 2222',
        'Host "quoted" # comment',
        '  HostName "quoted.example"',
      }))
      assert.are.same({ 'equal', 'lower', 'quoted' }, names(hosts))
      assert.are.same({ 'lower.example', 'me' }, { hosts.lower.HostName, hosts.lower.User })
      assert.are.same({ 'equal.example', '2222' }, { hosts.equal.HostName, hosts.equal.Port })
      assert.are.equal('quoted.example', hosts.quoted.HostName)
    end)

    it('does not list patterns', function()
      local hosts = parse(write('config', { 'Host web-* db? !bad good', '  Port 2222', 'Host *', '  Port 2200' }))
      assert.are.same({ 'good' }, names(hosts))
      assert.are.equal('2222', hosts.good.Port)
    end)

    it('uses the first value of a setting', function()
      local hosts = parse(write('config', {
        'Host box',
        '  HostName first.example',
        '  HostName second.example',
        'Host box',
        '  HostName third.example',
        '  Port 2222',
      }))
      assert.are.equal('first.example', hosts.box.HostName)
      assert.are.equal('2222', hosts.box.Port)
    end)

    it('uses the first config that has a setting', function()
      local first = write('first', { 'Host box', '  HostName first.example' })
      local second = write('second', { 'Host box', '  HostName second.example', '  Port 2222', '  # Path=/srv' })
      local hosts = parse(first, second)
      assert.are.equal(first, hosts.box.Config)
      assert.are.same({ 'first.example', '2222', '/srv' }, { hosts.box.HostName, hosts.box.Port, hosts.box.Path })
    end)

    it('does not apply a Match block to the host above it', function()
      local hosts = parse(write('config', {
        'Host box',
        '  HostName box.example',
        'Match host other',
        '  Port 9999',
        '  # Path=/other',
      }))
      assert.are.equal('box.example', hosts.box.HostName)
      assert.are_not.equal('9999', hosts.box.Port)
      assert.is_nil(hosts.box.Path)
    end)

    it('ignores spaces after the path', function()
      local hosts = parse(write('config', { 'Host box', '  # Path=/srv/my app \t' }))
      assert.are.equal('/srv/my app', hosts.box.Path)
    end)

    it('lists the hosts of included files', function()
      vim.fn.mkdir(root .. '/conf.d')
      write('conf.d/a', { 'Host a', '  HostName a.example', '  # Path=/a' })
      write('conf.d/b', { 'Include ' .. root .. '/nested', 'Host b', '  HostName b.example' })
      write('nested', { 'Host nested', '  HostName nested.example' })
      local config = write('config', { 'Include ' .. root .. '/conf.d/* ' .. root .. '/missing', 'Host box' })
      local hosts = parse(config)
      assert.are.same({ 'a', 'b', 'box', 'nested' }, names(hosts))
      assert.are.same({ 'a.example', '/a', config }, { hosts.a.HostName, hosts.a.Path, hosts.a.Config })
      assert.are.equal('nested.example', hosts.nested.HostName)
    end)

    it('applies the settings of a file included by a host', function()
      write('options', { 'HostName box.example' })
      local hosts = parse(write('config', { 'Host box', '  Include ' .. root .. '/options', '  Port 2222' }))
      assert.are.same({ 'box.example', '2222' }, { hosts.box.HostName, hosts.box.Port })
    end)

    it('looks for included files in the ssh folder of the user', function()
      local home = vim.env.HOME
      vim.fn.mkdir(root .. '/.ssh')
      write('.ssh/work', { 'Host work', '  HostName work.example' })
      vim.env.HOME = root
      local ok, hosts = pcall(parse, write('config', { 'Include work' }))
      vim.env.HOME = home
      assert.is_true(ok)
      assert.are.same({ 'work' }, names(hosts))
      assert.are.equal('work.example', hosts.work.HostName)
    end)

    it('survives a file that includes itself', function()
      local hosts = parse(write('config', { 'Host box', '  HostName box.example', 'Include ' .. root .. '/config' }))
      assert.are.same({ 'box' }, names(hosts))
      assert.are.equal('box.example', hosts.box.HostName)
    end)

    it('expands the host name', function()
      if vim.fn.executable 'ssh' == 0 then
        return
      end
      local hosts = parse(write('config', { 'Host web', '  HostName %h.example' }))
      assert.are.equal('web.example', hosts.web.HostName)
    end)
  end)
end)
