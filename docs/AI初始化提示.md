# `dk-dev` 架构与开发规范（AI Agent / 开发者初始化必读）

> 项目：D-Kaiser Dev (`dk`) — Termux 模块化工具调度器。Bash + jq，零编译、零重型依赖。
> 本文件是架构权威摘要；任何接手写代码的 AI Agent / 开发者必须严格遵守本文的目录、函数签名、退出码与性能约定。

---

## 1. 定位与设计原则

- `dk` 是**调度器/框架**，不是业务工具箱。仓库默认只保留框架代码 + `source-code/test/` 回归测试源。
- 业务工具通过 `dk module create` / `dk module auto` 进入 `source-code/<source>/`，由 `dk build` 构建。（外部 `dk install` 暂搁置，不预建目录。）
- 用户命令：`dk <cmd> [subcmd...] [args...]`；用户工具：`dk <name> [args...]`（id 或 alias）。
- 不修改用户 `$PWD`，参数原样透传，stdio 与退出码透传。

| 原则 | 说明 |
|---|---|
| 薄入口 | `dk.sh` 只做路径解析、内部前缀拒绝、两级分发与 exec，不含业务逻辑 |
| 函数式复用 | 内部脚本只定义函数，由调用方 source；禁止把内部子脚本当独立进程反复 exec |
| 双模式脚本 | 既被 source 又可直接执行的文件，末尾用 `BASH_SOURCE[0] == $0` 守护入口 |
| `_` 前缀 = 内部 | 不参与分发、不进保留字、不进 logo/help；`dk _xxx` 直接拒绝 |
| API 化 `_lib` | 共享函数把动作/上下文作为参数传入（如 `progress_prefix "building" ...`），禁止硬编码场景文字 |
| 数据/UI 分离 | 查询函数无 UI 输出；展示函数接收参数化上下文；错误日志展示由调用方负责 |
| 契约稳定 | `modules.json` 结构是稳定契约；`module.json` 内部格式可随 `index.sh` 演进 |
| TTY 感知 | 颜色/进度条/清行/figlet 非 TTY 自动退化 |
| 热路径零 fork | `printf -v`、`${f##*/}`、单次 `jq -s`/`awk`；禁止逐字符 `$(printf)`、逐文件 `sed\|tr\|head` |
| 元数据单点权威 | `meta.json` 的 `name`（或扁平脚本注释）为显示与路由权威；name 必须与物理名一致 |
| 两层嵌套 | 只支持 `dk <cmd>` 与 `dk <cmd> <subcmd>`；之后参数全部透传 |
| 保留字动态 | = `main/*.sh` 名 + `main/*/` 目录名，排除 `_*`；分组子命令名不占顶层保留字 |
| 退出码 | 0 成功；1 一般失败；`dk status`：0 全 OK / 1 warn / 2 error |

## 2. 目录结构

```text
dk-dev/
├── dk.sh                     # 唯一入口（极薄分发器）
├── install.sh                # 首次安装（赋权/软链/初始 index）
├── dev                       # 开发者标记（.gitignore）；存在时 dk update 跳过
├── modules.json              # 【.gitignore】生成索引（稳定契约）
├── docs/                     # 本文件 + 模板 + 教程
├── main/
│   ├── _lib/                 # common.sh / logo.sh / meta.sh / tools.sh（永不直接 exec）
│   ├── index.sh logo.sh run.sh info.sh which.sh edit.sh   # 扁平命令（头部注释元数据）
│   ├── list/                 # meta.json + main.sh + 查找.sh + 显示.sh
│   ├── build/                # meta.json + main.sh + _lib/{build_tool,clean_junk,progress}.sh
│   ├── clean/                # meta.json + main.sh + 清理.sh + 白名单.json
│   ├── status/               # meta.json + main.sh + 查找.sh + 显示.sh
│   ├── update/               # meta.json + main.sh + 下载.sh + 检测.sh + version.json
│   └── module/               # 分组：meta.json + main.sh + help.sh + auto/edit/trans/create
│       └── _lib/             # 定位.sh / 校验.sh / 扫描.sh
├── modules/                  # 【.gitignore】运行时产物（<id>/<entry>）
└── source-code/
    └── test/                 # 唯一内建回归测试源（c/go/python/rust/shell/t）
```

## 3. 入口分发（dk.sh）

```text
1) 无参数 → exec main/logo.sh
2) cmd 以 _ 开头 → stderr 报错，exit 1
3) main/<cmd>/ 存在且 $#>=1：sub=$1；sub 以 _ 开头拒绝；
   main/<cmd>/<sub>.sh 存在 → shift 后 exec（剩余参数透传）
4) main/<cmd>/main.sh 存在 → exec（剩余全部参数；未知 sub 由 main.sh 报错）
5) main/<cmd>.sh 存在 → exec（扁平命令）
6) 否则 → exec main/run.sh <cmd> [args...]
```

