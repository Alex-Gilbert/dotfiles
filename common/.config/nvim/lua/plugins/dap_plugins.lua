local M = {
	{
		"mfussenegger/nvim-dap",
		dependencies = {
			{ "igorlfs/nvim-dap-view", opts = {} },
			{ "theHamsta/nvim-dap-virtual-text" },
			{ "nvim-neotest/nvim-nio" },

			{ "jay-babu/mason-nvim-dap.nvim" },
			{ "LiadOz/nvim-dap-repl-highlights", opts = {} },
			{ "nvim-tree/nvim-web-devicons" },
			{ "echasnovski/mini.icons", opts = {} },
		},
        -- stylua: ignore
        keys = require("alex-config.keymaps").dap_keys,
		opts = {},
		config = function(plugin, opts)
			require("nvim-dap-virtual-text").setup(opts)

			local dap = require("dap")
			local dapui = require("dap-view")

			vim.cmd("hi DapBreakpointColor guifg=#e51400") -- Bright red for breakpoints
			vim.cmd("hi DapBreakpointConditionColor guifg=#ffa500") -- Orange for conditional breakpoints
			vim.cmd("hi DapBreakpointRejectedColor guifg=#888888") -- Gray for rejected breakpoints
			vim.cmd("hi DapStoppedColor guifg=#00ff00") -- Green for current execution line
			vim.cmd("hi DapLogPointColor guifg=#61afef") -- Blue for log points

			-- Define the signs with icons and colors
			vim.fn.sign_define(
				"DapBreakpoint",
				{ text = "●", texthl = "DapBreakpointColor", linehl = "", numhl = "" }
			)

			vim.fn.sign_define(
				"DapBreakpointCondition",
				{ text = "◐", texthl = "DapBreakpointConditionColor", linehl = "", numhl = "" }
			)

			vim.fn.sign_define(
				"DapBreakpointRejected",
				{ text = "●", texthl = "DapBreakpointRejectedColor", linehl = "", numhl = "" }
			)

			vim.fn.sign_define(
				"DapStopped",
				{ text = "󰁕", texthl = "DapStoppedColor", linehl = "DapStoppedLine", numhl = "DapStoppedColor" }
			)

			vim.fn.sign_define("DapLogPoint", { text = "◆", texthl = "DapLogPointColor", linehl = "", numhl = "" })

			-- JS/TS via js-debug-adapter (Mason). Node 24 runs .ts directly; .vscode/launch.json is also read.
			dap.adapters["pwa-node"] = {
				type = "server",
				host = "localhost",
				port = "${port}",
				executable = { command = "js-debug-adapter", args = { "${port}" } },
			}
			local skip = { "<node_internals>/**", "**/node_modules/**" }
			for _, ft in ipairs({ "javascript", "javascriptreact", "typescript", "typescriptreact" }) do
				dap.configurations[ft] = {
					{
						type = "pwa-node",
						request = "launch",
						name = "Launch current file (node)",
						program = "${file}",
						cwd = "${workspaceFolder}",
						skipFiles = skip,
					},
					{
						type = "pwa-node",
						request = "attach",
						name = "Attach to process (node --inspect)",
						processId = require("dap.utils").pick_process,
						cwd = "${workspaceFolder}",
						skipFiles = skip,
					},
				}
			end

			dap.listeners.after.event_initialized["dapui_config"] = function()
				dapui.open()
			end
			dap.listeners.before.event_terminated["dapui_config"] = function()
				dapui.close()
			end
			dap.listeners.before.event_exited["dapui_config"] = function()
				dapui.close()
			end
		end,
	},
	{
		"jay-babu/mason-nvim-dap.nvim",
		dependencies = "mason.nvim",
		cmd = { "DapInstall", "DapUninstall" },
		opts = {
			automatic_setup = true,
			handlers = {},
			ensure_installed = {
				"codelldb", -- Rust/C/C++ debugger
				"elixir", -- Elixir debugger (via elixir-ls)
			},
		},
	},

	{
		"nvim-neotest/neotest",
		dependencies = {
			"nvim-lua/plenary.nvim",
			"antoinemadec/FixCursorHold.nvim",
			"nvim-treesitter/nvim-treesitter",
			"Issafalcon/neotest-dotnet",
			{
				"fredrikaverpil/neotest-golang",
				dependencies = {
					"leoluz/nvim-dap-go",
				},
			},
			"jfpedroza/neotest-elixir",
			"marilari88/neotest-vitest",
		},
		keys = require("alex-config.keymaps").neotest_keys,
		config = function()
			local adapters = {
				require("neotest-dotnet"),
				require("neotest-elixir"),
				require("neotest-golang"),
				require("rustaceanvim.neotest"),
				require("neotest-vitest"),
			}
			-- ships in cook.nvim, which only loads where ~/dev/cook.nvim exists
			local ok, cook = pcall(require, "neotest-cook")
			if ok then
				table.insert(adapters, cook)
			end
			require("neotest").setup({ adapters = adapters })
		end,
	},
}

return M
