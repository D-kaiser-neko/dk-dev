# D-Kaiser Dev (`dk`)

Termux 环境下的模块化工具调度器。纯 Shell（bash）实现，零编译，把几十个零散脚本/二进制工具统一到一条 `dk` 命令下。

- 仓库：https://github.com/D-kaiser-neko/dk-dev
- 详细架构与 AI 开发规范：`docs/AI初始化提示.md`

```bash
dk list                       # 查看所有已注册工具与状态
dk binde -i archive.bin       # 按 id 调用
dk 解包 archive.bin           # 按别名调用（参数原样透传）
dk info krkr-pimg             # 查看单个工具详情
dk edit dos                   # 编辑工具对应的 module.json
dk status                     # 检查依赖 / 索引 / 产物 / 仓库健康状态
dk module auto                # 自动扫描当前 source 并生成/编辑 module.json
```

---

## 核心架构

### 三层数据模型

| 层 | 文件 | 手写 | 进 git | 说明 |
|---|---|---|---|---|
| 1 源码声明 | `source-code/<source>/module.json` | ✅ | ✅ | 定义工具 id、版本、类型、入口、别名、可选 subpath |
| 2 运行时索引 | `modules.json` | ❌ | ❌ | `dk index` 扫描生成，运行时 O(1) 查表 |
| 3 运行时产物 | `modules/<id>/<entry>` | ❌ | ❌ | 编译/复制得到的可执行文件（或脚本） |

**手写只有层 1**。`modules/` 与 `modules.json` 在 `.gitignore` 中，克隆后执行 `dk build` 或 `dk update` 即可重建。

### 命令分发模型

`dk.sh` 是极薄入口：

```
dk <cmd> [subcmd] [args...]
  │
  ├─ cmd 以 `_` 开头 → 拒绝（内部资源）
  ├─ main/<cmd>.sh 存在 → exec（扁平内置，优先）
  ├─ main/<cmd>/ 目录存在 → 分组内置：
  │    ├─ 有 subcmd 且 main/<cmd>/<subcmd>.sh 存在 → exec
  │    ├─ 无 subcmd → 运行 main/<cmd>/help.sh
  │    └─ 未知 subcmd → stderr 报错 + 提示 + 运行 help.sh（退出码 1）
  └─ 否则 → exec main/run.sh <cmd> [args...]（用户模块 fallback）
```

- **只支持两级嵌套**：`dk <cmd>` 或 `dk <cmd> <subcmd>`；子命令之后的参数透传给子命令脚本。
- **内建优先于用户模块**：`dk list` 永远走 `main/list.sh`，不会被同名用户模块劫持。
- **保留字集合**（动态发现，不硬编码）= `main/*.sh` 文件名 + `main/*/` 目录名（排除 `_*`）。当前：
  `build clean edit index info list logo module run status update which`
- 分组子命令（`auto`/`edit`/`help`/`trans`）**不是顶层保留字**，只在分组命名空间内生效；用户模块可以叫 `auto`（通过 `dk auto` 访问），但 `dk module auto` 访问内置。
- 每个内置脚本头部声明元数据，供 `logo.sh` 动态生成帮助、`help.sh` 列出子命令：

```bash
#!/usr/bin/env bash
#usage: dk build [-f] [-v] [id...]
#desc: 增量编译版本变动或产物缺失的工具
#order: 40
#version: 0.1.1
```

- `_` 前缀文件/目录（如 `main/_lib/common.sh`、`main/module/_internal/`）为内部资源：不参与分发、不进保留字、不进 logo/help。用户输入 `dk _lib` 会被直接拒绝。
- `dk`（无参数）→ `main/logo.sh`。
- `dk module` 或 `dk module help` → `main/module/help.sh`（退出码 0）。
- `dk module xxx`（未知子命令）→ stderr 输出错误与 `hint: dk module help`，stdout 输出帮助，**退出码 1**（在 `dk.sh` 内用子进程运行 help 后显式 `exit 1`，不要用 `exec` 吞掉退出码）。

### 目录结构（当前实际树）

