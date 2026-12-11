local t = require "test.setup"
local agent_review = require "agent-review"

t.describe("agent-review entrypoint", function()
    local original_executable
    local original_notify

    t.before_each(function()
        original_executable = vim.fn.executable
        original_notify = vim.notify
        agent_review.setup {}
    end)

    t.after_each(function()
        vim.fn.executable = original_executable
        vim.notify = original_notify
        pcall(vim.api.nvim_del_user_command, "Dispatch")
        agent_review.setup {}
    end)

    t.it("registers unified and compatibility commands at startup", function()
        local commands = vim.api.nvim_get_commands { builtin = false }
        t.neq(nil, commands.AgentReview)
        t.neq(nil, commands.CodexReview)
        t.neq(nil, commands.OpenCodeReview)
    end)

    t.it("lists and completes registered runners", function()
        agent_review.register_runner("custom", {
            argv = { "custom-review" },
            compiler = "make",
        })
        t.eq({ "codex", "custom", "opencode" }, agent_review.runners())
        t.eq({ "opencode" }, agent_review.complete("o", "AgentReview o"))
        t.eq({}, agent_review.complete("-", "AgentReview opencode -"))
    end)

    t.it("selects explicit runners and preserves command argv", function()
        local received = {}
        vim.fn.executable = function()
            return 1
        end
        vim.api.nvim_create_user_command("Dispatch", function(opts)
            received[#received + 1] = opts.args
        end, { nargs = "*" })
        agent_review.setup {
            backend = "dispatch",
            runners = {
                opencode = { default_args = { "--command", "review" } },
            },
        }

        vim.cmd "AgentReview opencode extra"
        vim.cmd "CodexReview --title a\\ b"

        t.matches(
            "'opencode' 'run' '--command' 'review' 'extra'",
            received[1],
            true
        )
        t.matches("'--title' 'a b'", received[2], true)
    end)

    t.it("returns false and notifies for invalid API input", function()
        local messages = {}
        vim.notify = function(message)
            messages[#messages + 1] = message
        end
        t.eq(false, agent_review.run "invalid")
        t.eq(false, agent_review.run { args = "invalid" })
        t.matches("options must be a table", messages[1], true)
        t.matches("args must be an argv list", messages[2], true)
    end)
end)
