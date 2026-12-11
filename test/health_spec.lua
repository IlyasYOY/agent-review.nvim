local t = require "test.setup"
local health = require "agent-review.health"

local function capture_health()
    local reports = {}
    local captured = {}
    for _, level in ipairs { "start", "ok", "warn", "error", "info" } do
        captured[level] = function(message, advice)
            reports[#reports + 1] = {
                level = level,
                message = message,
                advice = advice,
            }
        end
    end
    return captured, reports
end

local function has_report(reports, level, fragment)
    for _, report in ipairs(reports) do
        if report.level == level and report.message:find(fragment, 1, true) then
            return true
        end
    end
    return false
end

t.describe("agent-review health", function()
    local original_executable
    local original_health

    t.before_each(function()
        original_executable = vim.fn.executable
        original_health = vim.health
    end)

    t.after_each(function()
        vim.fn.executable = original_executable
        vim.health = original_health
    end)

    t.it("reports core runtime and commands", function()
        local captured, reports = capture_health()
        vim.health = captured
        vim.fn.executable = function()
            return 1
        end

        health.check()

        t.ok(has_report(reports, "start", "agent-review.nvim"))
        t.ok(has_report(reports, "ok", "Neovim 0.13"))
        t.ok(has_report(reports, "ok", ":AgentReview"))
        t.ok(has_report(reports, "ok", "codex is executable"))
    end)

    t.it("treats optional tools as informational", function()
        local captured, reports = capture_health()
        vim.health = captured
        vim.fn.executable = function()
            return 0
        end

        health.check()

        t.ok(has_report(reports, "info", "codex is not installed"))
        t.ok(has_report(reports, "info", "opencode is not installed"))
        t.ok(has_report(reports, "info", "vim-dispatch is not installed"))
    end)
end)
