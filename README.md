# D-Kaiser Dev (`dk`)

Termux 环境下的模块化**工具调度器/框架**。纯 Bash + jq 实现，零编译、零重型依赖，把零散脚本/二进制工具统一到一条 `dk` 命令下。

- 仓库：<https://github.com/D-kaiser-neko/dk-dev>
- 架构与开发规范：`docs/AI初始化提示.md`
- 模块清单教程：`docs/模板教程.md`

> **定位**：`dk` 是调度器，不是业务工具箱。仓库默认只保留框架代码 + `source-code/test/` 回归测试源；业务工具通过 `dk module create` / `dk module auto` 进入 `source-code/<source>/`，再由 `dk build` 安装构建。（外部 `dk install` 暂搁置，计划中。）

```bash
dk list                       # 查看已注册工具与状态
dk list all                   # 每个工具的全字段详情
dk build                      # 增量编译版本变动/产物缺失的工具
dk c                          # 调用工具（id 或别名，参数原样透传）
dk info c                     # 查看单个工具详情
dk edit test                  # 编辑工具对应的 module.json
dk module auto                # 自动扫描当前 source 并生成/编辑 module.json
dk status                     # 检查依赖 / 索引 / 产物 / 仓库健康状态
```

---

## 快速开始

### 依赖

```bash
pkg install jq git          # 必需
pkg install figlet          # 可选，dk logo 字符画
```

构建工具按需安装（`dk status` 会扫描 `source-code/` 实际出现的 type，提示缺哪些）：

| type | 依赖 |
|---|---|
| go | `pkg install golang` |
| c | `pkg install clang`（提供 gcc） |
| rust | `pkg install rust` |
| python | `pkg install python` |
| shell / binary | 无 |

### 安装

```bash
git clone https://github.com/D-kaiser-neko/dk-dev.git ~/dk-dev
cd ~/dk-dev
./install.sh                # 赋权 + 软链 dk + 初始索引
dk build                    # 首次构建
dk list
```

`install.sh` 在 Termux 下软链到 `$PREFIX/bin/dk`，其他环境软链到 `~/.local/bin/dk`。也可手动：`ln -s ~/dk-dev/dk.sh $PREFIX/bin/dk` 或 `alias dk=~/dk-dev/dk.sh`。`dk.sh` 执行脚本前会按需 `chmod +x`。

---

## 命令

| 命令 | 说明 |
|---|---|
| `dk <工具> [参数...]` | 调用工具（id 或别名，参数原样透传，不 chdir，stdio/退出码透传） |
| `dk list [all]` | 表格列出工具与编译状态；`all` 全字段详情 |
| `dk info <id>` | 单个工具详情 |
| `dk which <name>` | 工具名 → 可执行文件完整路径 |
| `dk edit <name>` | 编辑工具对应的 module.json（id / alias / source 均可） |
| `dk status` | 系统健康检查（依赖/索引/冲突/仓库/磁盘），退出码 0/1/2 |
| `dk index [--check-only]` | 重建 modules.json（含冲突校验）；`--check-only` 只校验不写 |
| `dk build [-f] [-v] [id...]` | 增量编译；`-f` 强制重编；`-v` 显示编译输出 |
| `dk clean [id]` | 清理产物（省略 id 清空整个 modules/） |
| `dk update [1\|2\|3\|4]` | 拉取最新源码并赋权（可选镜像线路） |
| `dk module <subcommand>` | 模块清单管理（见下） |
| `dk logo` | 帮助信息（无参数时默认行为） |

### `dk module` 子命令

| 子命令 | 说明 |
|---|---|
| `dk module auto [source]` | 自动扫描目录生成预填 module.json（已存在则进编辑）；新建时无改动也保存 |
| `dk module edit <source>` | 模板化编辑 module.json（无改动不保存；冲突自动回滚；保存后自动 index + build） |
| `dk module trans <to-template\|to-json> <file>` | 模板 ↔ JSON 双向转换 |
| `dk module create -i <path> -name <id> [-alias <a>]` | 一键创建：复制源码到 source-code/，扫描生成清单并编译 |
| `dk module help` / `dk module list` | 子命令帮助 |

### `dk update` 线路

```bash
dk update        # 线路 1: https://gh-proxy.org/（默认）
dk update 2      # 线路 2: https://v4.gh-proxy.org/（IPv4 优选，推荐）
dk update 3      # 线路 3: https://v6.gh-proxy.org/（IPv6 镜像）
dk update 4      # 线路 4: https://cdn.gh-proxy.org/（CDN 节点）
```

