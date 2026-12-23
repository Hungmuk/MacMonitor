"""Finder layout for dmgbuild. All paths point into the fresh packaging directory."""
import os

app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents", "Resources", "Monitor.icns")
background = os.path.join(os.path.dirname(app), "install.png")
format = "UDZO"
filesystem = "HFS+"
window_rect = ((210, 150), (600, 374))
icon_size = 104
text_size = 14
icon_locations = {os.path.basename(app): (156, 200), "Applications": (444, 200)}
default_view = "icon-view"
show_icon_preview = False
show_toolbar = False
show_status_bar = False
show_sidebar = False
