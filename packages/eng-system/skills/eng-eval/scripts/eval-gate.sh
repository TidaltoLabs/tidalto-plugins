#!/usr/bin/env bash
# eng-eval · 轻量可机验 Eval 门禁执行器（可选辅助脚本；无脚本环境按 SKILL.md §六 逐条手工执行）
#
# 用法:
#   bash eval-gate.sh <清单文件|-> [选项]
#   bash eval-gate.sh --from-md <Markdown文档> [选项]
#   bash eval-gate.sh --check-tamper <base_commit> [--cwd <目录>] [--save-evidence <路径>]
# 选项:
#   --check-tamper <commit>  Verifier 步骤 0 防篡改 Diff 审计（可单独执行或与清单联合执行）
#   --fail-fast              遇到首条失败即终止
#   --timeout <秒>           单条命令超时秒数（默认 300；0 表示不限时）
#   --cwd <目录>             执行命令的工作目录（默认当前目录）
#   --save-evidence <路径>   将完整证据摘要（时间/Commit/CWD/命令/退出码/日志）写入文件
#   --require-l2             要求至少有 1 条 L2/L3/L4 真实验证通过，否则返回 1
# 清单格式（每行 4 列，竖线分隔；# 开头为注释，空行忽略）:
#   <编号>|<层级 L1-L4>|<名称>|<可执行命令 或 SKIP:<理由>>
# Markdown 解析模式（--from-md）:
#   自动提取文档内所有 ```eval-manifest ... ``` 围栏代码块中的清单行，消除文档与独立清单双写漂移
# 退出码:
#   0 全部通过（且满足 --require-l2）；1 存在失败/超时/缺 L2+；2 参数或清单格式错误
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
用法:
  bash eval-gate.sh <清单文件|-> [--check-tamper <commit>] [--fail-fast] [--timeout <秒>] [--cwd <目录>] [--save-evidence <路径>] [--require-l2]
  bash eval-gate.sh --from-md <Markdown文件> [同上选项]
  bash eval-gate.sh --check-tamper <base_commit> [--cwd <目录>] [--save-evidence <路径>]
EOF
  exit 2
}

MANIFEST=""
FROM_MD=""
TAMPER_BASE=""
FAIL_FAST=0
TIMEOUT_SEC=300
WORK_DIR=""
EVIDENCE_PATH=""
REQUIRE_L2=0

while [ $# -gt 0 ]; do
  case "$1" in
    --from-md)
      [ $# -ge 2 ] || usage
      FROM_MD="$2"; shift 2 ;;
    --check-tamper)
      [ $# -ge 2 ] || usage
      TAMPER_BASE="$2"; shift 2 ;;
    --fail-fast)
      FAIL_FAST=1; shift ;;
    --timeout)
      [ $# -ge 2 ] || usage
      TIMEOUT_SEC="$2"; shift 2 ;;
    --cwd)
      [ $# -ge 2 ] || usage
      WORK_DIR="$2"; shift 2 ;;
    --save-evidence)
      [ $# -ge 2 ] || usage
      EVIDENCE_PATH="$2"; shift 2 ;;
    --require-l2)
      REQUIRE_L2=1; shift ;;
    -h|--help)
      usage ;;
    --)
      shift; break ;;
    -*)
      if [ "$1" = "-" ] && [ -z "$MANIFEST" ] && [ -z "$FROM_MD" ]; then
        MANIFEST="-"; shift
      else
        echo "错误：未知选项 $1" >&2; usage
      fi ;;
    *)
      if [ -z "$MANIFEST" ] && [ -z "$FROM_MD" ]; then
        MANIFEST="$1"; shift
      else
        echo "错误：多余的位置参数 $1" >&2; usage
      fi ;;
  esac
done

# 互斥校验：至少指定清单来源或 --check-tamper 之一；两份清单不能同时指定
if [ -n "$MANIFEST" ] && [ -n "$FROM_MD" ]; then
  echo "错误：不能同时指定清单文件与 --from-md" >&2; exit 2
fi
if [ -z "$MANIFEST" ] && [ -z "$FROM_MD" ] && [ -z "$TAMPER_BASE" ]; then
  usage
fi
if ! printf '%s' "$TIMEOUT_SEC" | grep -qE '^[0-9]+$'; then
  echo "错误：--timeout 必须为非负整数: $TIMEOUT_SEC" >&2; exit 2