前缀配置在 `main/update/version.json`。镜像失败自动回退原始 GitHub 地址。更新用 `git archive | tar` 覆盖工作树（`modules/`、`modules.json`、`.git/` 天然保留），递归赋权 `main/` 下所有 `.sh`，完成后自动重建索引。

### 退出码

- 一般命令：`0` 成功 / `1` 失败（未知子命令也是 1，stderr 有 error+hint，stdout 仍输出 help）
- `dk status`：`0` 全部正常 / `1` 有 warn / `2` 有 error，适合 `dk status || dk build`

---

## 核心架构

### 薄入口 + 两级分发

`dk.sh` 只做路径解析、内部前缀拒绝、分发与 `exec`：

```text
dk [cmd] [args...]
 1) 无参数            → exec main/logo.sh
 2) cmd 以 _ 开头     → 拒绝（内部资源），exit 1
 3) main/<cmd>/ 存在且有参数：
      sub 以 _ 开头   → 拒绝
      main/<cmd>/<sub>.sh 存在 → exec（剩余参数透传）
 4) main/<cmd>/main.sh 存在 → exec（无参/未知子命令由它路由）
 5) main/<cmd>.sh 存在 → exec（扁平命令）
 6) 否则              → exec main/run.sh <cmd> [args...]（用户模块 fallback）
```

- 只支持两级嵌套：`dk <cmd>` 与 `dk <cmd> <subcmd>`；子命令之后参数全部透传。
- **保留字动态发现** = `main/*.sh` 名 + `main/*/` 目录名（排除 `_*`）。当前：
  `build clean edit index info list logo module run status update which`
- 分组子命令名（auto/edit/trans/create/help）**不占顶层保留字**：用户模块可以叫 `auto`（`dk auto`），与 `dk module auto` 不冲突。

### 三层数据模型

| 层 | 文件 | 手写 | 进 git | 说明 |
|---|---|---|---|---|
| 1 源码声明 | `source-code/<source>/module.json` | ✅ | ✅ | 顶层直接是工具 map：id → {version,type,entry,subpath?,aliases?,description?,passthrough?} |
| 2 运行时索引 | `modules.json` | ❌ | ❌ | `dk index` 生成；`tools` + `alias_index`，运行时 O(1) 查表；**结构是稳定契约** |
| 3 运行时产物 | `modules/<id>/<entry>` | ❌ | ❌ | 编译/复制得到的可执行文件 |

**手写只有层 1**。`modules/`、`modules.json`、`dev` 均被 `.gitignore` 忽略。

### 分层库与目录化命令

```text
main/
├── _lib/                    # 全局共享库（只定义函数，永不直接 exec）
│   ├── common.sh            # 颜色/宽度/pad_to/trunc_to/err/warn/info/ok/have/require
│   ├── logo.sh              # show_logo()
│   ├── meta.sh              # load_metas / meta_field / 注释回退
│   └── tools.sh             # modules.json 查询 API（get_tool_id 等）
├── index.sh / logo.sh / run.sh / info.sh / which.sh / edit.sh   # 扁平命令
├── list/                    # 目录化：meta.json + main.sh + 查找.sh + 显示.sh
├── build/                   # meta.json + main.sh + _lib/{progress,build_tool,clean_junk}
├── clean/                   # meta.json + main.sh + 清理.sh + 白名单.json
├── status/                  # meta.json + main.sh + 查找.sh + 显示.sh
├── update/                  # meta.json + main.sh + 下载.sh + 检测.sh + version.json
└── module/                  # 分组：meta.json + main.sh + help/auto/edit/trans/create
    └── _lib/                # 定位.sh / 校验.sh / 扫描.sh
```

约定：

- **`_` 前缀 = 内部**：文件/目录不参与分发、不进保留字、不进帮助；`dk _xxx` 直接拒绝。
- **函数式复用**：内部脚本只定义函数，由调用方 `source`；不把内部子脚本当独立进程反复 exec。
- **双模式脚本**：`module/help.sh`、`module/edit.sh`、`module/trans.sh` 末尾用 `BASH_SOURCE[0] == $0` 守护入口，既可 source 又可直接执行。
- **数据/UI 分离**：`查找.sh` 只查数据，`显示.sh` 只渲染；`_lib` 函数不硬编码场景文字（进度 label 由参数传入）。
- **元数据**：目录命令写 `meta.json`（`name/usage/desc/order/version`，name 必须与物理名一致，usage 纯 ASCII）；扁平脚本用头部 `#usage/#desc/#order/#version` 注释过渡兼容。
- **TTY 感知**：颜色/进度条/清行/figlet 在非 TTY 自动退化，管道与日志干净。
- **热路径零 fork**：`printf -v`、参数扩展 `${f##*/}`、单次 `jq -s`/`awk`；禁止逐字符 `$(printf)`、逐文件 `sed|tr|head`。

