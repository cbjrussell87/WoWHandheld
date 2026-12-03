import pathlib, sys
try:
    from lupa import lua51 as lupa
except ImportError:
    import lupa
root = pathlib.Path(__file__).resolve().parent.parent
addon = root / "WoWHandheld"
files = [l.strip() for l in (addon / "WoWHandheld.toc").read_text().splitlines()
         if l.strip().endswith(".lua")]
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
if not g.loadstring:
    lua.execute("loadstring = load; math.atan2 = math.atan2 or math.atan")
g.FILES = lua.table_from(files)
g.SOURCES = lua.table_from({f: (addon / f.replace("\\", "/")).read_text() for f in files})
print(lua.execute((root / "tests" / "smoke.lua").read_text()))