```
dk-dev/
├── LICENSE
├── README.md
├── dev                         # 开发者标记（.gitignore）；存在时 dk update 跳过远程更新
├── dk.sh                       # 入口分发器
├── install.sh                  # 首次安装脚本（软链/权限/初始构建等）
├── modules.json                # 【.gitignore】生成索引
├── docs/
│   ├── AI初始化提示.md
│   ├── module(单).json
│   ├── module(多).json
│   ├── modules.json
│   └── 模板教程.md
├── main/
│   ├── _lib/
│   │   └── common.sh           # 颜色、宽字符宽度、对齐、截断（零 fork 实现）
│   ├── build.sh                # order 40
│   ├── clean.sh                # order 50
│   ├── edit.sh                 # order 11
│   ├── index.sh                # order 20
│   ├── info.sh                 # order 12
│   ├── list.sh                 # order 10
│   ├── logo.sh                 # order 999
│   ├── run.sh                  # order 0
│   ├── status.sh               # order 15
│   ├── update.sh               # order 30
│   ├── which.sh                # order 25
│   └── module/                 # 分组目录（order 35）
│       ├── auto.sh             # order 37
│       ├── edit.sh             # order 36（提供 edit_module_json 供 auto 复用）
│       ├── help.sh             # order 35
│       └── trans.sh            # order 39（JSON <-> 模板，可 source 调用）
├── modules/                    # 【.gitignore】产物（扁平目录）
│   ├── binde/binde
│   ├── c/c
│   ├── gitfast/gf
│   ├── go/go
│   ├── infile/infile
│   ├── krkr-pimg/pimg
│   ├── krkr-tjs/tjs2dec
│   ├── krkr-voice/krkr-voice
│   ├── nimail/mail.sh
│   ├── ons/ons
│   ├── python/python.py
│   ├── rust/rust
│   ├── shell/shell.sh
│   ├── spark-mcp/spark-mcp
│   └── t/t.sh
└── source-code/                # 源码与手写 module.json
    ├── binde二进制解包/{go.mod, main.go, module.json}
    ├── github加速/{gf, module.json}
    ├── infile文件注入/{infile.c, module.json}
    ├── krkr-extract-termux/
    │   ├── module.json
    │   ├── krkr_pimg_CG_merge/...
    │   ├── talk_to_voice/...
    │   └── tjs2Decompiler/...
    ├── ons解包go/{go.mod, main.go, module.json}
    ├── other/流量起飞.py           # 当前无 module.json（未注册）
    ├── spark-mcp/{Sparkdemo.go, go.mod, go.sum, module.json}
    ├── test/
    │   ├── module.json           # 多工具集：c/go/python/rust/shell
    │   ├── test-c/c.c
    │   ├── test-go/{go.mod, main.go}
    │   ├── test-python/python.py
    │   ├── test-rust/{Cargo.toml, Cargo.lock, src/main.rs}
    │   └── test-shell/shell.sh
    ├── test-tools/t.sh
    └── 临时邮箱/{mail.sh, module.json}
```

---

## 模块编写指南（核心）

### `source-code/<source>/module.json` 规范

- 每个 source 目录下**只有一份** `module.json`。
- **顶层直接是工具 map**：`{ "<id>": { ... }, ... }`。不要包 `tools` 字段，不要加 `schema_version`。
- 顶层 key 即工具 `id`：ASCII 短名（小写/数字/`-`/`_`/`.`），全局唯一，不能撞保留字。
- 一个 source 可以是单工具（1 个 key）或多工具（多个 key，按 `subpath` 区分构建目录或按文件区分脚本）。

字段：

| 字段 | 必填 | 类型 | 说明 |
|---|---|---|---|
| `version` | ✅ | string | semver；`dk build` 据此判断是否重编 |
| `type` | ✅ | string | `go` / `c` / `rust` / `python` / `shell` / `binary` |
| `entry` | ✅ | string | `modules/<id>/` 下产物名；Go/Rust 编译产物名必须与 `entry` 一致 |
| `subpath` | ❌ | string | 工具集内子目录（相对 source 根）；单工具/同目录多脚本省略 |
| `aliases` | ❌ | string[] | 别名，全局唯一（不能撞其他 id/alias/保留字） |
| `description` | ❌ | string | 一句话描述 |
| `passthrough` | ❌ | bool | 默认 `true`，保留字段 |

示例：单工具（`binde`）

