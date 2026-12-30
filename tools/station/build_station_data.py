#!/usr/bin/env python3
"""Builds the content of the station-management and investigation area from the tables in this folder:
data/station/*.json, data/cases/*.json, data/economy/{garage_prices,personal_extra,station_extra}.tres and
localization/parts/station_mgmt.csv. Edit the tables (station.py, cases.py, interrogations.py, economy.py, neighbourhood.py, ui_text.txt), then
run tools/station/rebuild.sh (it rebuilds the files, merges the strings and imports). Standard library only."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

import cases  # noqa: E402
import economy  # noqa: E402
import neighbourhood  # noqa: E402
import station  # noqa: E402
import ui_text  # noqa: E402
from common import write_strings  # noqa: E402

economy.build()
station.build()
cases.build()
neighbourhood.build()
ui_text.build()
write_strings("localization/parts/station_mgmt.csv")