- exec 前按需 chmod +x（只 chmod 即将执行的那一个）；`DK_ROOT` 用 `readlink -f "$0"` 解析并 export。
- 分组 `main.sh` 约定（以 module 为例）：`""/help/list` → show_help，exit 0；`_` 开头拒绝 exit 1；未知 → stderr `error: 未知子命令：module <sub>` + `hint: dk module help`，stdout show_help，**显式 exit 1**（不要 exec 吞退出码）。
- 当前保留字：`build clean edit index info list logo module run status update which`。

## 4. 元数据

- 目录命令/分组：`main/<cmd>/meta.json`；分组子命令：`main/<group>/<sub>.meta.json`。
- Schema：`{name, usage, desc, order, version}`；`name` 必须与目录/文件名一致（index/status 校验）；`usage` 纯 ASCII（列宽 = `${#usage}`），中文放 `desc`。
- order 建议：run 0 / list 10 / edit 11 / info 12 / status 15 / index 20 / which 25 / update 30 / module 35（auto 36 / edit 37 / create 38 / trans 39）/ build 40 / clean 50 / logo 999。
- 加载：`jq -s 'map({key:.name, value:del(.name)}) | from_entries' main/*/meta.json`（一次 fork）；分组子命令排除 help。
- 扁平脚本过渡：头部 `#usage/#desc/#order/#version` 注释，`_lib/meta.sh` 提供 `load_metas_from_comments` 回退。

## 5. 模块清单与索引契约

### module.json（手写，进 git）

顶层直接是工具 map；不要包 `tools`、不要 `schema_version`。字段：

| 字段 | 必填 | 说明 |
|---|---|---|
| version | ✅ | semver；改动递增；build 据此判断重编 |
| type | ✅ | go / c / rust / python / shell / binary |
| entry | ✅ | modules/<id>/ 下产物名；Go/Rust 与编译产物名一致 |
| subpath | ❌ | 工具集内子目录（相对 source 根） |
| aliases | ❌ | 全局唯一 |
| description | ❌ | 展示用 |
| passthrough | ❌ | 默认 true（保留字段） |

### modules.json（生成，.gitignore，稳定契约，顶层字段不得变）

```json
{
  "generated_at": "...",
  "tools": { "<id>": {"path": "modules/<id>/<entry>", "version": "...", "type": "...", "description": "...", "aliases": [], "source": "..."} },
  "alias_index": { "<id或alias>": "<canonical id>" }
}
```

### 构建规则

| type | 动作 |
|---|---|
| go | `(cd <work_dir> && go build -o <out> .)` |
| c | `(cd <work_dir> && gcc -o <out> *.c)` |
| rust | `cargo build --release`；复制 `target/release/<entry>` |
| python | 复制；无 `#!` 补 `#!/usr/bin/env python3`；chmod +x |
| shell | 复制；无 `#!` 补 `#!/usr/bin/env bash`；chmod +x |
| binary | 复制；chmod +x |

构建后 `clean_junk`（黑名单）：`rm -rf target build __pycache__`；`find -maxdepth 2 \( -name '*.o' -o -name '*.tmp' \) -delete`。不碰源码/资源/产物。

## 6. `_lib` API 契约（按签名实现；只定义函数，永不直接 exec）

### common.sh
颜色变量 `C_RESET C_BOLD C_DIM C_RED C_GREEN C_YELLOW C_BLUE C_CYAN C_MAGENTA C_GRAY C_SKY C_LINK`（非 TTY 全空）；`_DW`；`_dwidth_calc <str>`（零 fork，CJK 按 2 列）；`dwidth`（兼容，会 fork，新代码禁用）；`pad_to <var> <str> <width>`；`trunc_to <var> <str> <max>`；`err/warn/info <msg>`（stderr：`error:/warn:/· `）；`ok <msg>`（stdout `✓ `）；`have <cmd>`；`require <cmd> <hint>`（缺失 err + exit 1）。

### logo.sh
`show_logo [--no-color] [--font <name>]`：TTY figlet `-f slant -w 120 "D-kaiser-dev"` 三色渐变；非 TTY 单行降级；未装 figlet 降级提示。

