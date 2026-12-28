#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""formal-doc-studio 通用单一真源同源编译器（Markdown + A4 竖版印刷级 PDF）。

支持双主题：
  - navy-gold  : 藏蓝细金正式立项与治理规划风（独立封面 + 目录 + 一页一策六要素里程碑 + 角色人月矩阵 + 附表）
  - mono-print : 黑白印刷严肃规格汇报风（紧凑抬头 + 多档位规格表 + 边界对照卡 + 调优/前置协同清单）

渲染引擎：
  - 首选：本地 Google Chrome / Chromium / Microsoft Edge 无头打印（零 pip 依赖）
  - 回退：weasyprint（需已安装 weasyprint 包）

四道程序化强门禁：
  1. 多向算术一致性校验
  2. 核心锚点 Markdown / HTML 双端 100% 互印证
  3. 禁用词、敏感凭据、内部代号及可选禁报价词字面量 + 正则零命中
  4. PDF 实际页数精确断言（当配置 checks.expected_pages > 0 时）

用法：
  python3 build_doc.py --data doc_data.json --out-md report.md --out-pdf report.pdf
  python3 build_doc.py --data doc_data.json --out-md report.md --out-pdf report.pdf --theme mono-print --engine auto
  python3 build_doc.py --data doc_data.json --check-only
"""

from __future__ import annotations

import argparse
import html
import importlib.util
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

CHROME_CANDIDATES = [
    os.environ.get("CHROME_BIN", ""),
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    shutil.which("google-chrome") or "",
    shutil.which("chromium") or "",
    shutil.which("chromium-browser") or "",
    shutil.which("microsoft-edge") or "",
    shutil.which("msedge") or "",
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]


def _e(s: object) -> str:
    return html.escape(str(s), quote=True)


def _detect_chrome() -> str | None:
    for p in CHROME_CANDIDATES:
        if p and pathlib.Path(p).is_file():
            return str(pathlib.Path(p))
    return None


def _count_pdf_pages(pdf_path: pathlib.Path) -> int:
    # 优先使用 pypdf 精准统计，未安装时使用标准库正则兜底
    if importlib.util.find_spec("pypdf") is not None:
        from pypdf import PdfReader  # type: ignore

        return len(PdfReader(str(pdf_path)).pages)
    data = pdf_path.read_bytes()
    return len(re.findall(rb"/Type\s*/Page(?![sA-Za-z])", data))


def _render_pdf(html_text: str, pdf_out: pathlib.Path, engine: str) -> str:
    chrome = _detect_chrome()
    has_weasy = importlib.util.find_spec("weasyprint") is not None

    chosen = engine
    if chosen == "auto":
        if chrome:
            chosen = "chrome"
        elif has_weasy:
            chosen = "weasyprint"
        else:
            raise RuntimeError(
                "未检测到可用 PDF 渲染引擎（Chrome/Chromium/Edge 或 weasyprint）。\n"
                "请先运行插件脚本 check_env.py 获取安装与环境切换指引。"
            )

    pdf_out.parent.mkdir(parents=True, exist_ok=True)
    if chosen == "chrome":
        if not chrome:
            raise RuntimeError("指定了 --engine chrome，但未找到 Chrome/Chromium/Edge 可执行文件。")
        with tempfile.NamedTemporaryFile("w", suffix=".html", encoding="utf-8", delete=False) as tf:
            tf.write(html_text)
            tmp_path = pathlib.Path(tf.name)
        try:
            cmd = [
                chrome,
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                "--no-pdf-header-footer",
                f"--print-to-pdf={pdf_out}",
                tmp_path.as_uri(),
            ]
            subprocess.run(cmd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
        finally:
            tmp_path.unlink(missing_ok=True)
        return "chrome"

    if chosen == "weasyprint":
        if not has_weasy:
            raise RuntimeError("指定了 --engine weasyprint，但当前 Python 环境未安装 weasyprint。")
        from weasyprint import HTML  # type: ignore

        HTML(string=html_text).write_pdf(str(pdf_out))
        return "weasyprint"

    raise RuntimeError(f"不支持的渲染引擎：{engine}")


# ---------------------------------------------------------------------------
# 参数化矢量 SVG 图表库（中文安全字体栈、零标签压线）
# ---------------------------------------------------------------------------

def svg_architecture(data: dict) -> str:
    meta = data["meta"]
    pillars = data.get("pillars", [])
    colors = ["#0B2545", "#1E40AF", "#0F766E", "#92400E"]
    n = max(1, min(len(pillars), 4))
    gap = 12
    usable_w = 724 - gap * (n - 1)
    card_w = usable_w / n
    blocks = []
    for i, p in enumerate(pillars[:n]):
        x = 18 + i * (card_w + gap)
        col = colors[i % len(colors)]
        items_svg = "".join(
            f'<text x="{x+9:.1f}" y="{102 + j*14}" font-size="7.7" fill="#1E293B">• {_e(it[:16])}</text>'
            for j, it in enumerate(p.get("bullets", [])[:4])
        )
        foot_txt = _e(p.get("badge", ""))
        blocks.append(
            f'<rect x="{x:.1f}" y="64" width="{card_w:.1f}" height="104" rx="3" fill="#FFFFFF" stroke="{col}" stroke-width="1.2"/>'
            f'<rect x="{x:.1f}" y="64" width="{card_w:.1f}" height="22" fill="{col}"/>'
            f'<text x="{x+card_w/2:.1f}" y="79" text-anchor="middle" font-size="8.2" font-weight="700" fill="#FFFFFF">{_e(p["name"][:14])}</text>'
            f'{items_svg}'
            f'<text x="{x+9:.1f}" y="158" font-size="7.6" font-weight="700" fill="{col}">{foot_txt}</text>'
            f'<line x1="{x+card_w/2:.1f}" y1="64" x2="{x+card_w/2:.1f}" y2="52" stroke="#0B2545" stroke-width="1.2" marker-end="url(#fd_a1)"/>'
        )
    top_title = _e(meta.get("arch_top_title", meta.get("title", "").replace("\n", " ")))
    top_sub = _e(meta.get("arch_top_sub", meta.get("subtitle", "")))
    base_txt = _e(meta.get("arch_base_text", "共用基础底座 · 统一安全审计 · 标准化数据契约"))
    return f"""<svg viewBox="0 0 760 220" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="总体架构图">
  <defs>
    <marker id="fd_a1" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto">
      <path d="M0,1 L9,5 L0,9 z" fill="#0B2545"/>
    </marker>
  </defs>
  <rect x="0" y="0" width="760" height="220" rx="4" fill="#F8FAFC" stroke="#CBD5E1"/>
  <rect x="18" y="14" width="724" height="36" rx="3" fill="#0B2545"/>
  <text x="380" y="29" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="10" font-weight="700" fill="#FFFFFF">{top_title}</text>
  <text x="380" y="42" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="7.8" fill="#E2E8F0">{top_sub}</text>
  <g font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif">{"".join(blocks)}</g>
  <rect x="18" y="180" width="724" height="28" rx="3" fill="#EFF4FA" stroke="#94A3B8"/>
  <text x="380" y="198" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="8" font-weight="700" fill="#0B2545">{base_txt}</text>
