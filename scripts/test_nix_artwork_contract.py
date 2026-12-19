from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from tools.prepare_nix_catalog import normalize_skin_artwork


def main() -> None:
    records = [
        {"image": "https://cdn.example/one.png"},
        {"image_url": "https://cdn.example/two.png"},
        {"imageURL": "https://cdn.example/three.png"},
        {"artwork": {"url": "https://cdn.example/four.png"}},
        {"thumbnail": {"src": "https://cdn.example/five.png"}},
        {"portrait_url": "https://cdn.example/six.png"},
        {"icon": "https://cdn.example/seven.png"},
        {"image": "", "preview_url": "https://cdn.example/eight.png"},
        {"hero": "No artwork available"},
    ]

    count = normalize_skin_artwork(records)
    assert count == 8, count
    assert records[0]["image"] == "https://cdn.example/one.png"
    assert records[1]["image"] == "https://cdn.example/two.png"
    assert records[3]["image"] == "https://cdn.example/four.png"
    assert records[4]["image"] == "https://cdn.example/five.png"
    assert records[7]["image"] == "https://cdn.example/eight.png"
    assert "image" not in records[8]

    print("NIX ARTWORK FIELD NORMALIZATION TESTS PASSED")


if __name__ == "__main__":
    main()
