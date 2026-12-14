"""Builds the release zip locally, the way the BigWigs packager does on a tag (see .pkgmeta):

    python tools/package.py 0.1.0      -> dist/Buffy-0.1.0.zip

The zip holds one folder, Buffy/, with every file Buffy.toc loads, Bindings.xml, LICENSE, README.md and
CHANGELOG.md. In Buffy.toc the #@debug@ block goes, the #@non-debug@ block is uncommented and @project-version@
becomes the version.
"""
import os, re, sys, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXTRA = ["Bindings.xml", "LICENSE", "README.md", "CHANGELOG.md"]


def release_toc(text, version):
    text = re.sub(r"#@debug@\n.*?#@end-debug@\n", "", text, flags=re.S)
    def uncomment(m):
        return "".join(line[2:] if line.startswith("# ") else line for line in m.group(1).splitlines(True))
    text = re.sub(r"#@non-debug@\n(.*?)#@end-non-debug@\n", uncomment, text, flags=re.S)
    return text.replace("@project-version@", version)


def main(argv):
    if len(argv) != 1 or not re.match(r"^\d+\.\d+\.\d+$", argv[0]):
        print("usage: python tools/package.py <version, e.g. 0.1.0>")
        return 2
    version = argv[0]
    toc = open(os.path.join(ROOT, "Buffy.toc"), encoding="utf-8").read().replace("\r\n", "\n")
    files = [line.strip().replace("\\", "/") for line in toc.splitlines() if line.strip() and not line.startswith("#")]
    os.makedirs(os.path.join(ROOT, "dist"), exist_ok=True)
    target = os.path.join(ROOT, "dist", f"Buffy-{version}.zip")
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("Buffy/Buffy.toc", release_toc(toc, version))
        for rel in files + EXTRA:
            z.write(os.path.join(ROOT, rel), "Buffy/" + rel)
    print(target, len(files) + len(EXTRA) + 1, "files")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
