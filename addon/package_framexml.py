"""Prepare the Transmog directory for import into a WotLK interface MPQ."""

import re
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZIP_DEFLATED, ZipFile


def selection_models(world):
    """Build the pre-login model index from the same rows as the in-game catalog."""
    models = {}
    for sql in sorted(world.glob("*.sql")):
        reading = False
        for line in sql.read_text(encoding="utf-8-sig").splitlines():
            if line.startswith("INSERT INTO `mod_transmog_plus_backpacks` "):
                reading = True
            elif reading and line.startswith("("):
                match = re.fullmatch(r"\((\d+),.*,\s*'([^']+\.m2)',\s*\d+\)[,;]", line, re.I)
                if not match:
                    raise ValueError(f"Invalid backpack row in {sql.name}: {line}")
                models[int(match[1])] = match[2].replace("\\\\", "\\")
            if line.rstrip().endswith(";"):
                reading = False
    if not models:
        raise ValueError("Missing backpack catalog")
    return "".join(f"{key}\t{models[key]}\n" for key in sorted(models))


def package_framexml():
    source = Path(__file__).resolve().parent / "Transmog"
    destination = Path("Interface/FrameXML/Transmog")
    archive = source.with_name("Transmog-FrameXML.zip")
    loader = ElementTree.Element("Ui", xmlns="http://www.blizzard.com/wow/ui/")
    models = selection_models(source.parents[1] / "data/sql/world")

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
        package.writestr((destination / "BackpackModels.tsv").as_posix(), models)
        for asset in sorted((source / "assets").rglob("*")):
            if asset.is_file():
                package.write(asset, destination / asset.relative_to(source))

    print(archive)


if __name__ == "__main__":
    package_framexml()
