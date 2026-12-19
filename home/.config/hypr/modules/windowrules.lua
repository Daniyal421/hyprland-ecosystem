--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- and https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Example window rules that are useful

hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

hl.layer_rule({
    name = "rofi-popup",
    match = { namespace = "rofi"},
    animation = "slide bottom",
    dim_around = true
})

hl.layer_rule({
    name = "notification-animations",
    match = { namespace = "swaync-control-center"},
    animation = "slide top",
})

hl.layer_rule({
    name = "cumulus-power-overlay",
    match = { namespace = "cumulus-power" },
    blur = true,
    ignore_alpha = 0.1,
    dim_around = true,
})

-- NEXUS's own browser (separate Zen profile it uses for "play ___", searches, email drafts):
-- kept on a hidden workspace so you never see it. SUPER+SHIFT+B peeks at it.
hl.window_rule({
    name  = "nexus-browser-hidden",
    match = { class = "^nexus-browser$" },

    workspace = "special:nexus silent",
})
