#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""formal-doc-studio 一键脚手架生成器。

功能：
  从插件包内 templates/（相对于本脚本上三级目录的 templates/）复制同源构建脚本与
  选定主题样板数据 JSON 到目标目录，并自动替换文档标题与编号，开箱即可运行构建。

用法：
  python3 scaffold_doc.py --out ./my-plan --theme navy-gold --title "2027 年度实施规划" --doc-code "PLAN-2027-V1.0"
  python3 scaffold_doc.py --out ./my-spec --theme mono-print --title "平台服务器资源需求汇报" --doc-code "SPEC-2027-V1.0"
"""

from __future__ import annotations

import argparse
import json
import pathlib
import shutil
import sys


def _locate_templates_dir() -> pathlib.Path:
    # 脚本位于 <plugin_root>/skills/formal-doc-studio/scripts/scaffold_doc.py
    script_dir = pathlib.Path(__file__).resolve().parent
    plugin_root = script_dir.parent.parent.parent
    tpl_dir = plugin_root / "templates"
    if not tpl_dir.is_dir():
        raise FileNotFoundError(f"未找到插件模板目录：{tpl_dir}")
    return tpl_dir


def main() -> int:
    parser = argparse.ArgumentParser(description="生成 formal-doc-studio 正式文档构建脚手架。")
    parser.add_argument("--out", required=True, help="目标输出目录")
    parser.add_argument("--theme", choices=("navy-gold", "mono-print"), default="navy-gold", help="文档视觉主题")
    parser.add_argument("--title", default="", help="文档主标题（可选覆盖样板默认标题）")
    parser.add_argument("--doc-code", default="", help="文件编号（可选覆盖样板默认编号）")
    parser.add_argument("--force", action="store_true", help="允许覆盖目标目录中已存在的文件")
    args = parser.parse_args()

    tpl_dir = _locate_templates_dir()
    out_dir = pathlib.Path(args.out).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    compiler_src = tpl_dir / "build_doc.py.tpl"
    data_src = tpl_dir / f"doc_data.{args.theme}.json.tpl"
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
    old_code = data["meta"].get("doc_code", "")
    if args.title:
        data["meta"]["title"] = args.title
    if args.doc_code:
        data["meta"]["doc_code"] = args.doc_code
        checks = data.get("checks", {})
        if isinstance(checks.get("required_anchors"), list) and old_code:
            checks["required_anchors"] = [
                args.doc_code if a == old_code else a for a in checks["required_anchors"]
            ]
    data_dst.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"[OK] 已生成脚手架目录：{out_dir}")
    print(f"  - 构建脚本：{compiler_dst}")
    print(f"  - 数据真源：{data_dst}（主题：{args.theme}）")
    print("\n下一步命令：")
    print(f"  python3 {compiler_dst} --data {data_dst} --out-md {out_dir / 'report.md'} --out-pdf {out_dir / 'report.pdf'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
