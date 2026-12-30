#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""formal-doc-studio 单一数据真源多载体同源编译器（Markdown / 双轨或无分页 HTML / A4 竖横版 PDF / 移动端窄屏长图 PNG）。

核心能力（v0.3.0，经红队盲审安全加固）：
  1. 支持 JSON（.json）与 YAML（.yaml/.yml，需已安装 PyYAML）单一数据真源。
  2. 多载体按需组合输出：--out-md / --out-html / --out-pdf / --out-mobile-png（+ 可选 --out-mobile-html），
     支持 --formats md,html,pdf,mobile-png 任意组合。仅输出 MD / HTML 时纯 Python >= 3.10 零引擎依赖。
  3. 5 套严肃出版主题 × 3 种文档原型完全解耦：
     - theme : navy-gold | mono-print | warm-editorial | gov-slate | crimson-official
     - preset: plan | spec | tech-spec
  4. 渲染形态：--html-layout paginated|web、--orientation portrait|landscape、--out-mobile-png（390px@2x）。
  5. 安全与门禁加固：
     - CSS @page 严格转义 < / > / " / 反斜杠 / CR / LF；col_widths 严格正则白名单；
     - raw SVG 使用 ElementTree 严格白名单校验（禁 DOCTYPE/ENTITY/script/style/foreignObject/image/a/on*）；
     - 门禁 4A 使用 html.parser 做完整 DOM 级外链、锚点、内联 script 与 SVG/tspan/style 字号扫描；
     - 门禁 3 仅扫描剔除 <style>/<script> 后的纯文本（移除行内标签用空串防正则绕过），大小写不敏感。
"""

from __future__ import annotations

import argparse
import base64
import functools
import hashlib
import html
import html.parser
import http.server
import importlib.util
import json
import math
import os
import pathlib
import re
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from typing import Any

THEMES = ("navy-gold", "mono-print", "warm-editorial", "gov-slate", "crimson-official")
PRESETS = ("plan", "spec", "tech-spec")
FORMATS = ("md", "html", "pdf", "mobile-png")
LANGS = ("zh", "en")

_I18N: dict[str, dict[str, str]] = {
    "zh": {
        "html_lang": "zh-CN",
        "sidebar_aria": "文档目录导航",
        "print_btn": "打印 / 另存 PDF",
        "toggle_btn": "展开 / 收起目录",
        "end_seal": "正文完",
        "page_counter": 'content: "第 " counter(page) " 页 / 共 " counter(pages) " 页";',
        "mob_slice_fmt": "第 {idx} / {total} 节",
        "mono_print_tag": "黑白印刷正式版",
        "doc_code": "文件编号",
        "date": "编制日期",
        "org": "编制单位",
        "status": "文档状态",
        "default_status": "评审定稿",
        "scope": "评审范围",
        "plan_scope": "适用范围",
        "scale": "适用规模",
        "standards": "技术基准",
        "period": "规划周期",
        "effort": "工作量估算",
        "default_kicker_tech": "技术架构与专题评审报告",
        "kind_plan": "正式技术规划书",
        "kind_spec": "资源规格评估报告",
        "kind_tech": "技术架构与评审报告",
        "default_formula_lbl": "核心计算 / 判定规则",
        "section_kicker_fmt": "第 {idx} 节",
    },
    "en": {
        "html_lang": "en",
        "sidebar_aria": "Document Contents",
        "print_btn": "Print / Save PDF",
        "toggle_btn": "Toggle Contents",
        "end_seal": "End of Document",
        "page_counter": 'content: "Page " counter(page) " of " counter(pages);',
        "mob_slice_fmt": "Part {idx} / {total}",
        "mono_print_tag": "Monochrome Print Edition",
        "doc_code": "Doc Code",
        "date": "Date",
        "org": "Author / Unit",
        "status": "Status",
        "default_status": "Final",
        "scope": "Scope",
        "plan_scope": "Scope",
        "scale": "Scale",
        "standards": "Baseline",
        "period": "Timeline",
        "effort": "Effort",
        "default_kicker_tech": "Technical Architecture & Review Report",
        "kind_plan": "Technical Proposal",
        "kind_spec": "Resource Specification Report",
        "kind_tech": "Architecture & Review Report",
        "default_formula_lbl": "Formula / Rule",
        "section_kicker_fmt": "Section {idx}",
    },
}

_KNOWN_TOP_KEYS = {
    "preset", "theme", "lang", "meta", "checks",
    # plan
    "pillars", "baselines", "gaps", "milestones", "roles", "quarters", "kpis", "compliance_left", "compliance_right",
    # spec
    "tiers", "summary_rows", "detail_groups", "rationales", "boundaries", "prereqs",
    # tech-spec
    "sections",
}
_VALID_TECH_BLOCK_TYPES = (
    "lead_box", "paragraph", "kpi_strip", "formula_box", "table",
    "cards_2col", "cards_3col", "callout", "list", "svg",
)
_KNOWN_BLOCK_KEYS = {
    "type", "label", "text", "title", "items", "formula", "note",
    "headers", "rows", "col_widths", "aligns", "compact", "cards",
    "tone", "kind", "caption", "markup", "stages", "footer_note",
    "panels", "gate_bar",
}


def validate_data_schema(data: dict[str, Any], preset: str, theme: str, lang: str) -> None:
    """启动期前置 Schema 校验：拼写错误警告 + 必填结构/类型/列宽/百分比硬错误一次性汇总。"""
    errors: list[str] = []
    if theme not in THEMES:
        errors.append(f"theme={theme!r} 非法（可选：{', '.join(THEMES)}）")
    if preset not in PRESETS:
        errors.append(f"preset={preset!r} 非法（可选：{', '.join(PRESETS)}）")
    if lang not in LANGS:
        errors.append(f"lang={lang!r} 非法（可选：{', '.join(LANGS)}）")

    unknown_top = sorted(k for k in data.keys() if k not in _KNOWN_TOP_KEYS)
    if unknown_top:
        print(f"[WARN] Schema 检测到未知顶层字段（请核对是否拼写错误）：{', '.join(unknown_top)}")

    checks = data.get("checks")
    if checks is not None and not isinstance(checks, dict):
        errors.append("checks 必须是对象（dict）")

    meta = data.get("meta")
    if not isinstance(meta, dict):
        errors.append("meta 必须是对象（dict）")
    else:
        for req_k in ("title", "doc_code", "org", "date"):
            val = meta.get(req_k)
            if not isinstance(val, str) or not val.strip():
                errors.append(f"meta.{req_k} 缺失、为空或非字符串")

    if preset == "plan":
        milestones = data.get("milestones")
        if not isinstance(milestones, list) or not milestones:
            errors.append("plan 原型必须提供非空列表 milestones")
        elif not isinstance(data.get("roles"), list) or not data.get("roles"):
            errors.append("plan 原型必须提供非空列表 roles")
    elif preset == "spec":
        tiers = data.get("tiers")
        if not isinstance(tiers, list) or not tiers:
            errors.append("spec 原型必须提供非空列表 tiers")
        if not isinstance(data.get("summary_rows"), list) or not data.get("summary_rows"):
            errors.append("spec 原型必须提供非空列表 summary_rows")
    elif preset == "tech-spec":
        sections = data.get("sections")
        if not isinstance(sections, list) or not sections:
            errors.append("tech-spec 原型必须提供非空列表 sections")
        else:
            for si, sec in enumerate(sections):
                spath = f"sections[{si}]"
                if not isinstance(sec, dict):
                    errors.append(f"{spath} 必须是对象（dict）")
                    continue
                sec_title = sec.get("title")
                if not isinstance(sec_title, str) or not sec_title.strip():
                    errors.append(f"{spath}.title 缺失、为空或非字符串")
                blocks = sec.get("blocks", [])
                if not isinstance(blocks, list):
                    errors.append(f"{spath}.blocks 必须是列表")
                    continue
                for bi, blk in enumerate(blocks):
                    bpath = f"{spath}.blocks[{bi}]"
                    if not isinstance(blk, dict):
                        errors.append(f"{bpath} 必须是对象（dict）")
                        continue
                    unknown_bk = sorted(k for k in blk.keys() if k not in _KNOWN_BLOCK_KEYS)
                    if unknown_bk:
                        print(f"[WARN] Schema {bpath} 含未知字段（请核对拼写）：{', '.join(unknown_bk)}")
                    bt = str(blk.get("type", ""))
                    if bt not in _VALID_TECH_BLOCK_TYPES:
                        errors.append(f"{bpath}.type={bt!r} 非法（可选：{', '.join(_VALID_TECH_BLOCK_TYPES)}）")
                        continue
                    if bt == "kpi_strip":
                        items = blk.get("items")
                        if not isinstance(items, list) or not items:
                            errors.append(f"{bpath}.items 必须是非空列表")
                        else:
                            for ki, it in enumerate(items):
                                if not isinstance(it, dict) or not str(it.get("label", "")).strip() or not str(it.get("value", "")).strip():
                                    errors.append(f"{bpath}.items[{ki}] 必须包含非空 label 与 value")
                    elif bt in ("cards_2col", "cards_3col"):
                        cards = blk.get("cards")
                        if not isinstance(cards, list) or not cards:
                            errors.append(f"{bpath}.cards 必须是非空列表")
                        else:
                            for ci, c in enumerate(cards):
                                if not isinstance(c, dict) or not str(c.get("title", "")).strip():
                                    errors.append(f"{bpath}.cards[{ci}] 必须包含非空 title")
                    elif bt == "list":
                        if not isinstance(blk.get("items"), list):
                            errors.append(f"{bpath}.items 必须是列表")
                    elif bt == "svg":
                        sk = str(blk.get("kind", "")).strip()
                        if sk not in ("pipeline", "compare", "architecture", "gantt", "workload", "raw"):
                            errors.append(f"{bpath}.kind={sk!r} 非法（可选：pipeline/compare/architecture/gantt/workload/raw）")
                    elif bt == "table":
                        headers = blk.get("headers")
                        rows = blk.get("rows")
                        if not isinstance(headers, list) or not headers:
                            errors.append(f"{bpath}.headers 必须是非空列表")
                            continue
                        if not isinstance(rows, list):
                            errors.append(f"{bpath}.rows 必须是列表")
                            continue
                        ncols = len(headers)
                        cws = blk.get("col_widths")
                        if cws is not None:
                            if not isinstance(cws, list) or len(cws) != ncols:
                                errors.append(f"{bpath}.col_widths 长度须等于 headers 列数（{ncols}）")
                            else:
                                pct_sum = 0.0
                                has_pct = False
                                for wi, w in enumerate(cws):
                                    ws = str(w or "").strip()
                                    if ws:
                                        try:
                                            _safe_col_width(ws)
                                        except ValueError as exc:
                                            errors.append(f"{bpath}.col_widths[{wi}] 非法：{exc}")
                                            continue
                                    if ws.endswith("%"):
                                        try:
                                            fv = float(ws[:-1])
                                            if not math.isfinite(fv) or fv < 0 or fv > 100:
                                                errors.append(f"{bpath}.col_widths[{wi}]={ws!r} 超出 [0%, 100%]")
                                            else:
                                                pct_sum += fv
                                                has_pct = True
                                        except ValueError:
                                            errors.append(f"{bpath}.col_widths[{wi}]={ws!r} 非法百分比")
                                if has_pct and pct_sum > 100.5:
                                    errors.append(f"{bpath}.col_widths 百分比之和 {pct_sum:.1f}% 超过 100%")
                        for ri, row in enumerate(rows):
                            cells = row.get("cells") if isinstance(row, dict) else row
                            if not isinstance(cells, list):
                                errors.append(f"{bpath}.rows[{ri}] 必须是列表或含 cells 的对象")
                            elif len(cells) != ncols:
                                errors.append(f"{bpath}.rows[{ri}] 列数 {len(cells)} != 表头列数 {ncols}")

    if errors:
        msg = "前置数据 Schema 校验失败：\n  - " + "\n  - ".join(errors)
        raise ValueError(msg)

SANS_STACK = '"PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", sans-serif'
SERIF_STACK = '"Songti SC", "STSong", "Noto Serif CJK SC", "Source Han Serif SC", Georgia, serif'
SVG_SANS = "PingFang SC, Hiragino Sans GB, Microsoft YaHei, sans-serif"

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

# 允许出现在自定义 raw SVG 中的安全元素白名单
_RAW_SVG_ALLOWED_TAGS = {
    "svg", "g", "rect", "circle", "ellipse", "line", "polyline",
    "polygon", "path", "text", "tspan", "defs", "marker", "title", "desc",
}
_COL_WIDTH_RE = re.compile(r"^\d+(?:\.\d+)?(?:%|px|mm|pt|em|rem)$")
_BLOCK_TAGS = {
    "div", "p", "section", "article", "header", "footer", "aside", "nav", "main",
    "h1", "h2", "h3", "h4", "h5", "h6", "li", "ul", "ol", "tr", "td", "th",
    "table", "thead", "tbody", "tfoot", "br", "hr", "blockquote", "pre",
}

_SVG_UID = 0


def _next_svg_uid(prefix: str) -> str:
    """生成文档内唯一的 SVG marker id，防止多图全局重名冲突。"""
    global _SVG_UID
    _SVG_UID += 1
    return f"{prefix}_{_SVG_UID}"


def _e(s: object) -> str:
    """HTML 安全转义辅助函数。"""
    return html.escape(str(s), quote=True)


def _inline_html(s: object) -> str:
    """渲染安全行内文本：先转义 HTML，再将成对反引号转为 <code> 标签。"""
    escaped = _e(s)
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", escaped)


def _md_cell(s: object) -> str:
    """转义 Markdown 表格单元格中的竖线与换行，避免破坏表格行结构。"""
    txt = str(s).replace("\r\n", "\n").replace("\r", "\n")
    return txt.replace("|", "\\|").replace("\n", "<br/>")


def _strip_ticks(s: object) -> str:
    return str(s).replace("`", "")


def _clip_text(s: object, limit: int) -> str:
    """安全截断文本并在超出时追加省略号，避免静默丢字误导读者。"""
    txt = str(s)
    return txt if len(txt) <= limit else (txt[: max(1, limit - 1)] + "…")


def _safe_col_width(w: object) -> str:
    """严格白名单校验 table.col_widths，阻断 CSS 属性注入。"""
    s = str(w).strip()
    if not s:
        return ""
    if not _COL_WIDTH_RE.match(s):
        raise ValueError(f"非法的 table.col_widths 取值：{s!r}（仅允许数字加 %/px/mm/pt/em/rem）")
    return s


def _detect_chrome() -> str | None:
    for p in CHROME_CANDIDATES:
        if p and pathlib.Path(p).is_file() and os.access(p, os.X_OK):
            return str(pathlib.Path(p))
    return None


def _chrome_sandbox_flags() -> list[str]:
    """仅在 root、容器环境或显式环境变量下关闭 Chromium 沙箱，桌面环境保持开启。"""
    need_no_sandbox = (
        os.environ.get("FDS_CHROME_NO_SANDBOX") == "1"
        or pathlib.Path("/.dockerenv").exists()
        or (hasattr(os, "geteuid") and os.geteuid() == 0)
    )
    return ["--no-sandbox"] if need_no_sandbox else []


def _pick_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def _load_data(data_path: pathlib.Path) -> dict[str, Any]:
    """根据扩展名加载 JSON 或 YAML 单一数据真源。"""
    if not data_path.is_file():
        raise FileNotFoundError(f"未找到输入数据真源：{data_path}")
    suffix = data_path.suffix.lower()
    raw = data_path.read_text(encoding="utf-8")
    if suffix in (".yaml", ".yml"):
        if importlib.util.find_spec("yaml") is None:
            raise RuntimeError(
                f"检测到 YAML 数据源（{data_path.name}），但当前 Python 环境未安装 PyYAML。\n"
                "请先安装依赖（任选其一）：\n"
                "  uv pip install pyyaml\n"
                "  python3 -m pip install pyyaml"
            )
        import yaml  # type: ignore

        loaded = yaml.safe_load(raw)
    else:
        loaded = json.loads(raw)

    if not isinstance(loaded, dict):
        raise ValueError(f"数据真源根节点必须是对象/映射（dict），实际类型：{type(loaded).__name__}")
    return loaded


def _count_pdf_pages(pdf_path: pathlib.Path) -> int:
    """优先使用 pypdf 精确读取 PDF 页数，缺失时以标准库正则兜底。"""
    if importlib.util.find_spec("pypdf") is not None:
        from pypdf import PdfReader  # type: ignore

        return len(PdfReader(str(pdf_path)).pages)
    data = pdf_path.read_bytes()
    return len(re.findall(rb"/Type\s*/Page(?![sA-Za-z])", data))


def _render_pdf(html_text: str, pdf_out: pathlib.Path, engine: str, orientation: str) -> str:
    """按优先级调用无头 Chrome/Edge、playwright 或 weasyprint 生成 A4 竖/横版 PDF。"""
    chrome = _detect_chrome()
    has_pw = importlib.util.find_spec("playwright") is not None
    has_weasy = importlib.util.find_spec("weasyprint") is not None

    chosen = engine
    if chosen == "auto":
        if chrome:
            chosen = "chrome"
        elif has_pw:
            chosen = "playwright"
        elif has_weasy:
            chosen = "weasyprint"
        else:
            raise RuntimeError(
                "未检测到可用 PDF 渲染引擎（Chrome/Chromium/Edge、playwright 或 weasyprint）。\n"
                "请先运行插件脚本 check_env.py --mode pdf 获取安装与环境切换指引。"
            )

    pdf_out.parent.mkdir(parents=True, exist_ok=True)
    if chosen == "chrome":
        if not chrome:
            raise RuntimeError("指定了 --engine chrome，但未找到可执行的 Chrome/Chromium/Edge。")
        with tempfile.NamedTemporaryFile("w", suffix=".html", encoding="utf-8", delete=False) as tf:
            tf.write(html_text)
            tmp_path = pathlib.Path(tf.name)
        try:
            cmd = [
                chrome,
                "--headless=new",
                "--disable-gpu",
                *_chrome_sandbox_flags(),
                "--no-pdf-header-footer",
                f"--print-to-pdf={pdf_out}",
                tmp_path.as_uri(),
            ]
            subprocess.run(cmd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
        finally:
            tmp_path.unlink(missing_ok=True)
        return "chrome"

    if chosen == "playwright":
        if not has_pw:
            raise RuntimeError("指定了 --engine playwright，但当前 Python 环境未安装 playwright。")
        from playwright.sync_api import sync_playwright  # type: ignore

        with tempfile.NamedTemporaryFile("w", suffix=".html", encoding="utf-8", delete=False) as tf:
            tf.write(html_text)
            tmp_path = pathlib.Path(tf.name)
        try:
            with sync_playwright() as p:
                browser = p.chromium.launch()
                page = browser.new_page()
                page.goto(tmp_path.as_uri(), wait_until="load")
                page.pdf(
                    path=str(pdf_out),
                    format="A4",
                    landscape=(orientation == "landscape"),
                    print_background=True,
                    prefer_css_page_size=True,
                )
                browser.close()
        finally:
            tmp_path.unlink(missing_ok=True)
        return "playwright"

    if chosen == "weasyprint":
        if not has_weasy:
            raise RuntimeError("指定了 --engine weasyprint，但当前 Python 环境未安装 weasyprint。")
        from weasyprint import HTML  # type: ignore

        HTML(string=html_text).write_pdf(str(pdf_out))
        return "weasyprint"

    raise RuntimeError(f"不支持的渲染引擎：{engine}")


# ---------------------------------------------------------------------------
# 极简标准库 HTTP + CDP WebSocket 引擎（用于移动端无分页长图 PNG 导出）
# ---------------------------------------------------------------------------

class _QuietHandler(http.server.SimpleHTTPRequestHandler):
    """静默且仅放行单文件 /mobile.html 的临时 HTTP 处理器，禁止目录列表。"""

    def do_GET(self) -> None:
        if urllib.parse.urlparse(self.path).path != "/mobile.html":
            self.send_error(404, "Not Found")
            return
        super().do_GET()

    def list_directory(self, path: str | os.PathLike[str]) -> Any:
        self.send_error(403, "Forbidden")
        return None

    def log_message(self, format: str, *args: Any) -> None:
        return


class _SimpleWSClient:
    """极简纯标准库 RFC 6455 WebSocket 客户端（仅连接本地 Chrome CDP）。"""

    def __init__(self, ws_url: str, timeout: float = 30.0) -> None:
        parsed = urllib.parse.urlparse(ws_url)
        host = parsed.hostname or "127.0.0.1"
        port = parsed.port or 80
        path = parsed.path or "/"
        if parsed.query:
            path += "?" + parsed.query
        self.sock = socket.create_connection((host, port), timeout=timeout)
        self.sock.settimeout(timeout)
        key = base64.b64encode(os.urandom(16)).decode("ascii")
        req = (
            f"GET {path} HTTP/1.1\r\n"
            f"Host: {host}:{port}\r\n"
            f"Upgrade: websocket\r\n"
            f"Connection: Upgrade\r\n"
            f"Sec-WebSocket-Key: {key}\r\n"
            f"Sec-WebSocket-Version: 13\r\n\r\n"
        )
        self.sock.sendall(req.encode("ascii"))
        buf = b""
        while b"\r\n\r\n" not in buf:
            chunk = self.sock.recv(4096)
            if not chunk:
                raise RuntimeError("CDP WebSocket 握手意外断开")
            buf += chunk
        header, rest = buf.split(b"\r\n\r\n", 1)
        if b"101 " not in header.splitlines()[0]:
            raise RuntimeError(f"CDP WebSocket 握手失败：{header.splitlines()[0]!r}")
        expected_accept = base64.b64encode(
            hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")).digest()
        ).decode("ascii")
        if expected_accept.encode("ascii") not in header:
            raise RuntimeError("CDP WebSocket Accept 校验失败")
        self._buf = bytearray(rest)
        self._next_id = 1

    def _read_exact(self, n: int) -> bytes:
        while len(self._buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise RuntimeError("CDP WebSocket 连接关闭")
            self._buf.extend(chunk)
        out = bytes(self._buf[:n])
        del self._buf[:n]
        return out

    def _send_frame(self, opcode: int, payload: bytes) -> None:
        mask = os.urandom(4)
        length = len(payload)
        header = bytearray([0x80 | opcode])
        if length < 126:
            header.append(0x80 | length)
        elif length < 65536:
            header.append(0x80 | 126)
            header.extend(struct.pack("!H", length))
        else:
            header.append(0x80 | 127)
            header.extend(struct.pack("!Q", length))
        header.extend(mask)
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(bytes(header) + masked)

    def _recv_message(self) -> str:
        fragments: list[bytes] = []
        while True:
            b0, b1 = self._read_exact(2)
            fin = (b0 & 0x80) != 0
            opcode = b0 & 0x0F
            masked = (b1 & 0x80) != 0
            length = b1 & 0x7F
            if length == 126:
                length = struct.unpack("!H", self._read_exact(2))[0]
            elif length == 127:
                length = struct.unpack("!Q", self._read_exact(8))[0]
            mask = self._read_exact(4) if masked else b""
            data = self._read_exact(length)
            if masked:
                data = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
            if opcode == 0x8:
                raise RuntimeError("CDP WebSocket 被服务端关闭")
            if opcode == 0x9:
                self._send_frame(0xA, data)
                continue
            if opcode == 0xA:
                continue
            fragments.append(data)
            if fin:
                return b"".join(fragments).decode("utf-8")

    def call(self, method: str, params: dict[str, Any] | None = None) -> dict[str, Any]:
        msg_id = self._next_id
        self._next_id += 1
        self._send_frame(0x1, json.dumps({"id": msg_id, "method": method, "params": params or {}}).encode("utf-8"))
        while True:
            msg = json.loads(self._recv_message())
            if msg.get("id") == msg_id:
                if "error" in msg:
                    raise RuntimeError(f"CDP 调用 {method} 失败：{msg['error']}")
                return msg.get("result", {})

    def close(self) -> None:
        try:
            self._send_frame(0x8, b"")
        except Exception:
            pass
        try:
            self.sock.close()
        except Exception:
            pass


def _render_mobile_pngs(
    mobile_html: str,
    out_png: pathlib.Path,
    width: int,
    dpr: float,
    split_mode: str,
    engine: str,
    lang: str = "zh",
) -> tuple[str, list[pathlib.Path], int]:
    """将移动端专用无分页 HTML 渲染为高清长图 PNG（支持 auto/none/section 智能切图）。"""
    t = _I18N.get(lang, _I18N["zh"])
    if out_png.suffix.lower() != ".png":
        raise ValueError(f"--out-mobile-png 必须以 .png 结尾，实际：{out_png}")
    chrome = _detect_chrome()
    has_pw = importlib.util.find_spec("playwright") is not None
    chosen = engine
    if chosen == "auto":
        chosen = "chrome" if chrome else ("playwright" if has_pw else "")
    elif chosen == "weasyprint":
        raise RuntimeError("mobile-png 不支持 weasyprint 后端，请使用 --engine auto|chrome|playwright")
    if not chosen:
        raise RuntimeError(
            "生成移动端长图 PNG 需要本地可执行的 Chrome/Chromium/Edge 或 Playwright。\n"
            "请先运行 check_env.py --mode pdf 获取安装指引。"
        )

    out_png.parent.mkdir(parents=True, exist_ok=True)
    tmp_dir = pathlib.Path(tempfile.mkdtemp(prefix="fds_mob_"))
    tmp_html = tmp_dir / "mobile.html"
    tmp_html.write_text(mobile_html, encoding="utf-8")

    handler = functools.partial(_QuietHandler, directory=str(tmp_dir))
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    http_port = httpd.server_address[1]
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{http_port}/mobile.html"

    saved_files: list[pathlib.Path] = []
    auto_threshold = 4800

    try:
        if chosen == "chrome":
            assert chrome is not None
            debug_port = _pick_free_port()
            user_data_dir = tempfile.mkdtemp(prefix="fds_mob_cdp_")
            proc = subprocess.Popen(
                [
                    chrome,
                    "--headless=new",
                    "--disable-gpu",
                    *_chrome_sandbox_flags(),
                    "--disable-dev-shm-usage",
                    f"--remote-debugging-port={debug_port}",
                    f"--user-data-dir={user_data_dir}",
                    f"--window-size={width},844",
                    "about:blank",
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            ws: _SimpleWSClient | None = None
            try:
                ws_url = ""
                deadline = time.time() + 15.0
                while time.time() < deadline:
                    try:
                        with urllib.request.urlopen(f"http://127.0.0.1:{debug_port}/json/list", timeout=2) as resp:
                            targets = json.loads(resp.read().decode("utf-8"))
                        pts = [t for t in targets if t.get("type") == "page" and t.get("webSocketDebuggerUrl")]
                        if pts:
                            ws_url = pts[0]["webSocketDebuggerUrl"]
                            break
                    except Exception:
                        time.sleep(0.2)
                if not ws_url:
                    raise RuntimeError("等待无头 Chrome CDP 调试端口超时")

                ws = _SimpleWSClient(ws_url, timeout=40.0)
                ws.call("Emulation.setDeviceMetricsOverride", {
                    "width": width,
                    "height": 844,
                    "deviceScaleFactor": dpr,
                    "mobile": True,
                })
                ws.call("Page.enable")
                ws.call("Runtime.enable")
                ws.call("Page.navigate", {"url": url})
                for _ in range(100):
                    r = ws.call("Runtime.evaluate", {"expression": "document.readyState", "returnByValue": True})
                    if r.get("result", {}).get("value") == "complete":
                        break
                    time.sleep(0.1)
                ws.call("Runtime.evaluate", {
                    "expression": "document.fonts && document.fonts.ready ? document.fonts.ready.then(() => true) : true",
                    "awaitPromise": True,
                    "returnByValue": True,
                })
                time.sleep(0.25)

                meta_js = """(() => {
                  const totalH = Math.ceil(document.documentElement.scrollHeight);
                  const secs = Array.from(document.querySelectorAll('.mob-sec')).map((el, i) => {
                    const r = el.getBoundingClientRect();
                    return { index: i + 1, y: Math.max(0, Math.floor(r.top + window.scrollY)), h: Math.ceil(r.height) };
                  });
                  return { totalH, secs };
                })()"""
                meta_res = ws.call("Runtime.evaluate", {"expression": meta_js, "returnByValue": True})
                if "exceptionDetails" in meta_res:
                    raise RuntimeError(f"移动端页面测量脚本异常：{meta_res['exceptionDetails']}")
                info = meta_res["result"]["value"]
                total_h = int(info["totalH"])
                secs = info["secs"]
                do_split = (split_mode == "section") or (split_mode == "auto" and total_h > auto_threshold and len(secs) > 1)

                if not do_split:
                    if total_h * dpr > 16384:
                        print(f"[WARN] 移动端单图物理高度 {int(total_h * dpr)}px 超过 16384px，建议改用 --mobile-split section 切图")
                    shot = ws.call("Page.captureScreenshot", {
                        "format": "png",
                        "captureBeyondViewport": True,
                        "clip": {"x": 0, "y": 0, "width": width, "height": max(1, total_h), "scale": 1},
                    })
                    out_png.write_bytes(base64.b64decode(shot["data"]))
                    saved_files.append(out_png)
                else:
                    n_sec = len(secs)
                    for sc in secs:
                        toggle_js = f"""(() => {{
                          const all = Array.from(document.querySelectorAll('.mob-sec'));
                          all.forEach((el, idx) => {{ el.style.display = (idx + 1 === {sc['index']}) ? 'block' : 'none'; }});
                          let badge = document.getElementById('mob-slice-badge');
                          if (!badge) {{
                            badge = document.createElement('div');
                            badge.id = 'mob-slice-badge';
                            badge.style.cssText = 'text-align:center;font-size:12px;color:var(--c-muted);padding:8px 0 12px 0;background:transparent;';
                            document.querySelector('.mob-shell').appendChild(badge);
                          }}
                          badge.textContent = {json.dumps(t["mob_slice_fmt"].format(idx=sc["index"], total=n_sec), ensure_ascii=False)};
                          window.scrollTo(0, 0);
                          return Math.ceil(document.documentElement.scrollHeight);
                        }})()"""
                        sres = ws.call("Runtime.evaluate", {"expression": toggle_js, "returnByValue": True})
                        if "exceptionDetails" in sres:
                            raise RuntimeError(f"移动端切图脚本异常：{sres['exceptionDetails']}")
                        sec_h = int(sres["result"]["value"])
                        time.sleep(0.08)
                        shot = ws.call("Page.captureScreenshot", {
                            "format": "png",
                            "captureBeyondViewport": True,
                            "clip": {"x": 0, "y": 0, "width": width, "height": max(1, sec_h), "scale": 1},
                        })
                        slice_path = out_png.with_name(f"{out_png.stem}_{sc['index']:02d}{out_png.suffix}")
                        slice_path.write_bytes(base64.b64decode(shot["data"]))
                        saved_files.append(slice_path)
                return "chrome", saved_files, total_h
            finally:
                if ws is not None:
                    try:
                        ws.close()
                    except Exception:
                        pass
                try:
                    proc.terminate()
                except Exception:
                    pass
                try:
                    proc.wait(timeout=5)
                except Exception:
                    try:
                        proc.kill()
                    except Exception:
                        pass
                try:
                    shutil.rmtree(user_data_dir, ignore_errors=True)
                except Exception:
                    pass

        from playwright.sync_api import sync_playwright  # type: ignore

        with sync_playwright() as p:
            browser = p.chromium.launch()
            page = browser.new_page(viewport={"width": width, "height": 844}, device_scale_factor=dpr, is_mobile=True)
            page.goto(url, wait_until="load")
            page.evaluate("() => document.fonts ? document.fonts.ready : true")
            total_h = int(page.evaluate("() => Math.ceil(document.documentElement.scrollHeight)"))
            n_sec = int(page.evaluate("() => document.querySelectorAll('.mob-sec').length"))
            do_split = (split_mode == "section") or (split_mode == "auto" and total_h > auto_threshold and n_sec > 1)
            if not do_split:
                if total_h * dpr > 16384:
                    print(f"[WARN] 移动端单图物理高度 {int(total_h * dpr)}px 超过 16384px，建议改用 --mobile-split section 切图")
                page.screenshot(path=str(out_png), clip={"x": 0, "y": 0, "width": width, "height": max(1, total_h)})
                saved_files.append(out_png)
            else:
                for i in range(1, n_sec + 1):
                    sec_h = int(page.evaluate(f"""() => {{
                      Array.from(document.querySelectorAll('.mob-sec')).forEach((el, idx) => {{
                        el.style.display = (idx + 1 === {i}) ? 'block' : 'none';
                      }});
                      let badge = document.getElementById('mob-slice-badge');
                      if (!badge) {{
                        badge = document.createElement('div');
                        badge.id = 'mob-slice-badge';
                        badge.style.cssText = 'text-align:center;font-size:12px;color:var(--c-muted);padding:8px 0 12px 0;';
                        document.querySelector('.mob-shell').appendChild(badge);
                      }}
                      badge.textContent = {json.dumps(t["mob_slice_fmt"].format(idx=i, total=n_sec), ensure_ascii=False)};
                      window.scrollTo(0, 0);
                      return Math.ceil(document.documentElement.scrollHeight);
                    }}"""))
                    slice_path = out_png.with_name(f"{out_png.stem}_{i:02d}{out_png.suffix}")
                    page.screenshot(path=str(slice_path), clip={"x": 0, "y": 0, "width": width, "height": max(1, sec_h)})
                    saved_files.append(slice_path)
            browser.close()
        return "playwright", saved_files, total_h
    finally:
        try:
            httpd.shutdown()
        except Exception:
            pass
        try:
            httpd.server_close()
        except Exception:
            pass
        try:
            shutil.rmtree(tmp_dir, ignore_errors=True)
        except Exception:
            pass


# ---------------------------------------------------------------------------
# 五套严肃出版主题配色令牌（同时驱动 CSS 与桌面/移动 SVG）
# ---------------------------------------------------------------------------

def _palette(theme: str) -> dict[str, Any]:
    """返回指定严肃主题的完整设计令牌。"""
    if theme == "mono-print":
        return {
            "primary": "#111827", "secondary": "#374151", "accent": "#4B5563", "gold": "#1F2937",
            "canvas": "#F3F4F6", "surface": "#FFFFFF", "tint": "#F3F4F6", "tint_alt": "#E5E7EB",
            "accent_bg": "#F9FAFB", "accent_border": "#6B7280",
            "warn_bg": "#F3F4F6", "warn_border": "#111827", "warn_fg": "#111827",
            "text": "#111827", "muted": "#4B5563", "border": "#9CA3AF", "th_bg": "#1F2937",
            "series": ["#111827", "#374151", "#4B5563", "#6B7280", "#1F2937", "#52525B"],
            "badge_bg": "#F3F4F6", "badge_fg": "#111827", "badge_border": "#374151",
            "svg_bg": "#FFFFFF", "line_sub": "#D1D5DB",
            "heading_font": SANS_STACK, "body_font": SANS_STACK, "svg_font": SVG_SANS,
            "pill_ok": ("#F3F4F6", "#111827", "#111827"),
            "pill_warn": ("#E5E7EB", "#111827", "#111827"),
            "pill_info": ("#F9FAFB", "#1F2937", "#4B5563"),
            "pill_neutral": ("#FFFFFF", "#374151", "#9CA3AF"),
        }
    if theme == "warm-editorial":
        return {
            "primary": "#034641", "secondary": "#1F4E5F", "accent": "#3B6E48", "gold": "#8B7E6A",
            "canvas": "#EFECE6", "surface": "#FBFBFA", "tint": "#F2EFE9", "tint_alt": "#ECE8DF",
            "accent_bg": "#F1F5F2", "accent_border": "#9AB5A2",
            "warn_bg": "#F9F4EC", "warn_border": "#A67C52", "warn_fg": "#6B4423",
            "text": "#191919", "muted": "#5C564C", "border": "#CFC7B8", "th_bg": "#034641",
            "series": ["#034641", "#1F4E5F", "#3B6E48", "#8B7E6A", "#4A5568", "#7B3F2F"],
            "badge_bg": "#F2EFE9", "badge_fg": "#034641", "badge_border": "#8B7E6A",
            "svg_bg": "#F8F6F1", "line_sub": "#DFD9CD",
            "heading_font": SERIF_STACK, "body_font": SANS_STACK, "svg_font": SVG_SANS,
            "pill_ok": ("#EDF4EE", "#1E4629", "#3B6E48"),
            "pill_warn": ("#FAF3E8", "#7C4D1B", "#B07C3E"),
            "pill_info": ("#EEF3F5", "#1F4E5F", "#5F8391"),
            "pill_neutral": ("#F2EFE9", "#4A453E", "#9C9283"),
        }
    if theme == "gov-slate":
        return {
            "primary": "#0B0C0C", "secondary": "#005EA2", "accent": "#00703C", "gold": "#005EA2",
            "canvas": "#F3F2F1", "surface": "#FFFFFF", "tint": "#F3F2F1", "tint_alt": "#E8EDF2",
            "accent_bg": "#EDF6F0", "accent_border": "#00703C",
            "warn_bg": "#FFF7E6", "warn_border": "#912B88", "warn_fg": "#5A1A55",
            "text": "#0B0C0C", "muted": "#484949", "border": "#B1B4B6", "th_bg": "#005EA2",
            "series": ["#005EA2", "#0B0C0C", "#00703C", "#4C2C92", "#505A5F", "#942514"],
            "badge_bg": "#E8F1F8", "badge_fg": "#003C6B", "badge_border": "#005EA2",
            "svg_bg": "#FFFFFF", "line_sub": "#D5D8DA",
            "heading_font": SANS_STACK, "body_font": SANS_STACK, "svg_font": SVG_SANS,
            "pill_ok": ("#EDF6F0", "#004D28", "#00703C"),
            "pill_warn": ("#FDF2F8", "#5A1A55", "#912B88"),
            "pill_info": ("#E8F1F8", "#003C6B", "#005EA2"),
            "pill_neutral": ("#F3F2F1", "#0B0C0C", "#505A5F"),
        }
    if theme == "crimson-official":
        return {
            "primary": "#8B1A1A", "secondary": "#1C1917", "accent": "#4A5568", "gold": "#B45309",
            "canvas": "#F4F0EE", "surface": "#FFFFFF", "tint": "#FAF7F5", "tint_alt": "#F1EAE6",
            "accent_bg": "#F8FAFC", "accent_border": "#94A3B8",
            "warn_bg": "#FDF5F3", "warn_border": "#8B1A1A", "warn_fg": "#6E1313",
            "text": "#1C1917", "muted": "#57534E", "border": "#D6CCC8", "th_bg": "#8B1A1A",
            "series": ["#8B1A1A", "#374151", "#B45309", "#57534E", "#7F1D1D", "#475569"],
            "badge_bg": "#FAF0EE", "badge_fg": "#7F1D1D", "badge_border": "#C58985",
            "svg_bg": "#FDFCFB", "line_sub": "#E6DCD8",
            "heading_font": SERIF_STACK, "body_font": SANS_STACK, "svg_font": SVG_SANS,
            "pill_ok": ("#F1F5F2", "#1F4D2E", "#3D7350"),
            "pill_warn": ("#FDF2F2", "#7F1D1D", "#8B1A1A"),
            "pill_info": ("#FAF7F5", "#1C1917", "#57534E"),
            "pill_neutral": ("#F5F5F4", "#44403C", "#A8A29E"),
        }
    return {
        "primary": "#0B2545", "secondary": "#1E40AF", "accent": "#0F766E", "gold": "#B8860B",
        "canvas": "#F1F5F9", "surface": "#FFFFFF", "tint": "#EFF4FA", "tint_alt": "#F1F5F9",
        "accent_bg": "#F0FDFA", "accent_border": "#99F6E4",
        "warn_bg": "#FFFBEB", "warn_border": "#B8860B", "warn_fg": "#78350F",
        "text": "#0F172A", "muted": "#475569", "border": "#CBD5E1", "th_bg": "#0B2545",
        "series": ["#0B2545", "#1E40AF", "#0F766E", "#92400E", "#334155", "#475569"],
        "badge_bg": "#EFF4FA", "badge_fg": "#1E40AF", "badge_border": "#93C5FD",
        "svg_bg": "#F8FAFC", "line_sub": "#E2E8F0",
        "heading_font": SANS_STACK, "body_font": SANS_STACK, "svg_font": SVG_SANS,
        "pill_ok": ("#ECFDF5", "#065F46", "#10B981"),
        "pill_warn": ("#FFFBEB", "#92400E", "#D97706"),
        "pill_info": ("#EFF6FF", "#1E40AF", "#60A5FA"),
        "pill_neutral": ("#F1F5F9", "#334155", "#94A3B8"),
    }


def _css_escape_string(val: str) -> str:
    """严格转义 CSS @page content 双引号字符串，防御引号、换行与 </style> 逃逸。"""
    return (
        str(val)
        .replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("<", "\\3c ")
        .replace(">", "\\3e ")
        .replace("\r", " ")
        .replace("\n", " ")
    )


def _build_dual_media_css(
    theme: str,
    doc_code: str,
    doc_title: str,
    org: str,
    doc_kind_label: str,
    html_layout: str = "paginated",
    orientation: str = "portrait",
    lang: str = "zh",
) -> str:
    pal = _palette(theme)
    t = _I18N.get(lang, _I18N["zh"])
    code_css = _css_escape_string(doc_code)
    title_css = _css_escape_string(doc_title.replace("\n", " "))
    org_css = _css_escape_string(org)
    kind_css = _css_escape_string(doc_kind_label)
    if theme == "mono-print":
        top_left, top_right, bottom_left = f"{code_css} · {title_css}", _css_escape_string(t["mono_print_tag"]), org_css
    else:
        top_left, top_right, bottom_left = f"{code_css} · {kind_css}", org_css, kind_css

    cover_min_h = "176mm" if orientation == "landscape" else "266mm"
    page_size = f"A4 {orientation}"
    is_web = html_layout == "web"
    p_ok, p_warn, p_info, p_neu = pal["pill_ok"], pal["pill_warn"], pal["pill_info"], pal["pill_neutral"]

    web_screen_css = """
  .read-progress { position: fixed; top: 0; left: 0; height: 3px; width: 0%; background: var(--c-gold); z-index: 999; pointer-events: none; transition: width 0.08s linear; }
  .web-article {
    background: var(--c-surface);
    width: 100%;
    max-width: 960px;
    border: 1px solid var(--c-border);
    border-radius: 6px;
    padding: 36px 42px;
    box-shadow: 0 1px 4px rgba(15, 23, 42, 0.05);
    overflow: hidden;
  }
  .page {
    background: transparent; border: none; border-radius: 0; box-shadow: none;
    padding: 0 0 28px 0; margin: 0 0 28px 0; max-width: none; border-bottom: 1px solid var(--c-border);
  }
  .page:last-child { border-bottom: none; margin-bottom: 0; padding-bottom: 0; }
  .page-cover { min-height: auto; padding-bottom: 30px; }
  .cov-hero { margin: 24px 0 20px 0; }
  .toc-jump { color: var(--c-secondary); text-decoration: none; font-weight: 700; font-size: 13px; }
  .toc-jump:hover { text-decoration: underline; }