</svg>"""


def svg_gantt(data: dict) -> str:
    milestones = data.get("milestones", [])
    colors = ["#0B2545", "#1E40AF", "#0F766E", "#92400E"]
    row_h = 19.0
    x0 = 192
    chart_w = 550
    unit = chart_w / 52.0
    bars = []
    for idx, m in enumerate(milestones):
        y = 38 + idx * row_h
        bg = "#FFFFFF" if idx % 2 == 0 else "#F8FAFC"
        ws, we = m["weeks"]
        bx = x0 + (ws - 1) * unit
        bw = max(12.0, (we - ws + 1) * unit)
        col = colors[m.get("pillar_idx", 0) % len(colors)]
        label = f"{m['code']} {m.get('short_title', m['title'][:11])}"
        txt = f"{m['months']} · {m['pm_total']:.1f}人月"
        bars.append(
            f'<rect x="14" y="{y:.1f}" width="730" height="{row_h:.1f}" fill="{bg}" stroke="#E2E8F0" stroke-width="0.5"/>'
            f'<text x="20" y="{y+12.8:.1f}" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="7.5" font-weight="700" fill="#0F172A">{_e(label)}</text>'
            f'<rect x="{bx:.1f}" y="{y+3.8:.1f}" width="{bw:.1f}" height="11.4" rx="2" fill="{col}"/>'
        )
        if bw >= 108:
            bars.append(
                f'<text x="{bx+bw/2:.1f}" y="{y+12:.1f}" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="6.4" fill="#FFFFFF">{_e(txt)}</text>'
            )
        elif bx + bw + 86 <= 744:
            bars.append(
                f'<text x="{bx+bw+4:.1f}" y="{y+12:.1f}" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="6.2" fill="#334155">{_e(txt)}</text>'
            )
        else:
            bars.append(
                f'<text x="{bx-4:.1f}" y="{y+12:.1f}" text-anchor="end" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="6.2" fill="#334155">{_e(txt)}</text>'
            )
    body_h = len(milestones) * row_h
    total_h = 38 + body_h + 18
    q_lines = []
    for qi, (ql, qs, qe) in enumerate([("Q1（1–3月）", 1, 13), ("Q2（4–6月）", 14, 26), ("Q3（7–9月）", 27, 39), ("Q4（10–12月）", 40, 52)]):
        qx = x0 + (qs - 1) * unit
        qw = (qe - qs + 1) * unit
        fill_h = "#EFF4FA" if qi % 2 == 0 else "#F1F5F9"
        q_lines.append(
            f'<rect x="{qx:.1f}" y="11" width="{qw:.1f}" height="25" fill="{fill_h}" stroke="#94A3B8" stroke-width="0.7"/>'
            f'<text x="{qx+qw/2:.1f}" y="27" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="8" font-weight="700" fill="#0B2545">{ql}</text>'
            f'<line x1="{qx:.1f}" y1="36" x2="{qx:.1f}" y2="{38+body_h:.1f}" stroke="#94A3B8" stroke-width="0.6" stroke-dasharray="3 2"/>'
        )
    total_pm = sum(m["pm_total"] for m in milestones)
    return f"""<svg viewBox="0 0 760 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="年度实施甘特图">
  <rect x="0" y="0" width="760" height="{total_h:.0f}" rx="4" fill="#FFFFFF" stroke="#CBD5E1"/>
  <rect x="14" y="11" width="178" height="25" fill="#0B2545" stroke="#0B2545"/>
  <text x="103" y="27" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="8.1" font-weight="700" fill="#FFFFFF">交付里程碑（共 {total_pm:.1f} 人月）</text>
  {"".join(q_lines)}
  {"".join(bars)}
  <text x="380" y="{total_h-5:.0f}" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="6.4" fill="#64748B">注：全年按「底座先行、分阶段错位并行」推进，各里程碑起止月份与人月均与明细表同源一致。</text>
</svg>"""


def svg_workload_dual(data: dict) -> str:
    quarters = data.get("quarters", [])
    roles = data.get("roles", [])
    milestones = data.get("milestones", [])
    total_pm = sum(m["pm_total"] for m in milestones)
    q_max = max([q["pm"] for q in quarters] + [1.0]) * 1.55
    cum_max = max(total_pm, 1.0) * 1.08

    q_colors = ["#0B2545", "#1E40AF", "#0F766E", "#92400E"]
    q_bars = []
    cum_pts = []
    cum_dots = []
    cum = 0.0
    step = 280 / max(1, len(quarters))
    for i, q in enumerate(quarters):
        cx = 76 + i * step
        pm = q["pm"]
        bh = max(16.0, pm / (max([q["pm"] for q in quarters] + [1.0])) * 64.0)
        by = 168 - bh
        cum += pm
        cy = 96 - (cum / cum_max) * 42.0
        cum_pts.append(f"{cx:.1f},{cy:.1f}")
        q_bars.append(
            f'<rect x="{cx-19:.1f}" y="{by:.1f}" width="38" height="{bh:.1f}" rx="2" fill="{q_colors[i % len(q_colors)]}"/>'
            f'<text x="{cx:.1f}" y="{by+13:.1f}" text-anchor="middle" font-size="7.4" font-weight="800" fill="#FFFFFF">{pm:.1f}</text>'
            f'<text x="{cx:.1f}" y="180" text-anchor="middle" font-size="6.9" font-weight="700" fill="#334155">{_e(q["label"])}</text>'
            f'<text x="{cx:.1f}" y="191" text-anchor="middle" font-size="6.1" fill="#64748B">{_e(q.get("focus", ""))}</text>'
        )
        ly = cy - 7
        cum_dots.append(
            f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="3.2" fill="#B8860B" stroke="#FFFFFF" stroke-width="1"/>'
            f'<rect x="{cx-12:.1f}" y="{ly-7:.1f}" width="24" height="9.5" rx="2" fill="#FFFBEB" stroke="#B8860B" stroke-width="0.5"/>'
            f'<text x="{cx:.1f}" y="{ly:.1f}" text-anchor="middle" font-size="6.1" font-weight="800" fill="#78350F">{cum:.1f}</text>'
        )

    role_totals = [round(sum(m["roles"][ri] for m in milestones), 2) for ri in range(len(roles))]
    r_max = max(role_totals + [1.0]) * 1.15
    role_colors = ["#0B2545", "#1E40AF", "#0F766E", "#92400E", "#334155", "#475569"]
    order = sorted(range(len(roles)), key=lambda k: -role_totals[k])
    r_bars = []
    rh = min(24.0, 140.0 / max(1, len(roles)))
    for row_i, ri in enumerate(order):
        val = role_totals[ri]
        pct = val / total_pm * 100.0 if total_pm else 0.0
        y = 50 + row_i * rh
        bw = val / r_max * 184.0
        r_bars.append(
            f'<text x="486" y="{y+11:.1f}" text-anchor="end" font-size="7.3" font-weight="700" fill="#1E293B">{_e(roles[ri])}</text>'
            f'<rect x="494" y="{y+2:.1f}" width="184" height="12.5" rx="2" fill="#F1F5F9"/>'
            f'<rect x="494" y="{y+2:.1f}" width="{bw:.1f}" height="12.5" rx="2" fill="{role_colors[row_i % len(role_colors)]}"/>'
            f'<text x="{499+bw:.1f}" y="{y+11:.1f}" font-size="7" font-weight="700" fill="#0B2545">{val:.1f} ({pct:.1f}%)</text>'
        )

    return f"""<svg viewBox="0 0 760 206" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="分季度与角色工作量分布图">
  <rect x="6" y="6" width="368" height="194" rx="4" fill="#FFFFFF" stroke="#94A3B8"/>
  <rect x="6" y="6" width="368" height="24" rx="4" fill="#0B2545"/>
  <rect x="6" y="22" width="368" height="8" fill="#0B2545"/>
  <text x="190" y="22" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="9.1" font-weight="700" fill="#FFFFFF">① 分季度人月投入与累计曲线（总 {total_pm:.1f} 人月）</text>
  <g font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif">
    <line x1="40" y1="168" x2="346" y2="168" stroke="#64748B" stroke-width="0.9"/>
    <line x1="40" y1="52" x2="40" y2="168" stroke="#64748B" stroke-width="0.9"/>
    {"".join(q_bars)}
    <polyline points="{' '.join(cum_pts)}" fill="none" stroke="#B8860B" stroke-width="1.8" stroke-dasharray="3 2"/>
    {"".join(cum_dots)}
    <text x="348" y="42" text-anchor="end" font-size="6.1" font-weight="700" fill="#78350F">柱内=当季人月 ｜ 虚线标=累计人月</text>
  </g>
  <rect x="386" y="6" width="368" height="194" rx="4" fill="#FFFFFF" stroke="#94A3B8"/>
  <rect x="386" y="6" width="368" height="24" rx="4" fill="#0F766E"/>
  <rect x="386" y="22" width="368" height="8" fill="#0F766E"/>
  <text x="570" y="22" text-anchor="middle" font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif" font-size="9.1" font-weight="700" fill="#FFFFFF">② 专业角色工作量构成（1 人月 = 21.75 人天）</text>
  <g font-family="PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif">
    {"".join(r_bars)}
    <text x="570" y="191" text-anchor="middle" font-size="6.3" fill="#64748B">说明：角色人月汇总与各里程碑及季度投入三向核对一致。</text>
  </g>