```json
{
  "binde": {
    "version": "0.1.0",
    "type": "go",
    "entry": "binde",
    "aliases": ["binde解包", "解包"],
    "description": "binde 二进制解包工具",
    "passthrough": true
  }
}
```

示例：子目录工具集（`krkr-extract-termux`，注意 `entry` 可与 id 不同）

```json
{
  "krkr-pimg": {
    "version": "2.0.0",
    "type": "rust",
    "entry": "pimg",
    "subpath": "krkr_pimg_CG_merge",
    "aliases": ["krkr-CG"],
    "description": "krkr PSB 图像/CG 提取与合并"
  },
  "krkr-tjs": {
    "version": "0.5.0",
    "type": "rust",
    "entry": "tjs2dec",
    "subpath": "tjs2Decompiler",
    "aliases": ["tjs2"],
    "description": "krkr2/krkrz tjs2 字节码反编译"
  },
  "krkr-voice": {
    "version": "0.1.0",
    "type": "rust",
    "entry": "krkr-voice",
    "subpath": "talk_to_voice",
    "aliases": ["talk-to-voice"],
    "description": "krkr 语音提取/合成"
  }
}
```

示例：同目录多脚本（`test/` 内各自 `subpath` 指向子目录；若脚本直接在 source 根则可省略 `subpath`）

### `modules.json`（生成索引，稳定契约）

由 `dk index` 生成、`.gitignore` 忽略，是 `dk <name>` / `dk list` / `dk info` / `dk status` / `dk edit` 的唯一读取源：

```json
{
  "generated_at": "2026-12-17T12:00:00+08:00",
  "tools": {
    "binde": {
      "path": "modules/binde/binde",
      "version": "0.1.0",
      "type": "go",
      "description": "binde 二进制解包工具",
      "aliases": ["binde解包", "解包"],
      "source": "binde二进制解包"
    }
  },
  "alias_index": {
    "binde": "binde",
    "binde解包": "binde",
    "解包": "binde"
  }
}
```

- `tools.<id>.path` = `modules/<id>/<entry>`（索引里不存 `entry`，直接拼好 path）
- `alias_index` 同时包含 id 与 aliases → canonical id；运行时查这一张表。
- `source` 字段保留，用于 `dk list` 分组与 `dk edit` 反查 source。
- **兼容性契约**：`module.json` 内部格式可随 `index.sh` 演进调整，只要 `index.sh` 产出同样的 `modules.json` 结构，下游不受影响。

### 各 `type` 构建规则（`dk build`）

`<work_dir>` = `source-code/<source>`（有 `subpath` 时拼上 `/<subpath>`）。产物统一输出到 `modules/<id>/<entry>`。

| type | 动作 |
|---|---|
| `go` | `cd <work_dir> && go build -o <out> .` |
| `c` | `cd <work_dir> && gcc -o <out> *.c` |
| `rust` | `cd <work_dir> && cargo build --release`，复制 `target/release/<entry>` 到 `<out>` |
| `python` | 复制 `<work_dir>/<entry>` 到 `<out>`；若首行无 `#!` 自动补 `#!/usr/bin/env python3`；`chmod +x` |
| `shell` | 复制 `<work_dir>/<entry>` 到 `<out>`；若首行无 `#!` 自动补 `#!/usr/bin/env bash`；`chmod +x` |
| `binary` | 复制 `<work_dir>/<entry>` 到 `<out>`；`chmod +x` |

构建后清理：`target/`、`build/`、`__pycache__/`、`*.o`、`*.tmp`（仅黑名单清理，不碰源码/资源文件）。

`dk build` 细节：
- 支持 `-f/--force` 强制重编；`-v/--verbose` 透传所有编译输出。
- 默认 Rust 在 TTY 下实时透传 `cargo build` 输出（6 空格缩进），其他类型静默（完成后原地显示 `✓ ok / ✗ 失败`）；非 TTY 一律静默以免污染日志。
- 失败时静默模式显示日志最后 20 行；流式模式不重复打印。
- 进度条 `[████░░░░] 当前/总数  ID  TYPE 状态`；结束后有汇总，失败返回非零。
- 仅当成功编译数 > 0 或索引不存在时重建 `modules.json`。

### 别名、保留字与冲突校验

