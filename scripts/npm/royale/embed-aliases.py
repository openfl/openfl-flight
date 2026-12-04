"""Embed the Flash spelling of each canonical OpenFL AS3 definition."""
import re
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile
from xml.etree import ElementTree
from zipfile import ZipFile


entry = "META-INF/openfl-flash-aliases.properties"

filename = Path(sys.argv[1])
with ZipFile(filename) as swc:
    catalog = ElementTree.fromstring(swc.read("catalog.xml"))
    names = {
        definition.attrib["id"].replace(":", ".")
        for definition in catalog.findall(".//{*}def")
    }
    definitions = sorted(name for name in names if re.fullmatch(r"openfl\.(?:\w+\.)+\w+", name))
    if not definitions or entry in swc.namelist():
        raise ValueError("Expected a fresh OpenFL SWC catalog without Flash alias metadata")
    bridge_targets = {"openfl.utils.describeType": "openfl.royale.describeType"}
    aliases = "".join(f"flash.{name[7:]}={bridge_targets.get(name, name)}\n" for name in definitions)
    for global_name in ("Error", "ArgumentError"):
        canonical = f"openfl.errors.{global_name}"
        if canonical in names:
            aliases += f"{global_name}={canonical}\n"
    # Rewrite both ZIP headers so entries use consistent filename flags.
    with NamedTemporaryFile(dir=filename.parent, delete=False) as temporary:
        staged = Path(temporary.name)
        try:
            with ZipFile(temporary, "w") as updated:
                for previous in swc.infolist():
                    updated.writestr(previous, swc.read(previous))
                updated.writestr(entry, aliases)
            staged.chmod(filename.stat().st_mode)
            staged.replace(filename)
        finally:
            staged.unlink(missing_ok=True)
