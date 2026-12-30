#!/usr/bin/env bash
# eng-bootstrap · 编号占用预检（可选辅助脚本；入口 C/D 与单点整合分配新号前必跑）
#
# 用法:   bash number-inventory.sh [项目根目录 或 docs 目录]    # 默认当前目录
# 输出:   D<N>/A<N>/RFC-<NNNN>/R<N>/M<NN>/NN/E<N> 文件编号与 D-<N>/C<N> 引用号的占用清单（合并 docs/archive/ 防旧号重用）、
#         重复、断号与下一个可用号。并发分支禁止抢号，单点合入前统一运行
# 编号规则: D/A/R/E 不补零；M<NN> 与调研 NN 补零两位；RFC-<NNNN> 补零四位
# 退出码: 2 用法/目录错误；0 正常
set -euo pipefail

ARG="${1:-.}"
[ -d "$ARG" ] || { echo "目录不存在: $ARG" >&2; exit 2; }

# 兼容传入「项目根目录」或「docs 目录」，不再静默空跑
if [ -d "$ARG/docs" ]; then
  PROJ_ROOT="$ARG"
  DOCS="$ARG/docs"
elif [ "$(basename "$ARG")" = "docs" ] || [ -d "$ARG/decisions" ] || [ -d "$ARG/milestones" ] || [ -d "$ARG/architecture" ] || [ -d "$ARG/research" ]; then
  DOCS="$ARG"
  PROJ_ROOT="$(dirname "$ARG")"
else
  # 探索期轻量项目可能仅有 evals/ 尚无 docs/，友好提示而不报错崩溃
  PROJ_ROOT="$ARG"
  DOCS="$ARG/docs"
fi

ARCHIVE_DIR="$DOCS/archive"

scan_files() { # $1=标题 $2=活跃目录 $3=文件名正则 $4=号提取sed $5=下一号printf格式
  printf '\n== %s ==\n' "$1"
  local active="" archived="" nums=""
  if [ -d "$2" ]; then
    active="$(ls "$2" 2>/dev/null | grep -E "^$3" || true)"
  fi
  if [ -d "$ARCHIVE_DIR" ]; then
    archived="$(find "$ARCHIVE_DIR" -type f -name '*.md' -exec basename {} \; 2>/dev/null | grep -E "^$3" || true)"
  fi
  if [ -z "$active" ] && [ -z "$archived" ]; then
    echo "  （无编号文件，从 1 起）"
    return 0
  fi
  nums="$(printf '%s\n%s\n' "$active" "$archived" | sed '/^$/d' | sed -E "$4" | sort -n)"
  dup=$(printf '%s\n' "$nums" | uniq -d || true)
  gaps=$(printf '%s\n' "$nums" | awk 'NR>1 && $1>p+1 {printf "%s-%s ", p+1, $1-1} {p=$1}')
  max=$(printf '%s\n' "$nums" | tail -n 1)
  echo "  占用（含归档）: $(printf '%s ' $nums)"
  [ -n "$dup" ]  && echo "  ⚠ 重复: $dup"
  [ -n "$gaps" ] && echo "  ⚠ 断号（确认是否有意保留）: $gaps"
  echo "  下一个可用: $(printf "$5" "$((max + 1))")"
}

scan_files "决策文件 D<N>（docs/decisions/）"    "$DOCS/decisions"    'D[0-9]+-.*\.md$' 's/^D0*([0-9]+)-.*/\1/' 'D%s'
scan_files "架构文件 A<N>（docs/architecture/）" "$DOCS/architecture" 'A[0-9]+-.*\.md$' 's/^A0*([0-9]+)-.*/\1/' 'A%s'
scan_files "变更提案 RFC-<NNNN>（docs/rfcs/，可选）" "$DOCS/rfcs" 'RFC-[0-9]+-.*\.md$' 's/^RFC-0*([0-9]+)-.*/\1/' 'RFC-%04d'
scan_files "审查记录 R<N>（docs/reviews/）"      "$DOCS/reviews"      'R[0-9]+-.*\.md$' 's/^R0*([0-9]+)-.*/\1/' 'R%s'
scan_files "里程碑 M<NN>（docs/milestones/）"    "$DOCS/milestones"   'M[0-9]+-.*\.md$' 's/^M0*([0-9]+)-.*/\1/' 'M%02d'
scan_files "调研 NN（docs/research/）"           "$DOCS/research"     '[0-9]{2,3}-.*\.md$' 's/^0*([0-9]+)-.*/\1/'  '%02d'
scan_files "独立 Eval 套件 E<N>（evals/）"       "$PROJ_ROOT/evals"   'E[0-9]+-.*\.md$' 's/^E0*([0-9]+)-.*/\1/' 'E%s'

printf '\n== 决策索引 D-<N>（ROADMAP.md + docs/archive/） ==\n'
ROADMAP="$PROJ_ROOT/ROADMAP.md"
d="$( { [ -f "$ROADMAP" ] && grep -ohE '\bD-[0-9]+\b' "$ROADMAP" 2>/dev/null || true; \
        [ -d "$ARCHIVE_DIR" ] && find "$ARCHIVE_DIR" -type f -name '*.md' -exec grep -ohE '\bD-[0-9]+\b' {} + 2>/dev/null || true; } \
      | sed -E 's/^D-0*//' | sort -n -u || true )"
if [ -n "$d" ]; then
  echo "  占用（含归档）: $(printf 'D-%s ' $d)"
  echo "  下一个可用: D-$(( $(printf '%s\n' "$d" | tail -n 1) + 1 ))"
else
  echo "  （无 D-<N> 条目）"
fi

printf '\n== 架构约束 C<N>（docs/architecture/ 约束表，含归档） ==\n'
c="$( { [ -d "$DOCS/architecture" ] && find "$DOCS/architecture" -type f -name '*.md' -exec grep -ohE '^\|[[:space:]]*(~~|\*\*|`)*C[0-9]+[^|]*\|' {} + 2>/dev/null \
          | sed -E 's/^\|[[:space:]]*(~~|\*\*|`)*//; s/^(C[0-9]+).*/\1/' || true; \
        [ -d "$ARCHIVE_DIR" ] && find "$ARCHIVE_DIR" -type f -name 'A[0-9]*-*.md' -exec grep -ohE '^\|[[:space:]]*(~~|\*\*|`)*C[0-9]+[^|]*\|' {} + 2>/dev/null \
          | sed -E 's/^\|[[:space:]]*(~~|\*\*|`)*//; s/^(C[0-9]+).*/\1/' || true; } \
      | sed 's/^C0*//' | sort -n -u || true )"
if [ -z "$c" ] && [ -d "$DOCS/architecture" ]; then
  c="$(find "$DOCS/architecture" -type f -name '*.md' -exec grep -rohE '\bC[0-9]+\b' {} + 2>/dev/null \
       | grep -vxE 'C(89|90|99|11|17|23)' | sed 's/^C0*//' | sort -n -u || true)"
fi
if [ -n "$c" ]; then
  echo "  占用（含归档）: $(printf 'C%s ' $c)"
  echo "  下一个可用: C$(( $(printf '%s\n' "$c" | tail -n 1) + 1 ))"
  echo "  ⚠ C 号语义不得改变（eng-architecture §二）；分配前确认新号未被占用"
else
  echo "  （无 C 号）"
fi