- `dk index` 与 `dk build` 预检（`index.sh --check-only`）均做校验：
  1. id 全局唯一
  2. aliases 全局唯一（不能撞其他 id）
  3. id + aliases 不能撞保留字（`main/*.sh` 名 + `main/*/` 目录名，排除 `_*`）
- 冲突时**中断并报错**，输出冲突双方与具体名字；`update/build` 不继续编译，`index` 不覆盖旧索引。
- 保留字通过动态扫描得到；新增 `main/<name>.sh` 或 `main/<group>/` 后自动成为保留字。

---

## 交互式模块编辑

### `dk module auto [source]`

- 省略 `source` 时，要求当前目录在 `source-code/<source>/` 下（子目录也可，自动取第一层）。
- 若 `module.json` **已存在** → 自动进入编辑模式（调用 `edit_module_json`）。
- 若不存在 → 扫描目录生成预填 JSON，转模板打开编辑器，保存后校验、写入、校验冲突、重建索引、自动 `build` 该 source 下所有 id。
- 扫描优先级：
  1. 根有 `go.mod` / `Cargo.toml` / `*.c` → 单工具
  2. 顶层 `*.sh` / `*.py` → 每个脚本一工具（无 subpath）
  3. 子目录：含构建文件 → 构建工具（`subpath`=目录名）；含 `*.sh`/`*.py` → 脚本工具（`subpath`=目录名，`entry`=脚本文件名）
  - 排除隐藏目录、`target`、`build`、`node_modules`、`__pycache__`
- 预填规则：
  - `version` = `"0.0.1"`，`aliases` = `[]`，`passthrough` = `true`，`description` 留空
  - Go：id/entry 取 `go.mod` 中 `module` 行最后一段（注意：`module` 路径必须带斜杠，如 `module dk/go`，否则 `go build` 报 invalid module path）
  - Rust：id/entry 取 `Cargo.toml` 的 `[package] name`
  - C：单 `.c` 文件取去后缀名；多个 `.c` 取目录名
  - Python/Shell：id 取脚本去后缀，`entry` 为带后缀文件名
- 新建场景调用 `edit_module_json` 时传 `force_save=1`：用户直接退出编辑器也会保存（认可预填内容）。

### `dk module edit <source>` / `dk edit <name>`

- `dk edit <name>`：name 可为工具 id、alias 或 source 名。优先查 `modules.json` 的 `alias_index` → `source`；查不到则当作 source 名；找到后 exec `main/module/edit.sh <source>`。
- `main/module/edit.sh` 核心函数 `edit_module_json source init_json [force_save]`：
  1. JSON → 模板（`trans.sh`）
  2. `$VISUAL`/`$EDITOR`（回退 nano/vim/vi）打开模板
  3. 若 `force_save != 1` 且模板无变化（`cmp`）→ 打印“无改动，退出”，不写文件、不 build
  4. 模板 → JSON，校验：非空、`version/type/entry` 必填、`type` 合法
  5. 写入 `module.json`（先备份）；调用 `index.sh --check-only`；冲突则恢复备份（或删除新建文件）并退出 1
  6. 重建索引；自动 `build.sh <该 JSON 中所有 id>`
- 注意：`module.json` 是 source 级别的。编辑 `krkr-extract-termux` 下任一工具都会打开包含全部 3 个工具块的模板。

### 模板格式（`main/module/trans.sh`）

不填充冒号对齐，纯 `key: value`：

```
# 工具 1
name: c
alias:
version: 0.0.1
type: c
entry: c
subpath: test-c
passthrough: true
description:

# 工具 2
name: go
alias:
version: 0.0.1
type: go
entry: go
subpath: test-go
passthrough: true
description:
```

- `alias` 用英文逗号分隔；为空输出 `[]`
- `subpath`/`description` 为空时从 JSON 省略对应字段
- `passthrough` 默认输出 `true`
- `trans.sh` 可被 `source`（仅定义 `json_to_template` / `template_to_json`），也可 CLI：`dk module trans to-template <file>` / `to-json <file>`

---

## 其余内置命令

