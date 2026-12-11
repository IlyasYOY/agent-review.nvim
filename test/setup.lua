-- Run in the harness's clean, isolated Neovim process.
local root = vim.fn.getcwd()
if not vim.list_contains(vim.opt.runtimepath:get(), root) then
    vim.opt.runtimepath:prepend(root)
end

vim.opt.shadafile = "NONE"
vim.opt.swapfile = false
vim.opt.undofile = false

-- The harness resets Lua modules between spec files, so refresh commands
-- whose callbacks capture the newly loaded module.
vim.g.loaded_agent_review = nil
vim.cmd.runtime "plugin/agent-review.lua"

return require "test.testutil"
