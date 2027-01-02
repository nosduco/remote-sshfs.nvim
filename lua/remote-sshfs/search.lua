local utils = require "remote-sshfs.utils"

local M = {}

local file_commands = {
  { "rg", "--files", "--color", "never" },
  { "fd", "--type", "f", "--color", "never" },
  { "fdfind", "--type", "f", "--color", "never" },
  { "where", "/r", ".", "*" },
}

local host_commands = {}

local function quote(arg)
  if arg:match "^[%w%%+,./:=@_-]+$" then
    return arg
  end
  return "'" .. arg:gsub("[\\']", "'\\%0'") .. "'"
end

local function ssh(host, command)
  local args = { "ssh", "-C" }
  if host["Port"] then
    vim.list_extend(args, { "-p", host["Port"] })
  end
  local target = host["User"] and host["User"] .. "@" .. host["Name"] or host["Name"]
  return vim.list_extend(args, { target, command })
end

local function get_file_command(host)
  local name = table.concat(ssh(host, ""), " ")
  if not host_commands[name] then
    for _, args in ipairs(file_commands) do
      vim.fn.system(ssh(host, "which " .. args[1]))
      if vim.v.shell_error == 0 then
        host_commands[name] = args
        break
      end
    end
  end
  return vim.deepcopy(host_commands[name])
end

local function add_file_options(args, command, opts)
  local search_dirs = opts.search_dirs
  local search_file = opts.search_file
  if command == "fd" or command == "fdfind" or command == "rg" then
    if opts.hidden then
      table.insert(args, "--hidden")
    end
    if opts.no_ignore then
      table.insert(args, "--no-ignore")
    end
    if opts.no_ignore_parent then
      table.insert(args, "--no-ignore-parent")
    end
    if opts.follow then
      table.insert(args, "-L")
    end
    if search_file then
      vim.list_extend(args, command == "rg" and { "-g", "*" .. search_file .. "*" } or { search_file })
    end
    if search_dirs then
      if command ~= "rg" and not search_file then
        table.insert(args, ".")
      end
      vim.list_extend(args, search_dirs)
    end
  elseif command == "find" then
    if not opts.hidden then
      vim.list_extend(args, { "-not", "-path", "*/.*" })
    end
    if opts.follow then
      table.insert(args, 5, "-L")
    end
    if search_file then
      vim.list_extend(args, { "-name", "*" .. search_file .. "*" })
    end
    if search_dirs then
      table.remove(args, 5)
      for _, dir in pairs(search_dirs) do
        table.insert(args, 5, dir)
      end
    end
  end
  return args
end

local function search_ssh(host, command)
  local path = host["Path"]
  return ssh(host, path and "cd " .. quote(path) .. " && " .. command or command)
end

M.to_shell = function(args)
  return table.concat(vim.tbl_map(quote, args), " ")
end

M.scope = function(host, mount_point, opts)
  if opts.find_command or #(opts.search_dirs or {}) > 0 then
    return host, mount_point
  end
  local current = opts.cwd and vim.fn.expand(opts.cwd) or vim.fn.getcwd()
  local relative = utils.relative_path(mount_point, current) or ""
  if relative == "" then
    return host, mount_point
  end
  local path = host["Path"] or ""
  path = (path == "" and "." or path:gsub("/+$", "")) .. "/" .. relative
  return vim.tbl_extend("force", host, { Path = path }), mount_point .. relative .. "/"
end

M.clear_cache = function()
  host_commands = {}
end

M.find_files = function(host, opts)
  local custom = opts.find_command
  if type(custom) == "function" then
    custom = custom(opts)
  end
  if custom then
    return add_file_options(vim.deepcopy(custom), custom[3], opts)
  end
  local args = get_file_command(host)
  if not args then
    return nil
  end
  if args[1] == "where" then
    return search_ssh(host, table.concat(args, " "))
  end
  return search_ssh(host, M.to_shell(add_file_options(args, args[1], opts)))
end

M.grep_options = function(opts)
  local additional_args = opts.additional_args
  if type(additional_args) == "function" then
    additional_args = additional_args(opts)
  end
  local args = vim.deepcopy(additional_args or {})
  if opts.type_filter then
    table.insert(args, "--type=" .. opts.type_filter)
  end
  local globs = opts.glob_pattern or {}
  for _, glob in ipairs(type(globs) == "table" and globs or { globs }) do
    table.insert(args, "--glob=" .. glob)
  end
  return args
end

M.live_grep = function(host, query, opts, color)
  local args = { "rg", "--color=" .. (color or "never"), "--no-heading", "--with-filename" }
  vim.list_extend(args, { "--line-number", "--column", "--smart-case" })
  vim.list_extend(args, M.grep_options(opts))
  vim.list_extend(args, { "--", query })
  local search_dirs = opts.search_dirs or {}
  return search_ssh(host, M.to_shell(vim.list_extend(args, #search_dirs > 0 and search_dirs or { "." })))
end

return M
