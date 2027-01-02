"""Build the DMHub token mod with ASCII-only Lua source and UTF-8 labels."""
from pathlib import Path
import re
from dmhub_build import expand

scripts = Path(__file__).resolve().parent
source = expand('SessionLabTokenChecks_Source.lua')
encoded = "".join(
    char if char.isascii() else "".join(f"\\{byte:03d}" for byte in char.encode("utf-8"))
    for char in source
)
(scripts / "SessionLabTokenChecks_Main.lua").write_text(encoded, encoding="ascii", newline="\n")
