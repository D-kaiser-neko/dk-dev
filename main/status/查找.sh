#!/usr/bin/env bash
# 内部函数：各节检查（只收集数据到 _SEC_TITLE / _SEC_RESULTS 与计数器，无 UI 输出）

n_ok=0
n_warn=0
n_err=0
_SEC_TITLE=""
_SEC_RESULTS=()

_record() {
  case "$1" in
    ok)   n_ok=$((n_ok+1)) ;;
    warn) n_warn=$((n_warn+1)) ;;
    err)  n_err=$((n_err+1)) ;;
  esac
  _SEC_RESULTS+=("$1"$'\t'"$2")
}

# ─── [环境依赖] ───
check_env() {
  _SEC_TITLE="环境依赖"
  _SEC_RESULTS=()

  if have jq; then
    _record ok "jq — $(command -v jq)"
  else
    _record err "jq 未安装（必需，pkg install jq）"
  fi

  if have git; then
    _record ok "git — $(command -v git)"
  else
    _record warn "git 未安装（dk update 不可用，pkg install git）"
  fi

  local mfs=() all_types="" t v
  shopt -s nullglob
  mfs=("$DK_ROOT"/source-code/*/module.json)
  shopt -u nullglob
  if [ ${#mfs[@]} -gt 0 ] && have jq; then
    all_types=$(jq -s '[.[] | to_entries[] | .value.type] | unique | .[]' "${mfs[@]}" 2>/dev/null || true)
  fi

  if [ -n "$all_types" ]; then
    for t in $all_types; do
      case "$t" in
        go)
          if have go; then
            v=$(go version 2>/dev/null | awk '{print $3}')
            _record ok "go — $v"
          else
            _record err "go 未安装（有 go 类型模块）"
          fi
          ;;
        c)
          if have gcc; then
            v=$(gcc --version 2>/dev/null | head -1 | awk '{print $NF}')
            _record ok "gcc — $v"
          else
            _record err "gcc 未安装（有 c 类型模块）"
          fi
          ;;
        rust)
          if have cargo; then
            v=$(cargo --version 2>/dev/null | awk '{print $2}')
            _record ok "cargo — $v"
          else
            _record err "cargo 未安装（有 rust 类型模块）"
          fi
          ;;
        python)
          if have python3; then
            v=$(python3 --version 2>/dev/null | awk '{print $2}')
            _record ok "python3 — $v"
          else
            _record err "python3 未安装（有 python 类型模块）"
          fi
          ;;
      esac
    done
  else
    _record ok "无需额外构建工具"
  fi

  if have figlet; then
    _record ok "figlet — $(command -v figlet)"
  else
    _record warn "figlet 未安装（可选，仅影响 logo 显示）"
  fi
}

# ─── [索引一致性] ───
check_index() {
  _SEC_TITLE="索引一致性"
  _SEC_RESULTS=()

  local INDEX="$DK_ROOT/modules.json"
  if [ ! -f "$INDEX" ]; then
    _record err "modules.json 不存在（运行 dk index 生成）"
    return 0
  fi
  have jq || { _record warn "jq 缺失，跳过索引检查"; return 0; }

  local gen_at tool_count
  gen_at=$(jq -r '.generated_at // "未知"' "$INDEX")
  tool_count=$(jq '.tools | length' "$INDEX")
  _record ok "modules.json 已生成（$gen_at，$tool_count 个工具）"

  local mfs=() mf src_name
  shopt -s nullglob
  mfs=("$DK_ROOT"/source-code/*/module.json)
  shopt -u nullglob

  # 清单 mtime vs 索引
  local newer_count=0 newer_files=""
  for mf in "${mfs[@]}"; do
    if [ "$mf" -nt "$INDEX" ]; then
      newer_count=$((newer_count + 1))
      src_name="${mf%/module.json}"
      src_name="${src_name##*/}"
      newer_files="${newer_files:+$newer_files, }$src_name"
    fi
  done
  if [ "$newer_count" -gt 0 ]; then
    _record warn "$newer_count 个源码清单比索引更新（$newer_files）→ dk index"
  else
    _record ok "索引为最新"
  fi

  # 缓存索引 id → version / path
  declare -A idx_ver=() idx_path=()
  local _id _ver _path
  while IFS=$'\t' read -r _id _ver _path; do
    [ -z "$_id" ] && continue
    idx_ver["$_id"]="$_ver"
    idx_path["$_id"]="$_path"
  done < <(jq -r '.tools | to_entries[] | "\(.key)\t\(.value.version)\t\(.value.path)"' "$INDEX")

  # 版本漂移（一次 jq -s 读全部源清单）
  local drift_count=0 drift_ids="" _src_ver
  if [ ${#mfs[@]} -gt 0 ]; then
    while IFS=$'\t' read -r _id _src_ver; do
      [ -z "$_id" ] && continue
      if [ "${idx_ver[$_id]:-}" != "$_src_ver" ]; then
        drift_count=$((drift_count + 1))
        drift_ids="${drift_ids:+$drift_ids, }$_id"
      fi
    done < <(jq -s -r '.[] | to_entries[] | "\(.key)\t\(.value.version)"' "${mfs[@]}")
  fi
  if [ "$drift_count" -gt 0 ]; then
    _record warn "$drift_count 个工具版本有更新未编译（$drift_ids）→ dk build"
  else
    _record ok "所有版本已同步"
  fi

  # 产物缺失
  local miss_count=0 miss_ids=""
  for _id in "${!idx_path[@]}"; do
    if [ ! -f "$DK_ROOT/${idx_path[$_id]}" ]; then
      miss_count=$((miss_count + 1))
      miss_ids="${miss_ids:+$miss_ids, }$_id"
    fi
  done
  if [ "$miss_count" -gt 0 ]; then
    _record warn "$miss_count 个产物缺失（$miss_ids）→ dk build"
  else
    _record ok "所有产物就位"
  fi

  # modules/ 未注册目录
  if [ -d "$DK_ROOT/modules" ]; then
    local orphan_count=0 orphan_ids="" d
    shopt -s nullglob
    for d in "$DK_ROOT/modules"/*/; do
      _id="${d%/}"
      _id="${_id##*/}"
      if [ -z "${idx_ver[$_id]:-}" ]; then
        orphan_count=$((orphan_count + 1))
        orphan_ids="${orphan_ids:+$orphan_ids, }$_id"
      fi
    done
    shopt -u nullglob
    if [ "$orphan_count" -gt 0 ]; then
      _record warn "$orphan_count 个未注册目录在 modules/ 中（$orphan_ids）→ dk clean <id>"
    fi
  fi
}

# ─── [冲突检查] ───
check_conflicts() {
  _SEC_TITLE="冲突检查"
  _SEC_RESULTS=()
  local out
  if out=$(bash "$DK_ROOT/main/index.sh" --check-only 2>&1); then
    _record ok "无 alias / 保留字冲突"
  else
    _record err "存在冲突（运行 dk index 查看详情）"
    local line
    while IFS= read -r line; do
      [ -z "$line" ] && continue
      _SEC_RESULTS+=("detail"$'\t'"$line")
    done <<< "$out"
  fi
}

# ─── [仓库状态] ───
check_repo() {
  _SEC_TITLE="仓库状态"
  _SEC_RESULTS=()

  if [ -d "$DK_ROOT/.git" ] && have git; then
    local branch dirty_count ahead behind
    branch=$(git -C "$DK_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "?")
    _record ok "git 仓库（分支 $branch）"

    dirty_count=$(git -C "$DK_ROOT" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    if [ "$dirty_count" -eq 0 ]; then
      _record ok "工作区干净"
    else
      _record warn "工作区有 $dirty_count 处未提交修改"
    fi

    if git -C "$DK_ROOT" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
      ahead=$(git -C "$DK_ROOT" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)
      behind=$(git -C "$DK_ROOT" rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)
      if [ "$ahead" -eq 0 ] && [ "$behind" -eq 0 ]; then
        _record ok "与上游同步"
      elif [ "$behind" -gt 0 ]; then
        _record warn "落后上游 $behind 个提交（dk update）"
      else
        _record ok "领先上游 $ahead 个提交（未推送）"
      fi
    else
      _record warn "未设置上游分支"
    fi
  else
    _record warn "非 git 仓库（dk update 不可用）"
  fi

  if [ -f "$DK_ROOT/dev" ]; then
    _record warn "开发者模式已开启（dev 文件存在，dk update 将被跳过）"
  fi
}

# ─── [磁盘占用] ───
check_disk() {
  _SEC_TITLE="磁盘占用"
  _SEC_RESULTS=()
  have du || { _record warn "du 不可用，跳过磁盘检查"; return 0; }

  local _size
  if [ -d "$DK_ROOT/modules" ]; then
    _size=$(du -sh "$DK_ROOT/modules" 2>/dev/null | awk '{print $1}')
    _record ok "modules/ — $_size"
  else
    _record ok "modules/ — 尚未生成"
  fi
  if [ -d "$DK_ROOT/source-code" ]; then
    _size=$(du -sh "$DK_ROOT/source-code" 2>/dev/null | awk '{print $1}')
    _record ok "source-code/ — $_size"
  fi

  local junk_count=0 _j
  while IFS= read -r _j; do
    [ -z "$_j" ] && continue
    junk_count=$((junk_count + 1))
  done < <(find "$DK_ROOT/source-code" -maxdepth 4 -type d \( -name 'target' -o -name 'build' -o -name '__pycache__' \) 2>/dev/null)

  if [ "$junk_count" -gt 0 ]; then
    _record warn "$junk_count 处构建垃圾残留（dk build 会自动清理）"
  else
    _record ok "无构建垃圾残留"
  fi
}
