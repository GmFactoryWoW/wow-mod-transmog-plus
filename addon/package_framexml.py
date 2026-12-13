"""Prepare the Transmog directory for import into a WotLK interface MPQ."""

from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZIP_DEFLATED, ZipFile


def package_framexml():
    source = Path(__file__).resolve().parent / "Transmog"
    destination = Path("Interface/FrameXML/Transmog")
    archive = source.with_name("Transmog-FrameXML.zip")
    loader = ElementTree.Element("Ui", xmlns="http://www.blizzard.com/wow/ui/")

    with ZipFile(archive, "w", compression=ZIP_DEFLATED) as package:
        # Keep the same script and template order as the standalone addon.
        for line in (source / "Transmog.toc").read_text(encoding="utf-8-sig").splitlines():
            entry = line.strip()
            if not entry or entry.startswith("#"):
                continue
            relative = Path(entry.replace("\\", "/"))
            tag = {".lua": "Script", ".xml": "Include"}[relative.suffix]
            ElementTree.SubElement(loader, tag, file=entry)
            content = (source / relative).read_bytes()
            for separator in (b"\\", b"\\\\"):
                original = separator.join((b"Interface", b"AddOns", b"Transmog", b"assets"))
                content = content.replace(original, original.replace(b"AddOns", b"FrameXML"))
            package.writestr((destination / relative).as_posix(), content)

        ElementTree.indent(loader)
        package.writestr((destination / "Loader.xml").as_posix(), ElementTree.tostring(loader) + b"\n")
        for asset in sorted((source / "assets").rglob("*")):
            if asset.is_file():
                package.write(asset, destination / asset.relative_to(source))

    print(archive)


if __name__ == "__main__":
    package_framexml()
