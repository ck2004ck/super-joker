# Loaded by dmgbuild on macOS. Keep the app and Applications at equal height.
import os
app = defines['app']
files = [app]
symlinks = {'Applications': '/Applications'}
format = 'UDZO'
filesystem = 'HFS+'
background = defines['art']
window_rect = ((180, 160), (640, 380))
icon_locations = {os.path.basename(app): (147, 178), 'Applications': (493, 178)}
icon_size = 104
text_size = 15
show_icon_preview = False
show_status_bar = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
