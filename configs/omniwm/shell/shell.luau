return {
    profile = "lefty",
    profiles = {
        default = {
            center = {},
            leading = {
                "apple-menu",
                "omniwm",
                "workspaces",
            },
            theme = "dracula",
            trailing = {
                "media",
                "volume",
                "battery-details",
                "clock",
                "privacy",
            },
            widgets = {
                clock = {
                    date = false,
                },
            },
            workspaceBar = {
                fullWidth = false,
            },
        },
        lefty = {
            theme = "lefty-dark",
            workspaceBar = {
                solidBlackBackground = true,
            },
        },
    },
}
