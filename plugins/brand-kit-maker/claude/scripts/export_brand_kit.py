#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""brand-kit-maker 跨平台导出脚本（macOS / Linux / Windows 通用，基于 Python >= 3.10 与 Pillow）。

功能与 export-brand-kit.ps1 + render-brand-images.ps1 + write-brand-readmes.ps1 完全等价：
  - 支持 --preview-only（仅输出 preview.png，允许 approval 未全部勾选）；
  - 完整导出强制校验五项 approval（logo/palette/copy/typography/proof）；
  - 支持 alpha 与 color-key（含 tolerance/feather 反混合去色边）紧裁抠图与方形母图；
  - 产出 14 种尺寸透明 PNG、两套内嵌 PNG 的标准 ICO、独立文字图、横竖排组合图、preview.png、
    归档底稿/字体/授权、更新路径后的 brand.json 及全部 9 份中文 README。
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import math
import pathlib
import re
import shutil
import struct
import sys
import tempfile
import urllib.parse
from typing import Any

PNG_SIZES = (16, 24, 32, 48, 64, 96, 128, 180, 192, 256, 384, 512, 1024, 1280)
FAVICON_SIZES = (16, 32, 48)
WIN_ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)
APPROVAL_KEYS = ("logo", "palette", "copy", "typography", "proof")
SLUG_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
LAYOUT_KEY_RE = re.compile(r"^[a-z][a-z0-9-]{0,35}$")
HEX_RE = re.compile(r"^#[0-9a-fA-F]{6}$")


def _ensure_pillow():
    if importlib.util.find_spec("PIL") is None:
        raise RuntimeError(
            "未检测到 Pillow 依赖，无法执行跨平台品牌套件导出。\n"
            "请先安装（任选其一）：\n"
            "  uv pip install pillow\n"
            "  python3 -m pip install pillow"
        )
    from PIL import Image, ImageDraw, ImageFont  # type: ignore

    return Image, ImageDraw, ImageFont


def _parse_hex(color: str) -> tuple[int, int, int]:
    c = color.lstrip("#")
    return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)


def _confirm_number(value: Any, min_v: float, max_v: float, label: str, integer: bool = False) -> None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ValueError(f"{label} 须为 {min_v} 到 {max_v} 之间的有效数值。")
    if not math.isfinite(float(value)) or value < min_v or value > max_v:
        raise ValueError(f"{label} 须为 {min_v} 到 {max_v} 之间的有效数值。")
    if integer and int(value) != value:
        raise ValueError(f"{label} 须为整数。")


def _confirm_color(value: Any, label: str) -> None:
    if not isinstance(value, str) or not HEX_RE.match(value):
        raise ValueError(f"{label} 须使用 #RRGGBB 格式。")


def _confirm_title(value: Any, label: str, optional: bool = False) -> None:
    if optional and (value is None or value == ""):
        return
    if (
        not isinstance(value, str)
        or not value.strip()
        or len(value) > 120
        or re.search(r"[\r\n\t]", value)
        or value.strip() != value
    ):
        raise ValueError(f"{label} 须为去除首尾空格的单行文字，最多 120 字符。")


def _resolve_file(
    value: Any, config_dir: pathlib.Path, label: str, allowed_exts: tuple[str, ...] | None = None,
    allow_no_ext_names: tuple[str, ...] = (),
) -> pathlib.Path:
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"请提供{label}。")
    raw = pathlib.Path(value)
    p = raw if raw.is_absolute() else (config_dir / raw)
    if p.is_symlink():
        raise ValueError(f"{label} 不允许使用软链接：{p}")
    if not p.is_file():
        raise ValueError(f"找不到{label}：{p}")
    resolved = p.resolve()
    if allowed_exts is not None:
        if resolved.suffix.lower() not in allowed_exts and resolved.name.upper() not in allow_no_ext_names:
            raise ValueError(f"{label} 扩展名不支持（{resolved.name}），仅允许：{', '.join(allowed_exts)}")
    return resolved


def _escape_md_text(value: Any) -> str:
    """转义可注入 README Markdown/HTML 的换行与尖括号。"""
    s = re.sub(r"[\r\n]+", " ", str(value or "")).strip()
    return s.replace("<", "&lt;").replace(">", "&gt;")


def _confirm_dict(value: Any, label: str) -> dict[str, Any]:
    if not isinstance(value, dict):
        raise ValueError(f"{label} 必须是对象（dict）。")
    return value


