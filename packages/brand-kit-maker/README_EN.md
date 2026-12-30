<div align="center">

<img src="logos/logo-256.png" alt="brand-kit-maker logo" width="112" height="112" />

# Brand Kit Maker

**Finalize Logo, Palette, Copy & Typography Through Design Review, Then Export a Web Brand Kit**

[![Version](https://img.shields.io/badge/version-v0.2.0-D94E3B)](https://github.com/TidaltoLabs/tidalto-plugins/blob/main/packages/brand-kit-maker/VERSION)
[![Hosts](https://img.shields.io/badge/hosts-Claude_Code_%7C_Codex_%7C_Antigravity-23887C)](#typical-usage)
[![License: MIT](https://img.shields.io/badge/license-MIT-64748B)](LICENSE)

[简体中文](README.md) · English

</div>

---

Turn brand requirements and design discussions (logo, color palette, copy, and typography) into a finalized configuration and export an archive-ready web brand kit.

> **Supported hosts**: Claude Code, Codex & Antigravity (requires native image-generation capability in the host session). Cross-platform export runs on Python `>= 3.10` + `Pillow` (macOS / Linux / Windows); Windows PowerShell 7 scripts are also retained.

| Directory | Contents |
|---|---|
| [skills](skills/brand-kit/SKILL.md) | Interactive design review and sign-off workflow |
| [templates](templates/README.md) | Brief, discussion record, and `brand.json` templates |
| [scripts](scripts/README.md) | Cross-platform Python (`Pillow`) and PowerShell 7 export scripts |
| [examples](examples/README.md) | Reproducible Ravn Kolchis case study, source art, and finalized config |
| [assets](assets/README.md) | Bundled Cormorant Garamond fonts and OFL license |
| `logos/` | Plugin icons (`logo.svg` + 512/256/128 transparent PNGs) |

## Typical Usage

Start a Claude Code, Codex, or Antigravity session with the plugin enabled, describe your brand requirements (or provide an existing logo and specify which elements to iterate on), and review visual proofs for logo, palette, copy, typography, and lockups. Export locally with Python (`>= 3.10` + `Pillow`) or Windows PowerShell 7:

```bash
python3 ./scripts/export_brand_kit.py --config ./examples/ravn-kolchis/brand.json --output-dir ./rk-preview --preview-only
python3 ./scripts/export_brand_kit.py --config ./examples/ravn-kolchis/brand.json --output-dir ./rk-delivery --discussion process/README.md
```

```powershell
pwsh -File ./scripts/export-brand-kit.ps1 -ConfigPath ./examples/ravn-kolchis/brand.json -OutputDir ./rk-preview -PreviewOnly
pwsh -File ./scripts/export-brand-kit.ps1 -ConfigPath ./examples/ravn-kolchis/brand.json -OutputDir ./rk-delivery -DiscussionPath process/README.md
```

The bundled example preview shows the historical sign-off. Re-exporting preserves its palette, copy, layouts, and canvas sizes; exact text placement and tight-crop margins may vary slightly.
