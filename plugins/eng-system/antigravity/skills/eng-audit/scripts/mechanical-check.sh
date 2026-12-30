#!/usr/bin/env bash
# eng-audit · 机械六项校验（可选辅助脚本；无脚本环境按 SKILL.md §二 手工执行）
#
# 用法:   bash mechanical-check.sh [扫描根目录]     # 默认当前目录
# 覆盖:   ① 双链完整性与同名歧义（剔除围栏与行内码，保留 文件:行号）
#         ② 编号一致性（联合活跃区与 docs/archive/：D-<N>、约束表 C<N> 及 D/A/RFC/R/M/NN/E 重复与断号；不误伤正文 IETF RFC 号）
#         ③ frontmatter 必填与枚举校验（docs/**/*.md 与 evals/E<N>-*.md，无 SIGPIPE 隐患）
#         ④ 路径引用存在性（剔除行内码，支持带点文件名如 changelog-v0.x.md）
#         ⑤ 版本映射行与 M<NN> version_range 提取（兼容 0.x 与 1.x+）
#         ⑥ 热文档体积体检（支持环境变量 MAX_AGENTS_LINES / MAX_ROADMAP_LINES / MAX_CHANGELOG_LINES 覆盖）
# 退出码: 2 用法错误；1 存在机械问题；0 机械项干净
set -euo pipefail

ROOT="${1:-.}"
[ -d "$ROOT" ] || { echo "目录不存在: $ROOT" >&2; exit 2; }

MAX_AGENTS_LINES="${MAX_AGENTS_LINES:-200}"
MAX_ROADMAP_LINES="${MAX_ROADMAP_LINES:-250}"
MAX_CHANGELOG_LINES="${MAX_CHANGELOG_LINES:-400}"

TMP_ERR=$(mktemp)
TMP_WARN=$(mktemp)
TMP_LIST=$(mktemp)
TMP_SKIP=$(mktemp)
trap 'rm -f "$TMP_ERR" "$TMP_WARN" "$TMP_LIST" "$TMP_SKIP"' EXIT

add_err()  { printf '%s\n' "$*" >> "$TMP_ERR"; }
add_warn() { printf '%s\n' "$*" >> "$TMP_WARN"; }

# 收集活跃 Markdown 清单（精准排除 docs/archive、.eng-pending 及构建/依赖目录）
find "$ROOT" \
  \( -name '.git' -o -name '_refs' -o -name '.eng-pending' -o -name 'node_modules' \
     -o -name '.venv' -o -name 'venv' -o -name 'dist' -o -name 'build' -o -name '.next' -o -name 'target' \
     -o -path '*/docs/archive' -o -path '*/evals/fixtures' \) -prune \
  -o -type f -name '*.md' -print \
  | sort | while IFS= read -r f; do
    case "$f" in
      *" "*) printf '%s\n' "$f" >> "$TMP_SKIP" ;;
      *)     printf '%s\n' "$f" >> "$TMP_LIST" ;;
    esac
  done

if [ -s "$TMP_SKIP" ]; then
  while IFS= read -r sf; do
    add_warn "[跳过] 含空格路径未扫描: ${sf#"$ROOT"/}"
  done < "$TMP_SKIP"
fi

# 剔除围栏代码块（支持 ``` / ~~~ 及缩进），输出 "文件:行号:内容"，空清单不阻塞
clean_lines() {
  [ -s "$TMP_LIST" ] || return 0
  while IFS= read -r doc_file; do
    [ -n "$doc_file" ] || continue
    LC_ALL=C awk '
      /^[[:space:]]*(```|~~~)/ { f = !f; next }
      !f { print FILENAME ":" FNR ":" $0 }
    ' "$doc_file"
  done < "$TMP_LIST"
}

# 辅助：剔除正文中的行内码但保留前两段 "文件:行号:"（LC_ALL=C 避免 macOS BSD awk UTF-8 切片崩溃）
strip_inline_code() {
  LC_ALL=C awk -F: '{
    loc = $1 ":" $2
    rest = substr($0, length(loc) + 2)
    gsub(/`[^`]*`/, "", rest)
    print loc ":" rest
  }'
}

