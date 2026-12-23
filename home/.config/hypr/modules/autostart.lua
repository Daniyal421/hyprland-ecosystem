-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
hl.on("hyprland.start", function()
	hl.exec_cmd("TIDE_ISLAND_QML_PATH=$HOME/.local/share/tide-island-cooked tide-island") -- customised island (stock: plain "tide-island")
	hl.exec_cmd("~/NEXUS/.venv/bin/nexus") -- NEXUS assistant: background service + top-bar capsule
	hl.exec_cmd("swaync")
	hl.exec_cmd("wl-paste --type text --watch cliphist store") -- clipboard history for the island (SUPER+V)
	hl.exec_cmd("wl-paste --type image --watch cliphist store")
	hl.exec_cmd("hypridle") -- lock after 5 min away (~/.config/hypr/hypridle.conf)
	hl.exec_cmd("easyeffects --service-mode -w") -- laptop speaker preset (EQ, bass enhancer, limiter), auto-loads on the speakers only
	hl.exec_cmd("awww-daemon")
	hl.exec_cmd("qs -p ~/.config/quickshell/wallwidget") -- audio bars on the bare desktop, themed from the wallpaper
	hl.exec_cmd("hyprpm reload -n")
end)
