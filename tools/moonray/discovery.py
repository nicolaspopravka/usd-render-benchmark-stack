from pxr import Usd, UsdImagingGL, Sdr

print(Usd.GetVersion(), flush=True)
engine = UsdImagingGL.Engine
names = {engine.GetRendererDisplayName(p) for p in engine.GetRendererPlugins()}
print(names, flush=True)
assert {"Moonray", "Moonray (debug)"} <= names
registry = Sdr.Registry()
types = registry.GetAllShaderNodeSourceTypes() if hasattr(registry, "GetAllShaderNodeSourceTypes") else registry.GetAllNodeSourceTypes()
print(types, flush=True)
assert "moonrayClass" in types