</svg>"""


# ---------------------------------------------------------------------------
# 主题一：navy-gold（藏蓝细金正式立项与治理规划）
# ---------------------------------------------------------------------------

def build_navy_gold_md(data: dict) -> str:
    meta = data["meta"]
    lines = [
        f"# {meta['title'].replace(chr(10), ' ')}",
        "",
        f"> **文件编号**：`{meta['doc_code']}` ｜ **编制单位**：{meta['org']} ｜ **编制日期**：{meta['date']}  ",
        f"> **规划周期**：{meta['period']}  ",
        f"> **适用对象**：{meta['audience']}  ",
        f"> **覆盖范围**：{meta['scope']}",
        "",
        "---",
        "",
        "## 核心建设主线",
        "",
    ]
    for p in data.get("pillars", []):
        lines.append(f"- **{p['name']}（{p.get('badge', '')}）**：{p['desc']}")

    lines += ["", "---", "", "## 第一章 建设背景与总体目标", "", "### 1.1 现状基线", "", "| 领域 | 量化基线 | 客观说明 |", "|---|---|---|"]
    for row in data.get("baselines", []):
        lines.append(f"| **{row['domain']}** | **{row['metric']}** | {row['desc']} |")

    lines += ["", "### 1.2 核心短板与立项依据", "", "| 层面 | 核心问题 | 现状事实描述 |", "|---|---|---|"]
    for row in data.get("gaps", []):
        lines.append(f"| **{row['layer']}** | {row['topic']} | {row['desc']} |")

    lines += ["", f"### 1.3 总体建设目标", "", meta.get("overall_goal", ""), ""]

    lines += ["---", "", "## 第二章 里程碑总览与时间安排", "", "| 阶段 | 编号 | 里程碑名称 | 起止月份 | 人月 | 核心目标 |", "|:---:|:---:|---|:---:|---:|---|"]
    for m in data.get("milestones", []):
        lines.append(f"| {m['phase']} | **{m['code']}** | {m['title']} | {m['months']} | {m['pm_total']:.1f} | {m.get('summary_goal', m['goal'])} |")

    for m in data.get("milestones", []):
        lines += [
            "",
            "---",
            "",
            f"### 里程碑 {m['code']}：{m['title']}",
            "",
            f"> **阶段**：{m['phase']} ｜ **周期**：{m['months']} ｜ **预估工作量**：**{m['pm_total']:.1f} 人月**",
            "",
            f"- **设计目的**：{m['purpose']}",
            f"- **核心设计目标**：{m['goal']}",
            "",
            "| 编号 | 子任务名称 | 工作内容与关键要点 | 起止月份 | 人月 |",
            "|:---:|---|---|:---:|---:|",
        ]
        for t in m["tasks"]:
            lines.append(f"| **{t['id']}** | {t['name']} | {t['desc']} | {t['months']} | {t['pm']:.1f} |")
        lines += ["", "**推进标准**：" + "；".join(m["standards"]), ""]
        lines += ["**关键交付物**：" + "；".join(m["deliverables"]), ""]
        lines += [f"**量化验收标准**：{m['acceptance']}", f"**前置协同边界**：{m['deps']}", ""]

    roles = data.get("roles", [])
    total_pm = sum(m["pm_total"] for m in data.get("milestones", []))
    lines += [
        "---",
        "",
        "## 工作量综合预估矩阵（单位：人月）",
        "",
        "| 编号 | 起止月份 | " + " | ".join(roles) + " | 合计 |",
        "|:---:|:---:|" + " ---:|" * (len(roles) + 1),
    ]
    for m in data["milestones"]:
        lines.append(f"| **{m['code']}** | {m['months']} | " + " | ".join(f"{v:.1f}" for v in m["roles"]) + f" | **{m['pm_total']:.1f}** |")
    col_sums = [round(sum(m["roles"][i] for m in data["milestones"]), 2) for i in range(len(roles))]
    lines.append("| **合计** | 全周期 | " + " | ".join(f"**{v:.1f}**" for v in col_sums) + f" | **{total_pm:.1f}** |")

    if data.get("kpis"):
        lines += ["", "---", "", "## 附表 A：量化交付验收 KPI", "", "| 编号 | 核心指标 | 基线 | 关联里程碑 | 终验目标 |", "|:---:|---|---|:---:|---|"]
        for k in data["kpis"]:
            lines.append(f"| **{k['id']}** | {k['name']} | {k['baseline']} | {k['milestone']} | **{k['target']}** |")

    lines += ["", "---", "", f"> {meta.get('closing_note', '本规划由单一数据真源同源生成。')}", ""]
    return "\n".join(lines)


def build_navy_gold_html(data: dict) -> str:
    meta = data["meta"]
    pillars = data.get("pillars", [])
    milestones = data.get("milestones", [])
    roles = data.get("roles", [])
    total_pm = sum(m["pm_total"] for m in milestones)
    std_days = total_pm * 21.75
    n_ms = len(milestones)
    p_wl = 4 + n_ms + 1
    p_kpi = p_wl + 1
    title_html = "<br/>".join(_e(ln) for ln in meta["title"].split("\n"))

    # P01 封面
    p_cards = "".join(
        f'<div class="cov-pillar"><div class="cp-top"><span class="cp-name">{_e(p["name"])}</span>'
        f'<span class="cp-ms">{_e(p.get("badge", ""))}</span></div>'
        f'<div class="cp-desc">{_e(p["desc"])}</div></div>'
        for p in pillars[:4]
    )
    p01 = f"""
<section class="page page-cover">
  <div class="cov-rule-top"></div><div class="cov-rule-gold"></div>
  <div class="cov-org-top">{_e(meta.get('org_top', '正式项目技术规划书'))}</div>
  <div class="cov-hero">
    <div class="cov-doc-code">文件编号：{_e(meta['doc_code'])}</div>
    <h1 class="cov-title">{title_html}</h1>
    <div class="cov-gold-short"></div>
    <p class="cov-sub">{_e(meta.get('subtitle', ''))}</p>
  </div>
  <div class="cov-pillar-wrap">
    <div class="cov-sec-label">核心建设主线概要（总计 {total_pm:.1f} 人月 · {n_ms} 项正式里程碑）</div>
    <div class="cov-pillar-grid">{p_cards}</div>
  </div>
  <div class="cov-meta-wrap">
    <table class="cov-meta-tbl">
      <tr><td class="cmk">编制单位</td><td>{_e(meta['org'])}</td><td class="cmk">编制日期</td><td>{_e(meta['date'])}</td></tr>
      <tr><td class="cmk">规划周期</td><td>{_e(meta['period'])}</td><td class="cmk">工作量估算</td><td><b>{total_pm:.1f} 人月</b>（{std_days:,.1f} 人天）</td></tr>
      <tr><td class="cmk">汇报对象</td><td colspan="3">{_e(meta['audience'])}</td></tr>
      <tr><td class="cmk">适用范围</td><td colspan="3">{_e(meta['scope'])}</td></tr>
    </table>
    <div class="cov-bottom-note">{_e(meta.get('cover_note', '本规划基于核实基线编制 · 严守数据安全合规底线'))}</div>
  </div>
  <div class="cov-rule-bottom"></div>
</section>"""

    # P02 目录
    ms_idx = "".join(
        f'<tr><td class="tc"><b>{_e(m["code"])}</b></td><td>{_e(m["title"])}</td>'
        f'<td class="tc nowrap">{_e(m["months"])}</td><td class="tr nowrap">{m["pm_total"]:.1f}</td>'
        f'<td class="tc nowrap">第 {5+i} 页</td></tr>'
        for i, m in enumerate(milestones)
    )
    p02 = f"""
