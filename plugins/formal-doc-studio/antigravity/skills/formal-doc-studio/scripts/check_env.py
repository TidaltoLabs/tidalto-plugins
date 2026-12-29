#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""formal-doc-studio Python 环境、渲染引擎与依赖包检查工具。

功能：
1. 检查当前 Python 版本（要求 >= 3.10），识别 macOS 系统 Python 3.9 并给出切换命令。
2. 支持 --mode html|pdf|all：
   - html：仅需 Python >= 3.10，离线 HTML 与 Markdown 零外部引擎依赖即可编译；
   - pdf / all（默认 pdf，保持向后兼容）：额外严格探测本地 Chrome/Edge/WeasyPrint/Playwright。
3. 探测本地可用环境管理器（uv / conda / mamba / .venv / venv）并输出明确的环境切换指引。
4. 检查可选 Python 依赖包（pypdf / Pillow / PyYAML），输出可复制的安装命令。
5. 仅依赖 Python 标准库，无任何网络请求。

用法：
  python3 check_env.py
  python3 check_env.py --mode html
  python3 check_env.py --mode pdf --json
  python3 check_env.py --mode all --engine chrome
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import pathlib
import platform
import shutil
import subprocess
import sys

MIN_PYTHON = (3, 10)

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


def _detect_chrome() -> str | None:
    for p in CHROME_CANDIDATES:
        if p and pathlib.Path(p).is_file() and os.access(p, os.X_OK):
            return str(pathlib.Path(p))
    return None


def _has_module(mod_name: str) -> bool:
    return importlib.util.find_spec(mod_name) is not None


def _detect_conda_envs() -> list[str]:
    conda_bin = shutil.which("conda") or shutil.which("mamba")
    if not conda_bin:
        return []
    try:
        out = subprocess.check_output(
            [conda_bin, "env", "list", "--json"],
            stderr=subprocess.DEVNULL,
            timeout=6,
            text=True,
        )
        data = json.loads(out)
        return [str(p) for p in data.get("envs", [])]
    except Exception:
        return []


def _detect_local_venv() -> str | None:
    cwd = pathlib.Path.cwd()
    for name in (".venv", "venv"):
        cand = cwd / name
        if (cand / "bin" / "python").is_file() or (cand / "Scripts" / "python.exe").is_file():
            return str(cand)
    return None