| 命令 | 说明 |
|---|---|
| `dk <name> [args...]` | 查 `modules.json.alias_index` → `tools[id].path`，按 `type` 分派执行（python→`python3`，shell→`bash`，其他直接 exec）；工作目录保持用户 `$PWD`，stdio/退出码透传，注入 `DK_ROOT` |
| `dk list` | 读 `modules.json`，按 `source` 分组展示 SOURCE/ID/VER/TYPE/STATUS/DESCRIPTION；`stat` 产物判断 `ready`/`needs_build`；支持 CJK 宽字符对齐与终端宽度截断 |
| `dk info <id>` | 显示单个工具：ID、描述、版本、类型、别名、来源、产物路径、大小、修改时间、权限、状态；支持 id/alias |
| `dk status` | 健康检查分节：环境依赖（按实际 type 动态检查 go/gcc/cargo/python3、jq/git/figlet）、索引一致性（mtime、版本漂移、产物缺失、modules 多余目录）、冲突检查（`index.sh --check-only`）、仓库状态（git 分支/脏/领先落后/dev）、磁盘占用与构建垃圾残留；退出码 0 全 ok / 1 有 warn / 2 有 error |
| `dk which <name>` | 输出可执行文件完整路径（id 或 alias），入口缺失/未知报错 |
| `dk update [1\|2\|3\|4]` | 从 GitHub 拉取最新源码并覆盖工作树；`dev` 文件存在则跳过；四路 gh-proxy 前缀（1 默认 `gh-proxy.org`，2 `v4`，3 `v6`，4 `cdn`），失败自动回退原始地址；`git clone --depth 1 --progress` 到临时目录 → `git archive HEAD \| tar -x -C $DK_ROOT`（保留 `modules/`、`modules.json`、`.git/`）→ 赋权（应用 `find main -name '*.sh' -exec chmod +x` 覆盖嵌套目录）→ 重建索引 |
| `dk build [-f] [-v] [id...]` | 见上文构建规则 |
| `dk clean [id]` | 删除整个 `modules/` 或单个 `modules/<id>/`（不删索引） |
| `dk logo` | figlet slant 彩色字符画 + 版本 + 仓库地址 + 动态用法（扁平脚本按 `#order` 排序，分组折叠为一行并列出子命令，排除 `help` 与 `_*`）+ 文档路径 + `dev` 提醒；非 TTY 关闭颜色 |
| `dk module` / `dk module help` | 动态扫描 `main/module/*.sh` 的 `#desc`/`#order` 列出子命令 |

### `dk update` 线路

```bash
dk update        # 1: https://gh-proxy.org/
dk update 2      # 2: https://v4.gh-proxy.org/（IPv4 优选，推荐）
dk update 3      # 3: https://v6.gh-proxy.org/（IPv6 镜像）
dk update 4      # 4: https://cdn.gh-proxy.org/（CDN 节点）
dk update --help
```

---

## 首次安装与使用

```bash
pkg install jq git
# 可选：pkg install figlet（logo 字符画）
# 按需：pkg install golang clang rust python

git clone https://github.com/D-kaiser-neko/dk-dev.git ~/dk-dev
cd ~/dk-dev

# 可用 install.sh 完成软链/赋权等初始化（若存在）：
# ./install.sh
# 或手动：
ln -s ~/dk-dev/dk.sh $PREFIX/bin/dk
chmod +x dk.sh main/*.sh main/module/*.sh

dk index
dk build
dk list
```

`dk.sh` 会在 exec 具体脚本前按需 `chmod +x`（只针对即将执行的那一个），但分组内脚本被其他脚本直接调用时需要事先可执行，或用 `source` 复用函数（`trans.sh`/`edit.sh` 已按此设计）。

---

## 性能与实现约定（给后续开发者/AI）

1. **避免 fork 爆炸**（Termux 上每次 fork 昂贵）：
   - 不要用 `$(printf '%d' "'$c")` 逐字符算宽度；`_lib/common.sh` 使用 `printf -v` 内建，并提供全局 `_DW`。
   - 对齐输出优先用变量写入函数 `pad_to VAR STR WIDTH` / `trunc_to VAR STR MAX`，避免 `$(pad ...)` 子 shell。
   - 多文件元数据提取用单次 `awk`（如 `logo.sh`），不要每文件 × 每字段调用 `sed|tr|head`。
   - 文件名/去后缀用参数扩展 `${f##*/}`、`${name%.sh}`，不要 `basename` 子进程。
   - 纯 ASCII 字符串宽度 = `${#s}`，无需遍历。