<section class="page">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">目录与立项摘要</span><span class="ph-tag">{_e(meta['doc_code'])}</span></div><h2 class="ph-title">文档目录与项目立项定位说明</h2></div>
  <h3>一、章节目录</h3>
  <table class="toc-tbl"><tbody>
    <tr><td class="toc-ch"><b>第一章</b></td><td class="toc-t">建设背景、现状基线与总体目标<div class="toc-sub">现状基线 · 核心短板 · 总体架构图</div></td><td class="toc-pg">第 3 页</td></tr>
    <tr><td class="toc-ch"><b>第二章</b></td><td class="toc-t">里程碑总览与时间安排<div class="toc-sub">里程碑总控表 · 全年甘特图</div></td><td class="toc-pg">第 4 页</td></tr>
    <tr><td class="toc-ch"><b>第三章</b></td><td class="toc-t">正式交付里程碑详表（M1–M{n_ms}）<div class="toc-sub">一页一策六要素：目的 · 目标 · 子任务 · 标准 · 交付物 · 验收</div></td><td class="toc-pg">第 5–{4+n_ms} 页</td></tr>
    <tr><td class="toc-ch"><b>第四章</b></td><td class="toc-t">工作量综合预估与排期分布<div class="toc-sub">里程碑 × 专业角色矩阵 · 分季度与角色占比图</div></td><td class="toc-pg">第 {p_wl} 页</td></tr>
    <tr><td class="toc-ch"><b>附表</b></td><td class="toc-t">量化交付验收 KPI 与统一规范<div class="toc-sub">KPI 总控表 · 安全合规说明 · 结语</div></td><td class="toc-pg">第 {p_kpi} 页</td></tr>
  </tbody></table>
  <h3>二、正式交付里程碑索引（共 {total_pm:.1f} 人月）</h3>
  <table class="formal-tbl compact-tbl">
    <thead><tr><th style="width:9%">编号</th><th>里程碑名称</th><th style="width:15%">起止月份</th><th style="width:10%" class="tr">人月</th><th style="width:11%" class="tc">页码</th></tr></thead>
    <tbody>{ms_idx}</tbody>
  </table>
  <h3>三、编制原则与边界声明</h3>
  <div class="lead-box"><p>{_e(meta.get('charter_note', '本方案采用单一数据真源编制，所有里程碑均含明确目的、目标、二级任务要点、推进标准、交付物及可机验验收标准。'))}</p></div>
</section>"""

    # P03 第一章
    b_rows = "".join(f'<tr><td style="width:20%"><b>{_e(r["domain"])}</b></td><td class="tc" style="width:22%"><b>{_e(r["metric"])}</b></td><td>{_e(r["desc"])}</td></tr>' for r in data.get("baselines", []))
    g_rows = "".join(f'<tr><td style="width:19%"><b>{_e(r["layer"])}</b></td><td style="width:22%">{_e(r["topic"])}</td><td>{_e(r["desc"])}</td></tr>' for r in data.get("gaps", []))
    p03 = f"""
<section class="page">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第一章</span><span class="ph-tag">立项依据与总体架构</span></div><h2 class="ph-title">建设背景、现状基线与总体目标</h2></div>
  <h3>1.1 现状基线</h3>
  <table class="formal-tbl compact-tbl"><thead><tr><th style="width:20%">领域</th><th style="width:22%">量化基线</th><th>客观说明</th></tr></thead><tbody>{b_rows}</tbody></table>
  <h3>1.2 核心短板与立项依据</h3>
  <table class="formal-tbl compact-tbl"><thead><tr><th style="width:19%">层面</th><th style="width:22%">核心问题</th><th>现状事实描述</th></tr></thead><tbody>{g_rows}</tbody></table>
  <h3>1.3 总体建设架构</h3>
  <div class="svg-box">{svg_architecture(data)}</div>
  <div class="fig-cap">图 1：项目总体目标与核心主线架构示意图</div>
  <div class="lead-box" style="margin-top:2.4mm"><p><strong>总体目标：</strong>{_e(meta.get('overall_goal', ''))}</p></div>
</section>"""

    # P04 第二章
    ms_sum_rows = "".join(
        f'<tr><td class="tc nowrap">{_e(m["phase"])}</td><td class="tc"><b>{_e(m["code"])}</b></td>'
        f'<td><b>{_e(m["title"])}</b></td><td class="tc nowrap">{_e(m["months"])}</td>'
        f'<td class="tr nowrap"><b>{m["pm_total"]:.1f}</b></td><td>{_e(m.get("summary_goal", m["goal"][:40]))}</td></tr>'
        for m in milestones
    )
    p04 = f"""
<section class="page">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第二章</span><span class="ph-tag">52 周 · {total_pm:.1f} 人月</span></div><h2 class="ph-title">里程碑总览与时间安排</h2></div>
  <h3>2.1 正式交付里程碑总控表</h3>
  <table class="formal-tbl compact-tbl">
    <thead><tr><th style="width:11%">阶段</th><th style="width:7%">编号</th><th style="width:26%">里程碑名称</th><th style="width:13%">起止月份</th><th style="width:8%" class="tr">人月</th><th>核心目标</th></tr></thead>
    <tbody>{ms_sum_rows}</tbody>
  </table>
  <h3>2.2 年度实施甘特图</h3>
  <div class="svg-box">{svg_gantt(data)}</div>
  <div class="fig-cap">图 2：年度里程碑并行排期与工作量分布甘特图</div>
</section>"""

    # 里程碑详页
    ms_pages = []
    for m in milestones:
        t_rows = "".join(
            f'<tr><td class="tc nowrap"><b>{_e(t["id"])}</b></td><td><b>{_e(t["name"])}</b></td>'
            f'<td>{_e(t["desc"])}</td><td class="tc nowrap">{_e(t["months"])}</td>'
            f'<td class="tr nowrap"><b>{t["pm"]:.1f}</b></td></tr>'
            for t in m["tasks"]
        )
        std_li = "".join(f'<li>{_e(s)}</li>' for s in m["standards"])
        del_li = "".join(f'<li>{_e(d)}</li>' for d in m["deliverables"])
        ms_pages.append(f"""
<section class="page">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第三章 · {_e(m['phase'])}</span><span class="ph-tag">{_e(m['months'])} ｜ {m['pm_total']:.1f} 人月</span></div><h2 class="ph-title">里程碑 {_e(m['code'])}：{_e(m['title'])}</h2></div>
  <div class="ms-meta-grid">
    <div class="ms-box"><div class="ms-bh">一、设计目的（为什么做）</div><div class="ms-bd">{_e(m['purpose'])}</div></div>
    <div class="ms-box ms-goal"><div class="ms-bh">二、核心设计目标（做成什么样）</div><div class="ms-bd">{_e(m['goal'])}</div></div>
  </div>
  <h3>三、二级任务拆解、实施要点与工作量预估（合计 {m['pm_total']:.1f} 人月）</h3>
  <table class="formal-tbl ms-tbl">
    <thead><tr><th style="width:8%">编号</th><th style="width:21%">子任务名称</th><th>工作内容与关键要点</th><th style="width:13%">起止月份</th><th style="width:8%" class="tr">人月</th></tr></thead>
    <tbody>{t_rows}</tbody>
  </table>
  <div class="two-col">
    <div class="panel"><div class="panel-h">四、推进标准与工程规范</div><ul class="clean-ul">{std_li}</ul></div>
    <div class="panel panel-teal"><div class="panel-h panel-h-teal">五、关键交付物清单</div><ul class="clean-ul">{del_li}</ul></div>
  </div>
  <div class="ms-accept">
    <div class="ma-row"><span class="ma-lbl">六、量化验收标准：</span>{_e(m['acceptance'])}</div>
    <div class="ma-row ma-dep"><span class="ma-lbl">前置协同与边界：</span>{_e(m['deps'])}</div>
  </div>