def inspect_environment(target_engine: str = "auto", mode: str = "pdf") -> dict:
    py_ver = sys.version_info[:3]
    py_exe = sys.executable
    py_ok = py_ver >= MIN_PYTHON
    is_macos_sys_py = platform.system() == "Darwin" and py_exe.startswith("/usr/bin/python3")

    uv_bin = shutil.which("uv")
    conda_bin = shutil.which("conda") or shutil.which("mamba")
    local_venv = _detect_local_venv()
    conda_env_file = pathlib.Path.cwd() / ".conda_env"
    conda_envs = _detect_conda_envs() if conda_bin else []

    chrome_bin = _detect_chrome()
    has_weasyprint = _has_module("weasyprint")
    has_playwright = _has_module("playwright")

    optional_pkgs = {
        "pypdf": {
            "installed": _has_module("pypdf") or _has_module("PyPDF2"),
            "purpose": "精确校验 PDF 实际页数（未安装时自动使用内置正则统计兜底）",
            "install_uv": "uv pip install pypdf",
            "install_pip": "python3 -m pip install pypdf",
        },
        "PIL": {
            "installed": _has_module("PIL"),
            "purpose": "校验或处理文档嵌入图片/Logo 像素规格",
            "install_uv": "uv pip install pillow",
            "install_pip": "python3 -m pip install pillow",
        },
        "yaml": {
            "installed": _has_module("yaml"),
            "purpose": "支持 YAML（.yaml/.yml）格式单一数据真源输入",
            "install_uv": "uv pip install pyyaml",
            "install_pip": "python3 -m pip install pyyaml",
        },
    }

    # 判定可用引擎（auto 优先 chrome -> playwright -> weasyprint，因 playwright 同时支持 mobile-png/verify_layout）
    selected_engine: str | None = None
    if target_engine == "chrome" and chrome_bin:
        selected_engine = "chrome"
    elif target_engine == "playwright" and has_playwright:
        selected_engine = "playwright"
    elif target_engine == "weasyprint" and has_weasyprint:
        selected_engine = "weasyprint"
    elif target_engine == "auto":
        if chrome_bin:
            selected_engine = "chrome"
        elif has_playwright:
            selected_engine = "playwright"
        elif has_weasyprint:
            selected_engine = "weasyprint"

    mobile_png_ready = bool(chrome_bin or has_playwright)
    verify_layout_ready = bool(chrome_bin or has_playwright)

    switch_hints: list[str] = []
    if not py_ok or is_macos_sys_py:
        if uv_bin:
            switch_hints.append("uv run --no-project --python 3.12 python3 <script.py>   # 推荐：零污染隔离运行")
            switch_hints.append("uv venv .venv --python 3.12 && source .venv/bin/activate")
        if local_venv:
            if platform.system() == "Windows":
                switch_hints.append(rf"{local_venv}\Scripts\Activate.ps1")
            else:
                switch_hints.append(f"source {local_venv}/bin/activate")
        if conda_bin:
            if conda_env_file.is_file():
                try:
                    hint_env = conda_env_file.read_text(encoding="utf-8").strip()
                    if hint_env:
                        switch_hints.append(f"conda activate {hint_env}   # 来自项目根 .conda_env")
                except Exception:
                    switch_hints.append("conda env list && conda activate <env_name>")
            else:
                switch_hints.append("conda env list && conda activate <env_name>")
                switch_hints.append("conda create -n formal-doc python=3.12 -y && conda activate formal-doc")
        if not switch_hints:
            switch_hints.append("请安装 Python >= 3.10（推荐 uv 或 conda），避免使用系统自带 Python 3.9")

    need_pdf_engine = mode in ("pdf", "all")
    engine_install_hints: list[str] = []
    if need_pdf_engine and not selected_engine:
        if platform.system() == "Darwin":
            engine_install_hints.append("brew install --cask google-chrome   # 首选：无头 Chrome，零 pip 依赖")
        elif platform.system() == "Windows":
            engine_install_hints.append("winget install Google.Chrome   # 首选：无头 Chrome/Edge，零 pip 依赖")
        else:
            engine_install_hints.append("sudo apt-get install -y chromium   # Linux 首选无头 Chromium")
        if uv_bin:
            engine_install_hints.append("uv pip install weasyprint   # 备选纯 Python PDF 渲染引擎")
        else:
            engine_install_hints.append("python3 -m pip install weasyprint   # 备选纯 Python PDF 渲染引擎")
        engine_install_hints.append("python3 -m pip install playwright && playwright install chromium")

    if mode == "html":
        ready = py_ok
    elif mode == "all":
        ready = py_ok and (selected_engine is not None) and mobile_png_ready
    else:
        ready = py_ok and (selected_engine is not None)
    return {
        "mode": mode,
        "ready": ready,
        "capabilities": {
            "html_md": py_ok,
            "pdf": py_ok and (selected_engine is not None),
            "mobile_png": py_ok and mobile_png_ready,
            "verify_layout": py_ok and verify_layout_ready,
        },
        "platform": platform.system(),
        "python": {
            "executable": py_exe,
            "version": f"{py_ver[0]}.{py_ver[1]}.{py_ver[2]}",
            "ok": py_ok,
            "is_macos_system_python": is_macos_sys_py,
        },
        "env_managers": {
            "uv": uv_bin,
            "conda": conda_bin,
            "conda_env_file": str(conda_env_file) if conda_env_file.is_file() else None,
            "conda_envs_count": len(conda_envs),
            "local_venv": local_venv,
        },
        "pdf_engines": {
            "requested": target_engine,
            "selected": selected_engine,
            "chrome_bin": chrome_bin,
            "weasyprint": has_weasyprint,
            "playwright": has_playwright,
        },
        "optional_packages": optional_pkgs,
        "switch_hints": switch_hints,
        "engine_install_hints": engine_install_hints,
    }


