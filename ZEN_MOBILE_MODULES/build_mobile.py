#!/usr/bin/env python3
"""
ZEN AUTO COMBO — Mobile Edition Deterministic Bundler
Packages all 11 modular .luau files under D:\\AUTO COMBO\\ZEN_MOBILE_MODULES\\
into D:\\AUTO COMBO\\ZEN_MOBILE.lua using a clean, readable per-module lazy loader
(zero loadstring, zero exploit globals, 100% standard Roblox Luau), and verifies
exact byte-for-byte roundtrip extraction and rebuild.
"""

from __future__ import annotations

import hashlib
import pathlib
import re
import sys

MODULES_DIR = pathlib.Path(__file__).resolve().parent
OUTPUT_BUNDLE = MODULES_DIR.parent / "ZEN_MOBILE.lua"

MODULE_ORDER = [
    "SharedCore/Core",
    "SharedCore/Theme",
    "SharedCore/ComboSequence",
    "SharedCore/ConfigStore",
    "MobilePlatform/TouchInputManager",
    "MobilePlatform/MobileInputAdapter",
    "MobilePlatform/ComboRunner",
    "MobilePlatform/MobileHUD",
    "MobilePlatform/MobileUI",
    "MobilePlatform/MobileComboBuilder",
    "MobilePlatform/MobileMain",
]


def read_module_source(module_name: str) -> str:
    rel_path = pathlib.Path(*module_name.split("/")).with_suffix(".luau")
    full_path = MODULES_DIR / rel_path
    if not full_path.is_file():
        raise FileNotFoundError(f"Missing module file: {full_path}")
    # Normalize to LF internally for deterministic cross-platform builds
    return full_path.read_text(encoding="utf-8").replace("\r\n", "\n")


def indent_block(source: str, prefix: str = "\t") -> str:
    lines = source.split("\n")
    return "\n".join((prefix + line) if line != "" else "" for line in lines)


def unindent_block(block: str, prefix: str = "\t") -> str:
    lines = block.split("\n")
    out = []
    for line in lines:
        if line.startswith(prefix):
            out.append(line[len(prefix):])
        else:
            out.append(line)
    return "\n".join(out)


def build_bundle_text(module_sources: dict[str, str]) -> str:
    parts: list[str] = [
        "--!strict",
        "--[[",
        "\tZEN AUTO COMBO — Mobile Edition (Standalone Bundle)",
        "\tGenerated deterministically by ZEN_MOBILE_MODULES/build_mobile.py",
        "\tStandard Roblox Luau only: zero exploit APIs, zero loadstring, zero global pollution.",
        "]]",
        "",
        "local _MODULES: { [string]: () -> any } = {}",
        "local _CACHE: { [string]: any } = {}",
        "",
        "local function _require(name: string): any",
        "\tif _CACHE[name] ~= nil then",
        "\t\treturn _CACHE[name]",
        "\tend",
        "\tlocal loader = _MODULES[name]",
        "\tif type(loader) ~= \"function\" then",
        "\t\terror(\"ZEN_MOBILE missing module: \" .. tostring(name))",
        "\tend",
        "\tlocal result = loader()",
        "\t_CACHE[name] = result",
        "\treturn result",
        "end",
        "",
    ]

    for mod_name in MODULE_ORDER:
        src = module_sources[mod_name]
        parts.append(f'_MODULES["{mod_name}"] = function(): any')
        parts.append(f"\t-- [[MODULE_START:{mod_name}]]")
        parts.append(indent_block(src, "\t"))
        parts.append(f"\t-- [[MODULE_END:{mod_name}]]")
        parts.append("end")
        parts.append("")

    parts.extend([
        "local MobileMain = _require(\"MobilePlatform/MobileMain\")",
        "return MobileMain.Bootstrap({",
        "\tCore = _require(\"SharedCore/Core\"),",
        "\tTheme = _require(\"SharedCore/Theme\"),",
        "\tComboSequence = _require(\"SharedCore/ComboSequence\"),",
        "\tConfigStore = _require(\"SharedCore/ConfigStore\"),",
        "\tTouchInputManager = _require(\"MobilePlatform/TouchInputManager\"),",
        "\tMobileInputAdapter = _require(\"MobilePlatform/MobileInputAdapter\"),",
        "\tComboRunner = _require(\"MobilePlatform/ComboRunner\"),",
        "\tMobileHUD = _require(\"MobilePlatform/MobileHUD\"),",
        "\tMobileUI = _require(\"MobilePlatform/MobileUI\"),",
        "\tMobileComboBuilder = _require(\"MobilePlatform/MobileComboBuilder\"),",
        "})",
        "",
    ])

    return "\n".join(parts)


def extract_modules_from_bundle(bundle_text: str) -> dict[str, str]:
    normalized = bundle_text.replace("\r\n", "\n")
    extracted: dict[str, str] = {}
    for mod_name in MODULE_ORDER:
        start_marker = f"\t-- [[MODULE_START:{mod_name}]]\n"
        end_marker = f"\n\t-- [[MODULE_END:{mod_name}]]"
        start_idx = normalized.find(start_marker)
        if start_idx < 0:
            raise ValueError(f"Start marker not found for {mod_name}")
        content_start = start_idx + len(start_marker)
        end_idx = normalized.find(end_marker, content_start)
        if end_idx < 0:
            raise ValueError(f"End marker not found for {mod_name}")
        raw_indented = normalized[content_start:end_idx]
        extracted[mod_name] = unindent_block(raw_indented, "\t")
    return extracted


def verify_roundtrip(original_sources: dict[str, str], bundle_text: str) -> bool:
    extracted = extract_modules_from_bundle(bundle_text)
    if set(extracted.keys()) != set(original_sources.keys()):
        print("ROUNDTRIP FAIL: module key mismatch", file=sys.stderr)
        return False
    for mod_name in MODULE_ORDER:
        if extracted[mod_name] != original_sources[mod_name]:
            print(f"ROUNDTRIP FAIL: content mismatch in {mod_name}", file=sys.stderr)
            return False
    rebuilt = build_bundle_text(extracted)
    if rebuilt != bundle_text:
        print("ROUNDTRIP FAIL: rebuilt bundle differs from initial bundle", file=sys.stderr)
        return False
    return True


def main() -> int:
    sources = {mod: read_module_source(mod) for mod in MODULE_ORDER}
    bundle_text = build_bundle_text(sources)

    if not verify_roundtrip(sources, bundle_text):
        return 1

    OUTPUT_BUNDLE.write_text(bundle_text, encoding="utf-8", newline="\n")
    bundle_bytes = OUTPUT_BUNDLE.read_bytes()
    sha256 = hashlib.sha256(bundle_bytes).hexdigest()

    print(f"Built: {OUTPUT_BUNDLE}")
    print(f"Modules: {len(MODULE_ORDER)}/11")
    print(f"Size: {len(bundle_bytes):,} bytes ({bundle_text.count(chr(10))} lines)")
    print(f"SHA-256: {sha256}")
    print("Roundtrip extraction & rebuild verification: PASS (byte-for-byte identical)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
