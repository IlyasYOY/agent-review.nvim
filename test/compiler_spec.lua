local t = require "test.setup"
local backend = require "agent-review.backend"

local function parse(compiler, lines)
    vim.cmd "unlet! current_compiler b:current_compiler"
    vim.cmd("compiler " .. compiler)
    return vim.fn.getqflist({
        lines = lines,
        efm = vim.bo.errorformat,
        items = 0,
    }).items
end

t.describe("agent-review compiler integration", function()
    t.it("parses OpenCode findings and ignores clean output", function()
        local items = parse("opencodereview", {
            "lua/example.lua:12: warning: unsafe branch",
            "  additional context",
            "README.md:3: info: missing documentation",
            "main.lua:9: error: invalid state",
        })
        t.eq(3, #items)
        t.eq(12, items[1].lnum)
        t.eq("W", items[1].type)
        t.matches("additional context", items[1].text, true)
        t.eq("I", items[2].type)
        t.eq("E", items[3].type)
        t.eq({}, parse("opencodereview", { "NO FINDINGS" }))
    end)

    t.it("parses Codex priorities, ranges, and continuations", function()
        local items = parse("codexreview", {
            "- [P1] Avoid stale state — lua/example.lua:20-24",
            "  State survives the failed run",
            "- [P2] Check fallback — /tmp/project/init.lua:8",
        })
        t.eq(2, #items)
        t.eq(1, items[1].nr)
        t.eq(20, items[1].lnum)
        t.eq(24, items[1].end_lnum)
        t.eq("W", items[1].type)
        t.matches("State survives", items[1].text, true)
        t.eq(2, items[2].nr)
        t.eq("/tmp/project/init.lua", vim.api.nvim_buf_get_name(items[2].bufnr))
        t.eq({}, parse("codexreview", { "NO FINDINGS" }))
    end)

    t.it("populates quickfix through the real make fallback", function()
        local original_executable = vim.fn.executable
        vim.fn.executable = function()
            return 1
        end
        local ok, err = xpcall(function()
            t.eq(
                true,
                backend.run({
                    argv = {
                        "printf",
                        "%s\\n",
                        "lua/fallback.lua:7: warning: fallback works",
                    },
                    compiler = "opencodereview",
                }, "make")
            )
        end, debug.traceback)
        vim.fn.executable = original_executable
        if not ok then
            error(err, 0)
        end

        local items = vim.fn.getqflist()
        t.eq(1, #items)
        t.eq(7, items[1].lnum)
        t.eq("W", items[1].type)
        t.eq("fallback works", items[1].text)
    end)
end)