def _confirm_list(value: Any, label: str) -> list[Any]:
    if not isinstance(value, list):
        raise ValueError(f"{label} 必须是数组（list）。")
    return value


def _escape_md_label(name: str) -> str:
    return name.replace("[", r"\[").replace("]", r"\]")


def _fit_paste(canvas: Any, src: Any, x: float, y: float, w: float, h: float, Image: Any) -> None:
    """将 src 等比缩放并居中贴到 canvas 的 (x, y, w, h) 区域内（保留透明通道）。"""
    scale = min(w / src.width, h / src.height)
    nw = max(1, int(round(src.width * scale)))
    nh = max(1, int(round(src.height * scale)))
    resized = src.resize((nw, nh), Image.Resampling.LANCZOS)
    px = int(round(x + (w - nw) / 2))
    py = int(round(y + (h - nh) / 2))
    canvas.alpha_composite(resized, dest=(px, py))


def _unmix(sample: int, bg: int, coverage: float) -> int:
    val = (sample - bg * (1.0 - coverage)) / coverage
    return int(round(min(255.0, max(0.0, val))))


def _get_cutout(source_path: pathlib.Path, logo_cfg: dict[str, Any], Image: Any) -> Any:
    """执行 alpha 或 color-key（含容差与羽化反混合）清理，紧裁并留 8px 透明边距。"""
    with Image.open(source_path) as raw:
        if raw.format != "PNG":
            raise ValueError("Logo 源文件须为 PNG。")
        if raw.width > 8192 or raw.height > 8192:
            raise ValueError("Logo 源图的单边须在 8192 px 以内。")
        img = raw.convert("RGBA")

    w, h = img.size
    buf = bytearray(img.tobytes())
    min_alpha = int(logo_cfg["alphaThreshold"])
    use_key = logo_cfg["mode"] == "color-key"
    if use_key:
        kr, kg, kb = _parse_hex(logo_cfg["keyColor"])
        tol = int(logo_cfg.get("keyTolerance", 0))
        feather = int(logo_cfg.get("keyFeather", 0))
    else:
        kr = kg = kb = -1
        tol = feather = 0

    left, top, right, bottom = w, h, -1, -1
    has_clear = False
    for y in range(h):
        row_off = y * w * 4
        for x in range(w):
            i = row_off + x * 4
            r, g, b, a = buf[i], buf[i + 1], buf[i + 2], buf[i + 3]
            if use_key and a > 0:
                dist = max(abs(r - kr), abs(g - kg), abs(b - kb))
                delta = dist - tol
                if delta <= 0:
                    a = 0
                elif feather > 0 and delta < feather:
                    cov = delta / feather
                    r = _unmix(r, kr, cov)
                    g = _unmix(g, kg, cov)
                    b = _unmix(b, kb, cov)
                    a = int(round(a * cov))
            if a < min_alpha:
                buf[i] = buf[i + 1] = buf[i + 2] = buf[i + 3] = 0
                has_clear = True
                continue
            buf[i], buf[i + 1], buf[i + 2], buf[i + 3] = r, g, b, a
            if x < left:
                left = x
            if x > right:
                right = x
            if y < top:
                top = y
            if y > bottom:
                bottom = y

    if right < left:
        raise ValueError("清理后没有可见 Logo，请检查源图和抠图参数。")
    if not has_clear:
        raise ValueError("检测不到透明像素，请指定正确的色键或提供透明 PNG。")

    cleaned = Image.frombytes("RGBA", (w, h), bytes(buf))
    cropped = cleaned.crop((left, top, right + 1, bottom + 1))
    out = Image.new("RGBA", (cropped.width + 16, cropped.height + 16), (0, 0, 0, 0))
    out.paste(cropped, (8, 8))
    return out


def _write_ico(out_path: pathlib.Path, sizes: tuple[int, ...], png_dir: pathlib.Path, slug: str) -> None:
    """按标准 ICO 格式写入内嵌透明 PNG 的多尺寸图标。"""
    frames = [(s, (png_dir / f"{slug}-{s}.png").read_bytes()) for s in sizes]
    offset = 6 + 16 * len(frames)
    header = struct.pack("<HHH", 0, 1, len(frames))
    entries = []
    for s, blob in frames:
        dim = 0 if s == 256 else s
        entries.append(struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(blob), offset))
        offset += len(blob)
    out_path.write_bytes(header + b"".join(entries) + b"".join(blob for _, blob in frames))


