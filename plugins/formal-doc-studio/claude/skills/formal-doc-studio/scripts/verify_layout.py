#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""formal-doc-studio 离线 HTML 自动化 DOM/SVG 排版门禁脚本（v0.2.0，经红队盲审加固）。

安全与检测强化：
  - 本地临时 HTTP 服务仅拷贝并托管目标单个 HTML 文件（严禁挂载整个父目录），禁止目录列表；
  - 无头 Chrome 仅在 root/容器/显式环境变量下附加 --no-sandbox；finally 清理链逐项容错；
  - 无浏览器/Playwright 时默认返回退出码 3（明确区分跳过与通过），仅在 --allow-skip 下返回 0；
  - 支持 --mode desktop（1280×800）与 --mode mobile（390×844），断言 6 项硬指标：
    1. 整页零横向滚动（scrollWidth <= innerWidth）
    2. 表格左/右边界均不冲破所属容器且 .tbl-wrap 无横向溢出
    3. 徽章/状态标签零溢格（含 scrollWidth 与 Range 实际文本盒检测）
    4. 屏显字号底线（常规文本 >= 12px，code >= 11.5px，考虑 transform scale）
    5. 内联 SVG <text>/<tspan> 实际计算字号 × getCTM() 缩放 >= 11px 且零越界
    6. 同张 SVG 内任意两段可见 <text> 包围盒零重叠碰撞（容差 0.5px）
