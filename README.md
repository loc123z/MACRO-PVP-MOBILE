# MACRO-PVP-MOBILE (ZEN AUTO COMBO – Mobile Edition)

Phiên bản Mobile độc lập (Shared Core + Mobile Platform Layer) của **ZEN AUTO COMBO**.

## Cấu trúc
- `ZEN_MOBILE.lua` — File bundle gộp sẵn (lazy per-module loader).
- `ZEN_MOBILE_MODULES/` — Mã nguồn tách 11 module (`SharedCore/` + `MobilePlatform/`) và script đóng gói `build_mobile.py`.

## Public Loader
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/loc123z/MACRO-PVP-MOBILE/main/ZEN_MOBILE.lua"))()
```
