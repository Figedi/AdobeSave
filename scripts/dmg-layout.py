"""Write Finder's installer layout without opening a window."""
import os
import sys

from ds_store import DSStore
from mac_alias import Alias

volume = sys.argv[1]
background = Alias.for_file(os.path.join(volume, ".background/install.png"))
with DSStore.open(os.path.join(volume, ".DS_Store"), "w+") as store:
    store["."]["vSrn"] = ("long", 1)
    store["."]["icvl"] = ("type", b"icnv")
    store["."]["bwsp"] = {
        "ShowStatusBar": False, "ShowToolbar": False,
        "ShowPathbar": False, "ShowSidebar": False,
        "ShowTabView": False, "ContainerShowSidebar": False,
        "WindowBounds": "{{160, 120}, {720, 460}}",
    }
    store["."]["icvp"] = {
        "viewOptionsVersion": 1, "backgroundType": 2,
        "backgroundImageAlias": background.to_bytes(),
        "iconSize": 104.0, "textSize": 14.0, "gridSpacing": 100.0,
        "gridOffsetX": 0.0, "gridOffsetY": 0.0, "arrangeBy": "none",
        "showIconPreview": True, "showItemInfo": False,
        "labelOnBottom": True,
    }
    store["AdobeSave.app"]["Iloc"] = (200, 265)
    store["Applications"]["Iloc"] = (520, 265)
