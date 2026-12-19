if hl.plugin.hyprglass then
    local hg = hl.plugin.hyprglass

    hg.config({
        default_theme = "dark",
        default_preset = "glass",
        
        -- CHANGE THIS BACK TO 1
        -- This tells the plugin to bypass Hyprland's frame cache so the glass stays active
        manage_window_blur = 1, 
    })

    hg.preset("glass", {
        refraction = 1.1,
        chromatic_aberration = 2.0,
        specular_highlights = 0.3,
        vignette = 0.05,
    })

    hg.layer("waybar", { 
        mask_threshold = 0.35 
    })
end

-- Keep the workspace exception rule below it to prevent the overview plugin from freezing
hl.windowrulev2 = {
    { rule = "tag +hyprglass_disabled", workspace = "name:overview" }
}
