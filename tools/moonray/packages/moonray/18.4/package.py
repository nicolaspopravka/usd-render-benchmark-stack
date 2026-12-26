name = "moonray"
version = "18.4"


def commands():
    # This package describes a preinstalled image, not a Rez package tree.
    env.REZ_MOONRAY_ROOT = "/usr/local"
