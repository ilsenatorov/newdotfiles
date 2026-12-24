from ranger.ext.img_display import KittyImageDisplayer

_clear = KittyImageDisplayer.clear


# A second clear in a row makes ranger 1.9.4 draw with id 0, which kitty never answers: ranger hangs.
def clear(self, *args):
    _clear(self, *args)
    self.image_id = max(self.image_id, 0)


KittyImageDisplayer.clear = clear
