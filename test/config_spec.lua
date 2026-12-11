local t = require "test.setup"
local config = require "agent-review.config"

t.describe("agent-review config", function()
    t.after_each(function()
        config.setup {}
    end)

    t.it("provides stable defaults", function()
        config.setup {}
        t.eq({
            backend = "auto",
            default_runner = "codex",
            runners = {},
        }, config.get())
    end)

    t.it("stores configured runners", function()
        local opts = {
            backend = "make",
            default_runner = "custom",
            runners = {
                custom = {
                    argv = { "review" },
                    compiler = "make",
                },
            },
        }
        config.setup(opts)
        t.eq("review", config.get().runners.custom.argv[1])
    end)

    t.it("rejects invalid setup options", function()
        t.matches(
            "options must be a table",
            t.pcall_err(function()
                config.setup "invalid"
            end),
            true
        )
        t.matches(
            "backend must be",
            t.pcall_err(function()
                config.setup { backend = "invalid" }
            end),
            true
        )
        t.matches(
            "default_runner",
            t.pcall_err(function()
                config.setup { default_runner = "" }
            end),
            true
        )
        t.matches(
            "runners must be a table",
            t.pcall_err(function()
                config.setup { runners = false }
            end),
            true
        )
    end)
end)