""" if is_web else """
  .read-progress { display: none; }
  .page {
    background: var(--c-surface); width: 100%; max-width: 960px; overflow: hidden;
    border: 1px solid var(--c-border); border-radius: 6px; padding: 30px 34px; margin-bottom: 22px;
    box-shadow: 0 1px 4px rgba(15, 23, 42, 0.06);
  }
  .toc-jump { color: var(--c-secondary); text-decoration: none; font-weight: 700; }
"""

    return f"""
:root {{
  --c-primary: {pal["primary"]}; --c-secondary: {pal["secondary"]}; --c-accent: {pal["accent"]}; --c-gold: {pal["gold"]};
  --c-canvas: {pal["canvas"]}; --c-surface: {pal["surface"]}; --c-tint: {pal["tint"]}; --c-tint-alt: {pal["tint_alt"]};
  --c-accent-bg: {pal["accent_bg"]}; --c-accent-border: {pal["accent_border"]};
  --c-warn-bg: {pal["warn_bg"]}; --c-warn-border: {pal["warn_border"]}; --c-warn-fg: {pal["warn_fg"]};
  --c-text: {pal["text"]}; --c-muted: {pal["muted"]}; --c-border: {pal["border"]};
  --c-badge-bg: {pal["badge_bg"]}; --c-badge-fg: {pal["badge_fg"]}; --c-badge-border: {pal["badge_border"]};
  --c-th-bg: {pal["th_bg"]}; --f-heading: {pal["heading_font"]}; --f-body: {pal["body_font"]};
}}
* {{ box-sizing: border-box; }}
html, body {{ margin: 0; padding: 0; font-family: var(--f-body); color: var(--c-text); background: var(--c-surface); -webkit-print-color-adjust: exact; print-color-adjust: exact; }}
code {{ font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, "Liberation Mono", monospace; background: var(--c-tint-alt); color: var(--c-primary); border: 1px solid var(--c-border); border-radius: 3px; padding: 0.08em 0.32em; word-break: break-word; }}
.formal-tbl th code, .mp-tbl th code {{ background: rgba(255, 255, 255, 0.16); color: #FFFFFF; border: 1px solid rgba(255, 255, 255, 0.42); padding: 1px 5px; border-radius: 3px; }}
.tbl-wrap {{ width: 100%; overflow-x: auto; }}
.tc {{ text-align: center !important; }} .tr {{ text-align: right !important; }} .tl {{ text-align: left !important; }} .nowrap {{ white-space: nowrap; }}
.st-pill, .dec-pill, .prio-tag, .mp-tag, .cp-ms {{ display: inline-block; max-width: 100%; box-sizing: border-box; border-radius: 3px; font-weight: 700; line-height: 1.3; text-align: center; vertical-align: middle; word-break: break-word; overflow-wrap: anywhere; }}
.st-pill, .dec-pill, .prio-tag {{ padding: 2px 7px; border: 1px solid var(--c-primary); background: var(--c-tint); color: var(--c-primary); }}
.pill-ok {{ background: {p_ok[0]}; color: {p_ok[1]}; border-color: {p_ok[2]}; }}
.pill-warn {{ background: {p_warn[0]}; color: {p_warn[1]}; border-color: {p_warn[2]}; }}
.pill-info {{ background: {p_info[0]}; color: {p_info[1]}; border-color: {p_info[2]}; }}
.pill-neutral {{ background: {p_neu[0]}; color: {p_neu[1]}; border-color: {p_neu[2]}; }}
.mp-tag {{ border: 1px solid var(--c-primary); background: var(--c-surface); color: var(--c-primary); padding: 2px 6px; }}
.cp-ms {{ color: var(--c-badge-fg); background: var(--c-badge-bg); border: 1px solid var(--c-badge-border); padding: 2px 7px; white-space: normal; }}
.svg-box {{ border: 1px solid var(--c-border); background: #FFFFFF; border-radius: 4px; padding: 8px; margin: 8px 0 6px 0; break-inside: avoid; }}
.svg-box svg {{ display: block; width: 100%; height: auto; }}

@media screen {{
  body {{ background: var(--c-canvas); font-size: 15px; line-height: 1.65; overflow-x: clip; }}
  .doc-shell {{ display: flex; align-items: flex-start; gap: 20px; max-width: 1240px; margin: 0 auto; padding: 22px 18px 44px 18px; }}
  .doc-sidebar {{ width: 224px; flex: 0 0 224px; position: sticky; top: 18px; max-height: calc(100vh - 36px); overflow-y: auto; background: var(--c-surface); border: 1px solid var(--c-border); border-top: 4px solid var(--c-primary); border-radius: 6px; padding: 16px 14px; box-shadow: 0 1px 4px rgba(15, 23, 42, 0.05); }}
  .sb-head {{ margin-bottom: 12px; padding-bottom: 10px; border-bottom: 1px solid var(--c-border); }}
  .sb-code {{ display: inline-block; font-size: 12px; font-weight: 700; color: var(--c-muted); background: var(--c-tint); border: 1px solid var(--c-border); border-radius: 3px; padding: 2px 6px; margin-bottom: 6px; word-break: break-all; }}
  .sb-title {{ font-family: var(--f-heading); font-size: 14px; font-weight: 800; color: var(--c-primary); line-height: 1.4; }}
  .sb-actions {{ display: flex; flex-direction: column; gap: 8px; margin-bottom: 12px; }}
  .sb-print-btn, .sb-toggle-btn {{ width: 100%; padding: 7px 10px; font-size: 13px; font-weight: 700; border-radius: 4px; cursor: pointer; font-family: inherit; text-align: center; }}
  .sb-print-btn {{ background: var(--c-primary); color: #FFFFFF; border: 1px solid var(--c-primary); }}
  .sb-print-btn:hover {{ opacity: 0.92; }}
  .sb-toggle-btn {{ display: none; background: var(--c-surface); color: var(--c-primary); border: 1px solid var(--c-border); }}
  .sb-nav {{ display: flex; flex-direction: column; gap: 3px; }}
  .sb-link {{ display: block; font-size: 12.5px; line-height: 1.4; color: var(--c-text); text-decoration: none; padding: 6px 8px; border-radius: 4px; border-left: 3px solid transparent; word-break: break-word; }}
  .sb-link:hover {{ background: var(--c-tint); color: var(--c-primary); }}
  .sb-link.active {{ background: var(--c-tint); color: var(--c-primary); border-left-color: var(--c-gold); font-weight: 700; }}
  .doc-main {{ flex: 1 1 0; min-width: 0; max-width: 960px; }}
  {web_screen_css}
  .page-cover {{ display: flex; flex-direction: column; min-height: auto; }}
  .cov-rule-top {{ height: 6px; background: var(--c-primary); }} .cov-rule-gold {{ height: 2px; background: var(--c-gold); margin-top: 5px; }}
  .cov-org-top {{ margin-top: 18px; font-size: 14px; font-weight: 700; color: var(--c-secondary); letter-spacing: 0.08em; }}
  .cov-hero {{ margin: 34px 0 26px 0; }}
  .cov-doc-code {{ display: inline-block; font-size: 13px; font-weight: 700; color: var(--c-muted); border: 1px solid var(--c-border); background: var(--c-tint); padding: 4px 10px; margin-bottom: 18px; border-radius: 3px; }}
  .cov-title {{ font-family: var(--f-heading); font-size: 32px; font-weight: 900; color: var(--c-primary); line-height: 1.32; margin: 0; }}
  .cov-gold-short {{ width: 96px; height: 4px; background: var(--c-gold); margin: 18px 0 16px 0; }}
  .cov-sub {{ font-size: 16px; font-weight: 600; color: var(--c-muted); line-height: 1.6; margin: 0; }}
  .cov-pillar-wrap {{ margin: 16px 0 22px 0; }}
  .cov-sec-label {{ font-size: 14px; font-weight: 800; color: var(--c-primary); border-left: 4px solid var(--c-gold); padding-left: 10px; margin-bottom: 12px; }}
  .cov-pillar-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 14px; }}
  .cov-pillar {{ border: 1px solid var(--c-border); border-top: 4px solid var(--c-primary); background: var(--c-tint); padding: 14px 16px; border-radius: 4px; }}
  .cov-pillar:nth-child(2) {{ border-top-color: var(--c-secondary); }} .cov-pillar:nth-child(3) {{ border-top-color: var(--c-accent); }} .cov-pillar:nth-child(4) {{ border-top-color: var(--c-gold); }}
  .cp-top {{ display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-bottom: 8px; flex-wrap: wrap; }}
  .cp-name {{ font-family: var(--f-heading); font-size: 15px; font-weight: 800; color: var(--c-primary); }}
  .cp-ms {{ font-size: 12px; }}
  .cp-desc {{ font-size: 13.5px; color: var(--c-text); line-height: 1.6; }}
  .cov-meta-wrap {{ margin-top: 18px; }}
  .cov-meta-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; font-size: 13.5px; word-break: break-word; overflow-wrap: anywhere; }}
  .cov-meta-tbl td {{ border: 1px solid var(--c-border); padding: 8px 12px; color: var(--c-text); }}
  .cov-meta-tbl .cmk {{ background: var(--c-tint); font-weight: 700; color: var(--c-primary); width: 16%; }}
  .cov-bottom-note {{ margin-top: 16px; text-align: center; font-size: 12.5px; color: var(--c-muted); }}
  .cov-rule-bottom {{ height: 4px; background: var(--c-primary); margin-top: 14px; }}
  .ph-wrap {{ border-bottom: 2px solid var(--c-primary); padding-bottom: 8px; margin-bottom: 16px; position: relative; }}
  .ph-wrap::after {{ content: ""; display: block; width: 100%; height: 1px; background: var(--c-gold); position: absolute; bottom: -4px; left: 0; }}
  .ph-top {{ display: flex; justify-content: space-between; align-items: baseline; gap: 12px; margin-bottom: 4px; flex-wrap: wrap; }}
  .ph-kicker {{ font-size: 12.5px; font-weight: 800; color: var(--c-secondary); letter-spacing: 0.05em; }}
  .ph-tag {{ font-size: 12px; font-weight: 700; color: var(--c-muted); }}
  .ph-title {{ font-family: var(--f-heading); font-size: 21px; font-weight: 900; color: var(--c-primary); margin: 0; line-height: 1.32; }}
  .mp-banner {{ border-top: 5px solid var(--c-primary); border-bottom: 2px solid var(--c-primary); padding: 16px 4px 14px 4px; margin-bottom: 16px; }}
  .mp-kicker {{ font-size: 12.5px; font-weight: 700; color: var(--c-secondary); letter-spacing: 0.06em; margin-bottom: 6px; }}
  .mp-title {{ font-family: var(--f-heading); font-size: 26px; font-weight: 900; color: var(--c-primary); margin: 0 0 8px 0; line-height: 1.3; }}
  .mp-sub {{ font-size: 15px; color: var(--c-muted); margin: 0; line-height: 1.55; }}
  .mp-meta {{ width: 100%; border-collapse: collapse; table-layout: fixed; margin-bottom: 16px; font-size: 13.5px; word-break: break-word; overflow-wrap: anywhere; }}
  .mp-meta td {{ border: 1px solid var(--c-border); padding: 7px 10px; }}
  .mp-meta .mk {{ background: var(--c-tint); font-weight: 700; color: var(--c-primary); width: 15%; }}
  .mp-h2 {{ font-family: var(--f-heading); font-size: 21px; font-weight: 900; color: var(--c-primary); border-left: 4px solid var(--c-primary); padding-left: 10px; margin: 20px 0 10px 0; line-height: 1.32; }}
  .mp-lead {{ font-size: 15px; color: var(--c-muted); margin: 0 0 10px 0; line-height: 1.65; }}
  .mp-ul {{ margin: 8px 0 14px 0; padding-left: 22px; }} .mp-ul li {{ font-size: 15px; line-height: 1.65; margin-bottom: 6px; }}
  .mp-note-ul li {{ font-size: 13.5px; color: var(--c-muted); }}
  .mp-box {{ margin-top: 14px; border: 1px solid var(--c-primary); background: var(--c-tint); padding: 12px 16px; font-size: 15px; line-height: 1.65; border-radius: 4px; }}
  h3 {{ font-family: var(--f-heading); font-size: 15px; font-weight: 800; color: var(--c-primary); margin: 18px 0 10px 0; padding-left: 10px; border-left: 3.5px solid var(--c-primary); line-height: 1.4; }}
  .toc-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; margin: 6px 0 14px 0; }}
  .toc-tbl td {{ border-bottom: 1px dotted var(--c-border); padding: 9px 6px; vertical-align: top; word-break: break-word; overflow-wrap: anywhere; }}
  .toc-ch {{ width: 14%; color: var(--c-primary); font-size: 14px; }} .toc-t {{ font-size: 14.5px; font-weight: 700; color: var(--c-text); }}
  .toc-sub {{ font-size: 12.5px; font-weight: 400; color: var(--c-muted); margin-top: 2px; }}
  .toc-pg {{ width: 17%; text-align: right; font-size: 13.5px; font-weight: 700; color: var(--c-secondary); white-space: nowrap; }}
  .formal-tbl, .mp-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; margin: 6px 0 14px 0; font-size: 13.5px; line-height: 1.5; word-break: break-word; overflow-wrap: anywhere; }}
  .compact-tbl, .mp-dense, .wl-tbl, .ms-tbl {{ font-size: 13px; line-height: 1.45; }}
  .formal-tbl th, .mp-tbl th {{ background: var(--c-th-bg); color: #FFFFFF; font-weight: 700; padding: 8px 9px; border: 1px solid var(--c-th-bg); text-align: left; vertical-align: middle; }}
  .formal-tbl td, .mp-tbl td {{ border: 1px solid var(--c-border); padding: 8px 9px; vertical-align: top; color: var(--c-text); }}
  .formal-tbl tbody tr:nth-child(even) td, .mp-tbl tbody tr:nth-child(even) td {{ background: var(--c-tint); }}
  .formal-tbl tr.hl-sum td, .mp-tbl tr.hl td {{ background: var(--c-tint-alt) !important; color: var(--c-primary); border-top: 2px solid var(--c-primary); font-weight: 700; }}
  .formal-tbl code, .mp-tbl code {{ font-size: 12px; }}
  .wl-tbl th, .wl-tbl td {{ padding: 7px 6px; font-size: 12.5px; }} .wl-tbl .nowrap {{ white-space: normal; }}
  .st-pill, .dec-pill, .prio-tag, .mp-tag {{ font-size: 12px; }}
  .ms-meta-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 14px; margin: 0 0 14px 0; }}
  .ms-box {{ border: 1px solid var(--c-border); border-top: 4px solid var(--c-primary); background: var(--c-tint); padding: 12px 14px; border-radius: 4px; }}
  .ms-goal {{ border-top-color: var(--c-accent); background: var(--c-accent-bg); border-color: var(--c-accent-border); }}
  .ms-bh {{ font-family: var(--f-heading); font-size: 14px; font-weight: 800; color: var(--c-primary); margin-bottom: 6px; }} .ms-goal .ms-bh {{ color: var(--c-accent); }}
  .ms-bd {{ font-size: 15px; line-height: 1.65; color: var(--c-text); }}
  .two-col {{ display: grid; grid-template-columns: 1fr 1fr; gap: 14px; margin: 10px 0 14px 0; }}
  .three-col {{ display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 12px; margin: 10px 0 14px 0; }}
  .panel {{ border: 1px solid var(--c-border); border-top: 3px solid var(--c-secondary); background: #FFFFFF; padding: 12px 14px; border-radius: 4px; }}
  .panel-teal {{ border-top-color: var(--c-accent); }} .panel-gold {{ border-top-color: var(--c-gold); }}
  .panel-h {{ font-family: var(--f-heading); font-size: 14px; font-weight: 800; color: var(--c-primary); margin-bottom: 8px; }} .panel-h-teal {{ color: var(--c-accent); }} .panel-h-gold {{ color: var(--c-warn-fg); }}
  .panel-p {{ font-size: 14px; line-height: 1.6; color: var(--c-text); margin: 0; }}
  .clean-ul {{ margin: 0; padding-left: 20px; }} .clean-ul li {{ font-size: 15px; line-height: 1.65; color: var(--c-text); margin-bottom: 6px; }}
  .ms-accept {{ margin-top: 12px; border: 1px solid var(--c-border); border-left: 4px solid var(--c-warn-border); background: var(--c-warn-bg); padding: 12px 16px; border-radius: 4px; }}
  .ma-row {{ font-size: 15px; line-height: 1.65; color: var(--c-text); }}
  .ma-dep {{ margin-top: 8px; padding-top: 8px; border-top: 1px dashed var(--c-warn-border); color: var(--c-muted); font-size: 14px; }}
  .ma-lbl {{ font-weight: 800; color: var(--c-warn-fg); }}
  .lead-box {{ border: 1px solid var(--c-border); border-left: 4px solid var(--c-primary); background: var(--c-tint); padding: 12px 16px; font-size: 15px; line-height: 1.65; color: var(--c-text); border-radius: 4px; margin: 10px 0; }} .lead-box p {{ margin: 0; }}
  .callout-box {{ border: 1px solid var(--c-warn-border); border-left: 4px solid var(--c-warn-border); background: var(--c-warn-bg); padding: 12px 16px; font-size: 15px; line-height: 1.65; color: var(--c-text); border-radius: 4px; margin: 10px 0; }}
  .callout-title {{ font-size: 14px; font-weight: 800; color: var(--c-warn-fg); margin-bottom: 4px; }}
  .callout-info {{ border-color: var(--c-secondary); border-left-color: var(--c-secondary); background: var(--c-tint); }} .callout-info .callout-title {{ color: var(--c-primary); }}
  .callout-ok {{ border-color: var(--c-accent); border-left-color: var(--c-accent); background: var(--c-accent-bg); }} .callout-ok .callout-title {{ color: var(--c-accent); }}
  .kpi-strip {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(170px, 1fr)); gap: 12px; margin: 10px 0 14px 0; }}
  .kpi-card {{ border: 1px solid var(--c-border); border-top: 3px solid var(--c-primary); background: var(--c-tint); padding: 12px 14px; border-radius: 4px; }}
  .kpi-card:nth-child(2) {{ border-top-color: var(--c-secondary); }} .kpi-card:nth-child(3) {{ border-top-color: var(--c-accent); }} .kpi-card:nth-child(4) {{ border-top-color: var(--c-gold); }}
  .kpi-label {{ font-size: 12.5px; color: var(--c-muted); font-weight: 700; margin-bottom: 4px; }}
  .kpi-value {{ font-family: var(--f-heading); font-size: 22px; font-weight: 900; color: var(--c-primary); line-height: 1.25; }}
  .kpi-note {{ font-size: 12px; color: var(--c-muted); margin-top: 4px; line-height: 1.4; }}
  .formula-box {{ border: 1px solid var(--c-primary); background: var(--c-tint); border-radius: 4px; padding: 14px 16px; margin: 10px 0 14px 0; }}
  .formula-lbl {{ font-size: 12.5px; font-weight: 800; color: var(--c-secondary); margin-bottom: 6px; }}
  .formula-expr {{ font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; font-size: 14px; font-weight: 700; color: var(--c-primary); background: #FFFFFF; border: 1px solid var(--c-border); border-radius: 3px; padding: 8px 12px; word-break: break-word; overflow-wrap: anywhere; }}
  .formula-note {{ font-size: 13px; color: var(--c-muted); margin-top: 6px; line-height: 1.5; }}
  .fig-cap {{ text-align: center; font-size: 12.5px; color: var(--c-muted); margin: 4px 0 12px 0; font-style: italic; }}
  .end-seal {{ margin-top: 22px; text-align: center; font-size: 12.5px; font-weight: 700; color: var(--c-muted); letter-spacing: 0.08em; }}
  .sec-p {{ font-size: 15px; line-height: 1.65; margin: 6px 0 10px 0; color: var(--c-text); }}
}}