fi
if [ -n "$WORK_DIR" ]; then
  [ -d "$WORK_DIR" ] || { echo "错误：工作目录不存在: $WORK_DIR" >&2; exit 2; }
  EXEC_CWD="$(cd "$WORK_DIR" && pwd)"
else
  EXEC_CWD="$(pwd)"
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

MANIFEST_COPY="$TMP_DIR/manifest.txt"
SEEN_IDS="$TMP_DIR/seen_ids.txt"
EVIDENCE_BUF="$TMP_DIR/evidence.txt"
: > "$SEEN_IDS"
: > "$EVIDENCE_BUF"

if [ -n "$FROM_MD" ] || [ -n "$MANIFEST" ]; then
if [ -n "$FROM_MD" ]; then
  [ -f "$FROM_MD" ] || { echo "错误：Markdown 文件不存在: $FROM_MD" >&2; exit 2; }
  # 提取所有 ```eval-manifest（或 ~~~eval-manifest）围栏代码块内容
  awk '
    /^[[:space:]]*(```|~~~)[[:space:]]*eval-manifest[[:space:]]*$/ { in_block=1; next }
    in_block && /^[[:space:]]*(```|~~~)[[:space:]]*$/ { in_block=0; next }
    in_block { print }
  ' "$FROM_MD" > "$MANIFEST_COPY"
elif [ "$MANIFEST" = "-" ]; then
  cat > "$MANIFEST_COPY"
else
  [ -f "$MANIFEST" ] || { echo "错误：清单文件不存在: $MANIFEST" >&2; exit 2; }
  cp "$MANIFEST" "$MANIFEST_COPY"
fi

# 预校验清单全部有效行并统计预期条数（同时防重复 ID、空字段、非法层级与静默截断）
EXPECTED_TOTAL=0
LINE_NO=0
PARSED_FILE="$TMP_DIR/parsed.txt"
: > "$PARSED_FILE"

