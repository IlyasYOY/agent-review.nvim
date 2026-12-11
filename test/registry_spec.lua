local t = require "test.setup"
local registry = require "agent-review.registry"

t.describe("agent-review runner registry", function()
    t.before_each(function()
        registry.reset()
    end)

    t.after_each(function()
        registry.reset()
    end)

    t.it("provides sorted built-in runners", function()
        t.eq({ "codex", "opencode" }, registry.names())
        t.eq(
            { "codex", "review" },
            registry.build("codex", nil, "/project").argv
        )
    end)

    t.it("merges runner overrides and invocation arguments", function()
        registry.reset {
            opencode = {
                default_args = { "--command", "review" },
            },
        }
        local invocation =
            registry.build("opencode", { "--model", "test" }, "/project")
        t.eq({
            "opencode",
            "run",
            "--command",
            "review",
            "--model",
            "test",
        }, invocation.argv)
        t.eq("/project", invocation.cwd)
        t.eq("opencodereview", invocation.compiler)
    end)

    t.it("requires OpenCode review instructions", function()
        local invocation, err = registry.build("opencode", {}, "/project")
        t.eq(nil, invocation)
        t.matches("requires review instructions", err, true)
    end)

    t.it("registers and copies custom runners", function()
        local spec = {
            argv = { "custom-review" },
            compiler = "make",
        }
        registry.register("custom", spec)
        spec.argv[1] = "changed"
        t.eq("custom-review", registry.get("custom").argv[1])
    end)

    t.it("supports dynamic builders with a structured context", function()
        local received
        registry.register("dynamic", {
            compiler = "make",
            default_args = { "--default" },
            build = function(ctx)
                received = ctx
                return { argv = { "dynamic", ctx.args[1] } }
            end,
        })
        local invocation = registry.build("dynamic", { "a b" }, "/project")
        t.eq({
            name = "dynamic",
            args = { "a b" },
            default_args = { "--default" },
            cwd = "/project",
        }, received)
        t.eq({ "dynamic", "a b" }, invocation.argv)
        t.eq("make", invocation.compiler)
        t.eq("/project", invocation.cwd)
    end)

    t.it("reports unknown and failing dynamic runners", function()
        local invocation, err = registry.build("missing", {}, "/project")
        t.eq(nil, invocation)
        t.matches("unknown runner", err, true)

        registry.register("broken", {
            compiler = "make",
            build = function()
                error "builder failed"
            end,
        })
        invocation, err = registry.build("broken", {}, "/project")
        t.eq(nil, invocation)
        t.matches("builder failed", err, true)
    end)

    t.it("validates runner schemas", function()
        t.matches(
            "unsupported characters",
            t.pcall_err(function()
                registry.register("bad name", {})
            end),
            true
        )
        t.matches(
            "non-empty argv",
            t.pcall_err(function()
                registry.register("missing-argv", { compiler = "make" })
            end),
            true
        )
        t.matches(
            "compiler",
            t.pcall_err(function()
                registry.register("bad-compiler", {
                    argv = { "review" },
                    compiler = "bad compiler",
                })
            end),
            true
        )
        t.matches(
            "non-empty string",
            t.pcall_err(function()
                registry.register("bad-args", {
                    argv = { "review" },
                    compiler = "make",
                    default_args = { "" },
                })
            end),
            true
        )
    end)
end)