echo "== 1/6 双链完整性与同名歧义 =="
clean_lines | strip_inline_code | LC_ALL=C awk -F: '
  {
    loc = $1 ":" $2
    rest = substr($0, length(loc) + 2)
    while (match(rest, /\[\[[^]]+\]\]/)) {
      raw = substr(rest, RSTART + 2, RLENGTH - 4)
      sub(/[|#].*/, "", raw)
      if (raw != "") print loc "\t" raw
      rest = substr(rest, RSTART + RLENGTH)
    }
  }
' | sort -u -t "$(printf '\t')" -k2,2 | while IFS="$(printf '\t')" read -r loc t; do
  [ -z "$t" ] && continue
  rel_loc="${loc#"$ROOT"/}"
  case "$t" in
    */*)
      [ -f "$ROOT/$t.md" ] || [ -f "$ROOT/$t" ] || add_err "[双链] $rel_loc -> [[<$t>]] 按路径未找到"
      ;;
    *)
      matches=$(find "$ROOT" \
        \( -name '.git' -o -name '_refs' -o -name '.eng-pending' -o -name 'node_modules' \
           -o -name '.venv' -o -name 'venv' -o -name 'dist' -o -name 'build' -o -name '.next' -o -name 'target' \
           -o -path '*/evals/fixtures' \) -prune \
        -o -type f -name "$t.md" -print || true)
      cnt=$(printf '%s\n' "$matches" | sed '/^$/d' | wc -l | tr -d ' ')
      if [ "$cnt" -eq 0 ]; then
        add_err "[双链] $rel_loc -> [[<$t>]] 无同名文件"
      elif [ "$cnt" -gt 1 ]; then
        add_err "[双链歧义] $rel_loc -> [[<$t>]] 命中 $cnt 个同名文件，请改用带路径写法"
      fi
      ;;
  esac
done

echo "== 2/6 编号一致性（联合活跃区与 docs/archive/）=="
# D-<N>：权威 = ROADMAP.md + docs/archive/roadmap*.md
if [ -f "$ROOT/ROADMAP.md" ]; then
  AUTH_D="$( { grep -ohE '\bD-[0-9]+\b' "$ROOT/ROADMAP.md" 2>/dev/null || true; \
               find "$ROOT/docs/archive" -type f -name '*.md' -exec grep -ohE '\bD-[0-9]+\b' {} + 2>/dev/null || true; } | sort -u )"
  clean_lines | strip_inline_code | LC_ALL=C awk -F: '
    {
      loc = $1 ":" $2
      rest = substr($0, length(loc) + 2)
      while (match(rest, /(^|[^A-Za-z0-9_])D-[0-9]+([^A-Za-z0-9_]|$)/)) {
        rs = RSTART
        seg = substr(rest, rs, RLENGTH)
        match(seg, /D-[0-9]+/)
        id = substr(seg, RSTART, RLENGTH)
        print loc "\t" id
        rest = substr(rest, rs + RSTART + RLENGTH - 1)
      }
    }
  ' | sort -u -t "$(printf '\t')" -k2,2 | while IFS="$(printf '\t')" read -r loc id; do
    [ -z "$id" ] && continue
    printf '%s\n' "$AUTH_D" | grep -qxF "$id" || add_err "[编号] ${loc#"$ROOT"/} 引用 <$id>，但 ROADMAP 与归档索引均未定义"
  done
fi

# C<N>：优先从 docs/architecture/（含 archive）的约束表首列抽取权威集合，兼容废弃标注与加粗/反引号，避免误把 C99/C11 当约束
if [ -d "$ROOT/docs/architecture" ]; then
  AUTH_C="$( { find "$ROOT/docs/architecture" -type f -name '*.md' -exec grep -ohE '^\|[[:space:]]*(~~|\*\*|`)*C[0-9]+[^|]*\|' {} + 2>/dev/null \
                 | sed -E 's/^\|[[:space:]]*(~~|\*\*|`)*//; s/^(C[0-9]+).*/\1/' || true; \
               find "$ROOT/docs/archive" -type f -name 'A[0-9]*-*.md' -exec grep -ohE '^\|[[:space:]]*(~~|\*\*|`)*C[0-9]+[^|]*\|' {} + 2>/dev/null \
                 | sed -E 's/^\|[[:space:]]*(~~|\*\*|`)*//; s/^(C[0-9]+).*/\1/' || true; } | sort -u )"
  # 若架构文档尚未用表格列约束，回退到全文 C<N> 提取（排除 C89/C90/C99/C11/C17/C23）
  if [ -z "$AUTH_C" ]; then
    AUTH_C="$(find "$ROOT/docs/architecture" -type f -name '*.md' -exec grep -rohE '\bC[0-9]+\b' {} + 2>/dev/null \
      | grep -vxE 'C(89|90|99|11|17|23)' | sort -u || true)"
  fi
  if [ -n "$AUTH_C" ]; then
    clean_lines | strip_inline_code | LC_ALL=C awk -F: '
      {
        loc = $1 ":" $2
        rest = substr($0, length(loc) + 2)
        while (match(rest, /(^|[^A-Za-z0-9_])C[0-9]+([^A-Za-z0-9_]|$)/)) {
          rs = RSTART
          seg = substr(rest, rs, RLENGTH)
          match(seg, /C[0-9]+/)
          id = substr(seg, RSTART, RLENGTH)
          if (id !~ /^C(89|90|99|11|17|23)$/) print loc "\t" id
          rest = substr(rest, rs + RSTART + RLENGTH - 1)
        }
      }
    ' | sort -u -t "$(printf '\t')" -k2,2 | while IFS="$(printf '\t')" read -r loc id; do
      [ -z "$id" ] && continue
      printf '%s\n' "$AUTH_C" | grep -qxF "$id" || add_err "[编号] ${loc#"$ROOT"/} 引用 <$id>，但 docs/architecture/ 未定义该约束"
    done
  fi
fi

# 文件前缀重复与断号检查（联合活跃目录与 docs/archive/ 同前缀文件，归档旧号不再误报断号）
check_files() { # $1=标签 $2=活跃目录 $3=文件名正则 $4=号提取sed
  local label="$1" dir="$2" pat="$3" sed_expr="$4"
  local active_files="" arch_files="" all_nums=""
  if [ -d "$dir" ]; then
    active_files="$(ls "$dir" 2>/dev/null | grep -E "^$pat" || true)"
  fi
  if [ -d "$ROOT/docs/archive" ]; then
    arch_files="$(find "$ROOT/docs/archive" -type f -name '*.md' -exec basename {} \; 2>/dev/null | grep -E "^$pat" || true)"
  fi
  if [ -z "$active_files" ] && [ -z "$arch_files" ]; then
    echo "  $label: 无编号文件"
    return 0
  fi
  all_nums="$(printf '%s\n%s\n' "$active_files" "$arch_files" | sed '/^$/d' | sed -E "$sed_expr" | sort -n)"
  dup=$(printf '%s\n' "$all_nums" | uniq -d || true)
  [ -n "$dup" ] && add_err "[编号] $label 重复编号（含归档区）: $(printf '%s ' $dup)"
  gaps=$(printf '%s\n' "$all_nums" | awk 'NR>1 && $1>p+1 {printf "%s-%s ", p+1, $1-1} {p=$1}')
  [ -n "$gaps" ] && add_err "[编号] $label 断号（有意保留请登记）: $gaps"
  echo "  $label: 已用 $(printf '%s ' $all_nums)"
}
check_files "architecture/A<N>" "$ROOT/docs/architecture" 'A[0-9]+-.*\.md$' 's/^A0*([0-9]+)-.*/\1/'
check_files "rfcs/RFC-<NNNN>"   "$ROOT/docs/rfcs"         'RFC-[0-9]+-.*\.md$' 's/^RFC-0*([0-9]+)-.*/\1/'
check_files "decisions/D<N>"    "$ROOT/docs/decisions"    'D[0-9]+-.*\.md$' 's/^D0*([0-9]+)-.*/\1/'
check_files "reviews/R<N>"      "$ROOT/docs/reviews"      'R[0-9]+-.*\.md$' 's/^R0*([0-9]+)-.*/\1/'
check_files "milestones/M<NN>"  "$ROOT/docs/milestones"   'M[0-9]+-.*\.md$' 's/^M0*([0-9]+)-.*/\1/'
check_files "research/NN"       "$ROOT/docs/research"     '[0-9]{2,3}-.*\.md$' 's/^0*([0-9]+)-.*/\1/'
check_files "evals/E<N>"        "$ROOT/evals"             'E[0-9]+-.*\.md$' 's/^E0*([0-9]+)-.*/\1/'

echo "== 3/6 frontmatter 必填与枚举（docs/** 与 evals/E<N>-*.md）=="
VALID_TYPES="^(research-report|design-spec|rfc|milestone|decision|eval-spec|review-record|index|roadmap|changelog|agents-guide|project-readme)$"
VALID_STATUS="^(draft|draft-v[0-9]+(\.[0-9]+)?|in-review|active|accepted|verifying|blocked|completed|implemented|rejected|withdrawn|superseded)$"

check_fm_file() {
  local f="$1" rel="${1#"$ROOT"/}"
  if [ "$(head -n1 "$f" | tr -d '\r')" != "---" ]; then
    add_err "[frontmatter] $rel:1 缺 frontmatter"
    return 0
  fi
  # 用 awk 精准截取闭合 --- 内前 100 行，彻底避免 sed | head 的 SIGPIPE 崩溃与长 related 截断
  block="$(LC_ALL=C awk 'NR==1{next} /^[[:space:]]*---[[:space:]]*$/{closed=1; exit} NR<=101{print} END{if(!closed) print "__UNCLOSED__"}' "$f")"
  if printf '%s\n' "$block" | grep -qx '__UNCLOSED__'; then
    add_err "[frontmatter] $rel:1 frontmatter 未闭合"
    return 0
  fi
  for field in title type updated; do
    printf '%s\n' "$block" | grep -qE "^${field}:" || add_err "[frontmatter] $rel:1 缺 $field"
  done
  ftype="$(printf '%s\n' "$block" | sed -nE 's/^type:[[:space:]]*([^[:space:]#]+).*/\1/p' | head -n1 | tr -d "\"'")"
  if [ -n "$ftype" ] && ! printf '%s' "$ftype" | grep -qE "$VALID_TYPES"; then
    add_err "[frontmatter] $rel:1 非法 type 值: $ftype"
  fi
  fstatus="$(printf '%s\n' "$block" | sed -nE 's/^status:[[:space:]]*([^[:space:]#]+).*/\1/p' | head -n1 | tr -d "\"'")"
  if [ -n "$fstatus" ] && ! printf '%s' "$fstatus" | grep -qE "$VALID_STATUS"; then
    add_err "[frontmatter] $rel:1 非法 status 值: $fstatus"
  fi
  # accepted RFC 定稿硬门禁：禁止残留模糊占位词或未关闭阻断开放问题（支持嵌套围栏、数字/中文标题与按列精确校验）
  if [ "$ftype" = "rfc" ] && [ "$fstatus" = "accepted" ]; then
    LC_ALL=C awk '
      {
        line = $0
        sub(/\r$/, "", line)
        # 追踪开围栏字符与长度，防止 4 反引号内嵌 3 反引号提前翻转
        if (match(line, /^[[:space:]]*(```+|~~~+)/)) {
          tok = substr(line, RSTART, RLENGTH)
          sub(/^[[:space:]]+/, "", tok)
          ch = substr(tok, 1, 1)
          len = length(tok)
          if (!in_fence) {
            in_fence = 1; f_ch = ch; f_len = len; next
          } else if (ch == f_ch && len >= f_len && line ~ /^[[:space:]]*(```+|~~~+)[[:space:]]*$/) {
            in_fence = 0; next
          }
        }
        if (in_fence) next
        if (line ~ /^[[:space:]]*>/) next
        clean = line
        gsub(/`[^`]*`/, "", clean)
        # 剔除中文引号内元描述（如：禁止出现“视情况”）
        clean_ph = clean
        gsub(/“[^”]*”/, "", clean_ph)
        gsub(/「[^」]*」/, "", clean_ph)
        if (clean_ph ~ /(^|[^A-Za-z0-9_])TBD([^A-Za-z0-9_]|$)/ || clean_ph ~ /待定|待补充|待讨论|待后续确定|视情况|尽量|原则上/) {
          print "PLACEHOLDER:" NR ":" line
        }
        if (line ~ /^##[[:space:]]+.*开放问题/) { in_s7 = 1; next }
        if (in_s7 && line ~ /^##[[:space:]]+/) { in_s7 = 0 }
        if (in_s7 && line ~ /^\|/ && line !~ /^\|[[:space:]:|-]+\|$/ && line !~ /阻塞级别/) {
          n = split(clean, cols, "|")
          # 表头顺序：| # | 开放问题 | 阻塞级别 | 责任人 | 状态与最终决议 |
          lvl = (n >= 4) ? cols[4] : clean
          st  = (n >= 6) ? cols[6] : clean
          if (lvl ~ /阻断/ && lvl !~ /非阻断|不阻断/) {
            closed_ok = (st ~ /已解决|已关闭|已裁定/) || (st ~ /通过/ && st !~ /未通过|不通过|未获通过/)
            if (!closed_ok) {
              print "OPENBLOCK:" NR ":" line
            }
          }
        }
      }
    ' "$f" | while IFS= read -r hit; do
      kind="${hit%%:*}"
      rest="${hit#*:}"
      ln="${rest%%:*}"
      if [ "$kind" = "PLACEHOLDER" ]; then
        add_err "[RFC定稿] $rel:$ln accepted RFC 不得残留模糊占位词（TBD/待定/待补充/待讨论/待后续确定/视情况/尽量/原则上）"
      elif [ "$kind" = "OPENBLOCK" ]; then
        add_err "[RFC定稿] $rel:$ln accepted RFC 存在未关闭的阻断开放问题"
      fi
    done
  fi
}

if [ -d "$ROOT/docs" ]; then
  find "$ROOT/docs" \( -path '*/docs/archive' \) -prune -o -type f -name '*.md' -print | sort | while IFS= read -r f; do
    check_fm_file "$f"
  done
fi
if [ -d "$ROOT/evals" ]; then
  find "$ROOT/evals" -maxdepth 1 -type f -name 'E[0-9]*-*.md' | sort | while IFS= read -r f; do
    check_fm_file "$f"
  done
fi

echo "== 4/6 路径引用存在性（剔除行内码，支持带点文件名）=="
clean_lines | strip_inline_code | LC_ALL=C awk -F: '
  {
    loc = $1 ":" $2
    rest = substr($0, length(loc) + 2)
    while (match(rest, /(docs|evals)\/[A-Za-z0-9_.-]+(\/[A-Za-z0-9_.-]+)*\.(md|png|svg|jpg|sh|eval)/)) {
      p = substr(rest, RSTART, RLENGTH)
      print loc "\t" p
      rest = substr(rest, RSTART + RLENGTH)
    }
  }
' | sort -u -t "$(printf '\t')" -k2,2 | while IFS="$(printf '\t')" read -r loc p; do
  [ -z "$p" ] && continue
  [ -e "$ROOT/$p" ] || add_err "[路径] ${loc#"$ROOT"/} 引用 <$p> 不存在（计划引用请确认编号未占用）"
done

echo "== 5/6 版本映射行与里程碑 version_range（兼容 0.x 与 1.x+）=="
for f in "$ROOT/AGENTS.md" "$ROOT/ROADMAP.md"; do
  [ -f "$f" ] || continue
  echo "  --- ${f#"$ROOT"/} ---"
  grep -nE 'M[0-9]{2}|[0-9]+\.[0-9]+\.[x0-9z]' "$f" | head -n 15 | sed 's/^/  /' || true
done
if [ -d "$ROOT/docs/milestones" ]; then
  echo "  --- docs/milestones/*/version_range ---"
  grep -rnE '^version_range:' "$ROOT/docs/milestones" 2>/dev/null | sed "s|^$ROOT/||; s/^/  /" || true
fi

echo "== 6/6 热文档体积体检 =="
check_size() {
  local rel="$1" limit="$2"
  local f="$ROOT/$rel"
  [ -f "$f" ] || return 0
  local lines
  lines=$(wc -l < "$f" | tr -d ' ')
  echo "  $rel: ${lines} 行（软上限 ${limit}）"
  if [ "$lines" -gt "$limit" ]; then
    add_warn "[体积] $rel 当前 ${lines} 行，超过软上限 ${limit}，建议将历史内容冷归档至 docs/archive/"
  fi
}
check_size "AGENTS.md" "$MAX_AGENTS_LINES"
check_size "ROADMAP.md" "$MAX_ROADMAP_LINES"
check_size "CHANGELOG.md" "$MAX_CHANGELOG_LINES"

WARN_COUNT=$(grep -c . "$TMP_WARN" || true)
if [ "$WARN_COUNT" -gt 0 ]; then
  echo
  echo "== 提示与热文档体积建议 $WARN_COUNT 条（不阻断退出码）=="
  cat "$TMP_WARN"
fi

ERR_COUNT=$(grep -c . "$TMP_ERR" || true)
if [ "$ERR_COUNT" -gt 0 ]; then
  echo
  echo "== 机械问题 $ERR_COUNT 条（机械项允许自主闭环修复后重跑归零）=="
  cat "$TMP_ERR"
  exit 1
fi
echo
echo "机械校验干净（退出码 0）。逻辑矛盾仍需按 eng-audit §三 人工复核。"