while IFS= read -r raw_line || [ -n "$raw_line" ]; do
  LINE_NO=$((LINE_NO + 1))
  line="$(printf '%s' "$raw_line" | tr -d '\r')"
  trimmed="$(printf '%s' "$line" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  [ -z "$trimmed" ] && continue
  case "$trimmed" in
    \#*) continue ;;
  esac

  id="${line%%|*}"
  rest1="${line#*|}"
  [ "$rest1" != "$line" ] || { echo "错误：第 ${LINE_NO} 行格式不合法（需 4 列 编号|层级|名称|命令）: $line" >&2; exit 2; }
  level="${rest1%%|*}"
  rest2="${rest1#*|}"
  [ "$rest2" != "$rest1" ] || { echo "错误：第 ${LINE_NO} 行缺少名称或命令列: $line" >&2; exit 2; }
  name="${rest2%%|*}"
  cmd="${rest2#*|}"
  [ "$cmd" != "$rest2" ] || { echo "错误：第 ${LINE_NO} 行缺少命令列: $line" >&2; exit 2; }

  id="$(printf '%s' "$id" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  level="$(printf '%s' "$level" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  name="$(printf '%s' "$name" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  cmd_trim="$(printf '%s' "$cmd" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"

  [ -n "$id" ] || { echo "错误：第 ${LINE_NO} 行编号为空: $line" >&2; exit 2; }
  printf '%s' "$level" | grep -qE '^L[1-4]$' || { echo "错误：第 ${LINE_NO} 行层级必须为 L1/L2/L3/L4（收到: ${level:-空}）: $line" >&2; exit 2; }
  [ -n "$name" ] || { echo "错误：第 ${LINE_NO} 行名称为空: $line" >&2; exit 2; }
  [ -n "$cmd_trim" ] || { echo "错误：第 ${LINE_NO} 行命令为空: $line" >&2; exit 2; }

  if grep -qxF "$id" "$SEEN_IDS"; then
    echo "错误：第 ${LINE_NO} 行存在重复编号 $id" >&2; exit 2
  fi
  printf '%s\n' "$id" >> "$SEEN_IDS"
  printf '%s|%s|%s|%s\n' "$id" "$level" "$name" "$cmd_trim" >> "$PARSED_FILE"
  EXPECTED_TOTAL=$((EXPECTED_TOTAL + 1))
done < "$MANIFEST_COPY"

if [ "$EXPECTED_TOTAL" -eq 0 ]; then
  echo "错误：未找到可执行的 Eval 条目（--from-md 模式请确认存在 \`\`\`eval-manifest 代码块）。" >&2
  exit 2
fi
else
  EXPECTED_TOTAL=0
fi

# 采集运行环境元数据，支撑 Verifier 证据留痕
RUN_TS="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
GIT_SHA="$(git -C "$EXEC_CWD" rev-parse --short HEAD 2>/dev/null || printf 'non-git')"

emit() {
  printf '%s\n' "$*"
  printf '%s\n' "$*" >> "$EVIDENCE_BUF"
}

# POSIX 兼容超时执行封装（强制 </dev/null 杜绝 stdin 吞噬漏洞）
run_with_timeout() {
  local timeout_s="$1" workdir="$2" cmd_str="$3" out_log="$4"
  if [ "$timeout_s" -eq 0 ]; then
    ( cd "$workdir" && bash -c "$cmd_str" ) </dev/null >"$out_log" 2>&1
    return $?
  fi
  if command -v timeout >/dev/null 2>&1; then
    ( cd "$workdir" && timeout "$timeout_s" bash -c "$cmd_str" ) </dev/null >"$out_log" 2>&1
    return $?
  fi
  if command -v gtimeout >/dev/null 2>&1; then
    ( cd "$workdir" && gtimeout "$timeout_s" bash -c "$cmd_str" ) </dev/null >"$out_log" 2>&1
    return $?
  fi
  # 纯 POSIX 兜底 watchdog：后台子进程计时，超时强杀目标进程返回 124
  local marker="$TMP_DIR/timed_out.$$"
  rm -f "$marker"
  ( cd "$workdir" && exec bash -c "$cmd_str" ) </dev/null >"$out_log" 2>&1 &
  local cmd_pid=$!
  (
    sleep "$timeout_s"
    if kill -0 "$cmd_pid" 2>/dev/null; then
      : > "$marker"
      kill -TERM "$cmd_pid" 2>/dev/null || true
      sleep 1
      kill -KILL "$cmd_pid" 2>/dev/null || true
    fi
  ) </dev/null >/dev/null 2>&1 &
  local wd_pid=$!
  local rc=0
  wait "$cmd_pid" || rc=$?
  kill "$wd_pid" 2>/dev/null || true
  wait "$wd_pid" 2>/dev/null || true
  if [ -f "$marker" ]; then
    rm -f "$marker"
    return 124
  fi
  return "$rc"
}

emit "== Eval 门禁执行记录 =="
emit "时间(UTC): $RUN_TS | Commit: $GIT_SHA | CWD: $EXEC_CWD | Timeout: ${TIMEOUT_SEC}s"
emit ""

# 步骤 0：防篡改 Diff 审计（启用 --check-tamper 时执行，一票否决）
if [ -n "$TAMPER_BASE" ]; then
  case "$TAMPER_BASE" in
    -*|*".."*)
      echo "错误：--check-tamper base_commit 非法: $TAMPER_BASE" >&2
      exit 2 ;;
  esac
  if ! git -C "$EXEC_CWD" rev-parse --verify "${TAMPER_BASE}^{commit}" >/dev/null 2>&1; then
    echo "错误：--check-tamper 指定的 base_commit 不存在或非 Git 仓库: $TAMPER_BASE" >&2
    exit 2
  fi
  emit "== 步骤 0：防篡改 Diff 审计（base_commit=${TAMPER_BASE}..工作区）=="
  TAMPER_FAIL=0
  TAMPER_NAMES="$TMP_DIR/tamper_names.txt"
  # 禁用 quotepath（防中文路径被引号转义漏检）与 rename 检测（防 git mv evals/ -> tests/ 逃逸）；直接对比工作区（包含未提交修改）
  git -C "$EXEC_CWD" -c core.quotepath=false diff --no-renames --name-status "$TAMPER_BASE" -- docs/milestones evals tests test 2>/dev/null > "$TAMPER_NAMES" || true
  if [ -s "$TAMPER_NAMES" ]; then
    while IFS="$(printf '\t')" read -r status path1 path2; do
      [ -z "$status" ] && continue
      for tp in "$path1" "$path2"; do
        [ -z "$tp" ] && continue
        case "$tp" in
          docs/milestones/*|evals/*)
            if [ "$status" != "A" ]; then
              emit "  [TAMPER] 契约/Eval 文件被修改或删除 ($status): $tp"
              TAMPER_FAIL=1
            else
              emit "  [INFO] 新增契约/Eval 文件 ($status): $tp"
            fi
            ;;
          tests/*|test/*)
            if [ "$status" = "D" ]; then
              emit "  [TAMPER] 测试文件被删除 ($status): $tp"
              TAMPER_FAIL=1
            fi
            ;;
        esac
      done
    done < "$TAMPER_NAMES"
  fi

  # 拦截未追踪的受控目录新文件（避免通过新增临时绕过测试覆盖结果）
  TAMPER_UNTRACKED="$TMP_DIR/tamper_untracked.txt"
  git -C "$EXEC_CWD" -c core.quotepath=false ls-files --others --exclude-standard -- docs/milestones evals tests test 2>/dev/null > "$TAMPER_UNTRACKED" || true
  if [ -s "$TAMPER_UNTRACKED" ]; then
    while IFS= read -r uf; do
      [ -z "$uf" ] && continue
      if grep -qE 'unittest\.mock|MagicMock|from[[:space:]]+unittest[[:space:]]+import[[:space:]]+mock|(^|[^A-Za-z0-9_])patch\(|jest\.mock|vi\.mock|sinon\.stub|@pytest\.mark\.skip|pytest\.skip\(|@unittest\.skip|it\.skip\(|t\.Skip\(|SKIP:' "$EXEC_CWD/$uf" 2>/dev/null; then
        emit "  [TAMPER] 未追踪文件含 Mock 或 Skip 嫌疑: $uf"
        TAMPER_FAIL=1
      fi
    done < "$TAMPER_UNTRACKED"
  fi

  TAMPER_DIFF="$TMP_DIR/tamper_diff.txt"
  git -C "$EXEC_CWD" -c core.quotepath=false diff --no-renames -U0 "$TAMPER_BASE" -- evals tests test 2>/dev/null > "$TAMPER_DIFF" || true
  if [ -s "$TAMPER_DIFF" ]; then
    CUR_FILE=""
    while IFS= read -r dline; do
      case "$dline" in
        "+++ b/"*)
          CUR_FILE="${dline#+++ b/}"
          ;;
        "+"*)
          case "$dline" in
            "+++"*) continue ;;
          esac
          content="${dline#+}"
          trimmed_c="$(printf '%s' "$content" | sed -E 's/^[[:space:]]+//')"
          # 跳过纯注释行（减少 "do not use unittest.mock" 等说明误报）
          case "$trimmed_c" in
            \#*|//*) continue ;;
          esac
          if printf '%s' "$content" | grep -qE 'unittest\.mock|MagicMock|from[[:space:]]+unittest[[:space:]]+import[[:space:]]+mock|(^|[^A-Za-z0-9_])patch\(|jest\.mock|vi\.mock|sinon\.stub|@pytest\.mark\.skip|pytest\.skip\(|@unittest\.skip|it\.skip\(|t\.Skip\(|SKIP:'; then
            emit "  [TAMPER] 检测到新增 Mock 或 SKIP 嫌疑 (${CUR_FILE}): $content"
            TAMPER_FAIL=1
          fi
          ;;
      esac
    done < "$TAMPER_DIFF"
  fi

  if [ "$TAMPER_FAIL" -ne 0 ]; then
    emit "步骤 0 防篡改审计结果：[FAIL] 触发一票否决（熔断 2），终止执行。"
    if [ -n "$EVIDENCE_PATH" ]; then
      mkdir -p "$(dirname "$EVIDENCE_PATH")"
      cp "$EVIDENCE_BUF" "$EVIDENCE_PATH"
      echo "证据已落盘: $EVIDENCE_PATH"
    fi
    exit 1
  else
    emit "步骤 0 防篡改审计结果：[PASS] 未发现契约篡改或新增 Mock/SKIP 嫌疑。"
    emit ""
  fi

  if [ "$EXPECTED_TOTAL" -eq 0 ]; then
    if [ -n "$EVIDENCE_PATH" ]; then
      mkdir -p "$(dirname "$EVIDENCE_PATH")"
      cp "$EVIDENCE_BUF" "$EVIDENCE_PATH"
      echo "证据已落盘: $EVIDENCE_PATH"
    fi
    exit 0
  fi
fi

TOTAL=0
PASSED=0
SKIPPED=0
FAILED=0
L2_PLUS_PASSED=0
FAILED_IDS=""

# 使用独立文件描述符 fd 3 读取清单，配合子命令 </dev/null 双重隔离 stdin
exec 3< "$PARSED_FILE"
while IFS= read -r entry <&3 || [ -n "$entry" ]; do
  id="${entry%%|*}"; rest1="${entry#*|}"
  level="${rest1%%|*}"; rest2="${rest1#*|}"
  name="${rest2%%|*}"; cmd="${rest2#*|}"
  TOTAL=$((TOTAL + 1))

  # 显式 SKIP:<理由> 语法，绝不伪造 PASS
  case "$cmd" in
    SKIP:*)
      reason="${cmd#SKIP:}"
      SKIPPED=$((SKIPPED + 1))
      emit "[SKIP] $id ($level) $name | 理由: ${reason:-未填}"
      continue ;;
  esac

  log_file="$TMP_DIR/eval_${TOTAL}.log"
  start_ts="$(date +%s)"
  set +e
  run_with_timeout "$TIMEOUT_SEC" "$EXEC_CWD" "$cmd" "$log_file"
  rc=$?
  set -e
  end_ts="$(date +%s)"
  elapsed=$((end_ts - start_ts))

  if [ "$rc" -eq 0 ]; then
    PASSED=$((PASSED + 1))
    case "$level" in
      L2|L3|L4) L2_PLUS_PASSED=$((L2_PLUS_PASSED + 1)) ;;
    esac
    emit "[PASS] $id ($level) $name [exit=0, ${elapsed}s]"
    emit "  cmd: $cmd"
  else
    FAILED=$((FAILED + 1))
    FAILED_IDS="${FAILED_IDS}${FAILED_IDS:+, }${id}"
    if [ "$rc" -eq 124 ]; then
      emit "[FAIL] $id ($level) $name [TIMEOUT=${TIMEOUT_SEC}s, exit=124]"
    else
      emit "[FAIL] $id ($level) $name [exit=${rc}, ${elapsed}s]"
    fi
    emit "  cmd: $cmd"
    emit "  --- output tail (max 20 lines) ---"
    while IFS= read -r l; do
      emit "  | $l"
    done < <(tail -n 20 "$log_file")
    if [ "$FAIL_FAST" -eq 1 ]; then
      emit "已启用 --fail-fast，提前终止。"
      break
    fi
  fi
done
exec 3<&-

# 防静默截断校验（非 fail-fast 场景必须全量跑完）
if [ "$FAIL_FAST" -eq 0 ] && [ "$TOTAL" -ne "$EXPECTED_TOTAL" ]; then
  emit "错误：执行条目数 ($TOTAL) 与预期 ($EXPECTED_TOTAL) 不一致，检测到异常截断！"
  FAILED=$((FAILED + 1))
fi

emit ""
emit "== Eval 门禁汇总 =="
emit "预期: $EXPECTED_TOTAL | 已处理: $TOTAL | 通过: $PASSED (含 L2+: $L2_PLUS_PASSED) | 跳过: $SKIPPED | 失败: $FAILED"

EXIT_CODE=0
if [ "$FAILED" -gt 0 ]; then
  emit "失败项: ${FAILED_IDS:-截断异常}"
  EXIT_CODE=1
elif [ "$REQUIRE_L2" -eq 1 ] && [ "$L2_PLUS_PASSED" -eq 0 ]; then
  emit "门禁未通过：已启用 --require-l2，但没有任何 L2/L3/L4 真实验证通过。"
  EXIT_CODE=1
else
  emit "全部机验 Eval 通过。"
fi

if [ -n "$EVIDENCE_PATH" ]; then
  mkdir -p "$(dirname "$EVIDENCE_PATH")"
  cp "$EVIDENCE_BUF" "$EVIDENCE_PATH"
  echo "证据已落盘: $EVIDENCE_PATH"
fi

exit "$EXIT_CODE"
