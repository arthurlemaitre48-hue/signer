"""Winter light: a low sun over the sea, cold sky, warm edges."""
from __future__ import annotations

from .rbxlx import Inst

# Unit vector toward the sun: over the water, a little ahead of the walker.
SUN = (0.345, 0.285, -0.894)
CLOCK, LATITUDE = "08:33:00", -39.9


def services() -> list[Inst]:
    """Lighting, complete. Clouds belong to Terrain and are made by TerrainLoader."""
    L = Inst(
        "Lighting", "Lighting",
        Technology="Unified", LightingStyle="Realistic", PrioritizeLightingQuality=True,
        GlobalShadows=True, ShadowSoftness=0.32, Brightness=2.7, ExposureCompensation=0.08,
        Ambient=(38, 44, 56), OutdoorAmbient=(96, 107, 126), ColorShift_Top=(34, 21, 6), ColorShift_Bottom=(6, 10, 16),
        EnvironmentDiffuseScale=1.0, EnvironmentSpecularScale=0.85,
        TimeOfDay=CLOCK, GeographicLatitude=LATITUDE,
        FogStart=0, FogEnd=100000,  # the Atmosphere does the fog
    )
    # TerrainLoader checks the real sun against this and corrects clock and latitude.
    L.attrs["SunDirection"] = SUN
    L.add(
        Inst("Atmosphere", "Atmosphere", Density=0.37, Offset=0.12, Color=(186, 196, 209), Decay=(116, 122, 138), Glare=0.42, Haze=1.9),
        Inst("Sky", "Sky", CelestialBodiesShown=True, StarCount=900, SunAngularSize=9, MoonAngularSize=8),
        Inst("BloomEffect", "Bloom", Intensity=0.38, Size=30, Threshold=1.35),
        Inst("DepthOfFieldEffect", "DoF", FarIntensity=0.16, FocusDistance=36, InFocusRadius=48, NearIntensity=0.0),
        Inst("SunRaysEffect", "SunRays", Intensity=0.07, Spread=0.75),
        Inst("ColorCorrectionEffect", "Grade", Brightness=0.0, Contrast=0.09, Saturation=-0.14, TintColor=(240, 244, 255)),
        Inst("ColorGradingEffect", "Tonemap", TonemapperPreset="Default"),
    )
    return [L]


def workspace_props() -> dict:
    return dict(
        StreamingEnabled=False,  # whole shore is always there; scenes cut across the map
        GlobalWind=(7.0, 0.0, 3.0),
        Gravity=196.2,
        FallenPartsDestroyHeight=-300.0,
        ParticlesUseDynamicWind="Enabled",
    )