2. **CJK 宽字符**：`dwidth`/`pad_to`/`trunc_to` 处理中文/全角占 2 列；`#usage:` 必须写 ASCII 命令签名（中文放 `#desc:`），否则 `printf %-*s` 会错位。
3. **颜色与进度**：全部检测 `[ -t 1 ]`，非 TTY 关闭颜色/流式输出，便于管道与日志。
4. **脚本头部元数据**：`#usage:`、`#desc:`、`#order:`、`#version:`；无 `#desc:` 的脚本不出现在 logo/help。`#order` 小的排前面（如 run=0，logo=999）。
5. **`_` 前缀 = 内部**：统一用于文件与目录（`_lib/`、`_anything.sh`），分发/保留字/logo/help 全部跳过。
6. **依赖**：核心依赖仅 `jq`、bash；可选 `git`（update）、`figlet`（logo）、对应编译器。`status` 会按实际出现的 `type` 动态检查编译工具。
7. **终端宽度**：`list.sh` 读取 `$COLUMNS`（回退 `tput cols`/80）截断 DESCRIPTION，防止窄屏折行冲散表格。

---

## 常见问题

**Q: `dk <name>` 报 "no index"？**
运行 `dk index`（或 `dk build`/`dk update` 重建）。

**Q: `dk <name>` 报 "entry missing"？**
索引登记了但 `modules/<id>/<entry>` 不存在，运行 `dk build <id>`。

**Q: `dk list` 显示 `needs_build`？**
同上，或产物被 `dk clean` 删除。

**Q: 改了 `module.json` 但 `dk list` 没变化？**
手动 `dk index`，或 `dk build`（其结束时会重建索引）。

**Q: 为什么 `modules/` 与 `modules.json` 不在 git？**
派生数据。源码与手写清单在 `source-code/`，`dk build`/`dk update`/`dk index` 可完全重建。

**Q: Python/Shell 脚本没写 shebang 会怎样？**
`dk build` 复制到 `modules/` 时会自动补 `#!/usr/bin/env python3` 或 `#!/usr/bin/env bash`；`dk run` 也会按索引里的 `type` 用对应解释器执行。

**Q: alias 与保留字冲突怎么办？**
`dk index` / `dk build` 预检会报错指出双方；改掉其一后重跑。

**Q: 如何在本地开发时不覆盖未推送改动？**
创建空文件 `dev`（已 `.gitignore`）：`dk update` 会拦截并退出，`dk logo` 底部有黄字提示。要更新时删掉 `dev` 或手动 `git pull`。

**Q: Rust 的 `entry` 为什么和 id 不一样（如 `krkr-pimg` → `pimg`）？**
`entry` 必须匹配 `Cargo.toml` 的 `[[bin]] name`（或 `[package] name`）；`dk build` 按 `target/release/<entry>` 复制。

**Q: `source-code/other/` 为什么没出现在列表？**
当前只有 `流量起飞.py`、无 `module.json`，未注册。可在该目录执行 `dk module auto` 生成并注册。

---

## 给接手 AI Agent 的检查清单

写新代码或改脚本时请先核对：

1. 任何新内置扁平命令：`main/<name>.sh`，头部四行元数据，`chmod +x`；自动成为保留字，`dk logo`/`help` 自动发现。
2. 任何新分组：`main/<group>/help.sh`（元数据来源）+ 子命令 `main/<group>/<sub>.sh`；`dk.sh` 无需修改；保留字只占用 `<group>`，子命令名不占顶层。
3. 内部共享代码放 `main/_lib/` 或 `main/<group>/_internal/`，并 `source` 引用；避免直接执行内部脚本。
4. 修改 `module.json` 结构时，只需更新 `main/module/trans.sh` 与 `main/index.sh` 的解析；**不要改变 `modules.json` 的结构字段**。
5. `dk update` 覆盖后赋权要覆盖嵌套：`find "$DK_ROOT/main" -type f -name '*.sh' -exec chmod +x {} +`。
6. 所有对外命令的退出码约定：成功 0；一般失败 1；`dk status` 用 0/1(warn)/2(error)。
7. 别引入重型依赖或破坏零编译特性；保持 bash + jq 为主。
8. 新增工具后自测：`dk index --check-only` → `dk build <id>` → `dk list` → `dk <id>`。

---

## License

[MIT](LICENSE)