"""Every screen text of the station, the case files, the camera room and the new tablet tabs."""
from common import many


def build() -> None:
    many(open(__file__.replace("ui_text.py", "ui_text.txt"), encoding="utf-8").read())