def _render_text_image(
    lines: list[str], font_path: pathlib.Path, size: int, color_hex: str, stroke: float,
    Image: Any, ImageDraw: Any, ImageFont: Any,
) -> Any:
    """使用指定 TTF/OTF 字体渲染居中透明底单行/双行文字图（支持可选描边增粗）。"""
    font = ImageFont.truetype(str(font_path), size=size)
    stroke_w = max(0, int(round(stroke * 0.5)))
    rgb = _parse_hex(color_hex)
    fill = (rgb[0], rgb[1], rgb[2], 255)
    gap = size * 0.15

    probe = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    pdraw = ImageDraw.Draw(probe)
    boxes = []
    max_w = 0.0
    total_h = 0.0
    for ln in lines:
        bb = pdraw.textbbox((0, 0), ln, font=font, stroke_width=stroke_w)
        bw = bb[2] - bb[0]
        bh = bb[3] - bb[1]
        if bw <= 0 or bh <= 0:
            raise ValueError(f"文字无可见字形：{ln}")
        boxes.append((ln, bb, bw, bh))
        max_w = max(max_w, bw)
        total_h += bh + gap
    total_h -= gap

    pad = int(math.ceil(12 + stroke_w))
    cw = int(math.ceil(max_w + 2 * pad))
    ch = int(math.ceil(total_h + 2 * pad))
    if cw > 16000 or ch > 16000:
        raise ValueError("字图太长，请缩短文本。")

    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    y = float(pad)
    for ln, bb, bw, bh in boxes:
        dx = pad + (max_w - bw) / 2.0 - bb[0]
        dy = y - bb[1]
        draw.text((dx, dy), ln, font=font, fill=fill, stroke_width=stroke_w, stroke_fill=fill)
        y += bh + gap
    return canvas


def _save_composition(
    out_path: pathlib.Path, layout: dict[str, Any], mark: Any, name_img: Any, subtitle_img: Any, Image: Any,
) -> None:
    w, h = int(layout["width"]), int(layout["height"])
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if layout["direction"] == "horizontal":
        _fit_paste(canvas, mark, w * 0.04, h * 0.10, w * 0.30, h * 0.80, Image)
        if subtitle_img is None:
            _fit_paste(canvas, name_img, w * 0.37, h * 0.15, w * 0.58, h * 0.70, Image)
        else:
            _fit_paste(canvas, name_img, w * 0.37, h * 0.23, w * 0.58, h * 0.35, Image)
            _fit_paste(canvas, subtitle_img, w * 0.40, h * 0.59, w * 0.52, h * 0.20, Image)
    else:
        name_h = 0.30 if int(layout["lines"]) == 2 else 0.21
        mark_h = 0.46 if int(layout["lines"]) == 2 else 0.52
        name_top = 0.05 + mark_h + 0.035
        _fit_paste(canvas, mark, w * 0.15, h * 0.05, w * 0.70, h * mark_h, Image)
        _fit_paste(canvas, name_img, w * 0.09, h * name_top, w * 0.82, h * name_h, Image)
        if subtitle_img is not None:
            _fit_paste(canvas, subtitle_img, w * 0.12, h * (name_top + name_h + 0.016), w * 0.76, h * 0.10, Image)
    canvas.save(out_path, format="PNG")


def _load_label_font(fallback_font_path: pathlib.Path, ImageFont: Any) -> Any:
    candidates = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        r"C:\Windows\Fonts\segoeui.ttf",
        str(fallback_font_path),
    ]
    for path in candidates:
        p = pathlib.Path(path)
        if p.is_file():
            try:
                return ImageFont.truetype(str(p), size=18)
            except Exception:
                continue
    return ImageFont.load_default()


