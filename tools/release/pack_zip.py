#!/usr/bin/env python3
"""Puts build/TrumdorPolice.exe, the read-me and the .bat into one zip: pack_zip.py <zip path>.

The text files get Windows line ends; the read-me also a UTF-8 mark, so that every Notepad shows the Hebrew."""
import pathlib
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[2]


def main() -> None:
    with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED, compresslevel=9) as out:
        out.write(ROOT / "build" / "TrumdorPolice.exe", "TrumdorPolice.exe")
        for path in sorted((ROOT / "tools" / "release").iterdir()):
            if path.suffix not in (".txt", ".bat"):
                continue
            data = path.read_bytes().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            out.writestr(path.name, (b"\xef\xbb\xbf" if path.suffix == ".txt" else b"") + data, zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(sys.argv[1]) as made:
        bad = made.testzip()
        assert bad is None, bad
        print("\n".join(f"{i.file_size:>12,}  {i.filename}" for i in made.infolist()))


if __name__ == "__main__":
    main()