### 各 type 构建规则

`<work_dir>` = `source-code/<source>`（有 subpath 时拼 `/<subpath>`）；产物统一 `modules/<id>/<entry>`。

| type | 动作 |
|---|---|
| go | `(cd <work_dir> && go build -o <out> .)` |
| c | `(cd <work_dir> && gcc -o <out> *.c)` |
| rust | `cargo build --release`，复制 `target/release/<entry>`（entry 必须等于 Cargo bin 名） |
| python | 复制脚本；首行无 `#!` 自动补 `#!/usr/bin/env python3`；chmod +x |
| shell | 复制脚本；首行无 `#!` 自动补 `#!/usr/bin/env bash`；chmod +x |
| binary | 复制 + chmod +x |

构建后 `clean_junk` 黑名单清理：`target/ build/ __pycache__/ *.o *.tmp`（不碰源码/资源/产物）。运行时 `run.sh` 按 type 分派解释器（python → python3，shell → bash，其他直接 exec）。

---

## 模块编写指南（摘要）

`source-code/<source>/module.json`，一个 source 目录仅一份，**顶层直接是工具 map**（不要包 `tools`，不要 `schema_version`）：

```json
{
  "mytool": {
    "version": "0.1.0",
    "type": "go",
    "entry": "mytool",
    "aliases": ["我的工具"],
    "description": "一句话描述",
    "passthrough": true
  }
}
```

- id：ASCII 短名（小写字母/数字/`-`/`_`/`.`），全局唯一，不撞保留字
- `version`：semver，改动必须递增（`dk build` 据此判断重编）
- `entry`：产物名；Go/Rust 必须与编译产物名一致
- `subpath`：工具集内子目录（相对 source 根）；同目录多脚本省略
- `aliases`：全局唯一（不能撞其他 id/alias/保留字），中文可以

新增工具完整流程：

```bash
# 方式 A：一键创建（外部源码）
dk module create -i /path/to/src -name mytool -alias 我的工具

# 方式 B：放好源码后自动扫描
mkdir -p source-code/mytool        # 放入源码
dk module auto mytool              # 扫描预填 → 编辑器确认 → 自动 index + build

# 方式 C：手写 module.json
dk index --check-only              # 冲突预检
dk build mytool
dk list && dk info mytool && dk which mytool
git add source-code/mytool && git commit -m "add mytool"
```

详见 `docs/模板教程.md` 与模板 `docs/module(单).json`、`docs/module(多).json`。

---

## 开发者模式

```bash
touch ~/dk-dev/dev
```

- `dk update` 检测到 `dev` 直接拦截退出，避免覆盖未推送的本地改动
- `dk logo` 底部显示黄色提醒；`.gitignore` 已忽略 `/dev`
- 需要远程更新时：`rm dev && dk update`，或手动 `git pull`

## 回归测试

仓库自带 `source-code/test/`（c/go/python/rust/shell/t 六个工具）：

```bash
dk index
dk build -f c go python rust shell t
dk c; dk go; dk python; dk rust; dk shell; dk t
```

预期各输出「<lang> 测试通过」。`dk t` 是完整回归脚本（清理清单 → `EDITOR=true dk module auto` 重新扫描编译 → 逐个调用验证）。`dk module auto` 在 `source-code/test/` 下应扫描出全部 6 个工具（含子目录脚本）。

## 常见问题

**Q: `dk <name>` 报 "no index"？** 运行 `dk index` 或 `dk build`。

**Q: `list` 和 `status` 区别？** `list` 看有哪些工具、能不能跑；`status` 看系统健康（依赖/索引一致性/冲突/仓库/磁盘）。

**Q: 改了 alias 没改 version，`dk build` 会重编吗？** 不会（版本未变且产物存在），但 build 结束会重建索引，别名生效。

**Q: `dk module auto` 新建时编辑器直接退出会保存吗？** 会（新建 force_save=1）；`dk module edit` 无改动则不保存。

**Q: `dk update` 很慢？** 试 `dk update 2`（IPv4 优选）或 `dk update 4`（CDN）。

## License

[MIT](LICENSE)
