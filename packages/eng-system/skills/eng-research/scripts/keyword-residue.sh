#!/usr/bin/env bash
# eng-research · 旧结论残留扫描（可选辅助脚本；无脚本环境按 SKILL.md §五 判据手工 grep）
#
# 用法:   bash keyword-residue.sh [--root <扫描根目录>] <关键词1> [关键词2…]
# 场景:   结论被推翻、走完 §五 fan-out 清单后的复核判据：
#         「全库搜索旧结论的关键词，应该只在修订记录/历史留痕里出现」
# 行为:   扫描活跃 *.md（排除 _refs、docs/archive、.eng-pending、node_modules、.venv、dist、build 等），
#         剔除围栏代码块；命中行含 修订/superseded/已被/取代/对前序/校准/原假设/废弃/🔁 视为留痕行
# 注意:   旧调研正文保留旧结论是「合法的层次差异」（见 eng-audit §五）——
#         命中 docs/research/ 旧报告正文时人工判定即可，不要机械当 bug 改
# 退出码: 2 用法错误；1 有疑似残留；0 干净
set -euo pipefail

ROOT="."
if [ "${1:-}" = "--root" ]; then
  [ $# -ge 3 ] || { echo "用法: bash $0 [--root <目录>] <关键词1> [关键词2…]" >&2; exit 2; }
  ROOT="$2"
  shift 2
fi

[ $# -ge 1 ] || { echo "用法: bash $0 [--root <目录>] <关键词1> [关键词2…]" >&2; exit 2; }
[ -d "$ROOT" ] || { echo "目录不存在: $ROOT" >&2; exit 2; }

OUT=$(mktemp)
trap 'rm -f "$OUT"' EXIT

for kw in "$@"; do
  find "$ROOT" \
    \( -name '.git' -o -name '_refs' -o -name '.eng-pending' -o -name 'node_modules' \
       -o -name '.venv' -o -name 'venv' -o -name 'dist' -o -name 'build' -o -name '.next' -o -name 'target' \
       -o -path '*/docs/archive' -o -path '*/evals/fixtures' \) -prune \
    -o -type f -name '*.md' -print | sort | while IFS= read -r f; do
    LC_ALL=C awk -v kw="$kw" '
      /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
      !fence && index($0, kw) && $0 !~ /修订|superseded|已被|取代|对前序|校准|原假设|废弃|否决|撤回|🔁|status:[[:space:]]*(rejected|withdrawn|implemented|superseded)/ {
        print FILENAME ":" FNR ": " $0
      }' "$f"
  done >> "$OUT"
done

sort -u "$OUT" -o "$OUT"
COUNT=$(grep -c . "$OUT" || true)
if [ "$COUNT" -gt 0 ]; then
  echo "疑似残留 $COUNT 处（人工判定：docs/research/ 旧报告正文与修订表属合法留痕，其余才是残留）："
  cat "$OUT"
  exit 1
fi
echo "干净：关键词只出现在留痕行，或活跃文档无命中。"
