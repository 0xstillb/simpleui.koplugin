local _ = require("infra/sui_i18n").translate

return {
    name              = "simpleui",
    fullname          = _("Simple UI — Private Fork"),
    description       = _("A simple UI for KOReader with private fork adapters"),
    version           = "3.1.1-fork.1",
    author            = "Doctor Hetfield (fork maintained by 0xstillb)",
    upstream_version  = "3.1.1",
    upstream_commit   = "758aeddee13b2c6478bac10f90ee407ea935fceb",
    fork_revision     = 1,
    update = {
        owner = "0xstillb",
        repo  = "simpleui.koplugin",
        asset = "simpleui.koplugin.zip",
    },
}
