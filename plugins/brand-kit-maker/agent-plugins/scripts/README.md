# 素材导出工具

提供两套功能等价的导出脚本（输出目录均须尚不存在）：

## 1. 跨平台 Python（推荐，macOS / Linux / Windows）

依赖 Python `>= 3.10` 与 `Pillow`：

```bash
python3 ./scripts/export_brand_kit.py --config ./examples/ravn-kolchis/brand.json --output-dir ./rk-preview --preview-only
python3 ./scripts/export_brand_kit.py --config ./examples/ravn-kolchis/brand.json --output-dir ./rk-delivery --discussion process/README.md
```

## 2. Windows PowerShell 7（兼容保留）

入口 [export-brand-kit.ps1](export-brand-kit.ps1) 接收 `-ConfigPath`、`-OutputDir`、`-PreviewOnly` 与可选 `-DiscussionPath`；由辅助脚本 [render-brand-images.ps1](render-brand-images.ps1) 与 [write-brand-readmes.ps1](write-brand-readmes.ps1) 支撑。

默认导出包括 14 种尺寸的 PNG、两种 ICO、独立文字与组合图、可继续使用的品牌配置和各层 README。配置约定见 [定稿与交付](../skills/brand-kit/references/delivery.md)。
