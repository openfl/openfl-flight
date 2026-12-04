"""Remove the incompatible RegExpResult extern from the SDK catalog."""

import sys
from xml.etree import ElementTree
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as source, ZipFile(sys.argv[2], "w") as output:
    catalog = ElementTree.fromstring(source.read("catalog.xml"))
    ElementTree.register_namespace("", catalog.tag.split("}")[0][1:])
    removed = 0
    for library in catalog.findall(".//{*}library"):
        for script in library.findall("{*}script"):
            if script.find("{*}def[@id='RegExpResult']") is None:
                continue
            if len(script.findall("{*}def")) != 1:
                raise ValueError("Expected RegExpResult to have a dedicated catalog script")
            library.remove(script)
            removed += 1
    if removed != 1:
        raise ValueError("Expected exactly one Royale RegExpResult extern")
    for entry in source.infolist():
        data = ElementTree.tostring(catalog) if entry.filename == "catalog.xml" else source.read(entry)
        output.writestr(entry, data)