### meta.sh
`load_metas`（main/*/meta.json → `_METAS_JSON`）；`load_metas <group>`（排除 help）；`meta_field <id> <field>`；`load_metas_from_comments`（一次 awk 扫头部注释）。

### tools.sh
`get_tool_id <name>`（找不到 err+exit 1）；`get_tool_field <id> <field>`；`get_tool_path <name>`；`list_tool_ids`（按 source,name 排序）；`tool_exists <name>`（返回码）。无 UI 输出。

### build/_lib/progress.sh（第二处复用时整体提升 main/_lib/）
`progress_bar <cur> <total> [width=16]`；`progress_prefix <label> <cur> <total> <id> [type]`（TTY `[██░]  3/6  building  c  go`；非 TTY `[3/6] building c go`）；`progress_status_ok/skip/fail`；`progress_inline`；`progress_clear`。label 枚举英文（building/cleaning/downloading/installing/updating），由参数传入；`_PROG_TTY` source 时一次判断；非 TTY 全退化。

## 7. 双模式脚本

必须双模式：`module/help.sh`（show_help）、`module/edit.sh`（edit_module_json）、`module/trans.sh`（json_to_template/template_to_json）。`_lib/*` 不双模式。`module/auto.sh` 为独立入口，扫描函数拆在 `module/_lib/扫描.sh` 供 create 复用。

## 8. 关键命令行为

- **build**：预检 `index.sh --check-only` → 一次 jq -s 收集 → need_compile（-f / 无索引 / 版本漂移 / 产物缺失）→ 主循环（流式条件：`-v` 或 rust+TTY；`PIPESTATUS[0]` 取编译退出码；失败静默模式 tail -20 日志）→ 汇总 → success>0 或无索引时重建索引 → failed>0 exit 1。
- **edit_module_json <source> <init_json> [force_save]**：编辑器（$VISUAL/$EDITOR 回退 nano/vim/vi）→ force_save!=1 且 cmp 无改动 → 不保存退出 → 解析校验 → 备份写入 → `index.sh --check-only` 失败恢复/删除 → index → build 该清单所有 id。auto 新建传 force_save=1。
- **auto**：resolve_source（$1 或 pwd 推导）→ 已有清单进编辑；否则扫描（根构建文件 / 顶层脚本 / 子目录构建单元 / 子目录脚本；排除 .* target build node_modules __pycache__）→ 预填（version=0.0.1, aliases=[], passthrough=true, description=""；Go id 取 go.mod module 最后一段，Rust 取 Cargo package name，C 单文件去后缀/多文件用目录名，脚本 id 去后缀 entry 带后缀）→ force_save=1 编辑保存。
- **run**：alias_index 查 id → path/type → 缺失 err + hint `dk build <id>` → chmod → 按 type 分派（python→python3，shell→bash，其他 exec）。
- **index**：id 全局唯一 / id+aliases 全局唯一 / 不撞保留字 / id 字符集 / meta.name 与物理名一致；冲突 stderr 输出双方，exit 1 不写索引；生成临时文件原子 rename。
- **status**：五节（环境依赖 / 索引一致性 / 冲突 / 仓库 / 磁盘）计数 ok/warn/err；退出码 2/1/0。
- **update**：dev 拦截 exit 1 → 线路（version.json 4 前缀，--help exit 0，未知 exit 1）→ clone 镜像失败回退原始 → `git archive HEAD | tar -x`（保留 modules/、modules.json、.git/）→ 递归 `find main -name '*.sh' -exec chmod +x` → index（失败 warn 不中断）。
- **clean**：无参清空 modules/（白名单.json 保护路径，当前空）；指定 id 删 modules/<id>/，不存在 err exit 1。

## 9. 性能与 Termux 细则

1. 禁止 fork 爆炸：`printf -v` 代替 `$(printf ...)`；`${f##*/}` 代替 basename；多文件 meta 一次 `jq -s`/awk；对齐用 pad_to/trunc_to 写变量；分隔线用内建循环。
2. CJK 宽度按 2 列；usage 纯 ASCII。
3. 非 TTY：颜色空、进度退化、logo 单行；管道/日志无 ANSI。
4. `dk` / `dk list` 热路径目标 < 0.5s 量级。
5. 错误写 stderr；help/正常输出写 stdout；未知命令报错后仍输出 help 但 exit 1。

## 10. Do & Don't

**必须**：按 §3 分发与 §6 签名；_lib 参数化上下文；source 引用内部函数；双模式守护；修改 module.json 后 `--check-only → 写 → index → build`，冲突回滚；update 递归赋权；改动后跑回归。

**禁止**：module.json 包 tools / 加 schema_version；改 modules.json 顶层契约；_lib 硬编码场景词；`$(pad ...)` 子 shell、逐字符 fork；提交 dev / modules/ / modules.json；未知子命令 exit 0 或 exec 吞退出码；dk.sh 加业务逻辑；分组子命令占顶层保留字；改产物路径约定；clean_junk 误删源码；test 之外旧业务源码留在默认树。

## 11. 回归自查（提交前）

```bash
bash -n $(find . -name '*.sh')          # 全部语法通过
dk index --check-only && dk index       # 校验 + 合法索引
dk build -f c go python rust shell t    # 6 工具全成功（缺工具链时记录原因）
dk c; dk go; dk python; dk rust; dk shell; dk t   # 各输出「<lang> 测试通过」
dk; dk list; dk list all
dk list help; echo $?                   # 0
dk list foo; echo $?                    # 1
dk module; dk module help; dk module list          # 均 0
dk module foo; echo $?                  # 1（stderr error+hint，stdout help）
dk which c; dk info c; dk edit test
dk status; echo $?                      # 0/1/2
dk update --help; echo $?               # 0
cd source-code/test && rm module.json && EDITOR=true dk module auto   # 扫描出 6 工具并编译
```