@media screen and (max-width: 1040px) {{
  .doc-shell {{ flex-direction: column; padding: 12px; gap: 12px; }}
  .doc-sidebar {{ width: 100%; flex: none; position: static; max-height: none; }}
  .sb-toggle-btn {{ display: block; }} .sb-nav {{ display: none; margin-top: 8px; }}
  .doc-sidebar.is-open .sb-nav {{ display: flex; }}
  .page, .web-article {{ padding: 20px 18px; }}
  .ms-meta-grid, .two-col, .three-col, .cov-pillar-grid {{ grid-template-columns: 1fr; }}
}}

@page {{
  size: {page_size}; margin: 14mm 13mm 13.5mm 14mm;
  @top-left {{ content: "{top_left}"; font-family: {SANS_STACK}; font-size: 6.9pt; color: #374151; border-bottom: 0.6pt solid #94A3B8; padding-bottom: 1.3mm; margin-bottom: 1.5mm; vertical-align: bottom; }}
  @top-right {{ content: "{top_right}"; font-family: {SANS_STACK}; font-size: 6.9pt; font-weight: 700; color: {pal["primary"]}; border-bottom: 0.6pt solid #94A3B8; padding-bottom: 1.3mm; margin-bottom: 1.5mm; text-align: right; vertical-align: bottom; }}
  @bottom-left {{ content: "{bottom_left}"; font-family: {SANS_STACK}; font-size: 6.7pt; color: #4B5563; border-top: 0.5pt solid #CBD5E1; padding-top: 1.3mm; vertical-align: top; }}
  @bottom-right {{ {t["page_counter"]} font-family: {SANS_STACK}; font-size: 6.9pt; font-weight: 700; color: {pal["primary"]}; border-top: 0.5pt solid #CBD5E1; padding-top: 1.3mm; text-align: right; vertical-align: top; }}
}}
@page :first {{
  margin: 13mm 14mm 13.5mm 14mm;
  @top-left {{ content: none; border: none; }} @top-right {{ content: none; border: none; }}
  @bottom-left {{ content: none; border: none; }} @bottom-right {{ content: none; border: none; }}
}}
@media print {{
  html, body {{ background: #FFFFFF !important; font-size: 7.9pt; line-height: 1.44; }}
  .doc-sidebar, .read-progress {{ display: none !important; }}
  .doc-shell, .web-article {{ display: block; max-width: none; margin: 0; padding: 0; border: none; box-shadow: none; background: #FFFFFF !important; border-radius: 0; }}
  .doc-main {{ max-width: none; }} .tbl-wrap {{ overflow: visible; }}
  thead {{ display: table-header-group; }} tfoot {{ display: table-footer-group; }} tr {{ break-inside: avoid; page-break-inside: avoid; }}
  .page {{ background: #FFFFFF !important; border: none; border-radius: 0; box-shadow: none; padding: 0; margin: 0; max-width: none; overflow: visible; break-before: page; page-break-before: always; }}
  .page-first, .page-cover {{ break-before: auto; page-break-before: auto; }}
  .page-cover {{ display: flex; flex-direction: column; min-height: {cover_min_h}; }}
  .cov-rule-top {{ height: 5pt; background: var(--c-primary); }} .cov-rule-gold {{ height: 1.5pt; background: var(--c-gold); margin-top: 1.4mm; }}
  .cov-org-top {{ margin-top: 6mm; font-size: 9pt; font-weight: 700; color: var(--c-secondary); letter-spacing: 0.1em; }}
  .cov-hero {{ margin-top: {"12mm" if orientation == "landscape" else "24mm"}; margin-bottom: {"8mm" if orientation == "landscape" else "14mm"}; }}
  .cov-doc-code {{ display: inline-block; font-size: 8pt; font-weight: 700; color: var(--c-muted); border: 0.8pt solid var(--c-border); background: var(--c-tint); padding: 1.2mm 3mm; margin-bottom: 6mm; }}
  .cov-title {{ font-family: var(--f-heading); font-size: 24pt; font-weight: 900; color: var(--c-primary); line-height: 1.32; margin: 0; }}
  .cov-gold-short {{ width: 38mm; height: 2.6pt; background: var(--c-gold); margin: 6mm 0 5mm 0; }}
  .cov-sub {{ font-size: 10.2pt; font-weight: 600; color: var(--c-muted); line-height: 1.55; margin: 0; }}
  .cov-pillar-wrap {{ margin: 6mm 0 auto 0; }}
  .cov-sec-label {{ font-size: 8.6pt; font-weight: 800; color: var(--c-primary); border-left: 3pt solid var(--c-gold); padding-left: 2.8mm; margin-bottom: 3.5mm; }}
  .cov-pillar-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 3.6mm; }}
  .cov-pillar {{ border: 0.75pt solid var(--c-border); border-top: 2.5pt solid var(--c-primary); background: var(--c-tint); padding: 3.2mm 3.6mm; }}
  .cov-pillar:nth-child(2) {{ border-top-color: var(--c-secondary); }} .cov-pillar:nth-child(3) {{ border-top-color: var(--c-accent); }} .cov-pillar:nth-child(4) {{ border-top-color: var(--c-gold); }}
  .cp-top {{ display: flex; justify-content: space-between; align-items: center; gap: 4px; margin-bottom: 1.5mm; }}
  .cp-name {{ font-family: var(--f-heading); font-size: 8.5pt; font-weight: 800; color: var(--c-primary); }}
  .cp-ms {{ font-size: 6.7pt; border-width: 0.6pt; padding: 0.3mm 1.6mm; }}
  .cp-desc {{ font-size: 7.45pt; color: var(--c-text); line-height: 1.48; }}
  .cov-meta-wrap {{ margin-top: 8mm; }}
  .cov-meta-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; font-size: 8.1pt; }}
  .cov-meta-tbl td {{ border: 0.7pt solid var(--c-border); padding: 2.1mm 2.8mm; color: var(--c-text); }}
  .cov-meta-tbl .cmk {{ background: var(--c-tint); font-weight: 700; color: var(--c-primary); width: 14%; }}
  .cov-bottom-note {{ margin-top: 4mm; text-align: center; font-size: 7.4pt; color: var(--c-muted); }}
  .cov-rule-bottom {{ height: 3.5pt; background: var(--c-primary); margin-top: 4mm; }}
  .ph-wrap {{ border-bottom: 1.6pt solid var(--c-primary); padding-bottom: 1.6mm; margin-bottom: 2.8mm; position: relative; }}
  .ph-wrap::after {{ content: ""; display: block; width: 100%; height: 0.6pt; background: var(--c-gold); position: absolute; bottom: -2.1pt; left: 0; }}
  .ph-top {{ display: flex; justify-content: space-between; align-items: baseline; margin-bottom: 0.6mm; }}
  .ph-kicker {{ font-size: 7.5pt; font-weight: 800; color: var(--c-secondary); letter-spacing: 0.06em; }} .ph-tag {{ font-size: 7pt; font-weight: 700; color: var(--c-muted); }}
  .ph-title {{ font-family: var(--f-heading); font-size: 12.4pt; font-weight: 900; color: var(--c-primary); margin: 0; line-height: 1.24; }}
  .mp-banner {{ border-top: 3.5pt solid var(--c-primary); border-bottom: 1.2pt solid var(--c-primary); padding: 4.2mm 1mm 3.2mm 1mm; margin-bottom: 3mm; }}
  .mp-kicker {{ font-size: 7.4pt; font-weight: 700; color: var(--c-secondary); letter-spacing: 0.08em; margin-bottom: 1.2mm; }}
  .mp-title {{ font-family: var(--f-heading); font-size: 17.5pt; font-weight: 900; color: var(--c-primary); margin: 0 0 1.2mm 0; line-height: 1.24; }}
  .mp-sub {{ font-size: 8.4pt; color: var(--c-muted); margin: 0; }}
  .mp-meta {{ width: 100%; border-collapse: collapse; table-layout: fixed; margin-bottom: 2.8mm; font-size: 7.4pt; }}
  .mp-meta td {{ border: 0.6pt solid var(--c-border); padding: 1.4mm 2.2mm; }} .mp-meta .mk {{ background: var(--c-tint); font-weight: 700; width: 12%; color: var(--c-primary); }}
  .mp-h2 {{ font-family: var(--f-heading); font-size: 9.6pt; font-weight: 900; color: var(--c-primary); border-left: 3pt solid var(--c-primary); padding-left: 2.5mm; margin: 3.2mm 0 1.5mm 0; break-after: avoid; }}
  .mp-lead {{ font-size: 7.3pt; color: var(--c-muted); margin: 0 0 1.2mm 0; }}
  .mp-ul {{ margin: 0.8mm 0 1.8mm 0; padding-left: 4.5mm; }} .mp-ul li {{ font-size: 7.3pt; line-height: 1.42; margin-bottom: 1mm; text-align: justify; }}
  .mp-note-ul li {{ font-size: 6.9pt; color: var(--c-muted); }}
  .mp-box {{ margin-top: 2.8mm; border: 0.7pt solid var(--c-primary); background: var(--c-tint); padding: 2mm 2.6mm; font-size: 7.1pt; line-height: 1.4; }}
  h3 {{ font-family: var(--f-heading); font-size: 8.7pt; font-weight: 800; color: var(--c-primary); margin: 2.8mm 0 1.4mm 0; padding-left: 2.4mm; border-left: 2.6pt solid var(--c-primary); break-after: avoid; }}
  .toc-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; margin: 0.8mm 0 2.5mm 0; }}
  .toc-tbl td {{ border-bottom: 0.6pt dotted var(--c-border); padding: 1.8mm 1.4mm; vertical-align: top; }}
  .toc-ch {{ width: 13%; color: var(--c-primary); font-size: 8.4pt; }} .toc-t {{ font-size: 8.4pt; font-weight: 700; color: var(--c-text); }}
  .toc-sub {{ font-size: 6.9pt; font-weight: 400; color: var(--c-muted); margin-top: 0.3mm; }}
  .toc-pg {{ width: 14%; text-align: right; font-size: 8pt; font-weight: 700; color: var(--c-secondary); }} .toc-jump {{ color: var(--c-secondary); text-decoration: none; }}
  .formal-tbl, .mp-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; margin: 1mm 0 2mm 0; font-size: 7.3pt; line-height: 1.38; word-break: break-word; overflow-wrap: anywhere; }}
  .compact-tbl, .mp-dense {{ font-size: 6.95pt; line-height: 1.34; }}
  .formal-tbl th, .mp-tbl th {{ background: var(--c-th-bg); color: #FFFFFF; font-weight: 700; padding: 1.6mm 1.8mm; border: 0.6pt solid var(--c-th-bg); text-align: left; }}
  .formal-tbl td, .mp-tbl td {{ border: 0.55pt solid var(--c-border); padding: 1.5mm 1.8mm; vertical-align: top; color: var(--c-text); }}
  .formal-tbl tbody tr:nth-child(even) td, .mp-tbl tbody tr:nth-child(even) td {{ background: var(--c-tint); }}
  .formal-tbl tr.hl-sum td, .mp-tbl tr.hl td {{ background: var(--c-tint-alt) !important; color: var(--c-primary); border-top: 1.1pt solid var(--c-primary); font-weight: 700; }}
  .formal-tbl code, .mp-tbl code {{ font-size: 6.3pt; padding: 0 0.2em; }}
  .wl-tbl th {{ padding: 1.4mm 1mm; font-size: 6.5pt; }} .wl-tbl td {{ padding: 1.4mm 1.1mm; font-size: 6.85pt; }}
  .st-pill, .dec-pill, .prio-tag, .mp-tag {{ font-size: 6.2pt; padding: 0.25mm 1.4mm; border-width: 0.6pt; }}
  .ms-meta-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 3mm; margin: 0 0 2.4mm 0; }}
  .ms-box {{ border: 0.75pt solid var(--c-border); border-top: 2.5pt solid var(--c-primary); background: var(--c-tint); padding: 2.5mm 2.9mm; }}
  .ms-goal {{ border-top-color: var(--c-accent); background: var(--c-accent-bg); border-color: var(--c-accent-border); }}
  .ms-bh {{ font-family: var(--f-heading); font-size: 7.9pt; font-weight: 800; color: var(--c-primary); margin-bottom: 1mm; }} .ms-goal .ms-bh {{ color: var(--c-accent); }}
  .ms-bd {{ font-size: 7.45pt; line-height: 1.46; color: var(--c-text); text-align: justify; }}
  .ms-tbl {{ font-size: 7.35pt; line-height: 1.42; margin-bottom: 2.4mm; }} .ms-tbl td {{ padding: 1.8mm; }}
  .two-col {{ display: grid; grid-template-columns: 1fr 1fr; gap: 2.8mm; margin: 1.5mm 0 2.1mm 0; break-inside: avoid; }}
  .three-col {{ display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 2.4mm; margin: 1.5mm 0 2.1mm 0; break-inside: avoid; }}
  .panel {{ border: 0.75pt solid var(--c-border); border-top: 2.2pt solid var(--c-secondary); background: #FFFFFF; padding: 2.2mm 2.6mm; }}
  .panel-teal {{ border-top-color: var(--c-accent); }} .panel-gold {{ border-top-color: var(--c-gold); }}
  .panel-h {{ font-family: var(--f-heading); font-size: 7.8pt; font-weight: 800; color: var(--c-primary); margin-bottom: 1mm; }} .panel-h-teal {{ color: var(--c-accent); }} .panel-h-gold {{ color: var(--c-warn-fg); }}
  .panel-p {{ font-size: 7.15pt; line-height: 1.42; color: var(--c-text); margin: 0; }}
  .clean-ul {{ margin: 0; padding-left: 4mm; }} .clean-ul li {{ font-size: 7.25pt; line-height: 1.42; color: var(--c-text); margin-bottom: 1.1mm; text-align: justify; }}
  .ms-accept {{ margin-top: 2mm; border: 0.8pt solid var(--c-border); border-left: 3.5pt solid var(--c-warn-border); background: var(--c-warn-bg); padding: 2.2mm 3mm; break-inside: avoid; }}
  .ma-row {{ font-size: 7.35pt; line-height: 1.42; color: var(--c-text); }}
  .ma-dep {{ margin-top: 1.1mm; padding-top: 1mm; border-top: 0.5pt dashed var(--c-warn-border); color: var(--c-muted); }}
  .ma-lbl {{ font-weight: 800; color: var(--c-warn-fg); }}
  .lead-box {{ border: 0.75pt solid var(--c-border); border-left: 3.4pt solid var(--c-primary); background: var(--c-tint); padding: 2.2mm 3mm; font-size: 7.5pt; line-height: 1.46; color: var(--c-text); margin: 1.6mm 0; break-inside: avoid; }} .lead-box p {{ margin: 0; text-align: justify; }}
  .callout-box {{ border: 0.75pt solid var(--c-warn-border); border-left: 3.4pt solid var(--c-warn-border); background: var(--c-warn-bg); padding: 2.1mm 2.8mm; font-size: 7.25pt; line-height: 1.42; color: var(--c-text); margin: 1.5mm 0; break-inside: avoid; }}
  .callout-title {{ font-size: 7.5pt; font-weight: 800; color: var(--c-warn-fg); margin-bottom: 0.6mm; }}
  .callout-info {{ border-color: var(--c-secondary); border-left-color: var(--c-secondary); background: var(--c-tint); }} .callout-info .callout-title {{ color: var(--c-primary); }}
  .callout-ok {{ border-color: var(--c-accent); border-left-color: var(--c-accent); background: var(--c-accent-bg); }} .callout-ok .callout-title {{ color: var(--c-accent); }}
  .kpi-strip {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(36mm, 1fr)); gap: 2.4mm; margin: 1.5mm 0 2mm 0; break-inside: avoid; }}
  .kpi-card {{ border: 0.7pt solid var(--c-border); border-top: 2.2pt solid var(--c-primary); background: var(--c-tint); padding: 2mm 2.4mm; }}
  .kpi-card:nth-child(2) {{ border-top-color: var(--c-secondary); }} .kpi-card:nth-child(3) {{ border-top-color: var(--c-accent); }} .kpi-card:nth-child(4) {{ border-top-color: var(--c-gold); }}
  .kpi-label {{ font-size: 6.8pt; color: var(--c-muted); font-weight: 700; margin-bottom: 0.5mm; }}
  .kpi-value {{ font-family: var(--f-heading); font-size: 11.5pt; font-weight: 900; color: var(--c-primary); line-height: 1.2; }}
  .kpi-note {{ font-size: 6.3pt; color: var(--c-muted); margin-top: 0.5mm; line-height: 1.3; }}
  .formula-box {{ border: 0.75pt solid var(--c-primary); background: var(--c-tint); padding: 2mm 2.6mm; margin: 1.5mm 0 2mm 0; break-inside: avoid; }}
  .formula-lbl {{ font-size: 7pt; font-weight: 800; color: var(--c-secondary); margin-bottom: 0.8mm; }}
  .formula-expr {{ font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; font-size: 7.4pt; font-weight: 700; color: var(--c-primary); background: #FFFFFF; border: 0.5pt solid var(--c-border); padding: 1.2mm 2mm; }}
  .formula-note {{ font-size: 6.8pt; color: var(--c-muted); margin-top: 0.8mm; line-height: 1.35; }}
  .svg-box {{ border: 0.6pt solid var(--c-border); padding: 1mm; margin: 1mm 0 0.7mm 0; border-radius: 0; }}
  .fig-cap {{ text-align: center; font-size: 6.7pt; color: var(--c-muted); margin: 0 0 1.8mm 0; font-style: italic; }}
  .end-seal {{ margin-top: 5mm; text-align: center; font-size: 7.6pt; font-weight: 700; color: var(--c-muted); letter-spacing: 0.1em; }}
  .sec-p {{ font-size: 7.4pt; line-height: 1.44; margin: 0.8mm 0 1.4mm 0; color: var(--c-text); text-align: justify; }}
}}
"""


def _build_mobile_css(theme: str, mobile_width: int) -> str:
    pal = _palette(theme)
    p_ok, p_warn, p_info, p_neu = pal["pill_ok"], pal["pill_warn"], pal["pill_info"], pal["pill_neutral"]
    return f"""
:root {{
  --c-primary: {pal["primary"]}; --c-secondary: {pal["secondary"]}; --c-accent: {pal["accent"]}; --c-gold: {pal["gold"]};
  --c-canvas: {pal["canvas"]}; --c-surface: {pal["surface"]}; --c-tint: {pal["tint"]}; --c-tint-alt: {pal["tint_alt"]};
  --c-accent-bg: {pal["accent_bg"]}; --c-accent-border: {pal["accent_border"]};
  --c-warn-bg: {pal["warn_bg"]}; --c-warn-border: {pal["warn_border"]}; --c-warn-fg: {pal["warn_fg"]};
  --c-text: {pal["text"]}; --c-muted: {pal["muted"]}; --c-border: {pal["border"]};
  --c-badge-bg: {pal["badge_bg"]}; --c-badge-fg: {pal["badge_fg"]}; --c-badge-border: {pal["badge_border"]};
  --c-th-bg: {pal["th_bg"]}; --f-heading: {pal["heading_font"]}; --f-body: {pal["body_font"]};
}}
* {{ box-sizing: border-box; }}
html, body {{ margin: 0; padding: 0; background: var(--c-canvas); font-family: var(--f-body); font-size: 15px; line-height: 1.62; color: var(--c-text); overflow-x: hidden; }}
.mob-shell {{ width: 100%; max-width: {mobile_width}px; margin: 0 auto; padding: 12px 10px 18px 10px; background: var(--c-surface); }}
.mob-sec {{ padding: 14px 0 18px 0; border-bottom: 1.5px solid var(--c-border); }}
.mob-sec:last-of-type {{ border-bottom: none; padding-bottom: 6px; }}
.cov-rule-top {{ height: 5px; background: var(--c-primary); }} .cov-rule-gold {{ height: 2px; background: var(--c-gold); margin-top: 3px; }}
.cov-org-top {{ margin-top: 12px; font-size: 12.5px; font-weight: 700; color: var(--c-secondary); }}
.cov-doc-code, .sb-code {{ display: inline-block; font-size: 12px; font-weight: 700; color: var(--c-muted); border: 1px solid var(--c-border); background: var(--c-tint); padding: 2px 8px; border-radius: 3px; margin: 10px 0 8px 0; }}
.cov-title, .mp-title {{ font-family: var(--f-heading); font-size: 22px; font-weight: 900; color: var(--c-primary); line-height: 1.32; margin: 4px 0 8px 0; }}
.cov-gold-short {{ width: 64px; height: 3px; background: var(--c-gold); margin: 10px 0; }}
.cov-sub, .mp-sub {{ font-size: 14px; color: var(--c-muted); line-height: 1.55; margin: 0 0 12px 0; }}
.cov-sec-label {{ font-size: 13px; font-weight: 800; color: var(--c-primary); border-left: 3.5px solid var(--c-gold); padding-left: 8px; margin: 14px 0 10px 0; }}
.cov-pillar-grid, .ms-meta-grid, .two-col, .three-col {{ display: flex; flex-direction: column; gap: 10px; margin: 10px 0; }}
.cov-pillar, .ms-box, .panel {{ border: 1px solid var(--c-border); border-top: 3.5px solid var(--c-primary); background: var(--c-tint); padding: 12px; border-radius: 5px; }}
.panel {{ background: #FFFFFF; border-top-color: var(--c-secondary); }}
.panel-teal, .ms-goal {{ border-top-color: var(--c-accent); background: var(--c-accent-bg); border-color: var(--c-accent-border); }}
.panel-gold {{ border-top-color: var(--c-gold); }}
.cp-top {{ display: flex; justify-content: space-between; align-items: center; gap: 6px; margin-bottom: 6px; flex-wrap: wrap; }}
.cp-name, .ms-bh, .panel-h {{ font-family: var(--f-heading); font-size: 14.5px; font-weight: 800; color: var(--c-primary); margin-bottom: 5px; }}
.panel-h-teal, .ms-goal .ms-bh {{ color: var(--c-accent); }} .panel-h-gold {{ color: var(--c-warn-fg); }}
.cp-desc, .ms-bd, .panel-p, .sec-p, .mp-lead {{ font-size: 14.5px; line-height: 1.6; color: var(--c-text); margin: 0 0 8px 0; }}
.cov-bottom-note, .end-seal {{ margin-top: 12px; text-align: center; font-size: 12px; color: var(--c-muted); font-weight: 700; }}
.cov-rule-bottom {{ height: 3.5px; background: var(--c-primary); margin-top: 10px; }}
.mp-banner {{ border-top: 4px solid var(--c-primary); border-bottom: 1.5px solid var(--c-primary); padding: 12px 0 10px 0; margin-bottom: 12px; }}
.mp-kicker, .ph-kicker {{ font-size: 12px; font-weight: 800; color: var(--c-secondary); letter-spacing: 0.04em; }}
.ph-wrap {{ border-bottom: 2px solid var(--c-primary); padding-bottom: 6px; margin-bottom: 12px; position: relative; }}
.ph-wrap::after {{ content: ""; display: block; width: 100%; height: 1px; background: var(--c-gold); position: absolute; bottom: -3px; left: 0; }}
.ph-top {{ display: flex; justify-content: space-between; align-items: baseline; gap: 8px; flex-wrap: wrap; margin-bottom: 3px; }}
.ph-tag {{ font-size: 12px; color: var(--c-muted); font-weight: 700; }}
.ph-title, .mp-h2 {{ font-family: var(--f-heading); font-size: 19px; font-weight: 900; color: var(--c-primary); margin: 4px 0 8px 0; line-height: 1.32; }}
.mp-h2 {{ border-left: 3.5px solid var(--c-primary); padding-left: 8px; margin-top: 14px; }}
h3 {{ font-family: var(--f-heading); font-size: 15px; font-weight: 800; color: var(--c-primary); margin: 14px 0 8px 0; padding-left: 8px; border-left: 3px solid var(--c-primary); line-height: 1.38; }}
.clean-ul, .mp-ul {{ margin: 4px 0 10px 0; padding-left: 19px; }}
.clean-ul li, .mp-ul li {{ font-size: 14.5px; line-height: 1.6; margin-bottom: 5px; }} .mp-note-ul li {{ font-size: 13px; color: var(--c-muted); }}
code {{ font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; font-size: 12.5px; background: var(--c-tint-alt); color: var(--c-primary); border: 1px solid var(--c-border); border-radius: 3px; padding: 0.05em 0.3em; word-break: break-word; overflow-wrap: anywhere; }}
.st-pill, .dec-pill, .prio-tag, .mp-tag, .cp-ms {{ display: inline-block; max-width: 100%; font-size: 12px; font-weight: 700; border-radius: 3px; padding: 2px 7px; border: 1px solid var(--c-primary); background: var(--c-tint); color: var(--c-primary); line-height: 1.25; white-space: normal; }}
.pill-ok {{ background: {p_ok[0]}; color: {p_ok[1]}; border-color: {p_ok[2]}; }}
.pill-warn {{ background: {p_warn[0]}; color: {p_warn[1]}; border-color: {p_warn[2]}; }}
.pill-info {{ background: {p_info[0]}; color: {p_info[1]}; border-color: {p_info[2]}; }}
.pill-neutral {{ background: {p_neu[0]}; color: {p_neu[1]}; border-color: {p_neu[2]}; }}
.cp-ms {{ color: var(--c-badge-fg); background: var(--c-badge-bg); border-color: var(--c-badge-border); }}
.lead-box, .mp-box {{ border: 1px solid var(--c-border); border-left: 4px solid var(--c-primary); background: var(--c-tint); padding: 11px 13px; font-size: 14.5px; line-height: 1.6; border-radius: 4px; margin: 10px 0; }} .lead-box p {{ margin: 0; }}
.callout-box {{ border: 1px solid var(--c-warn-border); border-left: 4px solid var(--c-warn-border); background: var(--c-warn-bg); padding: 11px 13px; font-size: 14.5px; line-height: 1.6; border-radius: 4px; margin: 10px 0; }}
.callout-title {{ font-size: 13.5px; font-weight: 800; color: var(--c-warn-fg); margin-bottom: 4px; }}
.callout-info {{ border-color: var(--c-secondary); border-left-color: var(--c-secondary); background: var(--c-tint); }} .callout-info .callout-title {{ color: var(--c-primary); }}
.callout-ok {{ border-color: var(--c-accent); border-left-color: var(--c-accent); background: var(--c-accent-bg); }} .callout-ok .callout-title {{ color: var(--c-accent); }}
.ms-accept {{ border: 1px solid var(--c-border); border-left: 4px solid var(--c-warn-border); background: var(--c-warn-bg); padding: 11px 13px; border-radius: 4px; margin-top: 10px; }}
.ma-row {{ font-size: 14px; line-height: 1.58; }} .ma-dep {{ margin-top: 7px; padding-top: 7px; border-top: 1px dashed var(--c-warn-border); color: var(--c-muted); }} .ma-lbl {{ font-weight: 800; color: var(--c-warn-fg); }}
.kpi-strip {{ display: grid; grid-template-columns: 1fr 1fr; gap: 10px; margin: 10px 0; }}
.kpi-card {{ border: 1px solid var(--c-border); border-top: 3px solid var(--c-primary); background: var(--c-tint); padding: 10px 11px; border-radius: 4px; min-width: 0; }}
.kpi-card:nth-child(2) {{ border-top-color: var(--c-secondary); }} .kpi-card:nth-child(3) {{ border-top-color: var(--c-accent); }} .kpi-card:nth-child(4) {{ border-top-color: var(--c-gold); }}
.kpi-label {{ font-size: 12px; color: var(--c-muted); font-weight: 700; margin-bottom: 2px; }}
.kpi-value {{ font-family: var(--f-heading); font-size: 20px; font-weight: 900; color: var(--c-primary); line-height: 1.25; }}
.kpi-note {{ font-size: 12px; color: var(--c-muted); margin-top: 3px; line-height: 1.38; }}
.formula-box {{ border: 1px solid var(--c-primary); background: var(--c-tint); border-radius: 4px; padding: 11px 12px; margin: 10px 0; }}
.formula-lbl {{ font-size: 12.5px; font-weight: 800; color: var(--c-secondary); margin-bottom: 5px; }}
.formula-expr {{ font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; font-size: 12.5px; font-weight: 700; color: var(--c-primary); background: #FFFFFF; border: 1px solid var(--c-border); border-radius: 3px; padding: 7px 9px; word-break: break-word; overflow-wrap: anywhere; }}
.formula-note {{ font-size: 12.5px; color: var(--c-muted); margin-top: 5px; line-height: 1.48; }}
.tbl-wrap {{ width: 100%; overflow-x: auto; margin: 8px 0; }}
.formal-tbl, .mp-tbl, .mp-meta, .cov-meta-tbl, .toc-tbl {{ width: 100%; border-collapse: collapse; table-layout: fixed; font-size: 13px; line-height: 1.45; word-break: break-word; overflow-wrap: anywhere; }}
.formal-tbl th, .mp-tbl th {{ background: var(--c-th-bg); color: #FFFFFF; font-weight: 700; padding: 7px 6px; border: 1px solid var(--c-th-bg); text-align: left; }}
.formal-tbl td, .mp-tbl td, .mp-meta td, .cov-meta-tbl td {{ border: 1px solid var(--c-border); padding: 7px 6px; vertical-align: top; }}
.mp-meta .mk, .cov-meta-tbl .cmk {{ background: var(--c-tint); color: var(--c-primary); font-weight: 700; width: 28%; }}
.formal-tbl tbody tr:nth-child(even) td, .mp-tbl tbody tr:nth-child(even) td {{ background: var(--c-tint); }}
.formal-tbl tr.hl-sum td, .mp-tbl tr.hl td {{ background: var(--c-tint-alt) !important; font-weight: 700; border-top: 1.5px solid var(--c-primary); }}
.toc-tbl td {{ border-bottom: 1px dotted var(--c-border); padding: 8px 4px; }}
.toc-ch {{ width: 20%; color: var(--c-primary); font-weight: 700; }} .toc-sub {{ font-size: 12px; color: var(--c-muted); margin-top: 2px; }}
.toc-pg {{ width: 20%; text-align: right; color: var(--c-secondary); font-weight: 700; }} .toc-jump {{ color: var(--c-secondary); text-decoration: none; font-size: 12.5px; }}
.mob-rec-list {{ display: flex; flex-direction: column; gap: 10px; margin: 8px 0 12px 0; }}
.mob-rec-card {{ border: 1px solid var(--c-border); border-left: 3.5px solid var(--c-primary); border-radius: 5px; background: #FFFFFF; overflow: hidden; }}
.mob-rec-card.is-hl {{ background: var(--c-tint-alt); border-left-color: var(--c-gold); }}
.mob-rec-hd {{ background: var(--c-tint); padding: 7px 10px; font-size: 13.5px; font-weight: 800; color: var(--c-primary); border-bottom: 1px solid var(--c-border); word-break: break-word; overflow-wrap: anywhere; }}
.mob-rec-body {{ padding: 6px 10px; }}
.mob-rec-kv {{ display: flex; justify-content: space-between; align-items: flex-start; gap: 10px; padding: 4px 0; border-bottom: 1px dashed var(--c-border); font-size: 13px; line-height: 1.45; }}
.mob-rec-kv:last-child {{ border-bottom: none; }}
.mob-rec-k {{ flex: 0 0 38%; color: var(--c-muted); font-weight: 700; word-break: break-word; }}
.mob-rec-v {{ flex: 1 1 0; text-align: right; color: var(--c-text); word-break: break-word; overflow-wrap: anywhere; }}
.svg-box {{ border: 1px solid var(--c-border); background: #FFFFFF; border-radius: 5px; padding: 4px; margin: 8px 0 4px 0; }}
.svg-box svg {{ display: block; width: 100%; height: auto; }}
.fig-cap {{ text-align: center; font-size: 12px; color: var(--c-muted); margin: 2px 0 10px 0; font-style: italic; }}
.tc {{ text-align: center !important; }} .tr {{ text-align: right !important; }} .tl {{ text-align: left !important; }}
"""


_SIDEBAR_JS = """
(function () {
  var sidebar = document.getElementById("doc-sidebar");
  var toggleBtn = document.getElementById("sb-toggle");
  var progBar = document.getElementById("read-progress");
  if (toggleBtn && sidebar) {
    toggleBtn.addEventListener("click", function () {
      var open = sidebar.classList.toggle("is-open");
      toggleBtn.setAttribute("aria-expanded", open ? "true" : "false");
    });
  }
  function updateProgress() {
    if (!progBar) { return; }
    var docH = document.documentElement.scrollHeight - window.innerHeight;
    var pct = docH > 0 ? Math.min(100, Math.max(0, (window.scrollY / docH) * 100)) : 100;
    progBar.style.width = pct.toFixed(1) + "%";
  }
  window.addEventListener("scroll", updateProgress, { passive: true });
  updateProgress();
  var links = Array.prototype.slice.call(document.querySelectorAll(".sb-link"));
  var targets = links.map(function (a) {
    var href = a.getAttribute("href") || "";
    return href.charAt(0) === "#" ? document.getElementById(href.slice(1)) : null;
  });
  function setActive(idx) {
    links.forEach(function (a, i) {
      if (i === idx) { a.classList.add("active"); } else { a.classList.remove("active"); }
    });
  }
  if (links.length > 0) { setActive(0); }
  if ("IntersectionObserver" in window) {
    var io = new IntersectionObserver(function (entries) {
      var visible = entries.filter(function (e) { return e.isIntersecting; });
      if (visible.length === 0) { return; }
      visible.sort(function (a, b) { return a.boundingClientRect.top - b.boundingClientRect.top; });
      var idx = targets.indexOf(visible[0].target);
      if (idx >= 0) { setActive(idx); }
    }, { rootMargin: "-15% 0px -65% 0px", threshold: [0, 0.1] });
    targets.forEach(function (el) { if (el) { io.observe(el); } });
  } else {
    window.addEventListener("scroll", function () {
      var current = 0;
      targets.forEach(function (el, i) {
        if (el && el.getBoundingClientRect().top <= 140) { current = i; }
      });
      setActive(current);
    }, { passive: true });
  }
  links.forEach(function (a) {
    a.addEventListener("click", function () {
      if (sidebar && sidebar.classList.contains("is-open")) {
        sidebar.classList.remove("is-open");
        if (toggleBtn) { toggleBtn.setAttribute("aria-expanded", "false"); }
      }
    });
  });
})();
"""


def _wrap_document_html(
    meta: dict[str, Any],
    theme: str,
    doc_kind_label: str,
    toc_items: list[tuple[str, str]],
    sections_html: str,
    html_layout: str = "paginated",
    orientation: str = "portrait",
    mobile: bool = False,
    mobile_width: int = 390,
    lang: str = "zh",
) -> str:
    t = _I18N.get(lang, _I18N["zh"])
    doc_code = str(meta.get("doc_code", "DOC-V1.0"))
    doc_title_plain = str(meta.get("title", "Document" if lang == "en" else "正式文档")).replace("\n", " ")
    org = str(meta.get("org", t["org"]))
    if mobile:
        css = _build_mobile_css(theme, mobile_width)
        return (
            f'<!DOCTYPE html><html lang="{t["html_lang"]}"><head><meta charset="UTF-8"/>'
            f'<meta name="viewport" content="width=device-width, initial-scale=1.0"/>'
            f'<title>{_e(doc_title_plain)}</title>'
            f'<style>{css}</style></head><body>'
            f'<div class="mob-shell">{sections_html}</div>'
            f'</body></html>'
        )
    nav_links = "".join(f'<a class="sb-link" href="#{_e(sid)}">{_e(lbl)}</a>' for sid, lbl in toc_items)
    css = _build_dual_media_css(theme, doc_code, doc_title_plain, org, doc_kind_label, html_layout, orientation, lang=lang)
    main_inner = f'<article class="web-article">{sections_html}</article>' if html_layout == "web" else sections_html
    prog_el = '<div class="read-progress" id="read-progress" aria-hidden="true"></div>' if html_layout == "web" else ""
    return (
        f'<!DOCTYPE html><html lang="{t["html_lang"]}"><head><meta charset="UTF-8"/>'
        f'<meta name="viewport" content="width=device-width, initial-scale=1.0"/>'
        f'<title>{_e(doc_title_plain)}</title>'
        f'<style>{css}</style></head><body>'
        f'{prog_el}'
        f'<div class="doc-shell">'
        f'<aside class="doc-sidebar" id="doc-sidebar" aria-label="{t["sidebar_aria"]}">'
        f'<div class="sb-head"><div class="sb-code">{_e(doc_code)}</div><div class="sb-title">{_e(doc_title_plain)}</div></div>'
        f'<div class="sb-actions">'
        f'<button type="button" class="sb-print-btn" onclick="window.print()">{t["print_btn"]}</button>'
        f'<button type="button" class="sb-toggle-btn" id="sb-toggle" aria-expanded="false">{t["toggle_btn"]}</button>'
        f'</div>'
        f'<nav class="sb-nav">{nav_links}</nav>'
        f'</aside>'
        f'<main class="doc-main">{main_inner}</main>'
        f'</div>'
        f'<script>{_SIDEBAR_JS}</script>'
        f'</body></html>'
    )


def _tbl_wrap(table_html: str) -> str:
    return f'<div class="tbl-wrap">{table_html}</div>'


def _render_mobile_cards(headers: list[str], rows: list[tuple[bool, list[str]]]) -> str:
    cards = []
    for is_hl, cells in rows:
        hl_cls = " is-hl" if is_hl else ""
        head_txt = cells[0] if cells else ""
        if len(cells) >= 2 and len(re.sub(r"<[^>]+>", "", cells[0])) <= 12:
            head_txt, kv_start = f"{cells[0]} · {cells[1]}", 2
        else:
            kv_start = 1
        kvs = [
            f'<div class="mob-rec-kv"><span class="mob-rec-k">{_e(_strip_ticks(headers[idx]))}</span><span class="mob-rec-v">{cells[idx]}</span></div>'
            for idx in range(kv_start, min(len(headers), len(cells)))
        ]
        cards.append(f'<div class="mob-rec-card{hl_cls}"><div class="mob-rec-hd">{head_txt}</div><div class="mob-rec-body">{"".join(kvs)}</div></div>')
    return f'<div class="mob-rec-list">{"".join(cards)}</div>'


def _render_table_auto(
    headers: list[str],
    rows: list[tuple[bool, list[str]]],
    col_widths: list[str] | None = None,
    aligns: list[str] | None = None,
    tbl_cls: str = "formal-tbl compact-tbl",
    mobile: bool = False,
) -> str:
    if mobile and len(headers) >= 4:
        return _render_mobile_cards(headers, rows)
    align_cls = {"l": "tl", "c": "tc", "r": "tr"}
    ths = []
    for idx, h in enumerate(headers):
        safe_w = _safe_col_width(col_widths[idx]) if col_widths and idx < len(col_widths) else ""
        w_attr = f' style="width:{safe_w}"' if safe_w else ""
        a_cls = align_cls.get(aligns[idx] if aligns and idx < len(aligns) else "l", "tl")
        ths.append(f'<th{w_attr} class="{a_cls}">{_inline_html(h)}</th>')
    trs = []
    for is_hl, cells in rows:
        tds = [
            f'<td class="{align_cls.get(aligns[idx] if aligns and idx < len(aligns) else "l", "tl")}">{c}</td>'
            for idx, c in enumerate(cells)
        ]
        trs.append(f'<tr{" class=\"hl-sum\"" if is_hl else ""}>{"".join(tds)}</tr>')
    return _tbl_wrap(f'<table class="{tbl_cls}"><thead><tr>{"".join(ths)}</tr></thead><tbody>{"".join(trs)}</tbody></table>')


# ---------------------------------------------------------------------------
# 参数化矢量 SVG 图表库（完整折行零静默截断、唯一 marker id、极值安全）
# ---------------------------------------------------------------------------

def _wrap_chars(text: str, max_chars: int) -> list[str]:
    """完整按近似字符宽度多行折行，绝不静默丢弃末尾文字。"""
    s = str(text).strip()
    if not s:
        return [""]
    lines: list[str] = []
    cur = ""
    width = 0.0
    for ch in s:
        w = 1.0 if ord(ch) > 127 else 0.56
        if cur and width + w > max_chars:
            lines.append(cur)
            cur, width = ch, w
        else:
            cur += ch
            width += w
    if cur:
        lines.append(cur)
    return lines


def svg_architecture(data: dict[str, Any], theme: str = "navy-gold", mobile: bool = False) -> str:
    meta = data["meta"]
    pal = _palette(theme)
    f_svg = pal["svg_font"]
    all_pillars = data.get("pillars", [])
    if len(all_pillars) > 4:
        print(f"[WARN] svg_architecture 仅绘制前 4 条主线，已跳过 {len(all_pillars) - 4} 条")
    pillars = all_pillars[:4]
    n = max(1, len(pillars))
    series = pal["series"]
    top_title = str(meta.get("arch_top_title", meta.get("title", "").replace("\n", " ")))
    top_sub = str(meta.get("arch_top_sub", meta.get("subtitle", "")))
    base_txt = str(meta.get("arch_base_text", "共用基础底座 · 统一安全审计 · 标准化数据契约"))
    mid = _next_svg_uid("fd_arch")

    if mobile:
        t_lines = _wrap_chars(top_title, 24)
        s_lines = _wrap_chars(top_sub, 26)
        hdr_h = 16.0 + len(t_lines) * 17.0 + len(s_lines) * 15.0 + 10.0
        hdr_svg = "".join(
            f'<text x="180" y="{24 + k*17:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="12" font-weight="700" fill="#FFFFFF">{_e(ln)}</text>'
            for k, ln in enumerate(t_lines)
        )
        hdr_svg += "".join(
            f'<text x="180" y="{24 + len(t_lines)*17 + k*15:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" fill="#E2E8F0">{_e(ln)}</text>'
            for k, ln in enumerate(s_lines)
        )
        y = 10.0 + hdr_h + 18.0
        parts = []
        for i, p in enumerate(pillars):
            col = series[i % len(series)]
            raw_b = p.get("bullets", [])
            if len(raw_b) > 5:
                print(f"[WARN] 主线 {p.get('name', i+1)} bullets 超 5 条，SVG 仅绘制前 5 条")
            bullets = raw_b[:5]
            ch = 54.0 + max(1, len(bullets)) * 18.0 + 20.0
            items_svg = "".join(
                f'<text x="26" y="{y+46 + j*18:.1f}" font-family="{f_svg}" font-size="11.5" fill="{pal["text"]}">• {_e(_clip_text(it, 22))}</text>'
                for j, it in enumerate(bullets)
            )
            parts.append(
                f'<rect x="14" y="{y:.1f}" width="332" height="{ch:.1f}" rx="4" fill="#FFFFFF" stroke="{col}" stroke-width="1.3"/>'
                f'<rect x="14" y="{y:.1f}" width="332" height="26" rx="3" fill="{col}"/>'
                f'<text x="180" y="{y+18:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="12" font-weight="700" fill="#FFFFFF">{_e(_clip_text(p["name"], 22))}</text>'
                f'{items_svg}'
                f'<text x="26" y="{y+ch-10:.1f}" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{col}">{_e(_clip_text(p.get("badge", ""), 24))}</text>'
            )
            if i == 0:
                parts.append(f'<line x1="180" y1="{y:.1f}" x2="180" y2="{10.0 + hdr_h + 3:.1f}" stroke="{pal["primary"]}" stroke-width="1.4" marker-end="url(#{mid})"/>')
            else:
                parts.append(f'<line x1="180" y1="{y-16:.1f}" x2="180" y2="{y-2:.1f}" stroke="{pal["primary"]}" stroke-width="1.2"/>')
            y += ch + 16.0
        base_lines = _wrap_chars(base_txt, 25)
        bh = 16.0 + 17.0 * len(base_lines)
        base_svg = "".join(
            f'<text x="180" y="{y+19+k*17:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{_e(ln)}</text>'
            for k, ln in enumerate(base_lines)
        )
        total_h = y + bh + 12.0
        return f"""<svg viewBox="0 0 360 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="总体架构图">
  <defs><marker id="{mid}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="{pal["primary"]}"/></marker></defs>
  <rect x="0" y="0" width="360" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="14" y="10" width="332" height="{hdr_h:.1f}" rx="4" fill="{pal["primary"]}"/>
  {hdr_svg}{"".join(parts)}
  <rect x="14" y="{y:.1f}" width="332" height="{bh:.1f}" rx="4" fill="{pal["tint"]}" stroke="{pal["border"]}"/>
  {base_svg}
</svg>"""

    max_bullets = max([len(p.get("bullets", [])[:5]) for p in pillars] + [1])
    cols = 1 if n == 1 else 2
    rows = (n + 1) // 2
    gap_x, gap_y = 20.0, 22.0
    card_w = (780.0 - gap_x * (cols - 1)) / cols
    card_h = 56.0 + max_bullets * 19.0 + 22.0
    start_y = 86.0
    base_y = start_y + rows * card_h + (rows - 1) * gap_y + 20.0
    total_h = base_y + 48.0

    cards_svg = []
    for i, p in enumerate(pillars):
        row, col_idx = i // cols, i % cols
        x = 20.0 + col_idx * (card_w + gap_x)
        y = start_y + row * (card_h + gap_y)
        cx = x + card_w / 2
        color = series[i % len(series)]
        bullets = p.get("bullets", [])[:5]
        items_svg = "".join(
            f'<text x="{x+14:.1f}" y="{y+50 + j*19:.1f}" font-family="{f_svg}" font-size="11.5" fill="{pal["text"]}">• {_e(_clip_text(it, 26))}</text>'
            for j, it in enumerate(bullets)
        )
        cards_svg.append(
            f'<rect x="{x:.1f}" y="{y:.1f}" width="{card_w:.1f}" height="{card_h:.1f}" rx="4" fill="#FFFFFF" stroke="{color}" stroke-width="1.4"/>'
            f'<rect x="{x:.1f}" y="{y:.1f}" width="{card_w:.1f}" height="28" rx="3" fill="{color}"/>'
            f'<text x="{cx:.1f}" y="{y+19:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="12" font-weight="700" fill="#FFFFFF">{_e(_clip_text(p["name"], 24))}</text>'
            f'{items_svg}'
            f'<text x="{x+14:.1f}" y="{y+card_h-10:.1f}" font-family="{f_svg}" font-size="11" font-weight="700" fill="{color}">{_e(_clip_text(p.get("badge", ""), 28))}</text>'
        )
        if row == 0:
            cards_svg.append(f'<line x1="{cx:.1f}" y1="{y:.1f}" x2="{cx:.1f}" y2="70" stroke="{pal["primary"]}" stroke-width="1.5" marker-end="url(#{mid})"/>')
        if row == rows - 1:
            cards_svg.append(f'<line x1="{cx:.1f}" y1="{base_y:.1f}" x2="{cx:.1f}" y2="{y+card_h+3:.1f}" stroke="{pal["primary"]}" stroke-width="1.4" marker-end="url(#{mid})"/>')
        elif rows == 2:
            cards_svg.append(f'<line x1="{cx:.1f}" y1="{y+card_h:.1f}" x2="{cx:.1f}" y2="{y+card_h+gap_y:.1f}" stroke="{pal["border"]}" stroke-width="1.2" stroke-dasharray="4 3"/>')

    return f"""<svg viewBox="0 0 820 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="总体架构图">
  <defs><marker id="{mid}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="{pal["primary"]}"/></marker></defs>
  <rect x="0" y="0" width="820" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="20" y="14" width="780" height="52" rx="4" fill="{pal["primary"]}"/>
  <text x="410" y="36" text-anchor="middle" font-family="{f_svg}" font-size="13.5" font-weight="700" fill="#FFFFFF">{_e(_clip_text(top_title, 44))}</text>
  <text x="410" y="55" text-anchor="middle" font-family="{f_svg}" font-size="11" fill="#E2E8F0">{_e(_clip_text(top_sub, 62))}</text>
  {"".join(cards_svg)}
  <rect x="20" y="{base_y:.1f}" width="780" height="34" rx="4" fill="{pal["tint"]}" stroke="{pal["border"]}"/>
  <text x="410" y="{base_y+21:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{_e(_clip_text(base_txt, 58))}</text>
</svg>"""


def svg_gantt(data: dict[str, Any], theme: str = "navy-gold", mobile: bool = False) -> str:
    pal = _palette(theme)
    f_svg = pal["svg_font"]
    milestones = data.get("milestones", [])
    series = pal["series"]
    total_pm = sum(m["pm_total"] for m in milestones)

    def _clamp_weeks(w: Any) -> tuple[int, int]:
        ws, we = int(w[0]), int(w[1])
        ws = max(1, min(52, ws))
        we = max(ws, min(52, we))
        return ws, we

    if mobile:
        row_h = 54.0
        parts = []
        for idx, m in enumerate(milestones):
            y = 46.0 + idx * row_h
            ws, we = _clamp_weeks(m["weeks"])
            bx = 18.0 + (ws - 1) / 52.0 * 324.0
            bw = max(10.0, (we - ws + 1) / 52.0 * 324.0)
            col = series[m.get("pillar_idx", 0) % len(series)]
            label = f"{m['code']} {m.get('short_title', m['title'][:10])}"
            parts.append(
                f'<rect x="12" y="{y:.1f}" width="336" height="46" rx="4" fill="#FFFFFF" stroke="{pal["line_sub"]}"/>'
                f'<text x="20" y="{y+18:.1f}" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(label, 14))}</text>'
                f'<text x="340" y="{y+18:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{col}">{_e(m["months"])} · {m["pm_total"]:.1f}人月</text>'
                f'<rect x="18" y="{y+27:.1f}" width="324" height="10" rx="3" fill="{pal["tint_alt"]}"/>'
                f'<rect x="{bx:.1f}" y="{y+27:.1f}" width="{bw:.1f}" height="10" rx="3" fill="{col}"/>'
            )
        total_h = 46.0 + len(milestones) * row_h + 26.0
        return f"""<svg viewBox="0 0 360 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="年度实施甘特图">
  <rect x="0" y="0" width="360" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="12" y="10" width="336" height="28" rx="3" fill="{pal["primary"]}"/>
  <text x="180" y="29" text-anchor="middle" font-family="{f_svg}" font-size="12" font-weight="700" fill="#FFFFFF">里程碑排期总览（共 {total_pm:.1f} 人月）</text>
  {"".join(parts)}
  <text x="180" y="{total_h-9:.0f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" fill="{pal["muted"]}">横向轨道表示全年 Q1–Q4 时间跨度</text>
</svg>"""

    row_h, x0, chart_w = 30.0, 232.0, 570.0
    unit = chart_w / 52.0
    bars = []
    for idx, m in enumerate(milestones):
        y = 48.0 + idx * row_h
        bg = "#FFFFFF" if idx % 2 == 0 else pal["svg_bg"]
        ws, we = _clamp_weeks(m["weeks"])
        bx = x0 + (ws - 1) * unit
        bw = max(14.0, (we - ws + 1) * unit)
        col = series[m.get("pillar_idx", 0) % len(series)]
        label = f"{m['code']} {m.get('short_title', m['title'][:10])}"
        txt = f"{m['months']} · {m['pm_total']:.1f}人月"
        est_w = sum(11.0 if ord(ch) > 127 else 6.4 for ch in txt) + 12.0
        bars.append(
            f'<rect x="18" y="{y:.1f}" width="784" height="{row_h:.1f}" fill="{bg}" stroke="{pal["line_sub"]}" stroke-width="0.7"/>'
            f'<text x="26" y="{y+19.5:.1f}" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(label, 16))}</text>'
            f'<rect x="{bx:.1f}" y="{y+6:.1f}" width="{bw:.1f}" height="18" rx="3" fill="{col}"/>'
        )
        if bw >= est_w + 6.0:
            bars.append(f'<text x="{bx+bw/2:.1f}" y="{y+19:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11" font-weight="700" fill="#FFFFFF">{_e(txt)}</text>')
        elif bx + bw + est_w <= 800.0:
            bars.append(f'<text x="{bx+bw+6:.1f}" y="{y+19:.1f}" font-family="{f_svg}" font-size="11" fill="{pal["text"]}">{_e(txt)}</text>')
        else:
            bars.append(f'<text x="{bx-6:.1f}" y="{y+19:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11" fill="{pal["text"]}">{_e(txt)}</text>')

    body_h = len(milestones) * row_h
    total_h = 48.0 + body_h + 28.0
    q_lines = []
    for qi, (ql, qs, qe) in enumerate([("Q1 (1–3月)", 1, 13), ("Q2 (4–6月)", 14, 26), ("Q3 (7–9月)", 27, 39), ("Q4 (10–12月)", 40, 52)]):
        qx, qw = x0 + (qs - 1) * unit, (qe - qs + 1) * unit
        q_lines.append(
            f'<rect x="{qx:.1f}" y="14" width="{qw:.1f}" height="32" fill="{pal["tint"] if qi % 2 == 0 else pal["tint_alt"]}" stroke="{pal["border"]}" stroke-width="0.8"/>'
            f'<text x="{qx+qw/2:.1f}" y="35" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{ql}</text>'
            f'<line x1="{qx:.1f}" y1="46" x2="{qx:.1f}" y2="{48+body_h:.1f}" stroke="{pal["border"]}" stroke-width="0.8" stroke-dasharray="3 2"/>'
        )
    return f"""<svg viewBox="0 0 820 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="年度实施甘特图">
  <rect x="0" y="0" width="820" height="{total_h:.0f}" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>
  <rect x="18" y="14" width="214" height="32" fill="{pal["primary"]}" stroke="{pal["primary"]}"/>
  <text x="125" y="35" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">交付里程碑（{total_pm:.1f} 人月）</text>
  {"".join(q_lines)}{"".join(bars)}
  <text x="410" y="{total_h-9:.0f}" text-anchor="middle" font-family="{f_svg}" font-size="11" fill="{pal["muted"]}">注：全年按「底座先行、错位并行」推进，各里程碑周期与人月同明细表完全一致。</text>
</svg>"""


def svg_workload_dual(data: dict[str, Any], theme: str = "navy-gold", mobile: bool = False) -> str:
    pal = _palette(theme)
    f_svg = pal["svg_font"]
    quarters = data.get("quarters", [])
    roles = data.get("roles", [])
    milestones = data.get("milestones", [])
    total_pm = sum(m["pm_total"] for m in milestones)
    series = pal["series"]
    role_totals = [round(sum(m["roles"][ri] for m in milestones), 2) for ri in range(len(roles))]
    order = sorted(range(len(roles)), key=lambda k: -role_totals[k])

    if mobile:
        q_max = max([max(0.0, float(q["pm"])) for q in quarters] + [1.0])
        cum_max = max(total_pm, 1.0) * 1.12
        n_q = max(1, len(quarters))
        step = 304.0 / n_q
        bar_w = min(40.0, max(16.0, step * 0.62))
        q_bars, cum_pts, cum_dots = [], [], []
        cum = 0.0
        for i, q in enumerate(quarters):
            cx = 28.0 + (i + 0.5) * step
            pm = max(0.0, float(q["pm"]))
            bh = 0.0 if pm == 0 else max(18.0, (pm / q_max) * 52.0)
            by = 178.0 - bh
            cum += pm
            cy = 114.0 - (cum / cum_max) * 32.0
            cum_pts.append(f"{cx:.1f},{cy:.1f}")
            q_lbl = str(q["label"]).split("（")[0][:4]
            if bh > 0:
                q_bars.append(f'<rect x="{cx-bar_w/2:.1f}" y="{by:.1f}" width="{bar_w:.1f}" height="{bh:.1f}" rx="3" fill="{series[i % len(series)]}"/>')
                q_bars.append(f'<text x="{cx:.1f}" y="{by+14:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">{pm:.1f}</text>')
            else:
                q_bars.append(f'<text x="{cx:.1f}" y="172" text-anchor="middle" font-family="{f_svg}" font-size="11.5" fill="{pal["muted"]}">0.0</text>')
            q_bars.append(f'<text x="{cx:.1f}" y="196" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(q_lbl)}</text>')
            ly = cy - 9.0
            cum_dots.append(
                f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="3.5" fill="{pal["gold"]}" stroke="#FFFFFF" stroke-width="1"/>'
                f'<rect x="{cx-19:.1f}" y="{ly-14:.1f}" width="38" height="15" rx="2" fill="{pal["warn_bg"]}" stroke="{pal["gold"]}" stroke-width="0.7"/>'
                f'<text x="{cx:.1f}" y="{ly-2.5:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["warn_fg"]}">{cum:.1f}</text>'
            )
        r_max = max([max(0.0, v) for v in role_totals] + [1.0]) * 1.05
        p2_top = 224.0
        r_bars = []
        for row_i, ri in enumerate(order):
            val = max(0.0, role_totals[ri])
            pct = val / total_pm * 100.0 if total_pm else 0.0
            ry = p2_top + 44.0 + row_i * 42.0
            bw = 0.0 if val == 0 else max(3.0, (val / r_max) * 312.0)
            r_bars.append(
                f'<text x="24" y="{ry+14:.1f}" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(roles[ri], 12))}</text>'
                f'<text x="336" y="{ry+14:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{val:.1f} ({pct:.1f}%)</text>'
                f'<rect x="24" y="{ry+21:.1f}" width="312" height="12" rx="3" fill="{pal["tint_alt"]}"/>'
                + (f'<rect x="24" y="{ry+21:.1f}" width="{bw:.1f}" height="12" rx="3" fill="{series[row_i % len(series)]}"/>' if bw > 0 else "")
            )
        p2_h = 48.0 + max(1, len(order)) * 42.0 + 10.0
        total_h = p2_top + p2_h + 10.0
        return f"""<svg viewBox="0 0 360 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="工作量分布图">
  <rect x="0" y="0" width="360" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="10" y="10" width="340" height="202" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>
  <rect x="10" y="10" width="340" height="28" rx="3" fill="{pal["primary"]}"/>
  <text x="180" y="29" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">① 分季度投入与累计（共 {total_pm:.1f} 人月）</text>
  <text x="180" y="54" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["warn_fg"]}">柱内=当季人月 ｜ 虚线=累计人月</text>
  <line x1="26" y1="178" x2="334" y2="178" stroke="{pal["muted"]}" stroke-width="1"/>
  {"".join(q_bars)}
  <polyline points="{' '.join(cum_pts)}" fill="none" stroke="{pal["gold"]}" stroke-width="1.8" stroke-dasharray="3 2"/>
  {"".join(cum_dots)}
  <rect x="10" y="{p2_top:.0f}" width="340" height="{p2_h:.0f}" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>
  <rect x="10" y="{p2_top:.0f}" width="340" height="28" rx="3" fill="{pal["accent"]}"/>
  <text x="180" y="{p2_top+19:.0f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">② 专业角色工作量占比</text>
  {"".join(r_bars)}
</svg>"""

    q_max = max([max(0.0, float(q["pm"])) for q in quarters] + [1.0])
    cum_max = max(total_pm, 1.0) * 1.12
    n_q = max(1, len(quarters))
    step = 660.0 / n_q
    bar_w = min(68.0, max(24.0, step * 0.56))
    q_bars, cum_pts, cum_dots = [], [], []
    cum = 0.0
    for i, q in enumerate(quarters):
        cx = 92.0 + (i + 0.5) * step
        pm = max(0.0, float(q["pm"]))
        bh = 0.0 if pm == 0 else max(20.0, (pm / q_max) * 58.0)
        by = 178.0 - bh
        cum += pm
        cy = 122.0 - (cum / cum_max) * 38.0
        cum_pts.append(f"{cx:.1f},{cy:.1f}")
        if bh > 0:
            q_bars.append(f'<rect x="{cx-bar_w/2:.1f}" y="{by:.1f}" width="{bar_w:.1f}" height="{bh:.1f}" rx="3" fill="{series[i % len(series)]}"/>')
            q_bars.append(f'<text x="{cx:.1f}" y="{by+16:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">{pm:.1f}</text>')
        else:
            q_bars.append(f'<text x="{cx:.1f}" y="172" text-anchor="middle" font-family="{f_svg}" font-size="11.5" fill="{pal["muted"]}">0.0</text>')
        q_bars.append(f'<text x="{cx:.1f}" y="196" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(q["label"])}</text>')
        ly = cy - 9.0
        cum_dots.append(
            f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="4" fill="{pal["gold"]}" stroke="#FFFFFF" stroke-width="1.2"/>'
            f'<rect x="{cx-22:.1f}" y="{ly-14:.1f}" width="44" height="16" rx="3" fill="{pal["warn_bg"]}" stroke="{pal["gold"]}" stroke-width="0.8"/>'
            f'<text x="{cx:.1f}" y="{ly-2:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11" font-weight="700" fill="{pal["warn_fg"]}">{cum:.1f}</text>'
        )
    r_max = max([max(0.0, v) for v in role_totals] + [1.0]) * 1.05
    row_h, p2_top = 28.0, 226.0
    r_start = p2_top + 48.0
    r_bars = []
    for row_i, ri in enumerate(order):
        val = max(0.0, role_totals[ri])
        pct = val / total_pm * 100.0 if total_pm else 0.0
        y = r_start + row_i * row_h
        bw = 0.0 if val == 0 else max(3.0, (val / r_max) * 440.0)
        r_bars.append(
            f'<text x="190" y="{y+16:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(roles[ri], 12))}</text>'
            f'<rect x="204" y="{y+3:.1f}" width="440" height="18" rx="3" fill="{pal["tint_alt"]}"/>'
            + (f'<rect x="204" y="{y+3:.1f}" width="{bw:.1f}" height="18" rx="3" fill="{series[row_i % len(series)]}"/>' if bw > 0 else "")
            + f'<text x="794" y="{y+16:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{val:.1f} 人月 ({pct:.1f}%)</text>'
        )
    p2_h = 56.0 + max(1, len(order)) * row_h + 22.0
    total_h = p2_top + p2_h + 10.0

    return f"""<svg viewBox="0 0 820 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="分季度与角色工作量分布图">
  <rect x="0" y="0" width="820" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="14" y="12" width="792" height="200" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>
  <rect x="14" y="12" width="792" height="30" rx="3" fill="{pal["primary"]}"/>
  <text x="410" y="32" text-anchor="middle" font-family="{f_svg}" font-size="12.5" font-weight="700" fill="#FFFFFF">① 分季度人月投入与累计曲线（总计 {total_pm:.1f} 人月）</text>
  <text x="410" y="57" text-anchor="middle" font-family="{f_svg}" font-size="11" font-weight="700" fill="{pal["warn_fg"]}">图例：柱内数值 = 当季人月 ｜ 虚线徽标 = 累计人月</text>
  <line x1="68" y1="178" x2="778" y2="178" stroke="{pal["muted"]}" stroke-width="1"/>
  <line x1="68" y1="74" x2="68" y2="178" stroke="{pal["muted"]}" stroke-width="1"/>
  {"".join(q_bars)}
  <polyline points="{' '.join(cum_pts)}" fill="none" stroke="{pal["gold"]}" stroke-width="2" stroke-dasharray="4 3"/>
  {"".join(cum_dots)}
  <rect x="14" y="{p2_top:.0f}" width="792" height="{p2_h:.0f}" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>
  <rect x="14" y="{p2_top:.0f}" width="792" height="30" rx="3" fill="{pal["accent"]}"/>
  <text x="410" y="{p2_top+20:.0f}" text-anchor="middle" font-family="{f_svg}" font-size="12.5" font-weight="700" fill="#FFFFFF">② 专业角色工作量构成（1 人月 = 21.75 标准工作日）</text>
  {"".join(r_bars)}
  <text x="410" y="{p2_top+p2_h-10:.0f}" text-anchor="middle" font-family="{f_svg}" font-size="11" fill="{pal["muted"]}">说明：角色合计与里程碑及季度投入三向核对一致。</text>
</svg>"""


def svg_pipeline(spec: dict[str, Any], theme: str = "navy-gold", mobile: bool = False) -> str:
    pal = _palette(theme)
    f_svg = pal["svg_font"]
    series = pal["series"]
    all_stages = spec.get("stages", [])
    if len(all_stages) > 6:
        print(f"[WARN] svg_pipeline 仅绘制前 6 个阶段，已跳过 {len(all_stages) - 6} 个")
    stages = all_stages[:6]
    n = max(1, len(stages))
    title = str(spec.get("title", "核心处理流水线"))
    gate_bar = str(spec.get("gate_bar", ""))
    mid = _next_svg_uid("fd_pipe")

    if mobile:
        t_lines = _wrap_chars(title, 23)
        hdr_h = 16.0 + len(t_lines) * 18.0
        hdr_txt = "".join(
            f'<text x="180" y="{22 + k*18:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="12" font-weight="700" fill="#FFFFFF">{_e(ln)}</text>'
            for k, ln in enumerate(t_lines)
        )
        y = hdr_h + 16.0
        parts = []
        for idx, st in enumerate(stages):
            col = series[idx % len(series)]
            parts.append(
                f'<rect x="18" y="{y:.1f}" width="324" height="74" rx="4" fill="#FFFFFF" stroke="{col}" stroke-width="1.3"/>'
                f'<rect x="18" y="{y:.1f}" width="324" height="24" rx="3" fill="{col}"/>'
                f'<text x="180" y="{y+16.5:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">{_e(_clip_text(st.get("label", f"S{idx+1}"), 18))}</text>'
                f'<text x="180" y="{y+44:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(st.get("title", ""), 20))}</text>'
                f'<text x="180" y="{y+63:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" fill="{pal["muted"]}">{_e(_clip_text(st.get("detail", ""), 23))}</text>'
            )
            if idx < n - 1:
                parts.append(f'<line x1="180" y1="{y+74:.1f}" x2="180" y2="{y+90:.1f}" stroke="{pal["primary"]}" stroke-width="1.5" marker-end="url(#{mid})"/>')
            y += 94.0
        gate_svg = ""
        if gate_bar:
            g_lines = _wrap_chars(gate_bar, 24)
            gh = 16.0 + 17.0 * len(g_lines)
            g_txt = "".join(
                f'<text x="180" y="{y+16+k*17:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{_e(ln)}</text>'
                for k, ln in enumerate(g_lines)
            )
            gate_svg = f'<rect x="18" y="{y:.1f}" width="324" height="{gh:.1f}" rx="4" fill="{pal["tint"]}" stroke="{pal["primary"]}" stroke-dasharray="4 3"/>{g_txt}'
            total_h = y + gh + 12.0
        else:
            total_h = y + 4.0
        return f"""<svg viewBox="0 0 360 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="{_e(title)}">
  <defs><marker id="{mid}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="{pal["primary"]}"/></marker></defs>
  <rect x="0" y="0" width="360" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="0" y="0" width="360" height="{hdr_h:.1f}" rx="4" fill="{pal["primary"]}"/>
  <rect x="0" y="{hdr_h-10:.1f}" width="360" height="10" fill="{pal["primary"]}"/>
  {hdr_txt}{"".join(parts)}{gate_svg}
</svg>"""

    cols = min(n, 3) if n <= 3 else (2 if n == 4 else 3)
    rows = (n + cols - 1) // cols
    gap_x, gap_y, card_h, start_x, start_y = 34.0, 32.0, 84.0, 28.0, 56.0
    card_w = (764.0 - gap_x * (cols - 1)) / cols
    nodes: list[tuple[float, float, float, float]] = []
    parts = []
    for idx, st in enumerate(stages):
        r, c = idx // cols, idx % cols
        col_draw = (cols - 1 - c) if (r % 2 == 1) else c
        x, y = start_x + col_draw * (card_w + gap_x), start_y + r * (card_h + gap_y)
        nodes.append((x, y, card_w, card_h))
        col = series[idx % len(series)]
        parts.append(
            f'<rect x="{x:.1f}" y="{y:.1f}" width="{card_w:.1f}" height="{card_h}" rx="4" fill="#FFFFFF" stroke="{col}" stroke-width="1.4"/>'
            f'<rect x="{x:.1f}" y="{y:.1f}" width="{card_w:.1f}" height="24" rx="3" fill="{col}"/>'
            f'<text x="{x+card_w/2:.1f}" y="{y+16.5:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">{_e(_clip_text(st.get("label", f"S{idx+1}"), 18))}</text>'
            f'<text x="{x+card_w/2:.1f}" y="{y+46:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(st.get("title", ""), 18))}</text>'
            f'<text x="{x+card_w/2:.1f}" y="{y+68:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11" fill="{pal["muted"]}">{_e(_clip_text(st.get("detail", ""), 22))}</text>'
        )
    for idx in range(len(nodes) - 1):
        x1, y1, w1, h1 = nodes[idx]
        x2, y2, w2, h2 = nodes[idx + 1]
        if abs(y1 - y2) < 1:
            if x2 > x1:
                parts.append(f'<line x1="{x1+w1:.1f}" y1="{y1+h1/2:.1f}" x2="{x2-4:.1f}" y2="{y2+h2/2:.1f}" stroke="{pal["primary"]}" stroke-width="1.6" marker-end="url(#{mid})"/>')
            else:
                parts.append(f'<line x1="{x1:.1f}" y1="{y1+h1/2:.1f}" x2="{x2+w2+4:.1f}" y2="{y2+h2/2:.1f}" stroke="{pal["primary"]}" stroke-width="1.6" marker-end="url(#{mid})"/>')
        else:
            cx = x1 + w1 / 2
            parts.append(f'<line x1="{cx:.1f}" y1="{y1+h1:.1f}" x2="{cx:.1f}" y2="{y2-4:.1f}" stroke="{pal["primary"]}" stroke-width="1.6" marker-end="url(#{mid})"/>')
    end_y = start_y + rows * card_h + (rows - 1) * gap_y
    gate_svg = ""
    if gate_bar:
        gy = end_y + 18
        gate_svg = (
            f'<rect x="28" y="{gy:.1f}" width="764" height="32" rx="4" fill="{pal["tint"]}" stroke="{pal["primary"]}" stroke-dasharray="5 3"/>'
            f'<text x="410" y="{gy+20:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{_e(_clip_text(gate_bar, 58))}</text>'
        )
        total_h = gy + 48
    else:
        total_h = end_y + 20
    return f"""<svg viewBox="0 0 820 {total_h:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="{_e(title)}">
  <defs><marker id="{mid}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="{pal["primary"]}"/></marker></defs>
  <rect x="0" y="0" width="820" height="{total_h:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  <rect x="0" y="0" width="820" height="34" rx="4" fill="{pal["primary"]}"/>
  <rect x="0" y="24" width="820" height="10" fill="{pal["primary"]}"/>
  <text x="410" y="22" text-anchor="middle" font-family="{f_svg}" font-size="13" font-weight="700" fill="#FFFFFF">{_e(_clip_text(title, 44))}</text>
  {"".join(parts)}{gate_svg}
</svg>"""


def svg_compare(spec: dict[str, Any], theme: str = "navy-gold", mobile: bool = False) -> str:
    pal = _palette(theme)
    f_svg = pal["svg_font"]
    series = pal["series"]
    all_panels = spec.get("panels", [])
    if len(all_panels) > 2:
        print(f"[WARN] svg_compare 仅绘制前 2 组对比面板，已跳过 {len(all_panels) - 2} 组")
    panels = all_panels[:2]
    if not panels:
        panels = [{"title": spec.get("title", "对比分析"), "items": spec.get("items", []), "unit": spec.get("unit", "")}]

    if mobile:
        cur_y = 10.0
        parts = []
        for p_idx, panel in enumerate(panels):
            items = panel.get("items", [])
            unit = str(panel.get("unit", ""))
            max_v = max([max(0.0, float(it.get("value", 0))) for it in items] + [1.0]) * 1.05
            p_title_lines = _wrap_chars(panel.get("title", "指标对比"), 24)
            hdr_h = 12.0 + len(p_title_lines) * 17.0
            p_h = hdr_h + 12.0 + max(1, len(items)) * 42.0 + 10.0
            hdr_col = pal["primary"] if p_idx == 0 else pal["accent"]
            hdr_svg = "".join(
                f'<text x="180" y="{cur_y + 19 + k*17:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="#FFFFFF">{_e(ln)}</text>'
                for k, ln in enumerate(p_title_lines)
            )
            parts.append(
                f'<rect x="10" y="{cur_y:.1f}" width="340" height="{p_h:.1f}" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>'
                f'<rect x="10" y="{cur_y:.1f}" width="340" height="{hdr_h:.1f}" rx="3" fill="{hdr_col}"/>'
                f'{hdr_svg}'
            )
            for i, it in enumerate(items):
                val = max(0.0, float(it.get("value", 0)))
                ry = cur_y + hdr_h + 10.0 + i * 42.0
                bw = 0.0 if val == 0 else max(3.0, (val / max_v) * 312.0)
                bar_col = series[0] if it.get("highlight") else series[(i + 1) % len(series)]
                disp = str(it.get("display", f"{it.get('value', 0):g}{unit}"))
                parts.append(
                    f'<text x="24" y="{ry+14:.1f}" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(it.get("label", ""), 13))}</text>'
                    f'<text x="336" y="{ry+14:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{_e(_clip_text(disp, 14))}</text>'
                    f'<rect x="24" y="{ry+21:.1f}" width="312" height="12" rx="3" fill="{pal["tint_alt"]}"/>'
                    + (f'<rect x="24" y="{ry+21:.1f}" width="{bw:.1f}" height="12" rx="3" fill="{bar_col}"/>' if bw > 0 else "")
                )
            cur_y += p_h + 12.0
        return f"""<svg viewBox="0 0 360 {cur_y:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="双联对比柱图">
  <rect x="0" y="0" width="360" height="{cur_y:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  {"".join(parts)}
</svg>"""

    cur_y = 12.0
    parts = []
    for p_idx, panel in enumerate(panels):
        items = panel.get("items", [])
        unit = str(panel.get("unit", ""))
        max_v = max([max(0.0, float(it.get("value", 0))) for it in items] + [1.0]) * 1.05
        row_h = 28.0
        p_h = 46.0 + max(1, len(items)) * row_h + 18.0
        hdr_col = pal["primary"] if p_idx == 0 else pal["accent"]
        parts.append(
            f'<rect x="14" y="{cur_y:.1f}" width="792" height="{p_h:.1f}" rx="4" fill="#FFFFFF" stroke="{pal["border"]}"/>'
            f'<rect x="14" y="{cur_y:.1f}" width="792" height="30" rx="3" fill="{hdr_col}"/>'
            f'<text x="410" y="{cur_y+20:.1f}" text-anchor="middle" font-family="{f_svg}" font-size="12.5" font-weight="700" fill="#FFFFFF">{_e(_clip_text(panel.get("title", "指标对比"), 44))}</text>'
        )
        for i, it in enumerate(items):
            val = max(0.0, float(it.get("value", 0)))
            ry = cur_y + 42.0 + i * row_h
            bw = 0.0 if val == 0 else max(3.0, (val / max_v) * 440.0)
            bar_col = series[0] if it.get("highlight") else series[(i + 1) % len(series)]
            disp = str(it.get("display", f"{it.get('value', 0):g}{unit}"))
            parts.append(
                f'<text x="196" y="{ry+16:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["text"]}">{_e(_clip_text(it.get("label", ""), 14))}</text>'
                f'<rect x="210" y="{ry+3:.1f}" width="440" height="18" rx="3" fill="{pal["tint_alt"]}"/>'
                + (f'<rect x="210" y="{ry+3:.1f}" width="{bw:.1f}" height="18" rx="3" fill="{bar_col}"/>' if bw > 0 else "")
                + f'<text x="792" y="{ry+16:.1f}" text-anchor="end" font-family="{f_svg}" font-size="11.5" font-weight="700" fill="{pal["primary"]}">{_e(_clip_text(disp, 18))}</text>'
            )
        cur_y += p_h + 14.0
    return f"""<svg viewBox="0 0 820 {cur_y:.0f}" width="100%" xmlns="http://www.w3.org/2000/svg" role="img" aria-label="双联对比柱图">
  <rect x="0" y="0" width="820" height="{cur_y:.0f}" rx="4" fill="{pal["svg_bg"]}" stroke="{pal["border"]}"/>
  {"".join(parts)}
</svg>"""


def _validate_raw_svg(markup: str) -> str:
    """使用 ElementTree 对自定义 raw SVG 做严格白名单安全校验（防 XSS/外链/跳出根标签）。"""
    cleaned = markup.strip()
    if re.search(r"<!DOCTYPE\b|<!ENTITY\b", cleaned, re.I):
        raise RuntimeError("自定义 raw SVG 禁止包含 <!DOCTYPE> 或 <!ENTITY>")
    try:
        root = ET.fromstring(cleaned)
    except ET.ParseError as exc:
        raise RuntimeError(f"自定义 raw SVG 不是合法的单一 XML 根文档：{exc}") from exc
    root_tag = root.tag.split("}", 1)[-1].lower()
    if root_tag != "svg":
        raise RuntimeError(f"自定义 raw SVG 根元素必须为 <svg>，实际：{root_tag}")
    for el in root.iter():
        tag = el.tag.split("}", 1)[-1].lower()
        if tag not in _RAW_SVG_ALLOWED_TAGS:
            raise RuntimeError(f"自定义 raw SVG 包含不允许的元素：<{tag}>")
        for attr_name, attr_val in el.attrib.items():
            aname = attr_name.split("}", 1)[-1].lower()
            aval = attr_val.strip()
            if aname.startswith("on"):
                raise RuntimeError(f"自定义 raw SVG 禁止事件属性：{aname}")
            if aname in ("href", "src", "data", "action", "formaction") and not aval.startswith("#"):
                raise RuntimeError(f"自定义 raw SVG 禁止外部或非锚点引用：{aname}={aval!r}")
            if aname == "style" and re.search(r"url\s*\(|@import|expression\s*\(", aval, re.I):
                raise RuntimeError(f"自定义 raw SVG style 属性包含禁止语法：{aval!r}")
    return cleaned


def _render_svg_block(spec: dict[str, Any], data: dict[str, Any], theme: str, mobile: bool = False) -> str:
    kind = spec.get("kind", "pipeline")
    if kind == "architecture":
        return svg_architecture(data, theme, mobile=mobile)
    if kind == "gantt":
        return svg_gantt(data, theme, mobile=mobile)
    if kind == "workload":
        return svg_workload_dual(data, theme, mobile=mobile)
    if kind == "pipeline":
        return svg_pipeline(spec, theme, mobile=mobile)
    if kind == "compare":
        return svg_compare(spec, theme, mobile=mobile)
    if kind == "raw":
        return _validate_raw_svg(str(spec.get("markup", "")))
    raise RuntimeError(f"未知 SVG 积木类型：{kind}")


# ---------------------------------------------------------------------------
# 原型一：plan（年度立项规划 / 里程碑 / 角色人月矩阵）
# ---------------------------------------------------------------------------

def _check_plan_math(data: dict[str, Any]) -> float:
    """在渲染前校验 plan 算术与字段长度，避免先抛晦涩 IndexError。"""
    milestones = data.get("milestones", [])
    roles = data.get("roles", [])
    quarters = data.get("quarters", [])
    total = 0.0
    for m in milestones:
        if len(m.get("roles", [])) != len(roles):
            raise RuntimeError(f"门禁 1 失败：{m['code']} roles 长度 {len(m.get('roles', []))} != 角色定义长度 {len(roles)}")
        t_sum = sum(t["pm"] for t in m["tasks"])
        r_sum = sum(m["roles"])
        if abs(t_sum - m["pm_total"]) > 1e-6:
            raise RuntimeError(f"门禁 1 失败：{m['code']} 子任务人月合计 {t_sum:.2f} != 里程碑人月 {m['pm_total']:.2f}")
        if abs(r_sum - m["pm_total"]) > 1e-6:
            raise RuntimeError(f"门禁 1 失败：{m['code']} 角色人月合计 {r_sum:.2f} != 里程碑人月 {m['pm_total']:.2f}")
        total += m["pm_total"]
    if quarters:
        q_sum = sum(q["pm"] for q in quarters)
        if abs(q_sum - total) > 1e-6:
            raise RuntimeError(f"门禁 1 失败：季度人月合计 {q_sum:.2f} != 全局人月合计 {total:.2f}")
    return total


def build_plan_md(data: dict[str, Any]) -> str:
    meta = data["meta"]
    lines = [
        f"# {meta['title'].replace(chr(10), ' ')}", "",
        f"> **文件编号**：`{meta['doc_code']}` ｜ **编制单位**：{meta['org']} ｜ **编制日期**：{meta['date']}  ",
        f"> **规划周期**：{meta['period']}  ", f"> **适用对象**：{meta['audience']}  ", f"> **覆盖范围**：{meta['scope']}",
        "", "---", "", "## 核心建设主线", "",
    ]
    for p in data.get("pillars", []):
        lines.append(f"- **{p['name']}（{p.get('badge', '')}）**：{p['desc']}")
    lines += ["", "---", "", "## 第一章 建设背景与总体目标", "", "### 1.1 现状基线", "", "| 领域 | 量化基线 | 客观说明 |", "|---|---|---|"]
    for row in data.get("baselines", []):
        lines.append(f"| **{_md_cell(row['domain'])}** | **{_md_cell(row['metric'])}** | {_md_cell(row['desc'])} |")
    lines += ["", "### 1.2 核心短板与立项依据", "", "| 层面 | 核心问题 | 现状事实描述 |", "|---|---|---|"]
    for row in data.get("gaps", []):
        lines.append(f"| **{_md_cell(row['layer'])}** | {_md_cell(row['topic'])} | {_md_cell(row['desc'])} |")
    lines += ["", "### 1.3 总体建设目标", "", meta.get("overall_goal", ""), ""]
    lines += ["---", "", "## 第二章 里程碑总览与时间安排", "", "| 阶段 | 编号 | 里程碑名称 | 起止月份 | 人月 | 核心目标 |", "|:---:|:---:|---|:---:|---:|---|"]
    for m in data.get("milestones", []):
        lines.append(f"| {_md_cell(m['phase'])} | **{_md_cell(m['code'])}** | {_md_cell(m['title'])} | {_md_cell(m['months'])} | {m['pm_total']:.1f} | {_md_cell(m.get('summary_goal', m['goal']))} |")
    for m in data.get("milestones", []):
        lines += [
            "", "---", "", f"### 里程碑 {m['code']}：{m['title']}", "",
            f"> **阶段**：{m['phase']} ｜ **周期**：{m['months']} ｜ **预估工作量**：**{m['pm_total']:.1f} 人月**", "",
            f"- **设计目的**：{m['purpose']}", f"- **核心设计目标**：{m['goal']}", "",
            "| 编号 | 子任务名称 | 工作内容与关键要点 | 起止月份 | 人月 |", "|:---:|---|---|:---:|---:|",
        ]
        for t in m["tasks"]:
            lines.append(f"| **{_md_cell(t['id'])}** | {_md_cell(t['name'])} | {_md_cell(t['desc'])} | {_md_cell(t['months'])} | {t['pm']:.1f} |")
        lines += ["", "**推进标准**：" + "；".join(m["standards"]), ""]
        lines += ["**关键交付物**：" + "；".join(m["deliverables"]), ""]
        lines += [f"**量化验收标准**：{m['acceptance']}", f"**前置协同边界**：{m['deps']}", ""]
    roles = data.get("roles", [])
    total_pm = sum(m["pm_total"] for m in data.get("milestones", []))
    lines += ["---", "", "## 工作量综合预估矩阵（单位：人月）", "", "| 编号 | 起止月份 | " + " | ".join(_md_cell(r) for r in roles) + " | 合计 |", "|:---:|:---:|" + " ---:|" * (len(roles) + 1)]
    for m in data["milestones"]:
        lines.append(f"| **{_md_cell(m['code'])}** | {_md_cell(m['months'])} | " + " | ".join(f"{v:.1f}" for v in m["roles"]) + f" | **{m['pm_total']:.1f}** |")
    col_sums = [round(sum(m["roles"][i] for m in data["milestones"]), 2) for i in range(len(roles))]
    lines.append("| **合计** | 全周期 | " + " | ".join(f"**{v:.1f}**" for v in col_sums) + f" | **{total_pm:.1f}** |")
    if data.get("kpis"):
        lines += ["", "---", "", "## 附表 A：量化交付验收 KPI", "", "| 编号 | 核心指标 | 基线 | 关联里程碑 | 终验目标 |", "|:---:|---|---|:---:|---|"]
        for k in data["kpis"]:
            lines.append(f"| **{_md_cell(k['id'])}** | {_md_cell(k['name'])} | {_md_cell(k['baseline'])} | {_md_cell(k['milestone'])} | **{_md_cell(k['target'])}** |")
    lines += ["", "---", "", f"> {meta.get('closing_note', '本规划由单一数据真源同源生成。')}", ""]
    return "\n".join(lines)


def build_plan_html(
    data: dict[str, Any], theme: str, html_layout: str = "paginated",
    orientation: str = "portrait", mobile: bool = False, mobile_width: int = 390,
    lang: str = "zh",
) -> str:
    t = _I18N.get(lang, _I18N["zh"])
    meta = data["meta"]
    pillars = data.get("pillars", [])
    milestones = data.get("milestones", [])
    roles = data.get("roles", [])
    total_pm = sum(m["pm_total"] for m in milestones)
    std_days = total_pm * 21.75
    n_ms = len(milestones)
    p_wl, p_kpi = 4 + n_ms + 1, 4 + n_ms + 2
    title_html = "<br/>".join(_e(ln) for ln in meta["title"].split("\n"))
    sec_cls = "mob-sec" if mobile else "page"
    is_web = (html_layout == "web") or mobile

    toc_items: list[tuple[str, str]] = [
        ("sec-cover", "封面与主线概要"), ("sec-toc", "目录与立项摘要"),
        ("sec-ch1", "第一章 现状与总体架构"), ("sec-ch2", "第二章 里程碑与甘特图"),
    ]
    for m in milestones:
        toc_items.append((f"sec-{m['code'].lower()}", f"{m['code']} {m.get('short_title', m['title'][:12])}"))
    toc_items.extend([("sec-workload", "第四章 工作量与分布"), ("sec-appendix", "附表 KPI 与规范")])

    p_cards = "".join(
        f'<div class="cov-pillar"><div class="cp-top"><span class="cp-name">{_e(p["name"])}</span>'
        f'<span class="cp-ms">{_e(p.get("badge", ""))}</span></div>'
        f'<div class="cp-desc">{_e(p["desc"])}</div></div>'
        for p in pillars[:4]
    )
    if mobile:
        meta_rows_html = _tbl_wrap(
            f'<table class="cov-meta-tbl">'
            f'<tr><td class="cmk">{t["org"]}</td><td>{_e(meta["org"])}</td></tr>'
            f'<tr><td class="cmk">{t["date"]}</td><td>{_e(meta["date"])}</td></tr>'
            f'<tr><td class="cmk">{t["period"]}</td><td>{_e(meta["period"])}</td></tr>'
            f'<tr><td class="cmk">{t["effort"]}</td><td><b>{total_pm:.1f} 人月</b>（{std_days:,.1f} 人天）</td></tr>'
            f'<tr><td class="cmk">汇报对象</td><td>{_e(meta["audience"])}</td></tr>'
            f'<tr><td class="cmk">{t["plan_scope"]}</td><td>{_e(meta["scope"])}</td></tr>'
            f'</table>'
        )
    else:
        meta_rows_html = _tbl_wrap(
            f'<table class="cov-meta-tbl">'
            f'<tr><td class="cmk">{t["org"]}</td><td>{_e(meta["org"])}</td><td class="cmk">{t["date"]}</td><td>{_e(meta["date"])}</td></tr>'
            f'<tr><td class="cmk">{t["period"]}</td><td>{_e(meta["period"])}</td><td class="cmk">{t["effort"]}</td><td><b>{total_pm:.1f} 人月</b>（{std_days:,.1f} 人天）</td></tr>'
            f'<tr><td class="cmk">汇报对象</td><td colspan="3">{_e(meta["audience"])}</td></tr>'
            f'<tr><td class="cmk">{t["plan_scope"]}</td><td colspan="3">{_e(meta["scope"])}</td></tr>'
            f'</table>'
        )

    p01 = f"""
<section class="{sec_cls} page-cover page-first" id="sec-cover">
  <div class="cov-rule-top"></div><div class="cov-rule-gold"></div>
  <div class="cov-org-top">{_e(meta.get('org_top', '正式项目技术规划书'))}</div>
  <div class="cov-hero">
    <div class="cov-doc-code">{t["doc_code"]}：{_e(meta['doc_code'])}</div>
    <h1 class="cov-title">{title_html}</h1>
    <div class="cov-gold-short"></div>
    <p class="cov-sub">{_e(meta.get('subtitle', ''))}</p>
  </div>
  <div class="cov-pillar-wrap">
    <div class="cov-sec-label">核心建设主线概要（总计 {total_pm:.1f} 人月 · {n_ms} 项正式里程碑）</div>
    <div class="cov-pillar-grid">{p_cards}</div>
  </div>
  <div class="cov-meta-wrap">{meta_rows_html}<div class="cov-bottom-note">{_e(meta.get('cover_note', '本规划基于核实基线编制 · 严守数据安全合规底线'))}</div></div>
  <div class="cov-rule-bottom"></div>
</section>"""

    def _toc_ref(target_id: str, page_text: str) -> str:
        return f'<a class="toc-jump" href="#{_e(target_id)}">查看章节 →</a>' if is_web else _e(page_text)

    ms_idx_rows = [
        (False, [f'<b>{_e(m["code"])}</b>', _e(m["title"]), _e(m["months"]), f'{m["pm_total"]:.1f}', _toc_ref(f"sec-{m['code'].lower()}", f"第 {5+i} 页")])
        for i, m in enumerate(milestones)
    ]
    toc_tbl = _tbl_wrap(f'''<table class="toc-tbl"><tbody>
    <tr><td class="toc-ch"><b>第一章</b></td><td class="toc-t">建设背景、现状基线与总体目标<div class="toc-sub">现状基线 · 核心短板 · 总体架构图</div></td><td class="toc-pg">{_toc_ref("sec-ch1", "第 3 页")}</td></tr>
    <tr><td class="toc-ch"><b>第二章</b></td><td class="toc-t">里程碑总览与时间安排<div class="toc-sub">里程碑总控表 · 全年甘特图</div></td><td class="toc-pg">{_toc_ref("sec-ch2", "第 4 页")}</td></tr>
    <tr><td class="toc-ch"><b>第三章</b></td><td class="toc-t">正式交付里程碑详表（M1–M{n_ms}）<div class="toc-sub">六要素：目的 · 目标 · 子任务 · 标准 · 交付物 · 验收</div></td><td class="toc-pg">{_toc_ref(f"sec-{milestones[0]['code'].lower()}" if milestones else "sec-ch2", f"第 5–{4+n_ms} 页")}</td></tr>
    <tr><td class="toc-ch"><b>第四章</b></td><td class="toc-t">工作量综合预估与排期分布<div class="toc-sub">里程碑 × 专业角色矩阵 · 分季度与角色占比图</div></td><td class="toc-pg">{_toc_ref("sec-workload", f"第 {p_wl} 页")}</td></tr>
    <tr><td class="toc-ch"><b>附表</b></td><td class="toc-t">量化交付验收 KPI 与统一规范<div class="toc-sub">KPI 总控表 · 安全合规说明 · 结语</div></td><td class="toc-pg">{_toc_ref("sec-appendix", f"第 {p_kpi} 页")}</td></tr>
  </tbody></table>''')
    p02 = f"""
<section class="{sec_cls}" id="sec-toc">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">目录与立项摘要</span><span class="ph-tag">{_e(meta['doc_code'])}</span></div><h2 class="ph-title">文档目录与项目立项定位说明</h2></div>
  <h3>一、章节目录</h3>{toc_tbl}
  <h3>二、正式交付里程碑索引（共 {total_pm:.1f} 人月）</h3>
  {_render_table_auto(["编号", "里程碑名称", "起止月份", "人月", "跳转/页码" if is_web else "页码"], ms_idx_rows, col_widths=["10%", "", "17%", "10%", "14%"], aligns=["c", "l", "c", "r", "c"], mobile=mobile)}
  <h3>三、编制原则与边界声明</h3>
  <div class="lead-box"><p>{_e(meta.get('charter_note', '本方案采用单一数据真源编制，所有里程碑均含明确目的、目标、二级任务要点、推进标准、交付物及可机验验收标准。'))}</p></div>
</section>"""

    b_rows = [(False, [f'<b>{_e(r["domain"])}</b>', f'<b>{_e(r["metric"])}</b>', _e(r["desc"])]) for r in data.get("baselines", [])]
    g_rows = [(False, [f'<b>{_e(r["layer"])}</b>', _e(r["topic"]), _e(r["desc"])]) for r in data.get("gaps", [])]
    p03 = f"""
<section class="{sec_cls}" id="sec-ch1">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第一章</span><span class="ph-tag">立项依据与总体架构</span></div><h2 class="ph-title">建设背景、现状基线与总体目标</h2></div>
  <h3>1.1 现状基线</h3>{_render_table_auto(["领域", "量化基线", "客观说明"], b_rows, col_widths=["20%", "22%", ""], aligns=["l", "c", "l"], mobile=mobile)}
  <h3>1.2 核心短板与立项依据</h3>{_render_table_auto(["层面", "核心问题", "现状事实描述"], g_rows, col_widths=["19%", "22%", ""], aligns=["l", "l", "l"], mobile=mobile)}
  <h3>1.3 总体建设架构</h3><div class="svg-box">{svg_architecture(data, theme, mobile=mobile)}</div><div class="fig-cap">图 1：项目总体目标与核心主线架构示意图</div>
  <div class="lead-box"><p><strong>总体目标：</strong>{_e(meta.get('overall_goal', ''))}</p></div>
</section>"""

    ms_sum_rows = [
        (False, [_e(m["phase"]), f'<b>{_e(m["code"])}</b>', f'<b>{_e(m["title"])}</b>', _e(m["months"]), f'<b>{m["pm_total"]:.1f}</b>', _e(m.get("summary_goal", m["goal"][:40]))])
        for m in milestones
    ]
    p04 = f"""
<section class="{sec_cls}" id="sec-ch2">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第二章</span><span class="ph-tag">52 周 · {total_pm:.1f} 人月</span></div><h2 class="ph-title">里程碑总览与时间安排</h2></div>
  <h3>2.1 正式交付里程碑总控表</h3>
  {_render_table_auto(["阶段", "编号", "里程碑名称", "起止月份", "人月", "核心目标"], ms_sum_rows, col_widths=["18%", "7%", "27%", "13%", "7%", ""], aligns=["c", "c", "l", "c", "r", "l"], mobile=mobile)}
  <h3>2.2 年度实施甘特图</h3><div class="svg-box">{svg_gantt(data, theme, mobile=mobile)}</div><div class="fig-cap">图 2：年度里程碑并行排期与工作量分布甘特图</div>
</section>"""

    ms_pages = []
    for m in milestones:
        t_rows = [(False, [f'<b>{_e(t["id"])}</b>', f'<b>{_e(t["name"])}</b>', _e(t["desc"]), _e(t["months"]), f'<b>{t["pm"]:.1f}</b>']) for t in m["tasks"]]
        std_li = "".join(f'<li>{_e(s)}</li>' for s in m["standards"])
        del_li = "".join(f'<li>{_e(d)}</li>' for d in m["deliverables"])
        ms_pages.append(f"""
<section class="{sec_cls}" id="sec-{_e(m['code'].lower())}">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第三章 · {_e(m['phase'])}</span><span class="ph-tag">{_e(m['months'])} ｜ {m['pm_total']:.1f} 人月</span></div><h2 class="ph-title">里程碑 {_e(m['code'])}：{_e(m['title'])}</h2></div>
  <div class="ms-meta-grid">
    <div class="ms-box"><div class="ms-bh">一、设计目的（为什么做）</div><div class="ms-bd">{_e(m['purpose'])}</div></div>
    <div class="ms-box ms-goal"><div class="ms-bh">二、核心设计目标（做成什么样）</div><div class="ms-bd">{_e(m['goal'])}</div></div>
  </div>
  <h3>三、二级任务拆解、实施要点与工作量预估（合计 {m['pm_total']:.1f} 人月）</h3>
  {_render_table_auto(["编号", "子任务名称", "工作内容与关键要点", "起止月份", "人月"], t_rows, col_widths=["9%", "21%", "", "15%", "9%"], aligns=["c", "l", "l", "c", "r"], tbl_cls="formal-tbl ms-tbl", mobile=mobile)}
  <div class="two-col">
    <div class="panel"><div class="panel-h">四、推进标准与工程规范</div><ul class="clean-ul">{std_li}</ul></div>
    <div class="panel panel-teal"><div class="panel-h panel-h-teal">五、关键交付物清单</div><ul class="clean-ul">{del_li}</ul></div>
  </div>
  <div class="ms-accept"><div class="ma-row"><span class="ma-lbl">六、量化验收标准：</span>{_e(m['acceptance'])}</div><div class="ma-row ma-dep"><span class="ma-lbl">前置协同与边界：</span>{_e(m['deps'])}</div></div>
</section>""")

    r_w = round(60.0 / max(1, len(roles)), 1)
    wl_rows = [(False, [f'<b>{_e(m["code"])}</b>', _e(m["months"])] + [f"{v:.1f}" for v in m["roles"]] + [f'<b>{m["pm_total"]:.1f}</b>']) for m in milestones]
    c_sums = [round(sum(m["roles"][i] for m in milestones), 2) for i in range(len(roles))]
    wl_rows.append((True, ["<b>合计</b>", "全周期"] + [f"<b>{v:.1f}</b>" for v in c_sums] + [f"<b>{total_pm:.1f}</b>"]))
    p_workload = f"""
<section class="{sec_cls}" id="sec-workload">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">第四章</span><span class="ph-tag">工程人月参考</span></div><h2 class="ph-title">工作量综合预估与排期分布</h2></div>
  <h3>4.1 里程碑 × 专业角色工作量明细矩阵（单位：人月）</h3>
  {_render_table_auto(["编号", "起止月份"] + roles + ["合计"], wl_rows, col_widths=["9%", "16%"] + [f"{r_w}%"] * len(roles) + ["10%"], aligns=["c", "c"] + ["r"] * (len(roles) + 1), tbl_cls="formal-tbl compact-tbl wl-tbl", mobile=mobile)}
  <h3>4.2 分季度投入节奏与角色构成</h3><div class="svg-box">{svg_workload_dual(data, theme, mobile=mobile)}</div><div class="fig-cap">图 3：分季度人月投入节奏与专业角色工作量占比图</div>
  <div class="lead-box"><p><strong>测算口径与边界：</strong>{_e(meta.get('effort_note', '按 1 人月 = 21.75 标准工作日折算；本表仅作工期排期与资源参考，不涉及商务费用测算与定价，且不含硬件购置与外部系统改造工作量。'))}</p></div>
</section>"""

    kpi_rows = [(False, [f'<b>{_e(k["id"])}</b>', f'<b>{_e(k["name"])}</b>', _e(k["baseline"]), _e(k["milestone"]), f'<b>{_e(k["target"])}</b>']) for k in data.get("kpis", [])]
    std_left = "".join(f'<li>{_e(x)}</li>' for x in data.get("compliance_left", []))
    std_right = "".join(f'<li>{_e(x)}</li>' for x in data.get("compliance_right", []))
    p_app = f"""
<section class="{sec_cls}" id="sec-appendix">
  <div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">附表</span><span class="ph-tag">验收总账与结语</span></div><h2 class="ph-title">量化交付验收 KPI 与统一规范</h2></div>
  <h3>附表 A：核心量化交付验收 KPI 总控表</h3>
  {_render_table_auto(["编号", "核心指标", "当前基线", "关联里程碑", "终验目标"], kpi_rows, col_widths=["11%", "24%", "21%", "13%", ""], aligns=["c", "l", "l", "c", "l"], mobile=mobile)}
  <h3>附表 B：质量口径与安全合规准则</h3>
  <div class="two-col">
    <div class="panel"><div class="panel-h">统计口径与严谨性规范</div><ul class="clean-ul">{std_left}</ul></div>
    <div class="panel panel-teal"><div class="panel-h panel-h-teal">数据安全与辅助定位</div><ul class="clean-ul">{std_right}</ul></div>
  </div>
  <h3>结语</h3><div class="lead-box"><p>{_e(meta.get('closing_note', '本规划文档与同源 Markdown 均由脚本单一真源自动生成并经自动化门禁校验。'))}</p></div>
  <div class="end-seal">—— {t["end_seal"]} · {_e(meta['doc_code'])} ——</div>
</section>"""

    return _wrap_document_html(meta, theme, t["kind_plan"], toc_items, "".join([p01, p02, p03, p04] + ms_pages + [p_workload, p_app]), html_layout, orientation, mobile, mobile_width, lang=lang)


# ---------------------------------------------------------------------------
# 原型二：spec（资源规格 / 多档位配额与前置协同报告）
# ---------------------------------------------------------------------------

def _tier_labels(data: dict[str, Any]) -> tuple[str, str, str]:
    tiers = data.get("tiers", [])
    if len(tiers) >= 3:
        return str(tiers[0]), str(tiers[1]), str(tiers[2])
    return "最小档", "基准档（主推）", "远期档"


def build_spec_md(data: dict[str, Any]) -> str:
    meta = data["meta"]
    t0, t1, t2 = _tier_labels(data)
    lines = [
        f"# {meta['title']}", "",
        f"> **文件编号**：`{meta['doc_code']}` ｜ **编制单位**：{meta['org']} ｜ **编制日期**：{meta['date']}  ",
        f"> **适用规模**：{meta.get('scale', '')}  ", f"> **技术基准**：{meta.get('standards_line', '')}", "", "---", "",
        "## 一、综合需求总览", "",
        "| 档位 / 维度 | " + " | ".join(_md_cell(t) for t in data["tiers"]) + " |",
        "|---|" + " ---:|" * len(data["tiers"]),
    ]
    for r in data["summary_rows"]:
        lines.append(f"| **{_md_cell(r['label'])}** | " + " | ".join(_md_cell(v) for v in r["values"]) + " |")
    for grp in data.get("detail_groups", []):
        lines += ["", f"## {grp['title']}", "", grp.get("lead", ""), "", f"| 编号 | 配置项 | 区域 | 属性 | {_md_cell(t0)} | {_md_cell(t1)} | {_md_cell(t2)} |", "|:---:|---|:---:|:---:|---|---|---|"]
        for it in grp["items"]:
            lines.append(f"| {_md_cell(it['code'])} | {_md_cell(it['name'])} | {_md_cell(it['zone'])} | {_md_cell(it['attr'])} | {_md_cell(it['min'])} | **{_md_cell(it['base'])}** | {_md_cell(it['long'])} |")
    if data.get("boundaries"):
        lines += ["", "## 存储与职责边界对照", "", "| 维度 | 专属热层 / 强事务 | 共享对象存储 / 归档层 |", "|---|---|---|"]
        for b in data["boundaries"]:
            lines.append(f"| **{_md_cell(b['dim'])}** | {_md_cell(b['left'])} | {_md_cell(b['right'])} |")
    if data.get("prereqs"):
        lines += ["", "## 跨团队前置协调清单", "", "| 编号 | 级别 | 协同事项 | 牵头方 | 解锁条件 |", "|:---:|:---:|---|---|---|"]
        for p in data["prereqs"]:
            lines.append(f"| {_md_cell(p['code'])} | {_md_cell(p['level'])} | {_md_cell(p['item'])} | {_md_cell(p['owner'])} | {_md_cell(p['unlock'])} |")
    lines += ["", f"> {meta.get('closing_note', '本规格报告由单一数据真源同源生成。')}", ""]
    return "\n".join(lines)


def build_spec_html(
    data: dict[str, Any], theme: str, html_layout: str = "paginated",
    orientation: str = "portrait", mobile: bool = False, mobile_width: int = 390,
    lang: str = "zh",
) -> str:
    t = _I18N.get(lang, _I18N["zh"])
    meta = data["meta"]
    tiers = data["tiers"]
    t0, t1, t2 = _tier_labels(data)
    sec_cls = "mob-sec" if mobile else "page"
    sum_rows = [(bool(r.get("highlight")), [f'<b>{_e(r["label"])}</b>'] + [_e(v) for v in r["values"]]) for r in data["summary_rows"]]
    rat_li = "".join(f'<li>{_e(x)}</li>' for x in data.get("rationales", []))
    bnd_rows = [(False, [f'<b>{_e(b["dim"])}</b>', _e(b["left"]), _e(b["right"])]) for b in data.get("boundaries", [])]

    if mobile:
        meta_html = _tbl_wrap(
            f'<table class="mp-meta">'
            f'<tr><td class="mk">{t["doc_code"]}</td><td>{_e(meta["doc_code"])}</td></tr>'
            f'<tr><td class="mk">{t["date"]}</td><td>{_e(meta["date"])}</td></tr>'
            f'<tr><td class="mk">{t["org"]}</td><td>{_e(meta["org"])}</td></tr>'
            f'<tr><td class="mk">{t["scale"]}</td><td>{_e(meta.get("scale", ""))}</td></tr>'
            f'<tr><td class="mk">{t["standards"]}</td><td>{_e(meta.get("standards_line", ""))}</td></tr>'
            f'</table>'
        )
    else:
        meta_html = _tbl_wrap(
            f'<table class="mp-meta">'
            f'<tr><td class="mk">{t["doc_code"]}</td><td>{_e(meta["doc_code"])}</td><td class="mk">{t["date"]}</td><td>{_e(meta["date"])}</td></tr>'
            f'<tr><td class="mk">{t["org"]}</td><td>{_e(meta["org"])}</td><td class="mk">{t["scale"]}</td><td>{_e(meta.get("scale", ""))}</td></tr>'
            f'<tr><td class="mk">{t["standards"]}</td><td colspan="3">{_e(meta.get("standards_line", ""))}</td></tr>'
            f'</table>'
        )

    p01 = f"""
<section class="{sec_cls} page-first" id="sec-overview">
  <div class="mp-banner"><div class="mp-kicker">{_e(meta.get('kicker', '技术与资源规格需求报告'))}</div><h1 class="mp-title">{_e(meta['title'])}</h1><p class="mp-sub">{_e(meta.get('subtitle', ''))}</p></div>
  {meta_html}
  <h2 class="mp-h2">一、综合规格总需求汇总</h2>
  {_render_table_auto(["口径与指标"] + tiers, sum_rows, col_widths=["30%"] + [""] * len(tiers), aligns=["l"] + ["r"] * len(tiers), tbl_cls="mp-tbl", mobile=mobile)}
  <h2 class="mp-h2">二、规模合理性说明</h2><ul class="mp-ul">{rat_li}</ul>
  <h2 class="mp-h2">三、关键架构与存储边界对照</h2>
  {_render_table_auto(["对比维度", "专属热层 / 强事务边界", "共享对象存储 / 归档层边界"], bnd_rows, col_widths=["18%", "41%", ""], aligns=["l", "l", "l"], tbl_cls="mp-tbl", mobile=mobile)}
</section>"""

    grp_html = []
    for grp in data.get("detail_groups", []):
        rows = [(False, [f'<b>{_e(it["code"])}</b>', _e(it["name"]), _e(it["zone"]), _e(it["attr"]), _e(it["min"]), f'<b>{_e(it["base"])}</b>', _e(it["long"])]) for it in grp["items"]]
        notes = "".join(f'<li>{_e(n)}</li>' for n in grp.get("notes", []))
        grp_html.append(
            f'<h2 class="mp-h2">{_e(grp["title"])}</h2><p class="mp-lead">{_e(grp.get("lead", ""))}</p>'
            + _render_table_auto(["编号", "配置项", "区域", "属性", t0, t1, t2], rows, col_widths=["7%", "20%", "9%", "13%", "16%", "18%", ""], aligns=["c", "l", "c", "c", "l", "l", "l"], tbl_cls="mp-tbl mp-dense", mobile=mobile)
            + (f'<ul class="mp-ul mp-note-ul">{notes}</ul>' if notes else "")
        )
    pre_rows = [(False, [f'<b>{_e(p["code"])}</b>', f'<span class="mp-tag">{_e(p["level"])}</span>', _e(p["item"]), _e(p["owner"]), _e(p["unlock"])]) for p in data.get("prereqs", [])]
    p02 = f"""
<section class="{sec_cls}" id="sec-details">
  {"".join(grp_html)}
  <h2 class="mp-h2">跨团队前置协调清单</h2>
  {_render_table_auto(["编号", "级别", "协同事项", "牵头方", "解锁条件"], pre_rows, col_widths=["9%", "14%", "26%", "16%", ""], aligns=["c", "c", "l", "c", "l"], tbl_cls="mp-tbl mp-dense", mobile=mobile)}
  <div class="mp-box"><strong>编制与打印说明：</strong>{_e(meta.get('closing_note', '本报告采用单一数据真源同源产出 Markdown / 离线 HTML / PDF / 移动端长图。'))}</div>
</section>"""

    return _wrap_document_html(meta, theme, t["kind_spec"], [("sec-overview", "总览与存储边界" if lang == "zh" else "Overview & Boundaries"), ("sec-details", "规格明细与协同清单" if lang == "zh" else "Details & Prerequisites")], p01 + p02, html_layout, orientation, mobile, mobile_width, lang=lang)


# ---------------------------------------------------------------------------
# 原型三：tech-spec（声明式通用技术架构 / 专题评审 / 评测设计报告）
# ---------------------------------------------------------------------------

def _cell_to_md(cell: Any) -> str:
    if isinstance(cell, dict):
        return f"**{_md_cell(cell['pill'])}**" if "pill" in cell else _md_cell(cell.get("text", ""))
    return _md_cell(cell)


def _cell_to_html(cell: Any) -> str:
    if isinstance(cell, dict):
        if "pill" in cell:
            base_cls = {"st": "st-pill", "dec": "dec-pill", "prio": "prio-tag"}.get(cell.get("kind", "st"), "st-pill")
            tone = cell.get("tone", "info")
            tone_cls = f"pill-{tone}" if tone in ("ok", "warn", "info", "neutral") else "pill-info"
            return f'<span class="{base_cls} {tone_cls}">{_e(cell["pill"])}</span>'
        inner = _inline_html(cell.get("text", ""))
        return f"<b>{inner}</b>" if cell.get("bold") else inner
    return _inline_html(cell)


def build_tech_spec_md(data: dict[str, Any]) -> str:
    meta = data["meta"]
    lines = [f"# {meta['title'].replace(chr(10), ' ')}", "", f"> **文件编号**：`{meta['doc_code']}` ｜ **编制单位**：{meta['org']} ｜ **编制日期**：{meta['date']}  "]
    if meta.get("scope"):
        lines.append(f"> **评审范围**：{meta['scope']}  ")
    if meta.get("status"):
        lines.append(f"> **文档状态**：{meta['status']}")
    lines += ["", "---", ""]
    for sec in data.get("sections", []):
        lines += [f"## {sec['title']}", ""]
        for blk in sec.get("blocks", []):
            bt = blk.get("type", "")
            if bt == "lead_box":
                prefix = f"**{blk['label']}**：" if blk.get("label") else ""
                lines += [f"> {prefix}{blk.get('text', '')}", ""]
            elif bt == "paragraph":
                lines += [str(blk.get("text", "")), ""]
            elif bt == "kpi_strip":
                lines += ["| 指标 | 数值 | 说明 |", "|---|---|---|"]
                for it in blk.get("items", []):
                    lines.append(f"| {_md_cell(it['label'])} | **{_md_cell(it['value'])}** | {_md_cell(it.get('note', ''))} |")
                lines.append("")
            elif bt == "formula_box":
                lines += [f"**{blk.get('label', '核心规则')}**", "", "```text", str(blk.get("formula", "")), "```"]
                if blk.get("note"):
                    lines.append(f"\n_{blk['note']}_")
                lines.append("")
            elif bt == "table":
                if blk.get("title"):
                    lines += [f"### {blk['title']}", ""]
                headers = blk.get("headers", [])
                aligns = blk.get("aligns", ["l"] * len(headers))
                align_md = {"l": "---", "c": ":---:", "r": "---:"}
                lines.append("| " + " | ".join(_md_cell(h) for h in headers) + " |")
                lines.append("|" + "|".join(align_md.get(a, "---") for a in aligns) + "|")
                for row in blk.get("rows", []):
                    cells = row.get("cells", []) if isinstance(row, dict) else row
                    lines.append("| " + " | ".join(_cell_to_md(c) for c in cells) + " |")
                lines.append("")
            elif bt in ("cards_2col", "cards_3col"):
                for c in blk.get("cards", []):
                    lines.append(f"- **{c['title']}**：{c.get('body', '')}")
                    for li in c.get("items", []):
                        lines.append(f"  - {li}")
                lines.append("")
            elif bt == "callout":
                lines += [f"> **{blk.get('title', '提示')}**：{blk.get('text', '')}", ""]
            elif bt == "list":
                if blk.get("title"):
                    lines += [f"### {blk['title']}", ""]
                for li in blk.get("items", []):
                    lines.append(f"- {li}")
                lines.append("")
            elif bt == "svg":
                lines += [f"> *[内联矢量图]* {blk.get('caption', blk.get('title', '示意图'))}", ""]
        lines += ["---", ""]
    if meta.get("closing_note"):
        lines += [f"> {meta['closing_note']}", ""]
    return "\n".join(lines)


def _render_tech_block_html(blk: dict[str, Any], data: dict[str, Any], theme: str, mobile: bool = False, lang: str = "zh") -> str:
    t = _I18N.get(lang, _I18N["zh"])
    bt = blk.get("type", "")
    if bt == "lead_box":
        prefix = f"<strong>{_e(blk['label'])}：</strong>" if blk.get("label") else ""
        return f'<div class="lead-box"><p>{prefix}{_inline_html(blk.get("text", ""))}</p></div>'
    if bt == "paragraph":
        return f'<p class="sec-p">{_inline_html(blk.get("text", ""))}</p>'
    if bt == "kpi_strip":
        cards = "".join(
            f'<div class="kpi-card"><div class="kpi-label">{_e(it["label"])}</div><div class="kpi-value">{_e(it["value"])}</div>'
            + (f'<div class="kpi-note">{_inline_html(it["note"])}</div>' if it.get("note") else "") + "</div>"
            for it in blk.get("items", [])
        )
        return f'<div class="kpi-strip">{cards}</div>'
    if bt == "formula_box":
        return (
            f'<div class="formula-box"><div class="formula-lbl">{_e(blk.get("label", t["default_formula_lbl"]))}</div>'
            f'<div class="formula-expr">{_e(blk.get("formula", ""))}</div>'
            + (f'<div class="formula-note">{_inline_html(blk["note"])}</div>' if blk.get("note") else "") + "</div>"
        )
    if bt == "table":
        headers = [str(h) for h in blk.get("headers", [])]
        rows = [
            (isinstance(row, dict) and bool(row.get("highlight")), [_cell_to_html(c) for c in (row.get("cells", []) if isinstance(row, dict) else row)])
            for row in blk.get("rows", [])
        ]
        return (f'<h3>{_e(blk["title"])}</h3>' if blk.get("title") else "") + _render_table_auto(
            headers, rows, blk.get("col_widths"), blk.get("aligns"),
            "formal-tbl compact-tbl" if blk.get("compact") else "formal-tbl", mobile=mobile,
        )
    if bt in ("cards_2col", "cards_3col"):
        grid_cls = "two-col" if bt == "cards_2col" else "three-col"
        cards_html = []
        for c in blk.get("cards", []):
            tone = c.get("tone", "")
            p_cls = "panel panel-teal" if tone == "teal" else ("panel panel-gold" if tone == "gold" else "panel")
            h_cls = "panel-h panel-h-teal" if tone == "teal" else ("panel-h panel-h-gold" if tone == "gold" else "panel-h")
            inner = (f'<p class="panel-p">{_inline_html(c["body"])}</p>' if c.get("body") else "")
            if c.get("items"):
                inner += '<ul class="clean-ul">' + "".join(f"<li>{_inline_html(it)}</li>" for it in c["items"]) + "</ul>"
            cards_html.append(f'<div class="{p_cls}"><div class="{h_cls}">{_e(c["title"])}</div>{inner}</div>')
        return f'<div class="{grid_cls}">{"".join(cards_html)}</div>'
    if bt == "callout":
        tone = blk.get("tone", "warn")
        cls = "callout-box callout-info" if tone == "info" else ("callout-box callout-ok" if tone == "ok" else "callout-box")
        return f'<div class="{cls}">' + (f'<div class="callout-title">{_e(blk["title"])}</div>' if blk.get("title") else "") + f'<div>{_inline_html(blk.get("text", ""))}</div></div>'
    if bt == "list":
        return (f'<h3>{_e(blk["title"])}</h3>' if blk.get("title") else "") + '<ul class="clean-ul">' + "".join(f"<li>{_inline_html(it)}</li>" for it in blk.get("items", [])) + "</ul>"
    if bt == "svg":
        svg_markup = _render_svg_block(blk, data, theme, mobile=mobile)
        return f'<div class="svg-box">{svg_markup}</div>' + (f'<div class="fig-cap">{_e(blk["caption"])}</div>' if blk.get("caption") else "")
    raise RuntimeError(f"tech-spec 遇到未知积木类型：{bt}")


def build_tech_spec_html(
    data: dict[str, Any], theme: str, html_layout: str = "paginated",
    orientation: str = "portrait", mobile: bool = False, mobile_width: int = 390,
    lang: str = "zh",
) -> str:
    t = _I18N.get(lang, _I18N["zh"])
    meta = data["meta"]
    sections = data.get("sections", [])
    toc_items: list[tuple[str, str]] = []
    sec_html_parts: list[str] = []
    if mobile:
        meta_tbl = _tbl_wrap(
            f'<table class="mp-meta">'
            f'<tr><td class="mk">{t["doc_code"]}</td><td>{_e(meta["doc_code"])}</td></tr>'
            f'<tr><td class="mk">{t["date"]}</td><td>{_e(meta["date"])}</td></tr>'
            f'<tr><td class="mk">{t["org"]}</td><td>{_e(meta["org"])}</td></tr>'
            f'<tr><td class="mk">{t["status"]}</td><td>{_e(meta.get("status", t["default_status"]))}</td></tr>'
            f'<tr><td class="mk">{t["scope"]}</td><td>{_e(meta.get("scope", ""))}</td></tr>'
            f'</table>'
        )
    else:
        meta_tbl = _tbl_wrap(
            f'<table class="mp-meta">'
            f'<tr><td class="mk">{t["doc_code"]}</td><td>{_e(meta["doc_code"])}</td><td class="mk">{t["date"]}</td><td>{_e(meta["date"])}</td></tr>'
            f'<tr><td class="mk">{t["org"]}</td><td>{_e(meta["org"])}</td><td class="mk">{t["status"]}</td><td>{_e(meta.get("status", t["default_status"]))}</td></tr>'
            f'<tr><td class="mk">{t["scope"]}</td><td colspan="3">{_e(meta.get("scope", ""))}</td></tr>'
            f'</table>'
        )
    for idx, sec in enumerate(sections):
        sec_id = str(sec.get("id") or f"sec-{idx+1}")
        toc_items.append((sec_id, str(sec.get("nav_title") or sec["title"])))
        blocks_html = "".join(_render_tech_block_html(b, data, theme, mobile=mobile, lang=lang) for b in sec.get("blocks", []))
        if idx == 0:
            header_html = (
                f'<div class="mp-banner"><div class="mp-kicker">{_e(meta.get("kicker", t["default_kicker_tech"]))}</div>'
                f'<h1 class="mp-title">{_e(meta["title"].replace(chr(10), " "))}</h1>'
                f'<p class="mp-sub">{_e(meta.get("subtitle", ""))}</p></div>'
                + meta_tbl + f'<h2 class="mp-h2">{_e(sec["title"])}</h2>'
            )
            page_cls = "mob-sec page-first" if mobile else "page page-first"
        else:
            header_html = (
                f'<div class="ph-wrap"><div class="ph-top"><span class="ph-kicker">{_e(sec.get("kicker", t["section_kicker_fmt"].format(idx=idx+1)))}</span>'
                f'<span class="ph-tag">{_e(sec.get("tag", meta["doc_code"]))}</span></div>'
                f'<h2 class="ph-title">{_e(sec["title"])}</h2></div>'
            )
            page_cls = "mob-sec" if mobile else "page"
        footer_html = ""
        if idx == len(sections) - 1:
            if meta.get("closing_note"):
                footer_html += f'<div class="lead-box"><p>{_inline_html(meta["closing_note"])}</p></div>'
            footer_html += f'<div class="end-seal">—— {t["end_seal"]} · {_e(meta["doc_code"])} ——</div>'
        sec_html_parts.append(f'<section class="{page_cls}" id="{_e(sec_id)}">{header_html}{blocks_html}{footer_html}</section>')
    return _wrap_document_html(meta, theme, t["kind_tech"], toc_items, "".join(sec_html_parts), html_layout, orientation, mobile, mobile_width, lang=lang)


# ---------------------------------------------------------------------------
# 基于标准库 html.parser 的强门禁（零绕过）
# ---------------------------------------------------------------------------

class _DOMAuditParser(html.parser.HTMLParser):
    """解析 HTML DOM 属性、外链、锚点、内联脚本、SVG/tspan 字体及可见纯文本。"""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ids: set[str] = set()
        self.anchor_hrefs: list[str] = []
        self.external_hits: list[str] = []
        self.scripts: list[tuple[dict[str, str], str]] = []
        self.styles: list[str] = []
        self.inline_styles: list[str] = []
        self.svg_count = 0
        self.svg_bad_texts: list[str] = []
        self._in_script = False
        self._cur_script_attrs: dict[str, str] = {}
        self._cur_script_buf: list[str] = []
        self._in_style = False
        self._cur_style_buf: list[str] = []
        self._svg_depth = 0
        self._svg_text_fs_stack: list[tuple[float | None, float]] = []
        self._text_parts: list[str] = []

    @staticmethod
    def _is_external_url(val: str) -> bool:
        v = val.strip().lower()
        return v.startswith(("http://", "https://", "//", "data:text/html", "javascript:"))

    @staticmethod
    def _parse_font_size(raw: str) -> float | None:
        m = re.search(r"([0-9]+(?:\.[0-9]+)?)", raw.strip())
        return float(m.group(1)) if m else None

    @staticmethod
    def _parse_style_fs(style_str: str) -> float | None:
        m = re.search(r"font-size\s*:\s*([0-9]+(?:\.[0-9]+)?)", style_str, re.I)
        return float(m.group(1)) if m else None

    @staticmethod
    def _parse_scale(transform_str: str) -> float:
        m = re.search(r"scale\(\s*([0-9.]+)(?:[\s,]+([0-9.]+))?\s*\)", transform_str, re.I)
        if not m:
            return 1.0
        sx = float(m.group(1))
        sy = float(m.group(2)) if m.group(2) else sx
        return min(sx, sy)

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        t = tag.lower()
        ad = {k.lower(): (v or "") for k, v in attrs}
        if "id" in ad and ad["id"]:
            self.ids.add(ad["id"])
        if "style" in ad and ad["style"]:
            self.inline_styles.append(ad["style"])

        # 外链属性扫描（涵盖协议相对 //、前后空格、srcset、xlink:href 等）
        for attr in ("href", "xlink:href", "src", "data", "action", "formaction"):
            if attr in ad and self._is_external_url(ad[attr]):
                self.external_hits.append(f"<{t} {attr}={ad[attr].strip()[:36]!r}>")
        if "srcset" in ad:
            for cand in ad["srcset"].split(","):
                tok = cand.strip().split()[0] if cand.strip() else ""
                if tok and self._is_external_url(tok):
                    self.external_hits.append(f"<{t} srcset={tok[:36]!r}>")
        if t == "a" and ad.get("href", "").strip().startswith("#"):
            frag = ad["href"].strip()[1:]
            if frag:
                self.anchor_hrefs.append(frag)

        if t == "script":
            self._in_script = True
            self._cur_script_attrs = ad
            self._cur_script_buf = []
        elif t == "style":
            self._in_style = True
            self._cur_style_buf = []
        elif t == "svg":
            if self._svg_depth == 0:
                self.svg_count += 1
            self._svg_depth += 1
        elif self._svg_depth > 0 and t in ("text", "tspan"):
            parent_fs, parent_scale = self._svg_text_fs_stack[-1] if self._svg_text_fs_stack else (None, 1.0)
            fs = None
            if "font-size" in ad:
                fs = self._parse_font_size(ad["font-size"])
            if fs is None and "style" in ad:
                fs = self._parse_style_fs(ad["style"])
            if fs is None:
                fs = parent_fs
            scale = parent_scale * self._parse_scale(ad.get("transform", ""))
            self._svg_text_fs_stack.append((fs, scale))
            eff = None if fs is None else fs * scale
            if eff is None:
                self.svg_bad_texts.append(f"SVG#{self.svg_count}:<{t}>缺少font-size")
            elif eff < 11.0 - 0.01:
                self.svg_bad_texts.append(f"SVG#{self.svg_count}:<{t}>有效字号={eff:.2f}<11")
        elif t in _BLOCK_TAGS:
            self._text_parts.append(" ")

    def handle_endtag(self, tag: str) -> None:
        t = tag.lower()
        if t == "script" and self._in_script:
            self.scripts.append((self._cur_script_attrs, "".join(self._cur_script_buf)))
            self._in_script = False
        elif t == "style" and self._in_style:
            self.styles.append("".join(self._cur_style_buf))
            self._in_style = False
        elif t == "svg" and self._svg_depth > 0:
            self._svg_depth -= 1
        elif self._svg_depth > 0 and t in ("text", "tspan") and self._svg_text_fs_stack:
            self._svg_text_fs_stack.pop()
        elif t in _BLOCK_TAGS:
            self._text_parts.append(" ")

    def handle_data(self, data: str) -> None:
        if self._in_script:
            self._cur_script_buf.append(data)
        elif self._in_style:
            self._cur_style_buf.append(data)
        else:
            self._text_parts.append(data)

    def plain_text(self) -> str:
        return "".join(self._text_parts)


def _audit_css_external(css_text: str) -> list[str]:
    hits = []
    for m in re.finditer(r"@import\s+(?:url\(\s*)?['\"]?([^'\")\s;]+)", css_text, re.I):
        v = m.group(1).strip().lower()
        if v.startswith(("http://", "https://", "//")):
            hits.append(f"@import {v[:36]}")
    for m in re.finditer(r"url\(\s*['\"]?([^'\")]+)['\"]?\s*\)", css_text, re.I):
        v = m.group(1).strip().lower()
        if v.startswith(("http://", "https://", "//", "data:text/html")):
            hits.append(f"url({v[:36]})")
    return hits


def validate_html_static(html_text: str, checks: dict[str, Any], label: str = "HTML", allow_sidebar_js: bool = True) -> _DOMAuditParser:
    """门禁 4A：DOM 级零外链、内联脚本白名单、锚点命中、SVG 数量与有效字号 >= 11 校验。"""
    parser = _DOMAuditParser()
    parser.feed(html_text)
    parser.close()

    # 1. 外链扫描（DOM 属性 + <style> + 行内 style）
    ext_hits = list(parser.external_hits)
    for css_blk in parser.styles + parser.inline_styles:
        ext_hits.extend(_audit_css_external(css_blk))
    if ext_hits:
        raise RuntimeError(f"门禁 4A（{label}）失败：检测到外部或危险资源引用 {ext_hits[:6]}")

    # 2. <script> 白名单：仅允许内置 _SIDEBAR_JS（移动端不允许任何 script）
    for attrs, body in parser.scripts:
        if "src" in attrs:
            raise RuntimeError(f"门禁 4A（{label}）失败：禁止外部脚本标签 src={attrs['src']!r}")
        if not allow_sidebar_js or body.strip() != _SIDEBAR_JS.strip():
            raise RuntimeError(f"门禁 4A（{label}）失败：检测到未经允许的内联 <script> 内容")

    # 3. 锚点精确命中
    broken = [h for h in dict.fromkeys(parser.anchor_hrefs) if h not in parser.ids]
    if broken:
        raise RuntimeError(f"门禁 4A（{label}）失败：存在未命中的目录/页内锚点 {broken}")

    # 4. SVG 数量与 <text>/<tspan>（含 style 与 transform scale）字号 >= 11 校验
    expected_svgs = int(checks.get("expected_svgs", -1))
    if expected_svgs >= 0 and parser.svg_count != expected_svgs:
        raise RuntimeError(f"门禁 4A（{label}）失败：内联 SVG 数量 {parser.svg_count} != 期望 {expected_svgs}")
    if parser.svg_bad_texts:
        raise RuntimeError(f"门禁 4A（{label}）失败：SVG 存在无效或小于 11 的字号：{parser.svg_bad_texts[:8]}")

    print(f"[OK] 门禁 4A（{label} DOM 静态自包含/脚本/锚点/SVG 字号）通过：外链 0，锚点 {len(dict.fromkeys(parser.anchor_hrefs))} 个全命中，SVG {parser.svg_count} 张全 >= 11")
    return parser


def validate_all(
    data: dict[str, Any], preset: str, md_text: str, html_text: str,
    check_html_static: bool, mobile_html_text: str = "",
) -> None:
    checks = data.get("checks", {})
    if preset == "plan":
        total = _check_plan_math(data)
        print(f"[OK] 门禁 1（算术一致性）通过：总计 {total:.1f} 人月（{total*21.75:.1f} 人天）")
    elif preset == "tech-spec":
        sections = data.get("sections", [])
        if not sections:
            raise RuntimeError("门禁 1 失败：tech-spec 原型必须包含至少一个 section")
        print(f"[OK] 门禁 1（结构完整性）通过：tech-spec 共 {len(sections)} 个章节")
    else:
        print("[OK] 门禁 1（规格校验）通过：结构化数据字段完整")

    anchors = list(checks.get("required_anchors", []))
    if preset == "plan":
        for m in data.get("milestones", []):
            anchors.append(m["code"])
            anchors.extend(t["id"] for t in m["tasks"])
        anchors.extend(k["id"] for k in data.get("kpis", []))
    anchors = list(dict.fromkeys(anchors))

    # 门禁 4A 提前解析纯文本供门禁 3 使用（避免 CSS/HTML 标签属性误报与反引号插空格绕过）
    desk_parser = validate_html_static(html_text, checks, label="桌面HTML", allow_sidebar_js=True) if check_html_static else _DOMAuditParser()
    if not check_html_static:
        desk_parser.feed(html_text)
        desk_parser.close()
    desk_plain = desk_parser.plain_text()

    mob_plain = ""
    if mobile_html_text:
        mob_parser = validate_html_static(mobile_html_text, checks, label="移动HTML", allow_sidebar_js=False)
        mob_plain = mob_parser.plain_text()

    # 门禁 2：锚点互印证（桌面 + 若存在移动 HTML 同步核对）
    missing_md = [a for a in anchors if a not in md_text]
    missing_html = [a for a in anchors if a not in html_text]
    missing_mob = [a for a in anchors if mobile_html_text and a not in mobile_html_text]
    if missing_md or missing_html or missing_mob:
        raise RuntimeError(f"门禁 2 失败：锚点缺失 MD={missing_md}，HTML={missing_html}，MOBILE={missing_mob}")
    print(f"[OK] 门禁 2（锚点互印证）通过：{len(anchors)}/{len(anchors)}")

    # 门禁 3：禁用词（大小写不敏感）与正则拦截（纯文本扫描，行内标签移除不插空格）
    hits = []
    md_low, desk_low, mob_low = md_text.lower(), desk_plain.lower(), mob_plain.lower()
    for lit in checks.get("forbidden_literals", []):
        l_low = str(lit).lower()
        if l_low in md_low:
            hits.append(f"MD:{lit}")
        if l_low in desk_low:
            hits.append(f"HTML:{lit}")
        if mobile_html_text and l_low in mob_low:
            hits.append(f"MOBILE:{lit}")
    for pat in checks.get("forbidden_regex", []):
        if re.findall(pat, md_text):
            hits.append(f"MD_RE:{pat}")
        if re.findall(pat, desk_plain):
            hits.append(f"HTML_RE:{pat}")
        if mobile_html_text and re.findall(pat, mob_plain):
            hits.append(f"MOBILE_RE:{pat}")
    if hits:
        raise RuntimeError(f"门禁 3 失败：命中禁用词/正则 {hits}")
    print("[OK] 门禁 3（禁用词/凭据/正则拦截，纯文本不区分大小写）通过：0 命中")


def _resolve_targets(args: argparse.Namespace) -> set[str]:
    out_map = {"md": args.out_md, "html": args.out_html, "pdf": args.out_pdf, "mobile-png": args.out_mobile_png}
    if args.formats.strip():
        req = {x.strip().lower() for x in args.formats.split(",") if x.strip()}
        invalid = req - set(FORMATS)
        if invalid:
            raise ValueError(f"--formats 包含不支持的格式：{sorted(invalid)}（仅支持 {', '.join(FORMATS)}）")
        missing_paths = [f"--out-{fmt}" for fmt in sorted(req) if not out_map[fmt]]
        if missing_paths:
            raise ValueError(f"已指定 --formats={args.formats}，缺少对应输出路径参数：{', '.join(missing_paths)}")
        ignored = [f"--out-{fmt}" for fmt, p in out_map.items() if p and fmt not in req]
        if ignored:
            print(f"[WARN] --formats={args.formats} 未包含对应格式，以下输出路径参数将被忽略：{', '.join(ignored)}")
        return req
    return {fmt for fmt, path in out_map.items() if path}


def _build_by_preset(
    preset: str, data: dict[str, Any], theme: str, html_layout: str,
    orientation: str, mobile: bool = False, mobile_width: int = 390,
    lang: str = "zh",
) -> tuple[str, str]:
    if preset == "plan":
        return build_plan_md(data), build_plan_html(data, theme, html_layout, orientation, mobile, mobile_width, lang=lang)
    if preset == "spec":
        return build_spec_md(data), build_spec_html(data, theme, html_layout, orientation, mobile, mobile_width, lang=lang)
    return build_tech_spec_md(data), build_tech_spec_html(data, theme, html_layout, orientation, mobile, mobile_width, lang=lang)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="formal-doc-studio 单一数据真源多载体同源编译器（MD / 双轨或无分页 HTML / A4 竖横版 PDF / 移动端长图 PNG）。"
    )
    parser.add_argument("--data", required=True, help="输入结构化 JSON 或 YAML 数据真源路径")
    parser.add_argument("--out-md", default="", help="输出 Markdown 路径")
    parser.add_argument("--out-html", default="", help="输出离线 HTML 路径")
    parser.add_argument("--out-pdf", default="", help="输出 A4 PDF 路径")
    parser.add_argument("--out-mobile-png", default="", help="输出移动端窄屏长图 PNG 路径")
    parser.add_argument("--out-mobile-html", default="", help="可选：输出移动端专用无分页 HTML 路径")
    parser.add_argument("--formats", default="", help="可选：显式指定输出格式组合（如 md,html,pdf,mobile-png）")
    parser.add_argument("--theme", choices=THEMES, default="", help="覆盖数据文件中的视觉主题（共 5 套）")
    parser.add_argument("--preset", choices=PRESETS, default="", help="覆盖数据文件中的文档原型（plan/spec/tech-spec）")
    parser.add_argument("--lang", choices=LANGS, default="", help="覆盖界面外壳文案语言（zh / en；当前 en 完整覆盖 tech-spec 外壳与通用导航/打印页脚）")
    parser.add_argument("--html-layout", choices=("paginated", "web"), default="paginated", help="HTML 屏显形态（paginated 分页白卡 / web 无分页流式）")
    parser.add_argument("--orientation", choices=("portrait", "landscape"), default="portrait", help="PDF 页面方向（portrait 竖版 / landscape 横版）")
    parser.add_argument("--mobile-width", type=int, default=390, help="移动端渲染 CSS 逻辑宽度（默认 390px）")
    parser.add_argument("--mobile-dpr", type=float, default=2.0, help="移动端渲染 DPR（默认 2.0，产出 780px 宽 PNG）")
    parser.add_argument("--mobile-split", choices=("auto", "none", "section"), default="auto", help="移动端长图切图策略（auto/none/section）")
    parser.add_argument("--engine", choices=("auto", "chrome", "weasyprint", "playwright"), default="auto", help="PDF 与移动端长图渲染后端")
    parser.add_argument("--check-only", action="store_true", help="仅执行门禁校验，不写输出文件")
    args = parser.parse_args()

    try:
        data_path = pathlib.Path(args.data).resolve()
        data = _load_data(data_path)
        theme = args.theme or data.get("theme") or ("mono-print" if data.get("preset") == "spec" else "navy-gold")
        if theme not in THEMES:
            raise ValueError(f"未知视觉主题：{theme}（可选：{', '.join(THEMES)}）")
        default_preset = "spec" if theme == "mono-print" else "plan"
        preset = args.preset or data.get("preset") or default_preset
        if preset not in PRESETS:
            raise ValueError(f"未知文档原型：{preset}（可选：{', '.join(PRESETS)}）")
        lang = args.lang or str(data.get("lang") or "zh").strip().lower()
        validate_data_schema(data, preset, theme, lang)

        targets = set() if args.check_only else _resolve_targets(args)
        want_mobile_html = bool(args.out_mobile_html)
        if not args.check_only and not targets and not want_mobile_html:
            print("[ERROR] 请至少指定一种输出载体（--out-md / --out-html / --out-pdf / --out-mobile-png / --out-mobile-html），或启用 --check-only", file=sys.stderr)
            return 2

        # 渲染前前置检查 plan 算术一致性，避免 roles 长度不匹配时先抛出原始异常
        if preset == "plan":
            _check_plan_math(data)
    except ValueError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 2
    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1

    md_text, html_text = _build_by_preset(preset, data, theme, args.html_layout, args.orientation, mobile=False, lang=lang)
    need_mobile = ("mobile-png" in targets) or want_mobile_html
    mobile_html_text = ""
    if need_mobile:
        if args.mobile_width < 360:
            print(f"[WARN] --mobile-width={args.mobile_width} < 360，窄屏 360px SVG 缩放后可能略小于 11px")
        _, mobile_html_text = _build_by_preset(preset, data, theme, "web", args.orientation, mobile=True, mobile_width=args.mobile_width, lang=lang)

    # 无论仅输出 HTML 还是仅输出 PDF，只要涉及 HTML/PDF 渲染均强制执行门禁 4A
    validate_all(
        data=data, preset=preset, md_text=md_text, html_text=html_text,
        check_html_static=(args.check_only or "html" in targets or "pdf" in targets),
        mobile_html_text=mobile_html_text,
    )
    if args.check_only:
        return 0

    if "md" in targets:
        out_md = pathlib.Path(args.out_md).resolve()
        out_md.parent.mkdir(parents=True, exist_ok=True)
        out_md.write_text(md_text, encoding="utf-8")
        print(f"[OK] 已生成 Markdown：{out_md} ({out_md.stat().st_size / 1024:.1f} KB)")

    if "html" in targets:
        out_html = pathlib.Path(args.out_html).resolve()
        out_html.parent.mkdir(parents=True, exist_ok=True)
        out_html.write_text(html_text, encoding="utf-8")
        print(f"[OK] 已生成离线 HTML（{args.html_layout} / {theme}）：{out_html} ({out_html.stat().st_size / 1024:.1f} KB)")

    if want_mobile_html:
        out_mh = pathlib.Path(args.out_mobile_html).resolve()
        out_mh.parent.mkdir(parents=True, exist_ok=True)
        out_mh.write_text(mobile_html_text, encoding="utf-8")
        print(f"[OK] 已生成移动端 HTML（{args.mobile_width}px / {theme}）：{out_mh} ({out_mh.stat().st_size / 1024:.1f} KB)")

    if "pdf" in targets:
        out_pdf = pathlib.Path(args.out_pdf).resolve()
        used_engine = _render_pdf(html_text, out_pdf, args.engine, args.orientation)
        pages = _count_pdf_pages(out_pdf)
        checks = data.get("checks", {})
        expected = int(checks.get("expected_pages_landscape" if args.orientation == "landscape" else "expected_pages", 0) or 0)
        print(f"[OK] 已生成 PDF（{args.orientation} / {used_engine}）：{out_pdf} ({out_pdf.stat().st_size / 1024:.1f} KB，实际 {pages} 页)")
        if expected > 0 and pages != expected:
            raise RuntimeError(f"门禁 4B 失败：PDF 实际 {pages} 页 != 期望 {expected} 页，请调整排版或检查 expected_pages！")
        if expected > 0:
            print(f"[OK] 门禁 4B（PDF 页数断言）通过：{pages} 页")
        else:
            print(f"[OK] 门禁 4B（{args.orientation} 未配置期望页数）记录：{pages} 页")

    if "mobile-png" in targets:
        out_png = pathlib.Path(args.out_mobile_png).resolve()
        used_engine, files, total_h = _render_mobile_pngs(
            mobile_html=mobile_html_text, out_png=out_png, width=args.mobile_width,
            dpr=args.mobile_dpr, split_mode=args.mobile_split, engine=args.engine, lang=lang,
        )
        phys_w = int(round(args.mobile_width * args.mobile_dpr))
        print(f"[OK] 已生成移动端长图 PNG（{used_engine} · {args.mobile_width}px@{args.mobile_dpr:g}x={phys_w}px宽 · 总高 {total_h}px · 策略 {args.mobile_split}）：共 {len(files)} 张")
        for f in files:
            print(f"     -> {f} ({f.stat().st_size / 1024:.1f} KB)")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