def _save_preview(
    out_path: pathlib.Path, comp_dir: pathlib.Path, config: dict[str, Any], master: Any,
    fallback_font_path: pathlib.Path, Image: Any, ImageDraw: Any, ImageFont: Any,
) -> None:
    layouts = config["layouts"]
    weights = list(config["weights"].keys())
    cols = len(layouts) * len(weights)
    cell_w, cell_h, icon_strip = 490, 360, 72
    row_h = cell_h + icon_strip
    canvas = Image.new("RGBA", (cols * cell_w, row_h * 2), (255, 255, 255, 255))
    draw = ImageDraw.Draw(canvas)
    label_font = _load_label_font(fallback_font_path, ImageFont)

    for r_idx, mode in enumerate(("light", "dark")):
        surf = config["surfaces"][mode]
        bg = (*_parse_hex(surf["background"]), 255)
        fg = (*_parse_hex(surf["name"]), 255)
        row_top = r_idx * row_h
        draw.rectangle([0, row_top, canvas.width, row_top + row_h], fill=bg)
        col = 0
        for lay in layouts:
            for wk in weights:
                draw.text((col * cell_w + 20, row_top + 14), f"{lay['key']} / {wk}", font=label_font, fill=fg)
                with Image.open(comp_dir / f"{lay['key']}-{wk}-{mode}.png") as comp:
                    _fit_paste(canvas, comp.convert("RGBA"), col * cell_w + 16, row_top + 50, cell_w - 32, cell_h - 68, Image)
                col += 1
        x = 24
        for px in (16, 32, 48):
            y = row_top + cell_h + 27
            small = master.resize((px, px), Image.Resampling.LANCZOS)
            canvas.alpha_composite(small, dest=(x, y - px // 2))
            draw.text((x + px + 10, y - 10), f"{px} px", font=label_font, fill=fg)
            x += px + 84

    canvas.save(out_path, format="PNG")


def _asset_list(directory: pathlib.Path, pattern: str = "*", dimensions: bool = False, order_by_size: bool = False, Image: Any = None) -> str:
    files = [p for p in directory.glob(pattern) if p.is_file() and p.name != "README.md"]
    if order_by_size:
        files.sort(key=lambda p: int(re.sub(r"^.*-", "", p.stem)))
    else:
        files.sort(key=lambda p: p.name)
    out = ["| 文件 | 尺寸 |", "|---|---:|"] if dimensions else []
    for f in files:
        link = f"[{_escape_md_label(f.name)}]({urllib.parse.quote(f.name)})"
        if dimensions:
            with Image.open(f) as im:
                out.append(f"| {link} | {im.width}×{im.height} px |")
        else:
            out.append(f"- {link}")
    return "\n".join(out)


def _color_row(role: str, hex_val: str) -> str:
    r, g, b = _parse_hex(hex_val)
    safe_role = _escape_md_text(role).replace("|", r"\|")
    return f"| {safe_role} | {hex_val.upper()} | {r}, {g}, {b} |"


def _write_readmes(root: pathlib.Path, config: dict[str, Any], Image: Any) -> None:
    name = config["name"]
    slug = config["slug"]
    color_rows = [_color_row(role, hv) for role, hv in config["palette"].items()]
    for mode, lbl in (("light", "浅底"), ("dark", "深底")):
        surf = config["surfaces"][mode]
        color_rows.append(_color_row(f"{lbl}·背景", surf["background"]))
        color_rows.append(_color_row(f"{lbl}·名称", surf["name"]))
        if config.get("subtitle"):
            color_rows.append(_color_row(f"{lbl}·副标题", surf["subtitle"]))
    subtitle_line = f"副标题为 *{config['subtitle']}*。" if config.get("subtitle") else "本套件使用单独的品牌名称。"
    process_link = "[需求、讨论与定稿记录](process/README.md)" if (root / "process/README.md").is_file() else ""

    with Image.open(root / f"logo/{slug}-cutout.png") as cut:
        cut_size = f"{cut.width}×{cut.height} px"
    elem_dir = root / "brand-kit/elements"
    comp_dir = root / "brand-kit/compositions"
    elem_cnt = len(list(elem_dir.glob("*.png")))
    comp_cnt = len(list(comp_dir.glob("*.png")))

    layout_rows = "\n".join(
        f"| {lay['key']} | {'横排' if lay['direction'] == 'horizontal' else '竖排'} | {lay['lines']} |"
        for lay in config["layouts"]
    )
    style_zh = {"regular": "常规字形", "italic": "斜体字形"}
    motto_style = f"副标题用{style_zh[config['font']['subtitleStyle']]}。" if config.get("subtitle") else ""

    docs = {
        "README.md": f"""# {_escape_md_text(name)} 品牌素材

{_escape_md_text(config.get('description', ''))}

{subtitle_line}

## 快速选用

| 用途 | 文件 |
|---|---|
| 网站标签图标 | [favicon.ico](logo/icons/favicon.ico) |
| Windows 图标 | [多尺寸 Windows ICO](logo/icons/{slug}-windows.ico) |
| 大尺寸图形 | [方形透明母图](logo/{slug}-master.png)或[紧裁抠图](logo/{slug}-cutout.png) |
| 各尺寸透明图标 | [PNG 尺寸表](logo/png/README.md) |
| 直接使用品牌组合 | [组合索引](brand-kit/compositions/README.md)和[深浅底预览](brand-kit/preview.png) |
| 自行排版 | [独立图形与字图](brand-kit/elements/README.md) |

[Logo 说明](logo/README.md) · [图文素材说明](brand-kit/README.md) · [定稿配置](brand.json)

{process_link}

## 定稿色板

色板记录图形的代表色以及深浅底文字用色。正式图形和图文组合使用透明背景。

| 用途 | HEX | RGB |
|---|---|---|
{chr(10).join(color_rows)}

## 字体

采用 **{_escape_md_text(config['font']['family'])}**。字形、字体文件与授权原文见[字体说明](brand-kit/fonts/README.md)。""",
        "logo/README.md": f"""# {name} Logo 素材

[品牌总说明与配色](../README.md) · [图文素材](../brand-kit/README.md)

| 素材 | 用途 |
|---|---|
| [底稿](source/README.md) | 原样归档的源文件 |
| [紧裁透明图]({slug}-cutout.png) | {cut_size}，用于自行排版 |
| [方形透明母图]({slug}-master.png) | {config['logo']['masterSize']}×{config['logo']['masterSize']} px，用于缩放和再次导出 |
| [多尺寸 PNG](png/README.md) | 14 个方形透明图标 |
| [ICO](icons/README.md) | 网站 favicon 和 Windows 多尺寸图标 |""",
        "logo/source/README.md": f"""# Logo 底稿

这里保存未经重新编码的原始资料。生成使用的源图和透明处理参数见[定稿配置](../../brand.json)。

{_asset_list(root / 'logo/source')}

[返回 Logo 素材](../README.md)""",
        "logo/png/README.md": f"""# 多尺寸透明 PNG

16、32 和 48 px 主要用于小图标。大图展示使用较高分辨率的 PNG。

{_asset_list(root / 'logo/png', '*.png', dimensions=True, order_by_size=True, Image=Image)}

[返回 Logo 素材](../README.md) · [ICO 说明](../icons/README.md)""",
        "logo/icons/README.md": f"""# 网站和 Windows 图标

| 文件 | 图层（px） |
|---|---|
| [favicon.ico](favicon.ico) | 16、32、48 |
| [Windows ICO]({slug}-windows.ico) | 16、24、32、48、64、128、256 |

ICO 内嵌透明 PNG。小图只保留 Logo 图形。

[返回 Logo 素材](../README.md) · [PNG 尺寸表](../png/README.md)""",
        "brand-kit/README.md": f"""# {name} 图文素材包

[组合预览](preview.png)用于浅底与深底效果对照。正式图文素材为透明 PNG。

| 目录 | 内容 |
|---|---|
| [基础元素](elements/README.md) | {elem_cnt} 张图，包括图形、独立名称和已配置的副标题 |
| [组合图](compositions/README.md) | {comp_cnt} 张组合图，按布局、字重和背景适配选择 |
| [字体与授权](fonts/README.md) | 字体文件及许可原文 |

[品牌总说明与色板](../README.md) · [Logo 规格](../logo/README.md)""",
        "brand-kit/elements/README.md": f"""# 独立图形与文字

这里提供纯图形、单独的名称以及已配置的副标题，可用于自行排版。字重与深浅底的选用方法见[组合说明](../compositions/README.md)。

{_asset_list(elem_dir, '*.png', dimensions=True, Image=Image)}

[返回图文素材](../README.md)""",
        "brand-kit/compositions/README.md": f"""# 图文组合

文件名由布局、字重和配色组成。light 适配浅色背景，dark 适配深色背景。bolder 与 heavier 是两档字重。选用前可看[组合预览](../preview.png)。

| 布局名 | 排列 | 名称行数 |
|---|---|---:|
{layout_rows}

| 字重 | 名称描边 | 副标题描边 |
|---|---:|---:|
| bolder | {config['weights']['bolder']['titleStroke']} px | {config['weights']['bolder']['subtitleStroke']} px |
| heavier | {config['weights']['heavier']['titleStroke']} px | {config['weights']['heavier']['subtitleStroke']} px |

描边数值指文字母版的绘制参数，组合中的文字会随布局等比缩放。

{_asset_list(comp_dir, '*.png', dimensions=True, Image=Image)}

[返回图文素材](../README.md) · [完整色板](../../README.md#定稿色板)""",
        "brand-kit/fonts/README.md": f"""# 字体与授权

字体为 **{_escape_md_text(config['font']['family'])}**。名称用{style_zh[config['font']['nameStyle']]}。{motto_style}

{_asset_list(root / 'brand-kit/fonts')}

字体分发与使用条件以随附的授权原文为准。

[返回图文素材](../README.md)""",
    }
    for rel, body in docs.items():
        (root / rel).write_text(body.strip() + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="brand-kit-maker 跨平台导出工具（macOS / Linux / Windows）。")
    parser.add_argument("--config", required=True, help="brand.json 配置文件路径")
    parser.add_argument("--output-dir", required=True, help="尚不存在的输出目录路径")
    parser.add_argument("--discussion", default="", help="可选：Markdown 讨论记录文件路径")
    parser.add_argument("--preview-only", action="store_true", help="仅导出 preview.png，允许 approval 未全部确认")
    args = parser.parse_args()

    try:
        Image, ImageDraw, ImageFont = _ensure_pillow()
    except RuntimeError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 2

    config_file = pathlib.Path(args.config).resolve()
    if not config_file.is_file():
        print(f"[ERROR] 找不到配置文件：{config_file}", file=sys.stderr)
        return 2
    config_dir = config_file.parent
    output = pathlib.Path(args.output_dir).resolve()
    if output.exists():
        print(f"[ERROR] 请指定尚未存在的输出目录：{output}", file=sys.stderr)
        return 2

    try:
        config = json.loads(config_file.read_text(encoding="utf-8"))
        if not isinstance(config, dict):
            raise ValueError("brand.json 根节点必须是对象。")

        slug = config.get("slug", "")
        if not isinstance(slug, str) or not SLUG_RE.match(slug) or len(slug) > 64:
            raise ValueError("slug 须为 64 字符内的小写字母、数字与分隔连字符。")
        _confirm_title(config.get("name"), "品牌名称")
        raw_sub = config.get("subtitle")
        if raw_sub is None or raw_sub == "":
            subtitle_text = ""
        elif isinstance(raw_sub, str):
            subtitle_text = raw_sub
            _confirm_title(subtitle_text, "副标题", optional=True)
        else:
            raise ValueError("副标题必须是单行字符串或空串。")

        if not args.preview_only:
            approval = _confirm_dict(config.get("approval"), "approval")
            for item in APPROVAL_KEYS:
                if approval.get(item) is not True:
                    raise ValueError(f"尚未确认 {item}。请先用 --preview-only 生成样张，记录用户认可后再导出。")

        logo_cfg = _confirm_dict(config.get("logo"), "logo")
        if logo_cfg.get("mode") not in ("alpha", "color-key"):
            raise ValueError("logo.mode 须为 alpha 或 color-key。")
        _confirm_number(logo_cfg.get("alphaThreshold"), 1, 255, "alphaThreshold", integer=True)
        _confirm_number(logo_cfg.get("masterSize"), 64, 8192, "masterSize", integer=True)
        if logo_cfg["mode"] == "color-key":
            _confirm_color(logo_cfg.get("keyColor"), "色键")
            _confirm_number(logo_cfg.get("keyTolerance"), 0, 254, "色键容差", integer=True)
            _confirm_number(logo_cfg.get("keyFeather"), 0, 255 - logo_cfg["keyTolerance"], "色键羽化", integer=True)

        source = _resolve_file(logo_cfg.get("path"), config_dir, "Logo 源文件", allowed_exts=(".png",))
        archive = _resolve_file(
            logo_cfg["archive"], config_dir, "归档底稿",
            allowed_exts=(".png", ".jpg", ".jpeg", ".webp", ".svg", ".pdf", ".psd", ".ai"),
        ) if logo_cfg.get("archive") else None
        discussion = None
        if args.discussion:
            discussion = _resolve_file(args.discussion, config_dir, "讨论记录", allowed_exts=(".md",))

        palette = _confirm_dict(config.get("palette"), "palette")
        if not palette:
            raise ValueError("请至少记录一种 Logo 代表色。")
        for role, hv in palette.items():
            _confirm_color(hv, role)

        surfaces = _confirm_dict(config.get("surfaces"), "surfaces")
        for mode in ("light", "dark"):
            surf = _confirm_dict(surfaces.get(mode), f"surfaces.{mode}")
            for role in ("name", "background"):
                _confirm_color(surf.get(role), f"{mode} {role}")
            if subtitle_text:
                _confirm_color(surf.get("subtitle"), f"{mode} subtitle")

        weights = _confirm_dict(config.get("weights"), "weights")
        if set(weights.keys()) != {"bolder", "heavier"}:
            raise ValueError("请设置 bolder 和 heavier 两档字重。")
        for wk in ("bolder", "heavier"):
            wobj = _confirm_dict(weights.get(wk), f"weights.{wk}")
            for role in ("titleStroke", "subtitleStroke"):
                _confirm_number(wobj.get(role), 0, 30, f"{wk} {role}")

        layouts = _confirm_list(config.get("layouts"), "layouts")
        if not (1 <= len(layouts) <= 3):
            raise ValueError("请选择一种至三种组合布局。")
        seen_keys = set()
        needed_lines = set()
        for li, lay in enumerate(layouts):
            lay = _confirm_dict(lay, f"layouts[{li}]")
            lk = lay.get("key", "")
            if not isinstance(lk, str) or not LAYOUT_KEY_RE.match(lk) or lk in seen_keys:
                raise ValueError("布局 key 须唯一且使用小写英文。")
            seen_keys.add(lk)
            if lay.get("direction") not in ("horizontal", "vertical"):
                raise ValueError("布局方向须为 horizontal 或 vertical。")
            _confirm_number(lay.get("lines"), 1, 2, "名称行数", integer=True)
            _confirm_number(lay.get("width"), 320, 5000, "画布宽度", integer=True)
            _confirm_number(lay.get("height"), 320, 5000, "画布高度", integer=True)
            needed_lines.add(int(lay["lines"]))

        two_line = config.get("twoLineName") if config.get("twoLineName") is not None else []
        if 2 in needed_lines:
            if not isinstance(two_line, list) or len(two_line) != 2:
                raise ValueError("双行布局需要 twoLineName 中的两行文字。")
            for row in two_line:
                _confirm_title(row, "双行名称")

        font_cfg = _confirm_dict(config.get("font"), "font")
        _confirm_title(font_cfg.get("family"), "字体名称 font.family")
        for style_k in ("nameStyle", "subtitleStyle"):
            if font_cfg.get(style_k) not in ("regular", "italic"):
                raise ValueError("字形须为 regular 或 italic。")

        default_fonts = pathlib.Path(__file__).resolve().parent.parent / "assets/fonts"
        fonts: dict[str, pathlib.Path | None] = {
            "regular": default_fonts / "CormorantGaramond[wght].ttf",
            "italic": default_fonts / "CormorantGaramond-Italic[wght].ttf",
            "license": default_fonts / "OFL.txt",
        }
        if font_cfg.get("regular") or font_cfg.get("italic") or font_cfg.get("license"):
            fonts["regular"] = _resolve_file(font_cfg.get("regular"), config_dir, "字体 regular 文件", allowed_exts=(".ttf", ".otf"))
            fonts["license"] = _resolve_file(font_cfg.get("license"), config_dir, "字体 license 文件", allowed_exts=(".txt", ".md"), allow_no_ext_names=("LICENSE", "OFL"))
            fonts["italic"] = _resolve_file(font_cfg["italic"], config_dir, "斜体字体", allowed_exts=(".ttf", ".otf")) if font_cfg.get("italic") else None

        uses_italic = (font_cfg["nameStyle"] == "italic") or (bool(subtitle_text) and font_cfg["subtitleStyle"] == "italic")
        if uses_italic and fonts["italic"] is None:
            raise ValueError("所选字形需要斜体字体文件。")
    except (KeyError, ValueError, TypeError, AttributeError, json.JSONDecodeError) as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 2

    output.parent.mkdir(parents=True, exist_ok=True)
    stage = pathlib.Path(tempfile.mkdtemp(prefix=".brand-kit-build-", dir=output.parent))
    try:
        mark = _get_cutout(source, logo_cfg, Image)
        m_size = int(logo_cfg["masterSize"])
        master = Image.new("RGBA", (m_size, m_size), (0, 0, 0, 0))
        pad = max(2, int(math.floor(m_size * 0.045)))
        _fit_paste(master, mark, pad, pad, m_size - pad * 2, m_size - pad * 2, Image)

        comp_dir = stage / "brand-kit/compositions"
        elem_dir = stage / "brand-kit/elements"
        comp_dir.mkdir(parents=True, exist_ok=True)

        if not args.preview_only:
            for sub in ("logo/source", "logo/png", "logo/icons", "brand-kit/fonts", "brand-kit/elements"):
                (stage / sub).mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, stage / "logo/source/original.png")
            logo_cfg["path"] = "logo/source/original.png"
            if archive is not None:
                ref_name = "reference" + archive.suffix
                shutil.copy2(archive, stage / f"logo/source/{ref_name}")
                logo_cfg["archive"] = f"logo/source/{ref_name}"
            for fk, fp in fonts.items():
                if fp is not None:
                    ext = ".txt" if fk == "license" else fp.suffix
                    rel = f"brand-kit/fonts/{fk}{ext}"
                    shutil.copy2(fp, stage / rel)
                    font_cfg[fk] = rel

            cutout_path = stage / f"logo/{slug}-cutout.png"
            mark.save(cutout_path, format="PNG")
            master.save(stage / f"logo/{slug}-master.png", format="PNG")
            shutil.copy2(cutout_path, elem_dir / f"{slug}-mark.png")

            png_dir = stage / "logo/png"
            for px in PNG_SIZES:
                icon = master.resize((px, px), Image.Resampling.LANCZOS)
                icon.save(png_dir / f"{slug}-{px}.png", format="PNG")
            _write_ico(stage / "logo/icons/favicon.ico", FAVICON_SIZES, png_dir, slug)
            _write_ico(stage / f"logo/icons/{slug}-windows.ico", WIN_ICO_SIZES, png_dir, slug)

        name_font = fonts["italic"] if font_cfg["nameStyle"] == "italic" else fonts["regular"]
        sub_font = fonts["italic"] if font_cfg["subtitleStyle"] == "italic" else fonts["regular"]
        assert name_font is not None and sub_font is not None

        for mode in ("light", "dark"):
            surf = config["surfaces"][mode]
            for wk, wcfg in weights.items():
                names_map: dict[int, Any] = {}
                for lc in needed_lines:
                    rows = [config["name"]] if lc == 1 else list(two_line)
                    img_t = _render_text_image(rows, name_font, 360, surf["name"], float(wcfg["titleStroke"]), Image, ImageDraw, ImageFont)
                    names_map[lc] = img_t
                    if not args.preview_only:
                        label = "single" if lc == 1 else "double"
                        img_t.save(elem_dir / f"name-{label}-line-{wk}-{mode}.png", format="PNG")
                sub_img = None
                if subtitle_text:
                    sub_img = _render_text_image([subtitle_text], sub_font, 210, surf["subtitle"], float(wcfg["subtitleStroke"]), Image, ImageDraw, ImageFont)
                    if not args.preview_only:
                        sub_img.save(elem_dir / f"subtitle-{wk}-{mode}.png", format="PNG")
                for lay in layouts:
                    _save_composition(comp_dir / f"{lay['key']}-{wk}-{mode}.png", lay, mark, names_map[int(lay["lines"])], sub_img, Image)

        proof_path = stage / ("preview.png" if args.preview_only else "brand-kit/preview.png")
        _save_preview(proof_path, comp_dir, config, master, fonts["regular"], Image, ImageDraw, ImageFont)

        if args.preview_only:
            proof_dir = stage / "proof"
            proof_dir.mkdir(parents=True, exist_ok=True)
            shutil.move(str(proof_path), str(proof_dir / "preview.png"))
            shutil.move(str(proof_dir), str(output))
        else:
            if discussion is not None:
                (stage / "process").mkdir(parents=True, exist_ok=True)
                shutil.copy2(discussion, stage / "process/README.md")
            (stage / "brand.json").write_text(json.dumps(config, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            _write_readmes(stage, config, Image)
            shutil.move(str(stage), str(output))
            stage = None

        print(f"[OK] 品牌套件已导出至：{output}")
        return 0
    except Exception as exc:
        print(f"[ERROR] 导出失败：{exc}", file=sys.stderr)
        return 1
    finally:
        if stage is not None and stage.exists():
            shutil.rmtree(stage, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
