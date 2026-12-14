import json
import sqlite3
import sys
from pathlib import Path

import pytest

LIBRARY_DIR = Path(__file__).resolve().parent.parent
REPO_ROOT = LIBRARY_DIR.parent.parent
PACKAGE_DIR = REPO_ROOT / "assets" / "library"

sys.path.insert(0, str(LIBRARY_DIR))


@pytest.fixture(scope="session")
def db():
    path = PACKAGE_DIR / "library.sqlite"
    if not path.is_file():
        pytest.fail(f"{path} missing; run tool/library/build.py first")
    con = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    con.row_factory = sqlite3.Row
    yield con
    con.close()


@pytest.fixture(scope="session")
def manifest_json():
    return json.loads((PACKAGE_DIR / "manifest.json").read_text(encoding="utf-8"))
