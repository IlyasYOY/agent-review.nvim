local t = require "test.setup"
local backend = require "agent-review.backend"

t.describe("agent-review backend", function()
    local original_cmd
    local original_executable
    local original_notify

    t.before_each(function()
        original_cmd = vim.cmd
        original_executable = vim.fn.executable
        original_notify = vim.notify
    end)

    t.after_each(function()
        vim.cmd = original_cmd
        vim.fn.executable = original_executable
        vim.notify = original_notify
        pcall(vim.api.nvim_del_user_command, "Dispatch")
    end)

    t.it("shell-escapes every argv element", function()
        t.eq(
            "'review' 'a b' '$HOME;true'",
            backend.shell_join { "review", "a b", "$HOME;true" }
        )
    end)

    t.it("validates invocations before crossing a shell boundary", function()
        local messages = {}
        vim.notify = function(message)
            messages[#messages + 1] = message
        end
        t.eq(false, backend.run({ argv = {}, compiler = "make" }, "make"))
        t.eq(
            false,
            backend.run({
                argv = { "review", "bad\narg" },
                compiler = "make",
            }, "make")
        )
        t.eq(
            false,
            backend.run({
                argv = { "review" },
                compiler = "bad compiler",
            }, "make")
        )
        t.matches("empty argv", messages[1], true)
        t.matches("must not contain newlines", messages[2], true)
        t.matches("compiler", messages[3], true)
    end)

    t.it("reports a missing executable", function()
        local message
        vim.notify = function(value)
            message = value
        end
        vim.fn.executable = function()
            return 0
        end
        t.eq(
            false,
            backend.run({
                argv = { "missing-review" },
                compiler = "make",
            }, "make")
        )
        t.matches("was not found", message, true)
    end)

    t.it("builds an escaped Dispatch command", function()
        local received
        vim.fn.executable = function()
            return 1
        end
        vim.api.nvim_create_user_command("Dispatch", function(opts)
            received = opts.args
        end, { nargs = "*" })

        t.eq(
            true,
            backend.run({
                argv = { "review", "%s", "a#b|c<d", "a b;$HOME" },
                cwd = vim.fn.getcwd() .. "/project with spaces",
                compiler = "opencodereview",
            }, "dispatch")
        )

        t.matches("-compiler=opencodereview", received, true)
        t.matches("-dir=", received, true)
        t.matches("\\%s", received, true)
        t.matches("a\\#b\\|c\\<d", received, true)
        t.matches("'a b;$HOME'", received, true)
    end)

    t.it("reports an explicitly unavailable Dispatch backend", function()
        local message
        vim.fn.executable = function()
            return 1
        end
        vim.notify = function(value)
            message = value
        end
        t.eq(
            false,
            backend.run({
                argv = { "review" },
                compiler = "make",
            }, "dispatch")
        )
        t.matches(":Dispatch is unavailable", message, true)
    end)

    t.it("restores compiler options after the make fallback", function()
        local commands = {}
        vim.fn.executable = function()
            return 1
        end
        vim.bo.makeprg = "original"
        vim.bo.errorformat = "%f:%l:%m"
        vim.b.current_compiler = "original"
        vim.cmd = function(command)
            commands[#commands + 1] = command
        end

        t.eq(
            true,
            backend.run({
                argv = { "review", "a b" },
                compiler = "make",
            }, "make")
        )

        t.eq("original", vim.bo.makeprg)
        t.eq("%f:%l:%m", vim.bo.errorformat)
        t.eq("original", vim.b.current_compiler)
        t.eq({ "compiler make", "silent make!" }, commands)
    end)
end)