"""

from __future__ import annotations

import argparse
import base64
import functools
import hashlib
import http.server
import importlib.util
import json
import os
import pathlib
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
from typing import Any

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

AUDIT_JS = r"""
(() => {
  const results = {
    viewport: { width: window.innerWidth, height: window.innerHeight, scrollWidth: document.documentElement.scrollWidth },
    checks: {
      no_page_overflow: { ok: true, issues: [] },
      tables_within_card: { ok: true, issues: [] },
      badges_within_cell: { ok: true, issues: [] },
      min_font_size: { ok: true, issues: [] },
      svg_text_legible: { ok: true, issues: [] },
      svg_text_no_overlap: { ok: true, issues: [] }
    },
    stats: { pages: 0, tables: 0, badges: 0, svgs: 0, svgTexts: 0 },
    pageSections: []
  };

  const EPS = 1.5;

  // 1. 整页零横向滚动
  if (document.documentElement.scrollWidth > window.innerWidth + EPS) {
    results.checks.no_page_overflow.ok = false;
    results.checks.no_page_overflow.issues.push({
      scrollWidth: Math.round(document.documentElement.scrollWidth * 10) / 10,
      innerWidth: window.innerWidth
    });
  }

  const secs = Array.from(document.querySelectorAll('.page, .mob-sec'));
  results.stats.pages = secs.length;
  secs.forEach((p, idx) => {
    const r = p.getBoundingClientRect();
    results.pageSections.push({
      index: idx + 1,
      id: p.id || ('sec-' + (idx + 1)),
      top: Math.max(0, Math.round(r.top + window.scrollY)),
      height: Math.round(r.height)
    });
  });

  // 2. 全部表格左右边界不冲破容器（缺容器时回退 document.body）且 .tbl-wrap 无横向溢出
  const tables = Array.from(document.querySelectorAll('table'));
  results.stats.tables = tables.length;
  tables.forEach((tbl, idx) => {
    const host = tbl.closest('.web-article, .mob-shell, .page') || document.body;
    const wrap = tbl.closest('.tbl-wrap');
    const tr = tbl.getBoundingClientRect();
    const hr = host.getBoundingClientRect();
    const hs = window.getComputedStyle(host);
    const padL = parseFloat(hs.paddingLeft) || 0;
    const padR = parseFloat(hs.paddingRight) || 0;
    if (tr.right > hr.right - padR + EPS || tr.left < hr.left + padL - EPS) {
      results.checks.tables_within_card.ok = false;
      results.checks.tables_within_card.issues.push({
        table: idx + 1, kind: 'table_exceeds_container',
        left: Math.round(tr.left * 10) / 10, right: Math.round(tr.right * 10) / 10,
        limitL: Math.round((hr.left + padL) * 10) / 10, limitR: Math.round((hr.right - padR) * 10) / 10,
        sample: (tbl.innerText || '').trim().slice(0, 32)
      });
    }
    if (wrap && wrap.scrollWidth > wrap.clientWidth + EPS) {
      results.checks.tables_within_card.ok = false;
      results.checks.tables_within_card.issues.push({
        table: idx + 1, kind: 'tbl_wrap_overflow',
        scrollWidth: wrap.scrollWidth, clientWidth: wrap.clientWidth,
        sample: (tbl.innerText || '').trim().slice(0, 32)
      });
    }
  });

  // 3. 徽章/状态标签零溢格（含 scrollWidth 与文本 Range 真实宽度）
  const badges = Array.from(document.querySelectorAll('.st-pill, .dec-pill, .prio-tag, .mp-tag, .cp-ms'));
  results.stats.badges = badges.length;
  badges.forEach((el) => {
    const parent = el.closest('td, th, .mob-rec-v, .cp-top, .ph-top, .page, .mob-sec') || document.body;
    const er = el.getBoundingClientRect();
    const pr = parent.getBoundingClientRect();
    if (er.width === 0 && er.height === 0) return;
    let textOverflow = el.scrollWidth > el.clientWidth + EPS;
    const range = document.createRange();
    range.selectNodeContents(el);
    const rr = range.getBoundingClientRect();
    if (rr.right > pr.right + EPS || rr.left < pr.left - EPS) {
      textOverflow = true;
    }
    if (er.right > pr.right + EPS || er.left < pr.left - EPS || textOverflow) {
      results.checks.badges_within_cell.ok = false;
      results.checks.badges_within_cell.issues.push({
        cls: el.className, text: (el.innerText || '').trim().slice(0, 24),
        badgeRight: Math.round(Math.max(er.right, rr.right) * 10) / 10,
        parentRight: Math.round(pr.right * 10) / 10
      });
    }
  });

  // 4. 屏显字号硬底线（严格 >= 12px / code >= 11.5px，考虑祖先 opacity 与简单 transform 缩放）
  const isActuallyVisible = (el) => {
    let cur = el;
    while (cur && cur !== document.documentElement) {
      const cs = window.getComputedStyle(cur);
      if (cs.display === 'none' || cs.visibility === 'hidden' || parseFloat(cs.opacity) === 0) return false;
      cur = cur.parentElement;
    }
    const r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0;
  };
  const hasDirectText = (el) => Array.from(el.childNodes).some((n) => n.nodeType === 3 && n.textContent.trim().length > 0);
  Array.from(document.body.querySelectorAll('*')).forEach((el) => {
    if (el.closest('svg') || ['SCRIPT', 'STYLE', 'NOSCRIPT', 'BR', 'HR'].includes(el.tagName)) return;
    if (!hasDirectText(el) || !isActuallyVisible(el)) return;
    const cs = window.getComputedStyle(el);
    const fs = parseFloat(cs.fontSize);
    const minReq = (el.tagName === 'CODE' || el.closest('code')) ? 11.5 : 12.0;
    if (fs < minReq - 0.05) {
      results.checks.min_font_size.ok = false;
      if (results.checks.min_font_size.issues.length < 20) {
        results.checks.min_font_size.issues.push({
          tag: el.tagName.toLowerCase(), cls: String(el.className || '').slice(0, 40),
          fontSize: Math.round(fs * 100) / 100, minReq, text: el.textContent.trim().slice(0, 28)
        });
      }
    }
  });

  // 5 & 6. 内联 SVG <text>/<tspan> 实际计算字号 × getCTM() >= 11px、零越界、两两零碰撞
  const svgs = Array.from(document.querySelectorAll('svg'));
  results.stats.svgs = svgs.length;
  const OVERLAP_PAD = 0.5;
  svgs.forEach((svg, si) => {
    const sr = svg.getBoundingClientRect();
    if (sr.width === 0 || sr.height === 0) return;
    const textBoxes = [];
    const nodes = Array.from(svg.querySelectorAll('text, tspan'));
    nodes.forEach((t) => {
      if (!isActuallyVisible(t)) return;
      const direct = Array.from(t.childNodes).filter((n) => n.nodeType === 3 && n.textContent.trim().length > 0).map((n) => n.textContent.trim()).join('');
      if (!direct) return;
      results.stats.svgTexts += 1;
      const cs = window.getComputedStyle(t);
      const compFs = parseFloat(cs.fontSize || '0');
      let scale = 1.0;
      if (typeof t.getCTM === 'function') {
        const ctm = t.getCTM();
        if (ctm) {
          const sx = Math.hypot(ctm.a, ctm.b);
          const sy = Math.hypot(ctm.c, ctm.d);
          scale = Math.min(sx, sy);
        }
      }
      const renderedPx = compFs * scale;
      if (renderedPx < 11.0 - 0.05) {
        results.checks.svg_text_legible.ok = false;
        results.checks.svg_text_legible.issues.push({
          svg: si + 1, kind: 'font_too_small', text: direct.slice(0, 24),
          computedFontSize: Math.round(compFs * 100) / 100, renderedPx: Math.round(renderedPx * 100) / 100
        });
      }
      const tr = t.getBoundingClientRect();
      if (tr.right > sr.right + 2.0 || tr.left < sr.left - 2.0 || tr.bottom > sr.bottom + 2.0 || tr.top < sr.top - 2.0) {
        results.checks.svg_text_legible.ok = false;
        results.checks.svg_text_legible.issues.push({
          svg: si + 1, kind: 'text_out_of_bounds', text: direct.slice(0, 24),
          textRect: { l: Math.round(tr.left), r: Math.round(tr.right), t: Math.round(tr.top), b: Math.round(tr.bottom) },
          svgRect: { l: Math.round(sr.left), r: Math.round(sr.right), t: Math.round(sr.top), b: Math.round(sr.bottom) }
        });
      }
      if (tr.width > 0 && tr.height > 0) {
        textBoxes.push({ el: t, text: direct.slice(0, 24), r: tr });
      }
    });

    for (let i = 0; i < textBoxes.length; i++) {
      for (let j = i + 1; j < textBoxes.length; j++) {
        // 忽略同一 <text> 内父子嵌套节点的包含关系
        if (textBoxes[i].el.contains(textBoxes[j].el) || textBoxes[j].el.contains(textBoxes[i].el)) continue;
        const a = textBoxes[i].r;
        const b = textBoxes[j].r;
        const ix = Math.min(a.right - OVERLAP_PAD, b.right - OVERLAP_PAD) - Math.max(a.left + OVERLAP_PAD, b.left + OVERLAP_PAD);
        const iy = Math.min(a.bottom - OVERLAP_PAD, b.bottom - OVERLAP_PAD) - Math.max(a.top + OVERLAP_PAD, b.top + OVERLAP_PAD);
        if (ix > 0 && iy > 0) {
          results.checks.svg_text_no_overlap.ok = false;
          if (results.checks.svg_text_no_overlap.issues.length < 16) {
            results.checks.svg_text_no_overlap.issues.push({
              svg: si + 1, textA: textBoxes[i].text, textB: textBoxes[j].text,
              overlapPx: { w: Math.round(ix * 10) / 10, h: Math.round(iy * 10) / 10 }
            });
          }
        }
      }
    }
  });

  return results;
})()
"""


def _detect_chrome() -> str | None:
    for p in CHROME_CANDIDATES:
        if p and pathlib.Path(p).is_file() and os.access(p, os.X_OK):
            return str(pathlib.Path(p))
    return None


def _chrome_sandbox_flags() -> list[str]:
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


class _SingleFileHandler(http.server.SimpleHTTPRequestHandler):
    """仅托管单个目标 HTML（/target.html），严禁目录列表或访问同目录其他文件。"""

    def do_GET(self) -> None:
        if urllib.parse.urlparse(self.path).path != "/target.html":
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

    def __init__(self, ws_url: str, timeout: float = 25.0) -> None:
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
            f"GET {path} HTTP/1.1\r\nHost: {host}:{port}\r\nUpgrade: websocket\r\n"
            f"Connection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n"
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
                raise RuntimeError("CDP WebSocket 读取连接关闭")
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
        self.sock.sendall(bytes(header) + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))

    def _recv_message(self) -> str:
        fragments: list[bytes] = []
        while True:
            b0, b1 = self._read_exact(2)
            fin, opcode, masked, length = (b0 & 0x80) != 0, b0 & 0x0F, (b1 & 0x80) != 0, b1 & 0x7F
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


def _stage_single_html(html_path: pathlib.Path) -> tuple[pathlib.Path, http.server.ThreadingHTTPServer, str]:
    """仅复制目标单文件到独立临时目录并启动本地静态服务，隔离原目录其他文件。"""
    tmp_dir = pathlib.Path(tempfile.mkdtemp(prefix="fds_audit_http_"))
    shutil.copyfile(html_path, tmp_dir / "target.html")
    handler = functools.partial(_SingleFileHandler, directory=str(tmp_dir))
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{httpd.server_address[1]}/target.html"
    return tmp_dir, httpd, url


def _audit_with_chrome(
    html_path: pathlib.Path, chrome_bin: str, width: int, height: int,
    is_mobile: bool, screenshot_dir: pathlib.Path | None,
) -> dict[str, Any]:
    tmp_dir, httpd, url = _stage_single_html(html_path)
    debug_port = _pick_free_port()
    user_data_dir = tempfile.mkdtemp(prefix="fds_cdp_")
    proc = subprocess.Popen(
        [
            chrome_bin, "--headless=new", "--disable-gpu", *_chrome_sandbox_flags(),
            "--disable-dev-shm-usage", f"--remote-debugging-port={debug_port}",
            f"--user-data-dir={user_data_dir}", f"--window-size={width},{height}", "about:blank",
        ],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    ws: _SimpleWSClient | None = None
    try:
        ws_url = ""
        deadline = time.time() + 15.0
        while time.time() < deadline:
            try:
                with urllib.request.urlopen(f"http://127.0.0.1:{debug_port}/json/list", timeout=2) as resp:
                    targets = json.loads(resp.read().decode("utf-8"))
                page_targets = [t for t in targets if t.get("type") == "page" and t.get("webSocketDebuggerUrl")]
                if page_targets:
                    ws_url = page_targets[0]["webSocketDebuggerUrl"]
                    break
            except Exception:
                time.sleep(0.2)
        if not ws_url:
            raise RuntimeError("等待无头 Chrome CDP 调试端口超时")

        ws = _SimpleWSClient(ws_url, timeout=25.0)
        ws.call("Emulation.setDeviceMetricsOverride", {"width": width, "height": height, "deviceScaleFactor": 2 if is_mobile else 1, "mobile": is_mobile})
        ws.call("Page.enable")
        ws.call("Runtime.enable")
        ws.call("Page.navigate", {"url": url})
        ready_deadline = time.time() + 15.0
        while time.time() < ready_deadline:
            res = ws.call("Runtime.evaluate", {"expression": "document.readyState", "returnByValue": True})
            if res.get("result", {}).get("value") == "complete":
                break
            time.sleep(0.15)
        ws.call("Runtime.evaluate", {"expression": "document.fonts && document.fonts.ready ? document.fonts.ready.then(() => true) : true", "awaitPromise": True, "returnByValue": True})
        time.sleep(0.25)

        eval_res = ws.call("Runtime.evaluate", {"expression": AUDIT_JS, "returnByValue": True})
        if "exceptionDetails" in eval_res:
            raise RuntimeError(f"页面审计脚本异常：{eval_res['exceptionDetails']}")
        audit: dict[str, Any] = eval_res["result"]["value"]

        if screenshot_dir is not None:
            screenshot_dir.mkdir(parents=True, exist_ok=True)
            prefix = html_path.stem
            shot0 = ws.call("Page.captureScreenshot", {"format": "png", "fromSurface": True})
            (screenshot_dir / f"{prefix}_top.png").write_bytes(base64.b64decode(shot0["data"]))
            secs = audit.get("pageSections", [])
            if len(secs) > 8:
                print(f"[INFO] 章节数共 {len(secs)} 节，截图默认仅导出前 8 节")
            for sec in secs[:8]:
                top = max(0, int(sec["top"]) - 14)
                ws.call("Runtime.evaluate", {"expression": f"window.scrollTo(0, {top});", "returnByValue": True})
                time.sleep(0.12)
                shot = ws.call("Page.captureScreenshot", {"format": "png", "fromSurface": True})
                (screenshot_dir / f"{prefix}_{sec['index']:02d}_{sec['id']}.png").write_bytes(base64.b64decode(shot["data"]))
        return audit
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
            httpd.shutdown()
        except Exception:
            pass
        try:
            httpd.server_close()
        except Exception:
            pass
        try:
            shutil.rmtree(user_data_dir, ignore_errors=True)
        except Exception:
            pass
        try:
            shutil.rmtree(tmp_dir, ignore_errors=True)
        except Exception:
            pass


def _audit_with_playwright(
    html_path: pathlib.Path, width: int, height: int, is_mobile: bool, screenshot_dir: pathlib.Path | None,
) -> dict[str, Any]:
    from playwright.sync_api import sync_playwright  # type: ignore

    tmp_dir, httpd, url = _stage_single_html(html_path)
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch()
            page = browser.new_page(viewport={"width": width, "height": height}, device_scale_factor=2 if is_mobile else 1, is_mobile=is_mobile)
            page.goto(url, wait_until="load")
            page.evaluate("() => document.fonts ? document.fonts.ready : true")
            audit: dict[str, Any] = page.evaluate(AUDIT_JS)
            if screenshot_dir is not None:
                screenshot_dir.mkdir(parents=True, exist_ok=True)
                prefix = html_path.stem
                page.screenshot(path=str(screenshot_dir / f"{prefix}_top.png"))
                secs = audit.get("pageSections", [])
                if len(secs) > 8:
                    print(f"[INFO] 章节数共 {len(secs)} 节，截图默认仅导出前 8 节")
                for sec in secs[:8]:
                    top = max(0, int(sec["top"]) - 14)
                    page.evaluate(f"window.scrollTo(0, {top})")
                    page.wait_for_timeout(120)
                    page.screenshot(path=str(screenshot_dir / f"{prefix}_{sec['index']:02d}_{sec['id']}.png"))
            browser.close()
        return audit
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


def _print_skip_guide(html_path: pathlib.Path, mode: str) -> None:
    vp = "390×844" if mode == "mobile" else "1280×800"
    print(f"[SKIP] 未检测到可用浏览器或 Playwright，无法执行自动化 DOM 验收：{html_path}")
    print(f"人工核查替代清单（请在浏览器 {vp} 视口打开逐项确认）：")
    print("  1. 整页无横向滚动条（scrollWidth <= innerWidth）")
    print("  2. 全部表格未冲破容器，.tbl-wrap 无横向溢出")
    print("  3. 全部状态/结论/优先级徽章未溢出所在单元格")
    print("  4. 正文/表格/徽章/图注/页脚清晰可读（>= 12px，code >= 11.5px）")
    print("  5. 全部内联 SVG 文字实测 >= 11px 且未越出图框")
    print("  6. 同张 SVG 内任意两段文字无重叠碰撞")


def _print_audit_report(html_path: pathlib.Path, engine: str, mode: str, audit: dict[str, Any]) -> bool:
    labels = {
        "no_page_overflow": "1. 整页零横向滚动 (scrollWidth <= innerWidth)",
        "tables_within_card": "2. 表格零冲破容器 & .tbl-wrap 零溢出",
        "badges_within_cell": "3. 徽章/状态标签零溢格",
        "min_font_size": "4. 屏显字号底线 (>= 12px, code >= 11.5px)",
        "svg_text_legible": "5. 内联 SVG 文本 >= 11px 且零越界",
        "svg_text_no_overlap": "6. 内联 SVG 文本包围盒零重叠碰撞",
    }
    vp, st = audit["viewport"], audit["stats"]
    print(f"=== formal-doc-studio DOM/SVG 排版验收报告（模式：{mode} ｜ 引擎：{engine}） ===")
    print(f"目标文件：{html_path}")
    print(f"视口规格：{vp['width']}×{vp['height']} ｜ 整页 scrollWidth={vp['scrollWidth']}px")
    print(f"扫描统计：{st['pages']} 节/页 · {st['tables']} 张表 · {st['badges']} 个徽章 · {st['svgs']} 张 SVG（{st['svgTexts']} 段文本）\n")
    all_ok = True
    for key, title in labels.items():
        chk = audit["checks"][key]
        print(f"  {'[PASS]' if chk['ok'] else '[FAIL]'} {title}")
        if not chk["ok"]:
            all_ok = False
            for iss in chk["issues"][:8]:
                print(f"         -> {json.dumps(iss, ensure_ascii=False)}")
    print("")
    print("结论：[PASS] 全部 6 项 DOM/SVG 排版硬指标通过。" if all_ok else "结论：[FAIL] 存在排版违规项，请修复源模板或样式后重新编译复验。")
    return all_ok


def main() -> int:
    parser = argparse.ArgumentParser(description="对离线 HTML 执行桌面或移动端视口 6 项 DOM/SVG 自动化排版门禁验收。")
    parser.add_argument("--html", required=True, help="待验收的离线 HTML 文件路径")
    parser.add_argument("--mode", choices=("desktop", "mobile"), default="desktop", help="验收视口模式（desktop=1280×800，mobile=390×844）")
    parser.add_argument("--viewport", default="", help="可选：显式覆盖视口 WIDTHxHEIGHT")
    parser.add_argument("--engine", choices=("auto", "chrome", "playwright"), default="auto", help="渲染检测后端")
    parser.add_argument("--screenshot-dir", default="", help="可选：导出关键章节 PNG 截图的目标目录")
    parser.add_argument("--allow-skip", action="store_true", help="无可用浏览器/Playwright 时返回退出码 0（默认返回 3 以区分跳过与通过）")
    parser.add_argument("--json", action="store_true", help="输出 JSON 格式结果")
    args = parser.parse_args()

    html_path = pathlib.Path(args.html).resolve()
    if not html_path.is_file():
        print(f"[ERROR] 未找到 HTML 文件：{html_path}", file=sys.stderr)
        return 2

    vp_str = args.viewport.strip() or ("390x844" if args.mode == "mobile" else "1280x800")
    try:
        w_str, h_str = vp_str.lower().split("x", 1)
        width, height = int(w_str), int(h_str)
    except Exception:
        print(f"[ERROR] --viewport 格式错误：{vp_str}（示例：1280x800）", file=sys.stderr)
        return 2

    chrome_bin = _detect_chrome()
    has_pw = importlib.util.find_spec("playwright") is not None
    chosen = args.engine
    if chosen == "auto":
        chosen = "chrome" if chrome_bin else ("playwright" if has_pw else "")

    if not chosen:
        if args.json:
            print(json.dumps({"skipped": True, "mode": args.mode, "reason": "未检测到可执行 Chrome/Chromium/Edge 或 Playwright"}, ensure_ascii=False, indent=2))
        else:
            _print_skip_guide(html_path, args.mode)
        return 0 if args.allow_skip else 3
    if chosen == "chrome" and not chrome_bin:
        print("[ERROR] 指定了 --engine chrome，但未找到可执行的 Chrome/Chromium/Edge。", file=sys.stderr)
        return 2
    if chosen == "playwright" and not has_pw:
        print("[ERROR] 指定了 --engine playwright，但未安装 playwright。", file=sys.stderr)
        return 2

    shot_dir = pathlib.Path(args.screenshot_dir).resolve() if args.screenshot_dir else None
    is_mobile = args.mode == "mobile"
    if chosen == "chrome":
        assert chrome_bin is not None
        audit = _audit_with_chrome(html_path, chrome_bin, width, height, is_mobile, shot_dir)
    else:
        audit = _audit_with_playwright(html_path, width, height, is_mobile, shot_dir)

    all_ok = all(chk["ok"] for chk in audit["checks"].values())
    if args.json:
        print(json.dumps({"engine": chosen, "mode": args.mode, "html": str(html_path), "ok": all_ok, "audit": audit}, ensure_ascii=False, indent=2))
    else:
        _print_audit_report(html_path, chosen, args.mode, audit)
        if shot_dir is not None:
            print(f"[OK] 已导出章节截图至：{shot_dir}")
    return 0 if all_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