def _print_report(info: dict) -> None:
    py = info["python"]
    pe = info["pdf_engines"]
    em = info["env_managers"]
    mode = info.get("mode", "pdf")
    print("=== formal-doc-studio 本地环境诊断报告 ===")
    print(f"检测模式：{mode}")
    print(f"系统平台：{info['platform']}")
    status_py = "[OK]" if py["ok"] else "[MISSING]"
    warn_sys = "（检测到 macOS 系统 Python，建议切换）" if py["is_macos_system_python"] else ""
    print(f"{status_py} Python：{py['version']} -> {py['executable']} {warn_sys}")

    print("\n--- 环境管理器 ---")
    print(f"  uv      : {em['uv'] or '未检测到（可选：curl -LsSf https://astral.sh/uv/install.sh | sh）'}")
    print(f"  conda   : {em['conda'] or '未检测到'}（可用环境数：{em['conda_envs_count']}）")
    print(f"  .venv   : {em['local_venv'] or '当前目录未检测到'}")
    if em["conda_env_file"]:
        print(f"  .conda_env: {em['conda_env_file']}")

    if mode in ("pdf", "all"):
        print("\n--- PDF 渲染引擎 ---")
        print(f"  Chrome/Edge : {'[OK] ' + pe['chrome_bin'] if pe['chrome_bin'] else '[MISSING] 未检测到'}")
        print(f"  WeasyPrint  : {'[OK] 已安装' if pe['weasyprint'] else '[OPTIONAL] 未安装'}")
        print(f"  Playwright  : {'[OK] 已安装' if pe['playwright'] else '[OPTIONAL] 未安装'}")
        print(f"  当前选定引擎: {pe['selected'] or '无可用引擎'}")
    else:
        print("\n--- PDF / 移动端长图渲染引擎 ---")
        print("  --mode html 已跳过强制引擎检查（如需导出 PDF、移动端长图 PNG 或运行 verify_layout.py，请改用 --mode pdf）")

    print("\n--- 可选 Python 依赖包 ---")
    for pkg, meta in info["optional_packages"].items():
        tag = "[OK]" if meta["installed"] else "[OPTIONAL]"
        cmd = meta["install_uv"] if em["uv"] else meta["install_pip"]
        extra = "" if meta["installed"] else f" | 安装建议：{cmd}"
        print(f"  {tag:<10} {pkg:<8} - {meta['purpose']}{extra}")

    if info["switch_hints"]:
        print("\n--- 环境切换建议 ---")
        for h in info["switch_hints"]:
            print(f"  $ {h}")

    if info["engine_install_hints"]:
        print("\n--- PDF 引擎安装建议（任选其一） ---")
        for h in info["engine_install_hints"]:
            print(f"  $ {h}")

    print("")
    if info["ready"]:
        if mode == "html":
            print("结论：[OK] 离线 HTML 与 Markdown 零外部引擎依赖，可直接编译（如需导出 PDF 或移动端长图请运行 --mode pdf / --mode all）。")
        elif info["capabilities"]["mobile_png"]:
            print("结论：[OK] 环境已就绪，可直接运行 build_doc.py 生成 Markdown / 离线 HTML / A4 PDF 与移动端长图 PNG。")
        else:
            print("结论：[OK-PARTIAL] 仅检测到 WeasyPrint，可导出 A4 PDF；如需生成移动端长图 PNG 或运行 verify_layout.py，请补装 Chrome 或 Playwright。")
    else:
        if mode == "html":
            print("结论：[BLOCKED] 缺少 Python >= 3.10，请按上方提示切换后重试。")
        else:
            print("结论：[BLOCKED] 缺少 Python >= 3.10 或可用 PDF 渲染引擎，请按上方提示切换/安装后重试。")


def main() -> int:
    parser = argparse.ArgumentParser(description="检查 formal-doc-studio 运行所需的 Python 环境、PDF 引擎与可选依赖包。")
    parser.add_argument("--json", action="store_true", help="输出 JSON 格式诊断结果")
    parser.add_argument(
        "--mode",
        choices=("html", "pdf", "all"),
        default="pdf",
        help="检测模式：html 仅校验 Python >= 3.10；pdf/all 额外检测 PDF 渲染引擎（默认 pdf）",
    )
    parser.add_argument(
        "--engine",
        choices=("auto", "chrome", "weasyprint", "playwright"),
        default="auto",
        help="期望检测的 PDF 渲染引擎（默认 auto）",
    )
    args = parser.parse_args()
    info = inspect_environment(args.engine, mode=args.mode)
    if args.json:
        print(json.dumps(info, ensure_ascii=False, indent=2))
    else:
        _print_report(info)
    return 0 if info["ready"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
