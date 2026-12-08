import argparse
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description="Generate the LuneOS-only Go source overlay")
    parser.add_argument("output", type=Path)
    arguments = parser.parse_args()
    backend = Path(__file__).resolve().parent
    service = backend.parents[1] / "tools/netease-music/service"
    replacements = {
        str(service / filename): str(backend / filename)
        for filename in ["playlist_track_all_service.go", "playlist_track_all_service_test.go"]
    }
    arguments.output.parent.mkdir(parents=True, exist_ok=True)
    arguments.output.write_text(json.dumps({"Replace": replacements}, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