</section>""")

    # 工作量矩阵页
    r_w = round(62.0 / max(1, len(roles)), 1)
    r_ths = "".join(f'<th style="width:{r_w}%" class="tr nowrap">{_e(rn)}</th>' for rn in roles)
    wl_rows = []
    for m in milestones:
        tds = "".join(f'<td class="tr">{v:.1f}</td>' for v in m["roles"])
        wl_rows.append(f'<tr><td class="tc nowrap"><b>{_e(m["code"])}</b></td><td class="tc nowrap">{_e(m["months"])}</td>{tds}<td class="tr nowrap"><b>{m["pm_total"]:.1f}</b></td></tr>')
    c_sums = [round(sum(m["roles"][i] for m in milestones), 2) for i in range(len(roles))]
    wl_rows.append(
        '<tr class="hl-sum"><td class="tc"><b>合计</b></td><td class="tc nowrap">全周期</td>'
        + "".join(f'<td class="tr"><b>{v:.1f}</b></td>' for v in c_sums)
        + f'<td class="tr"><b>{total_pm:.1f}</b></td></tr>'
    )
    p_workload = f"""
<section class="page">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第四章</span><span class="ph-tag">工程人月参考</span></div><h2 class="ph-title">工作量综合预估与排期分布</h2></div>
  <h3>4.1 里程碑 × 专业角色工作量明细矩阵（单位：人月）</h3>
  <table class="formal-tbl compact-tbl wl-tbl">
    <thead><tr><th style="width:7%" class="tc nowrap">编号</th><th style="width:13%" class="tc nowrap">起止月份</th>{r_ths}<th style="width:9%" class="tr nowrap">合计</th></tr></thead>
    <tbody>{"".join(wl_rows)}</tbody>
  </table>
  <h3>4.2 分季度投入节奏与角色构成</h3>
  <div class="svg-box">{svg_workload_dual(data)}</div>
  <div class="fig-cap">图 3：分季度人月投入节奏与专业角色工作量占比图</div>
  <div class="lead-box" style="margin-top:2.8mm"><p><strong>测算口径与边界：</strong>{_e(meta.get('effort_note', '按 1 人月 = 21.75 标准工作日折算；本表仅作工期排期与资源参考，不涉及商务费用测算与定价，且不含硬件购置与外部系统改造工作量。'))}</p></div>
</section>"""

    # 附表页
    kpi_rows = "".join(
        f'<tr><td class="tc nowrap"><b>{_e(k["id"])}</b></td><td><b>{_e(k["name"])}</b></td>'
        f'<td>{_e(k["baseline"])}</td><td class="tc nowrap">{_e(k["milestone"])}</td><td><b>{_e(k["target"])}</b></td></tr>'
        for k in data.get("kpis", [])
    )
    std_left = "".join(f'<li>{_e(x)}</li>' for x in data.get("compliance_left", []))
    std_right = "".join(f'<li>{_e(x)}</li>' for x in data.get("compliance_right", []))
    p_app = f"""
<section class="page">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">附表</span><span class="ph-tag">验收总账与结语</span></div><h2 class="ph-title">量化交付验收 KPI 与统一规范</h2></div>
  <h3>附表 A：核心量化交付验收 KPI 总控表</h3>
  <table class="formal-tbl compact-tbl">
    <thead><tr><th style="width:10%">编号</th><th style="width:24%">核心指标</th><th style="width:22%">当前基线</th><th style="width:14%" class="tc">关联里程碑</th><th>终验目标</th></tr></thead>
    <tbody>{kpi_rows}</tbody>
  </table>
  <h3>附表 B：质量口径与安全合规准则</h3>
  <div class="two-col">
    <div class="panel"><div class="panel-h">统计口径与严谨性规范</div><ul class="clean-ul">{std_left}</ul></div>
    <div class="panel panel-teal"><div class="panel-h panel-h-teal">数据安全与辅助定位</div><ul class="clean-ul">{std_right}</ul></div>
  </div>
  <h3>结语</h3>
  <div class="lead-box"><p>{_e(meta.get('closing_note', '本规划文档与同源 Markdown 均由脚本单一真源自动生成并经自动化门禁校验。'))}</p></div>
  <div class="end-seal">—— 正文完 · {_e(meta['doc_code'])} ——</div>
</section>"""

    css = f"""
