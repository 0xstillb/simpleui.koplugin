local _ = require("infra/sui_i18n").translate

return {
    name              = "simpleui",
    fullname          = _("Simple UI — Private Fork"),
    description       = _("A simple UI for KOReader with private fork adapters"),
    version           = "2.7.1-fork.1",
    author            = "Doctor Hetfield (fork maintained by 0xstillb)",
    upstream_version  = "2.7.1",
    upstream_commit   = "79dfd7e3bffb45c3072e1e50562cbe122644d1fe",
    fork_revision     = 1,
    update = {
        owner = "0xstillb",
        repo  = "simpleui.koplugin",
        asset = "simpleui.koplugin.zip",
    },
}
