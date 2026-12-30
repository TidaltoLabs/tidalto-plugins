#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""formal-doc-studio 一键脚手架生成器（v0.3.0）。

支持 5 套严肃视觉主题 × 3 种文档原型自由搭配，以及 md / html / pdf / mobile-png 按需组合输出。

用法：
  python3 scaffold_doc.py --out ./my-arch --preset tech-spec --theme warm-editorial --html-layout web --formats md,html,mobile-png
  python3 scaffold_doc.py --out ./my-plan --preset plan --theme crimson-official --formats md,html,pdf,mobile-png
  python3 scaffold_doc.py --out ./my-spec --preset spec --theme gov-slate --orientation landscape --formats md,pdf
  # 兼容旧参数：未传 --preset 时按 --theme 自动映射（mono-print -> spec，其余 -> plan）
"""

from __future__ import annotations

import argparse
import json
import pathlib
import shlex
import shutil
import sys

THEMES = ("navy-gold", "mono-print", "warm-editorial", "gov-slate", "crimson-official")
VALID_FORMATS = {"md", "html", "pdf", "mobile-png"}
PRESET_TEMPLATE_MAP = {
    "plan": "doc_data.navy-gold.json.tpl",
    "spec": "doc_data.mono-print.json.tpl",
    "tech-spec": "doc_data.tech-spec.json.tpl",
}


def _locate_templates_dir() -> pathlib.Path:
    script_dir = pathlib.Path(__file__).resolve().parent
    plugin_root = script_dir.parent.parent.parent
    tpl_dir = plugin_root / "templates"
    if not tpl_dir.is_dir():
        raise FileNotFoundError(f"未找到插件模板目录：{tpl_dir}")
    return tpl_dir


def _parse_formats(raw: str) -> list[str]:
    items = [x.strip().lower() for x in raw.split(",") if x.strip()]
    if not items:
        raise ValueError("--formats 不能为空，可选组合：md,html,pdf,mobile-png")
    invalid = [x for x in items if x not in VALID_FORMATS]
    if invalid:
        raise ValueError(f"--formats 含非法值：{invalid}（仅支持 md, html, pdf, mobile-png）")
    return list(dict.fromkeys(items))


def main() -> int:
    parser = argparse.ArgumentParser(description="生成 formal-doc-studio 正式文档构建脚手架。")
    parser.add_argument("--out", required=True, help="目标输出目录")
    parser.add_argument("--preset", choices=("plan", "spec", "tech-spec"), default="", help="文档原型（未传时按 --theme 自动映射）")
    parser.add_argument("--theme", choices=THEMES, default="navy-gold", help="视觉主题（共 5 套）")
    parser.add_argument("--html-layout", choices=("paginated", "web"), default="paginated", help="HTML 屏显形态（paginated 分页白卡 / web 无分页流式）")
    parser.add_argument("--orientation", choices=("portrait", "landscape"), default="portrait", help="PDF 页面方向（portrait 竖版 / landscape 横版）")
    parser.add_argument("--formats", default="md,html,pdf", help="计划输出格式组合（逗号分隔：md,html,pdf,mobile-png）")
    parser.add_argument("--lang", choices=("zh", "en"), default="zh", help="界面文案语言（zh 简体中文 / en 英文）")
    parser.add_argument("--title", default="", help="文档主标题（可选覆盖样板默认标题）")
    parser.add_argument("--doc-code", default="", help="文件编号（可选覆盖样板默认编号）")
    parser.add_argument("--force", action="store_true", help="允许覆盖目标目录中已存在的文件")
    args = parser.parse_args()

    try:
        formats = _parse_formats(args.formats)
    except ValueError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 2

    preset = args.preset or ("spec" if args.theme == "mono-print" else "plan")
    tpl_dir = _locate_templates_dir()
    out_dir = pathlib.Path(args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    compiler_src = tpl_dir / "build_doc.py.tpl"
    data_src = tpl_dir / PRESET_TEMPLATE_MAP[preset]
    if not compiler_src.is_file() or not data_src.is_file():
        print(f"[ERROR] 缺少样板文件：{compiler_src} 或 {data_src}", file=sys.stderr)
        return 1

    compiler_dst = out_dir / "build_doc.py"
    data_dst = out_dir / "doc_data.json"
    if not args.force and (compiler_dst.exists() or data_dst.exists()):
        print(f"[ERROR] 目标文件已存在（{out_dir}），如需覆盖请追加 --force", file=sys.stderr)
        return 1

    shutil.copyfile(compiler_src, compiler_dst)
    data = json.loads(data_src.read_text(encoding="utf-8"))
    data["preset"] = preset
    data["theme"] = args.theme
    data["lang"] = args.lang

    old_code = data.get("meta", {}).get("doc_code", "")
    if args.title:
        data["meta"]["title"] = args.title
    if args.doc_code:
        data["meta"]["doc_code"] = args.doc_code
        checks = data.get("checks", {})
        if isinstance(checks.get("required_anchors"), list) and old_code:
            checks["required_anchors"] = [args.doc_code if a == old_code else a for a in checks["required_anchors"]]
    data_dst.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    cmd_parts = [f"python3 {shlex.quote(str(compiler_dst))}", f"--data {shlex.quote(str(data_dst))}"]
    if "md" in formats:
        cmd_parts.append(f"--out-md {shlex.quote(str(out_dir / 'report.md'))}")
    if "html" in formats:
        cmd_parts.append(f"--out-html {shlex.quote(str(out_dir / 'report.html'))}")
        if args.html_layout != "paginated":
            cmd_parts.append(f"--html-layout {args.html_layout}")
    if "pdf" in formats:
        cmd_parts.append(f"--out-pdf {shlex.quote(str(out_dir / 'report.pdf'))}")
        if args.orientation != "portrait":
            cmd_parts.append(f"--orientation {args.orientation}")
    if "mobile-png" in formats:
        cmd_parts.append(f"--out-mobile-png {shlex.quote(str(out_dir / 'report_mobile.png'))}")
    cmd_parts.append(f"--formats {','.join(formats)}")
    if args.lang != "zh":
        cmd_parts.append(f"--lang {args.lang}")

    print(f"[OK] 已生成脚手架目录：{out_dir}")
    print(f"  - 构建脚本：{compiler_dst}")
    print(f"  - 数据真源：{data_dst}（原型：{preset}，主题：{args.theme}，语言：{args.lang}，HTML形态：{args.html_layout}，PDF方向：{args.orientation}，格式：{','.join(formats)}）")
    print("\n下一步构建命令：")
    print("  " + " ".join(cmd_parts))
    if "html" in formats:
        verify_script = pathlib.Path(__file__).resolve().parent / "verify_layout.py"
        print("\nHTML 自动化 6 项 DOM/SVG 验收命令（需本地 Chrome/Playwright）：")
        print(f"  python3 {shlex.quote(str(verify_script))} --html {shlex.quote(str(out_dir / 'report.html'))} --mode desktop")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