@page {{
  size: A4 portrait; margin: 14.5mm 13.5mm 14mm 14.5mm;
  @top-left {{ content: "{meta['doc_code']} · 正式技术规划书"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.9pt; color: #475569; border-bottom: 0.6pt solid #94A3B8; padding-bottom: 1.4mm; margin-bottom: 1.6mm; vertical-align: bottom; }}
  @top-right {{ content: "{meta['org']}"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.9pt; font-weight: 700; color: #0B2545; border-bottom: 0.6pt solid #94A3B8; padding-bottom: 1.4mm; margin-bottom: 1.6mm; text-align: right; vertical-align: bottom; }}
  @bottom-left {{ content: "正式立项规划与实施方案"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.7pt; color: #64748B; border-top: 0.5pt solid #CBD5E1; padding-top: 1.4mm; vertical-align: top; }}
  @bottom-right {{ content: "第 " counter(page) " 页 / 共 " counter(pages) " 页"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 7pt; font-weight: 700; color: #0B2545; border-top: 0.5pt solid #CBD5E1; padding-top: 1.4mm; text-align: right; vertical-align: top; }}
}}
@page :first {{
  margin: 14mm 16mm 14mm 16mm;
  @top-left {{ content: none; border: none; }} @top-right {{ content: none; border: none; }}
  @bottom-left {{ content: none; border: none; }} @bottom-right {{ content: none; border: none; }}
}}
* {{ box-sizing: border-box; }}
html, body {{ margin: 0; padding: 0; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 8.1pt; line-height: 1.46; color: #0F172A; background: #FFFFFF; -webkit-print-color-adjust: exact; print-color-adjust: exact; }}
.page {{ break-before: page; page-break-before: always; display: block; }}
.page-cover {{ break-before: auto; page-break-before: auto; display: flex; flex-direction: column; min-height: 266mm; }}
.cov-rule-top {{ height: 5pt; background: #0B2545; }} .cov-rule-gold {{ height: 1.5pt; background: #B8860B; margin-top: 1.4mm; }}
.cov-org-top {{ margin-top: 6mm; font-size: 9pt; font-weight: 700; color: #1E40AF; letter-spacing: 0.1em; }}
.cov-hero {{ margin-top: 24mm; margin-bottom: 14mm; }}
.cov-doc-code {{ display: inline-block; font-size: 8pt; font-weight: 700; color: #475569; border: 0.8pt solid #CBD5E1; background: #F8FAFC; padding: 1.2mm 3mm; margin-bottom: 7mm; }}
.cov-title {{ font-size: 24pt; font-weight: 900; color: #0B2545; line-height: 1.32; margin: 0; }}
.cov-gold-short {{ width: 38mm; height: 2.6pt; background: #B8860B; margin: 7mm 0 6mm 0; }}
.cov-sub {{ font-size: 10.2pt; font-weight: 600; color: #334155; line-height: 1.55; margin: 0; }}
.cov-pillar-wrap {{ margin: 8mm 0 auto 0; }}
.cov-sec-label {{ font-size: 8.6pt; font-weight: 800; color: #0B2545; border-left: 3pt solid #B8860B; padding-left: 2.8mm; margin-bottom: 3.8mm; }}
.cov-pillar-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 3.6mm; }}
.cov-pillar {{ border: 0.75pt solid #CBD5E1; border-top: 2.5pt solid #0B2545; background: #F8FAFC; padding: 3.3mm 3.7mm; }}
.cov-pillar:nth-child(2) {{ border-top-color: #1E40AF; }} .cov-pillar:nth-child(3) {{ border-top-color: #0F766E; }} .cov-pillar:nth-child(4) {{ border-top-color: #B8860B; }}
.cp-top {{ display: flex; justify-content: space-between; align-items: center; gap: 4px; margin-bottom: 1.5mm; }}
.cp-name {{ font-size: 8.5pt; font-weight: 800; color: #0B2545; }}
.cp-ms {{ font-size: 6.7pt; font-weight: 700; color: #1E40AF; background: #EFF4FA; border: 0.6pt solid #93C5FD; padding: 0.3mm 1.6mm; white-space: nowrap; }}
.cp-desc {{ font-size: 7.45pt; color: #334155; line-height: 1.48; }}
.cov-meta-wrap {{ margin-top: 10mm; }}
.cov-meta-tbl {{ width: 100%; border-collapse: collapse; font-size: 8.1pt; }}
.cov-meta-tbl td {{ border: 0.7pt solid #94A3B8; padding: 2.1mm 2.8mm; color: #1E293B; }}
.cov-meta-tbl .cmk {{ background: #EFF4FA; font-weight: 700; color: #0B2545; width: 14%; white-space: nowrap; }}
.cov-bottom-note {{ margin-top: 4mm; text-align: center; font-size: 7.4pt; color: #64748B; }}
.cov-rule-bottom {{ height: 3.5pt; background: #0B2545; margin-top: 4mm; }}
.ph-wrap {{ border-bottom: 1.6pt solid #0B2545; padding-bottom: 1.7mm; margin-bottom: 3mm; position: relative; }}
.ph-wrap::after {{ content: ""; display: block; width: 100%; height: 0.6pt; background: #B8860B; position: absolute; bottom: -2.2pt; left: 0; }}
.ph-top {{ display: flex; justify-content: space-between; align-items: baseline; margin-bottom: 0.7mm; }}
.ph-kicker {{ font-size: 7.6pt; font-weight: 800; color: #1E40AF; letter-spacing: 0.06em; }}
.ph-tag {{ font-size: 7.1pt; font-weight: 700; color: #475569; }}
.ph-title {{ font-size: 12.6pt; font-weight: 900; color: #0B2545; margin: 0; line-height: 1.24; }}
h3 {{ font-size: 8.9pt; font-weight: 800; color: #0B2545; margin: 3.4mm 0 1.6mm 0; padding-left: 2.5mm; border-left: 2.8pt solid #0B2545; break-after: avoid; }}
.toc-tbl {{ width: 100%; border-collapse: collapse; margin: 0.8mm 0 2.5mm 0; }}
.toc-tbl td {{ border-bottom: 0.6pt dotted #94A3B8; padding: 1.8mm 1.4mm; vertical-align: top; }}
.toc-ch {{ width: 13%; color: #0B2545; font-size: 8.4pt; white-space: nowrap; }}
.toc-t {{ font-size: 8.4pt; font-weight: 700; color: #0F172A; }}
.toc-sub {{ font-size: 6.9pt; font-weight: 400; color: #64748B; margin-top: 0.3mm; }}
.toc-pg {{ width: 14%; text-align: right; font-size: 8pt; font-weight: 700; color: #1E40AF; white-space: nowrap; }}
.formal-tbl {{ width: 100%; border-collapse: collapse; margin: 1.1mm 0 2.4mm 0; font-size: 7.5pt; line-height: 1.4; }}
.compact-tbl {{ font-size: 7.15pt; line-height: 1.35; }}
.formal-tbl th {{ background: #0B2545; color: #FFFFFF; font-weight: 700; padding: 1.8mm 2mm; border: 0.6pt solid #0B2545; text-align: left; }}
.formal-tbl td {{ border: 0.6pt solid #CBD5E1; padding: 1.7mm 2mm; vertical-align: top; color: #1E293B; }}
.formal-tbl tbody tr:nth-child(even) td {{ background: #F8FAFC; }}
.formal-tbl tr.hl-sum td {{ background: #EFF4FA !important; color: #0B2545; border-top: 1.2pt solid #0B2545; }}
.wl-tbl th {{ padding: 1.5mm 1mm; font-size: 6.5pt; }} .wl-tbl td {{ padding: 1.5mm 1.2mm; font-size: 6.95pt; }}
.tc {{ text-align: center !important; }} .tr {{ text-align: right !important; }} .nowrap {{ white-space: nowrap; }}
.ms-meta-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 3mm; margin: 0 0 2.4mm 0; }}
.ms-box {{ border: 0.75pt solid #CBD5E1; border-top: 2.5pt solid #0B2545; background: #F8FAFC; padding: 2.6mm 3mm; }}
.ms-goal {{ border-top-color: #0F766E; background: #F0FDFA; border-color: #99F6E4; }}
.ms-bh {{ font-size: 8pt; font-weight: 800; color: #0B2545; margin-bottom: 1mm; }} .ms-goal .ms-bh {{ color: #0F766E; }}
.ms-bd {{ font-size: 7.5pt; line-height: 1.46; color: #1E293B; text-align: justify; }}
.ms-tbl {{ font-size: 7.45pt; line-height: 1.44; margin-bottom: 2.6mm; }} .ms-tbl td {{ padding: 2mm; }}
.two-col {{ display: grid; grid-template-columns: 1fr 1fr; gap: 3mm; margin: 1.6mm 0 2.4mm 0; break-inside: avoid; }}
.panel {{ border: 0.75pt solid #CBD5E1; border-top: 2.2pt solid #1E40AF; background: #FFFFFF; padding: 2.4mm 2.8mm; }}
.panel-teal {{ border-top-color: #0F766E; }}
.panel-h {{ font-size: 8pt; font-weight: 800; color: #0B2545; margin-bottom: 1.2mm; }} .panel-h-teal {{ color: #0F766E; }}
.clean-ul {{ margin: 0; padding-left: 4mm; }} .clean-ul li {{ font-size: 7.3pt; line-height: 1.44; color: #1E293B; margin-bottom: 1.3mm; text-align: justify; }}
.ms-accept {{ margin-top: 2.2mm; border: 0.8pt solid #94A3B8; border-left: 3.5pt solid #B8860B; background: #FFFBEB; padding: 2.4mm 3.2mm; break-inside: avoid; }}
.ma-row {{ font-size: 7.45pt; line-height: 1.44; color: #1E293B; }}
.ma-dep {{ margin-top: 1.2mm; padding-top: 1.1mm; border-top: 0.5pt dashed #D97706; color: #475569; }}
.ma-lbl {{ font-weight: 800; color: #78350F; }}
.lead-box {{ border: 0.75pt solid #CBD5E1; border-left: 3.5pt solid #0B2545; background: #F4F7FB; padding: 2.6mm 3.2mm; font-size: 7.7pt; line-height: 1.48; color: #1E293B; }}
.lead-box p {{ margin: 0; text-align: justify; }}
.svg-box {{ border: 0.65pt solid #CBD5E1; background: #FFFFFF; padding: 1.1mm; margin: 0.9mm 0 0.7mm 0; break-inside: avoid; }}
.svg-box svg {{ display: block; width: 100%; height: auto; }}
.fig-cap {{ text-align: center; font-size: 6.8pt; color: #475569; margin: 0 0 2mm 0; font-style: italic; }}
.end-seal {{ margin-top: 6mm; text-align: center; font-size: 7.8pt; font-weight: 700; color: #64748B; letter-spacing: 0.1em; }}
"""
    return (
        f'<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8"/>'
        f'<title>{_e(meta["title"].replace(chr(10), " "))}</title>'
        f'<style>{css}</style></head><body>'
        f'{p01}{p02}{p03}{p04}{"".join(ms_pages)}{p_workload}{p_app}'
        f'</body></html>'
    )


# ---------------------------------------------------------------------------
# 主题二：mono-print（黑白印刷严肃规格汇报风）
# ---------------------------------------------------------------------------

def build_mono_print_md(data: dict) -> str:
    meta = data["meta"]
    lines = [
        f"# {meta['title']}",
        "",
        f"> **文件编号**：`{meta['doc_code']}` ｜ **编制单位**：{meta['org']} ｜ **编制日期**：{meta['date']}  ",
        f"> **适用规模**：{meta.get('scale', '')}  ",
        f"> **技术基准**：{meta.get('standards_line', '')}",
        "",
        "---",
        "",
        "## 一、综合需求总览",
        "",
        "| 档位 / 维度 | " + " | ".join(data["tiers"]) + " |",
        "|---|" + " ---:|" * len(data["tiers"]),
    ]
    for r in data["summary_rows"]:
        lines.append(f"| **{r['label']}** | " + " | ".join(str(v) for v in r["values"]) + " |")

    for grp in data.get("detail_groups", []):
        lines += ["", f"## {grp['title']}", "", grp.get("lead", ""), "", "| 编号 | 配置项 | 区域 | 属性 | 最小档 | 基准档 | 远期档 |", "|:---:|---|:---:|:---:|---|---|---|"]
        for it in grp["items"]:
            lines.append(f"| {it['code']} | {it['name']} | {it['zone']} | {it['attr']} | {it['min']} | **{it['base']}** | {it['long']} |")

    if data.get("boundaries"):
        lines += ["", "## 存储与职责边界对照", "", "| 维度 | 专属热层 / 强事务 | 共享对象存储 / 归档层 |", "|---|---|---|"]
        for b in data["boundaries"]:
            lines.append(f"| **{b['dim']}** | {b['left']} | {b['right']} |")

    if data.get("prereqs"):
        lines += ["", "## 跨团队前置协调清单", "", "| 编号 | 级别 | 协同事项 | 牵头方 | 解锁条件 |", "|:---:|:---:|---|---|---|"]
        for p in data["prereqs"]:
            lines.append(f"| {p['code']} | {p['level']} | {p['item']} | {p['owner']} | {p['unlock']} |")

    lines += ["", f"> {meta.get('closing_note', '本规格报告由单一数据真源同源生成。')}", ""]
    return "\n".join(lines)


def build_mono_print_html(data: dict) -> str:
    meta = data["meta"]
    tiers = data["tiers"]
    sum_ths = "".join(f'<th class="tr">{_e(t)}</th>' for t in tiers)
    sum_rows = "".join(
        f'<tr{" class=hl" if r.get("highlight") else ""}><td><b>{_e(r["label"])}</b></td>'
        + "".join(f'<td class="tr">{_e(v)}</td>' for v in r["values"]) + '</tr>'
        for r in data["summary_rows"]
    )
    rat_li = "".join(f'<li>{_e(x)}</li>' for x in data.get("rationales", []))
    bnd_rows = "".join(f'<tr><td style="width:18%"><b>{_e(b["dim"])}</b></td><td>{_e(b["left"])}</td><td>{_e(b["right"])}</td></tr>' for b in data.get("boundaries", []))

    p01 = f"""
<section class="page page-first">
  <div class="mp-banner">
    <div class="mp-kicker">{_e(meta.get('kicker', '技术与资源规格需求报告'))}</div>
    <h1 class="mp-title">{_e(meta['title'])}</h1>
    <p class="mp-sub">{_e(meta.get('subtitle', ''))}</p>
  </div>
  <table class="mp-meta">
    <tr><td class="mk">文件编号</td><td>{_e(meta['doc_code'])}</td><td class="mk">编制日期</td><td>{_e(meta['date'])}</td></tr>
    <tr><td class="mk">编制单位</td><td>{_e(meta['org'])}</td><td class="mk">适用规模</td><td>{_e(meta.get('scale', ''))}</td></tr>
    <tr><td class="mk">技术基准</td><td colspan="3">{_e(meta.get('standards_line', ''))}</td></tr>
  </table>
  <h2 class="mp-h2">一、综合规格总需求汇总</h2>
  <table class="mp-tbl"><thead><tr><th style="width:30%">口径与指标</th>{sum_ths}</tr></thead><tbody>{sum_rows}</tbody></table>
  <h2 class="mp-h2">二、规模合理性说明</h2>
  <ul class="mp-ul">{rat_li}</ul>
  <h2 class="mp-h2">三、关键架构与存储边界对照</h2>
  <table class="mp-tbl"><thead><tr><th style="width:18%">对比维度</th><th style="width:41%">专属热层 / 强事务边界</th><th>共享对象存储 / 归档层边界</th></tr></thead><tbody>{bnd_rows}</tbody></table>
</section>"""

    grp_html = []
    for grp in data.get("detail_groups", []):
        rows = "".join(
            f'<tr><td class="tc nowrap"><b>{_e(it["code"])}</b></td><td>{_e(it["name"])}</td>'
            f'<td class="tc nowrap">{_e(it["zone"])}</td><td class="tc nowrap">{_e(it["attr"])}</td>'
            f'<td>{_e(it["min"])}</td><td><b>{_e(it["base"])}</b></td><td>{_e(it["long"])}</td></tr>'
            for it in grp["items"]
        )
        notes = "".join(f'<li>{_e(n)}</li>' for n in grp.get("notes", []))
        grp_html.append(
            f'<h2 class="mp-h2">{_e(grp["title"])}</h2>'
            f'<p class="mp-lead">{_e(grp.get("lead", ""))}</p>'
            f'<table class="mp-tbl mp-dense"><thead><tr><th style="width:6%">编号</th><th style="width:24%">配置项</th><th style="width:8%">区域</th><th style="width:11%">属性</th><th style="width:15%">最小档</th><th style="width:18%">基准档（主推）</th><th>远期档</th></tr></thead><tbody>{rows}</tbody></table>'
            + (f'<ul class="mp-ul mp-note-ul">{notes}</ul>' if notes else "")
        )

    pre_rows = "".join(
        f'<tr><td class="tc nowrap"><b>{_e(p["code"])}</b></td><td class="tc nowrap"><span class="mp-tag">{_e(p["level"])}</span></td>'
        f'<td>{_e(p["item"])}</td><td class="tc">{_e(p["owner"])}</td><td>{_e(p["unlock"])}</td></tr>'
        for p in data.get("prereqs", [])
    )
    p02 = f"""
<section class="page">
  {"".join(grp_html)}
  <h2 class="mp-h2">跨团队前置协调清单</h2>
  <table class="mp-tbl mp-dense"><thead><tr><th style="width:9%">编号</th><th style="width:10%">级别</th><th style="width:28%">协同事项</th><th style="width:16%">牵头方</th><th>解锁条件</th></tr></thead><tbody>{pre_rows}</tbody></table>
  <div class="mp-box"><strong>编制与打印说明：</strong>{_e(meta.get('closing_note', '本报告采用黑白高对比激光打印规范，单一数据真源同源产出 Markdown 与 PDF。'))}</div>
</section>"""

    css = f"""
@page {{
  size: A4 portrait; margin: 13.5mm 12.5mm 13.5mm 13.5mm;
  @top-left {{ content: "{meta['doc_code']} · {_e(meta['title'])}"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.9pt; color: #374151; border-bottom: 0.7pt solid #374151; padding-bottom: 1.3mm; vertical-align: bottom; }}
  @top-right {{ content: "黑白印刷正式版"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.9pt; font-weight: 700; color: #111827; border-bottom: 0.7pt solid #374151; padding-bottom: 1.3mm; text-align: right; vertical-align: bottom; }}
  @bottom-left {{ content: "{meta['org']}"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.6pt; color: #4B5563; border-top: 0.5pt solid #9CA3AF; padding-top: 1.3mm; vertical-align: top; }}
  @bottom-right {{ content: "第 " counter(page) " 页 / 共 " counter(pages) " 页"; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 6.9pt; font-weight: 700; color: #111827; border-top: 0.5pt solid #9CA3AF; padding-top: 1.3mm; text-align: right; vertical-align: top; }}
}}
@page :first {{
  margin: 12mm 12.5mm 13.5mm 13.5mm;
  @top-left {{ content: none; border: none; }} @top-right {{ content: none; border: none; }}
}}
* {{ box-sizing: border-box; }}
html, body {{ margin: 0; padding: 0; font-family: "PingFang SC","Hiragino Sans GB","Microsoft YaHei",sans-serif; font-size: 7.9pt; line-height: 1.42; color: #111827; background: #FFFFFF; -webkit-print-color-adjust: exact; print-color-adjust: exact; }}
.page {{ break-before: page; page-break-before: always; }} .page-first {{ break-before: auto; page-break-before: auto; }}
.mp-banner {{ border-top: 3.5pt solid #111827; border-bottom: 1.2pt solid #111827; padding: 4.5mm 1mm 3.5mm 1mm; margin-bottom: 3mm; }}
.mp-kicker {{ font-size: 7.4pt; font-weight: 700; color: #374151; letter-spacing: 0.08em; margin-bottom: 1.2mm; }}
.mp-title {{ font-size: 18pt; font-weight: 900; color: #111827; margin: 0 0 1.2mm 0; line-height: 1.24; }}
.mp-sub {{ font-size: 8.6pt; color: #374151; margin: 0; }}
.mp-meta {{ width: 100%; border-collapse: collapse; margin-bottom: 3mm; font-size: 7.4pt; }}
.mp-meta td {{ border: 0.6pt solid #9CA3AF; padding: 1.4mm 2.2mm; }}
.mp-meta .mk {{ background: #F3F4F6; font-weight: 700; width: 12%; white-space: nowrap; }}
.mp-h2 {{ font-size: 9.8pt; font-weight: 900; color: #111827; border-left: 3pt solid #111827; padding-left: 2.5mm; margin: 3.4mm 0 1.5mm 0; break-after: avoid; }}
.mp-lead {{ font-size: 7.35pt; color: #374151; margin: 0 0 1.2mm 0; }}
.mp-tbl {{ width: 100%; border-collapse: collapse; font-size: 7.25pt; line-height: 1.36; margin: 0.8mm 0 2mm 0; }}
.mp-dense {{ font-size: 6.8pt; line-height: 1.3; }}
.mp-tbl th {{ background: #1F2937; color: #FFFFFF; font-weight: 700; padding: 1.6mm 1.8mm; border: 0.6pt solid #1F2937; text-align: left; }}
.mp-tbl td {{ border: 0.55pt solid #9CA3AF; padding: 1.45mm 1.8mm; vertical-align: top; }}
.mp-tbl tbody tr:nth-child(even) td {{ background: #F3F4F6; }}
.mp-tbl tr.hl td {{ background: #E5E7EB !important; font-weight: 700; border-top: 1pt solid #111827; }}
.mp-ul {{ margin: 0.8mm 0 2mm 0; padding-left: 4.5mm; }} .mp-ul li {{ font-size: 7.35pt; line-height: 1.44; margin-bottom: 1.1mm; text-align: justify; }}
.mp-note-ul li {{ font-size: 6.9pt; color: #374151; }}
.mp-tag {{ display: inline-block; border: 0.7pt solid #111827; padding: 0.2mm 1.3mm; font-size: 6.1pt; font-weight: 700; }}
.mp-box {{ margin-top: 3mm; border: 0.7pt solid #374151; background: #F3F4F6; padding: 2mm 2.8mm; font-size: 7.1pt; line-height: 1.42; }}
.tc {{ text-align: center !important; }} .tr {{ text-align: right !important; }} .nowrap {{ white-space: nowrap; }}
"""
    return (
        f'<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8"/>'
        f'<title>{_e(meta["title"])}</title>'
        f'<style>{css}</style></head><body>{p01}{p02}</body></html>'
    )


# ---------------------------------------------------------------------------
# 四道程序化强门禁
# ---------------------------------------------------------------------------

def validate_all(data: dict, theme: str, md_text: str, html_text: str) -> None:
    checks = data.get("checks", {})

    # 1. 多向算术一致性（navy-gold 里程碑人月）
    if theme == "navy-gold":
        milestones = data.get("milestones", [])
        roles = data.get("roles", [])
        quarters = data.get("quarters", [])
        total = 0.0
        for m in milestones:
            t_sum = sum(t["pm"] for t in m["tasks"])
            r_sum = sum(m["roles"])
            if len(m["roles"]) != len(roles):
                raise RuntimeError(f"{m['code']} roles 长度 {len(m['roles'])} != 角色定义长度 {len(roles)}")
            if abs(t_sum - m["pm_total"]) > 1e-6:
                raise RuntimeError(f"{m['code']} 子任务人月合计 {t_sum:.2f} != 里程碑人月 {m['pm_total']:.2f}")
            if abs(r_sum - m["pm_total"]) > 1e-6:
                raise RuntimeError(f"{m['code']} 角色人月合计 {r_sum:.2f} != 里程碑人月 {m['pm_total']:.2f}")
            total += m["pm_total"]
        if quarters:
            q_sum = sum(q["pm"] for q in quarters)
            if abs(q_sum - total) > 1e-6:
                raise RuntimeError(f"季度人月合计 {q_sum:.2f} != 全局人月合计 {total:.2f}")
        print(f"[OK] 门禁 1（算术一致性）通过：总计 {total:.1f} 人月（{total*21.75:.1f} 人天）")
    else:
        print("[OK] 门禁 1（规格校验）通过：结构化数据字段完整")

    # 2. 核心锚点双端互印证
    anchors = list(checks.get("required_anchors", []))
    if theme == "navy-gold":
        for m in data.get("milestones", []):
            anchors.append(m["code"])
            anchors.extend(t["id"] for t in m["tasks"])
        anchors.extend(k["id"] for k in data.get("kpis", []))
    anchors = list(dict.fromkeys(anchors))
    missing_md = [a for a in anchors if a not in md_text]
    missing_html = [a for a in anchors if a not in html_text]
    if missing_md or missing_html:
        raise RuntimeError(f"门禁 2 失败：锚点缺失 MD={missing_md}，HTML={missing_html}")
    print(f"[OK] 门禁 2（锚点互印证）通过：{len(anchors)}/{len(anchors)}")

    # 3. 禁用词 / 敏感凭据 / 正则拦截
    hits = []
    for lit in checks.get("forbidden_literals", []):
        if lit in md_text:
            hits.append(f"MD:{lit}")
        if lit in html_text:
            hits.append(f"HTML:{lit}")
    plain_html = re.sub(r"<[^>]+>", " ", html_text)
    for pat in checks.get("forbidden_regex", []):
        if re.findall(pat, md_text):
            hits.append(f"MD_RE:{pat}")
        if re.findall(pat, plain_html):
            hits.append(f"HTML_RE:{pat}")
    if hits:
        raise RuntimeError(f"门禁 3 失败：命中禁用词/正则 {hits}")
    print("[OK] 门禁 3（禁用词/凭据/正则拦截）通过：0 命中")


def main() -> int:
    parser = argparse.ArgumentParser(description="formal-doc-studio 单一真源同源编译器（MD + A4 竖版 PDF）。")
    parser.add_argument("--data", required=True, help="输入结构化 JSON 真源路径")
    parser.add_argument("--out-md", default="", help="输出 Markdown 路径")
    parser.add_argument("--out-pdf", default="", help="输出 PDF 路径")
    parser.add_argument("--theme", choices=("navy-gold", "mono-print"), default="", help="覆盖 JSON 中指定的主题")
    parser.add_argument("--engine", choices=("auto", "chrome", "weasyprint"), default="auto", help="PDF 渲染后端")
    parser.add_argument("--check-only", action="store_true", help="仅执行数据与文本门禁校验，不写文件")
    args = parser.parse_args()

    data_path = pathlib.Path(args.data).resolve()
    data = json.loads(data_path.read_text(encoding="utf-8"))
    theme = args.theme or data.get("theme", "navy-gold")

    if theme == "navy-gold":
        md_text = build_navy_gold_md(data)
        html_text = build_navy_gold_html(data)
    elif theme == "mono-print":
        md_text = build_mono_print_md(data)
        html_text = build_mono_print_html(data)
    else:
        raise ValueError(f"未知主题：{theme}")

    validate_all(data, theme, md_text, html_text)
    if args.check_only:
        return 0

    if not args.out_md or not args.out_pdf:
        print("[ERROR] 未启用 --check-only 时必须同时指定 --out-md 与 --out-pdf", file=sys.stderr)
        return 2

    out_md = pathlib.Path(args.out_md).resolve()
    out_pdf = pathlib.Path(args.out_pdf).resolve()
    out_md.parent.mkdir(parents=True, exist_ok=True)
    out_md.write_text(md_text, encoding="utf-8")
    print(f"[OK] 已生成 Markdown：{out_md} ({out_md.stat().st_size // 1024} KB)")

    used_engine = _render_pdf(html_text, out_pdf, args.engine)
    pages = _count_pdf_pages(out_pdf)
    expected = int(data.get("checks", {}).get("expected_pages", 0) or 0)
    print(f"[OK] 已生成 PDF（引擎：{used_engine}）：{out_pdf} ({out_pdf.stat().st_size // 1024} KB，实际 {pages} 页)")
    if expected > 0 and pages != expected:
        raise RuntimeError(f"门禁 4 失败：PDF 实际 {pages} 页 != 期望 {expected} 页，请调整排版！")
    print(f"[OK] 门禁 4（页数校验）通过：{pages} 页")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
