-- ppu.toys toys (a folder with ppu.json): luau-lsp with the engine's API, `ppu check` findings on save,
-- and buffers that reload when `ppu connect` writes a file (the Studio's Apply).
local M = {}

local function toy_root(path)
	return vim.fs.root(path, "ppu.json")
end

-- luau-lsp: ppu.d.luau (written by `ppu new`/`ppu types`/`ppu connect`) declares every engine global,
-- and its comments are the API docs. .luaurc (same writers) maps @ppu to the library stubs.

-- luau-lsp only shows `---` comments as docs; ppu.d.luau writes `--`. Serve a copy with them doubled.
-- shortcut: drop this once ppu.d.luau itself writes `---` doc comments.
local function doc_copy(defs, root)
	local lines = {}
	for _, line in ipairs(vim.fn.readfile(defs)) do
		table.insert(lines, (line:gsub("^(%s*)%-%- ", "%1--- ")))
	end
	local dir = vim.fn.stdpath("cache") .. "/ppu"
	vim.fn.mkdir(dir, "p")
	local copy = dir .. "/" .. vim.fn.sha256(root):sub(1, 16) .. ".d.luau"
	vim.fn.writefile(lines, copy)
	return copy
end

M.luau_lsp = {
	root_markers = { "ppu.json", ".luaurc", ".git" },
	cmd = function(dispatchers, config)
		-- the new solver: the old one reports a write to a declared global (`mode = 2`) as unknown
		local cmd = { "luau-lsp", "lsp", "--flag:LuauSolverV2=true" }
		local defs = config.root_dir and config.root_dir .. "/ppu.d.luau"
		if defs and vim.uv.fs_stat(defs) then
			table.insert(cmd, "--definitions:@ppu=" .. doc_copy(defs, config.root_dir))
		end
		return vim.lsp.rpc.start(cmd, dispatchers, { cwd = config.root_dir })
	end,
	settings = {
		["luau-lsp"] = {
			platform = { type = "standard" },
			sourcemap = { enabled = false },
		},
	},
}

-- `ppu check` over a few frames: the cartridge check plus a short run, about 0.3 s.
local ns = vim.api.nvim_create_namespace("ppu-check")
local severity = { error = vim.diagnostic.severity.ERROR, warning = vim.diagnostic.severity.WARN }

-- Lines look like `play.luau:12: error[snes.unsupported]: ...` or `Error: play.luau:12: runtime error: ...`.
function M.parse(output)
	local found, seen = {}, {}
	for line in output:gmatch("[^\n]+") do
		local file, lnum, sev, code, msg = line:match("^(%S+%.luau):(%d+): (%a+)%[([%w._]+)%]: (.*)$")
		if not file then
			file, lnum, msg = line:match("^Error: (%S+%.luau):(%d+): (.*)$")
			sev = "error"
		end
		-- a runtime error prints on both stdout and stderr
		if file and severity[sev] and not seen[file .. lnum .. msg] then
			seen[file .. lnum .. msg] = true
			table.insert(found, {
				file = file,
				lnum = tonumber(lnum) - 1,
				col = 0,
				severity = severity[sev],
				message = msg,
				code = code,
				source = "ppu",
			})
		end
	end
	return found
end

local running = {}
local function check(root)
	if running[root] then
		return
	end
	running[root] = true
	vim.system({ "ppu", "check", ".", "--duration", "0.5" }, { cwd = root, text = true }, function(out)
		vim.schedule(function()
			running[root] = nil
			local by_file = {}
			for _, d in ipairs(M.parse((out.stdout or "") .. "\n" .. (out.stderr or ""))) do
				local path = vim.fs.joinpath(root, d.file)
				by_file[path] = by_file[path] or {}
				table.insert(by_file[path], d)
			end
			-- every loaded file of the toy gets its findings, or none
			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				local name = vim.api.nvim_buf_get_name(buf)
				if vim.api.nvim_buf_is_loaded(buf) and vim.startswith(name, root .. "/") then
					vim.diagnostic.set(ns, buf, by_file[name] or {})
				end
			end
		end)
	end)
end

-- Reload on write from outside: a watcher on the toy's folders, since the Studio's Apply lands while the
-- terminal may have focus (FocusGained never fires). Folders, not files: a write by rename replaces the
-- file a watcher holds. A buffer with unsaved edits gets Vim's usual "changed" prompt instead.
local watchers = {}
local function watch(dir)
	if watchers[dir] then
		return
	end
	local w = vim.uv.new_fs_event()
	watchers[dir] = w
	w:start(dir, {}, function(_, name)
		if name and name:match("%.luau$") then
			vim.schedule(function()
				vim.cmd("silent! checktime")
			end)
		end
	end)
end

function M.setup()
	if vim.fn.executable("ppu") == 0 then
		return
	end
	local group = vim.api.nvim_create_augroup("ppu-toys", { clear = true })
	vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
		group = group,
		pattern = "*.luau",
		callback = function(ev)
			local root = toy_root(ev.file)
			if not root then
				return
			end
			vim.bo[ev.buf].autoread = true
			watch(vim.fs.dirname(vim.api.nvim_buf_get_name(ev.buf)))
			check(root)
		end,
	})
	-- a reload from disk (connect wrote it) checks too
	vim.api.nvim_create_autocmd("FileChangedShellPost", {
		group = group,
		pattern = "*.luau",
		callback = function(ev)
			local root = toy_root(ev.file)
			if root then
				check(root)
			end
		end,
	})
end

return M
