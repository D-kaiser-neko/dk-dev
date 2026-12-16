# D-Kaiser Dev (dk) — 项目架构与开发规范

> 本文件面向 AI 助手。阅读后你应能：
> 1. 理解项目分层与命令分发模型
> 2. 正确读写 `source-code/<source>/module.json`
> 3. 理解 `modules.json` 的生成契约与消费方式
> 4. 新增用户模块 / 内建子命令 / alias 时不踩隔离原则与冲突校验

## 一、项目定位

`dk` 是 Termux 环境下的**模块调度器**，用 Shell（bash）实现。自身不做业务逻辑，只做四件事：

- **分发**：把 `dk <cmd>` 分发给 `main/<cmd>.sh`（内建）或 `main/run.sh`（用户模块）
- **调度**：`run.sh` 查索引得到可执行路径，`exec` 执行
- **构建**：`main/update.sh` 按 `type` 编译 `source-code/` 到 `modules/`
- **索引**：`main/index.sh` 扫描 `source-code/*/module.json`，生成 `modules.json`

`dk.sh` 是伪二进制入口，通过 `symlink` 到 `$PREFIX/bin/dk` 或 `alias` 全局调用。整个项目**零编译**，`git clone` 后即可使用。

用户调用形如：`dk <name> [args...]`，`<name>` 是工具 id 或 alias，`args` 原样透传给工具。`dk` 不 `chdir`，工作目录保持用户当前 `$PWD`。

## 二、目录结构

```
dk-dev/
├── LICENSE
├── README.md
├── dk.sh                       # 入口：shebang + exec，极薄分发器
├── .gitignore                  # 忽略 /modules/ 和 /modules.json
├── docs/
│   ├── AI初始化提示.md          # 本文件
│   ├── module.json             # 单工具 module.json 模板
│   ├── module-toolset.json     # 工具集 module.json 模板
│   └── modules.json            # 生成索引模板（参考结构）
├── main/                       # 内建子命令，文件名即命令名
│   ├── build.sh                # dk build [id]
│   ├── clean.sh                # dk clean [id]
│   ├── index.sh                # dk index [--check-only]
│   ├── list.sh                 # dk list
│   ├── logo.sh                 # dk logo / 无参数时
│   ├── run.sh                  # 用户模块执行器（fallback）
│   └── update.sh               # dk update [id]
├── source-code/                # 【git】模块源码
│   └── <source>/
│       ├── module.json         # 【手写，git】顶层即工具 map
│       └── ...                 # 源码与构建文件
├── modules/                    # 【.gitignore】运行时产物，扁平结构
│   └── <id>/
│       └── <entry>             # 只有可执行文件，无 module.json
└── modules.json                # 【生成，.gitignore】运行时索引
```

## 三、命令解析模型

### 3.1 分发规则（`dk.sh`）

```
dk <cmd> [args...]
  │
  ├─ main/<cmd>.sh 存在 → exec main/<cmd>.sh [args...]    （内建优先）
  │
  ├─ 否则 → exec main/run.sh <cmd> [args...]               （用户模块 fallback）
  │
  └─ 两者都失败 → 报错，退出 1
```

`dk.sh` 必须极薄——只做 `main/<cmd>.sh` 是否存在判断 + `exec`，不含任何业务逻辑。`DK_ROOT` 通过 `readlink -f "$0"` 解析，保证通过 symlink 调用时也能定位真实目录。

### 3.2 内建子命令

`main/*.sh` 去掉 `.sh` 后缀的文件名集合 = 内建子命令集合 = **保留字集合**。**运行时动态扫描得到，不硬编码**。

当前保留字：`build` / `clean` / `index` / `list` / `logo` / `run` / `update`。

新增内建子命令 = 加一个 `main/<name>.sh` + `chmod +x`，无需改 `dk.sh`，无需注册。

### 3.3 用户模块

用户模块由 `source-code/<source>/module.json` 声明，每个顶层 key 是一个工具。`dk <id>` / `dk <alias>` 通过 `modules.json` 的 `alias_index` 查表定位。

**保留字冲突规则**：任何工具的 `id` 或 `aliases` 不能占用保留字。`dk index` 与 `dk update` 校验时发现冲突，**中断并报错**，输出冲突双方。

## 四、`source-code/<source>/module.json` 规范

**手写，git tracked，跟源码同 commit。顶层直接是工具 map**，单工具就是只有 1 个 key，工具集就是多个 key，不再包一层 `tools` 字段。

### 4.1 字段

**顶层 key**：工具 `id`，ASCII 短名，全局唯一，不能撞保留字。

每个 value 是一个工具定义对象：

| 字段 | 必填 | 说明 |
|---|---|---|
| `version` | ✅ | semver，`dk update` 对比依据 |
| `type` | ✅ | `go` / `c` / `rust` / `python` / `shell` / `binary` |
| `entry` | ✅ | `modules/<id>/` 下的产物文件名；Go/Rust 编译时同时是目标二进制名 |
| `subpath` | ❌ | 工具集内子目录（相对 source 根）；省略时默认 source 根 |
| `aliases` | ❌ | 别名数组，全局唯一（不能撞其他 id、alias、保留字） |
| `description` | ❌ | 一句话描述，`dk list` 展示 |
| `passthrough` | ❌ | 默认 `true`，保留字段 |

**不加 `schema_version`**——`modules.json` 的结构才是稳定契约，`module.json` 内部格式随 `index.sh` 演进自由调整。

### 4.2 示例：单工具

`source-code/binde二进制解包/module.json`：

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

### 4.3 示例：工具集（多子项目）

`source-code/krkr-extract-termux/module.json`：

```json
{
  "krkr-pimg": {
    "version": "0.1.0",
    "type": "rust",
    "entry": "krkr-pimg",
    "subpath": "krkr_pimg_CG_merge",
    "aliases": ["krkr-CG"],
    "description": "krkr CG 合并",
    "passthrough": true
  },
  "krkr-tjs": {
    "version": "0.1.0",
    "type": "rust",
    "entry": "krkr-tjs",
    "subpath": "tjs2Decompiler",
    "aliases": ["tjs2"],
    "description": "tjs2 反编译",
    "passthrough": true
  },
  "krkr-voice": {
    "version": "0.1.0",
    "type": "rust",
    "entry": "krkr-voice",
    "subpath": "talk_to_voice",
    "aliases": ["talk-to-voice"],
    "description": "语音合成",
    "passthrough": true
  }
}
```

### 4.4 示例：同目录多脚本（shell 工具集）

`source-code/菜单/AI类/module.json`：

```json
{
  "qwen2.5": {
    "version": "0.1.0",
    "type": "shell",
    "entry": "qwen2.5.sh",
    "description": "Qwen2.5 本地推理"
  },
  "ai": {
    "version": "0.1.0",
    "type": "shell",
    "entry": "ai.sh",
    "description": "AI 辅助工具"
  }
}
```

省略 `subpath`（脚本同目录），`entry` 为脚本文件名。

## 五、`modules.json` 规范（生成，稳定契约）

**由 `dk index` 生成，不手写，`.gitignore` 忽略**。这是 `dk` 运行时与 `dk list` / `dk gui` 的**唯一读取对象**。

### 5.1 结构

```json
{
  "generated_at": "2026-12-16T12:00:00+08:00",
  "tools": {
    "binde": {
      "path": "modules/binde/binde",
      "version": "0.1.0",
      "type": "go",
      "description": "binde 二进制解包工具",
      "aliases": ["binde解包", "解包"],
      "source": "binde二进制解包"
    },
    "krkr-pimg": {
      "path": "modules/krkr-pimg/krkr-pimg",
      "version": "0.1.0",
      "type": "rust",
      "description": "krkr CG 合并",
      "aliases": ["krkr-CG"],
      "source": "krkr-extract-termux"
    }
  },
  "alias_index": {
    "binde": "binde",
    "binde解包": "binde",
    "解包": "binde",
    "krkr-pimg": "krkr-pimg",
    "krkr-CG": "krkr-pimg"
  }
}
```

### 5.2 字段

| 字段 | 说明 |
|---|---|
| `generated_at` | ISO 8601，生成时间 |
| `tools.<id>.path` | 相对 `dk` 根目录的可执行路径，`dk` 运行时拼 `$DK_ROOT/<path>` |
| `tools.<id>.version` / `type` / `description` / `aliases` | 从 `module.json` 原样投影 |
| `tools.<id>.source` | 来源 source 目录名，`dk list` 分组展示用 |
| `alias_index` | 摊平表：用户可输入的任何名字（id 或 alias）→ canonical id。`dk` 运行时**只查这张表**，O(1) |

**关键约定**：
- `alias_index` 中 `id → id` 也占一条（`"binde": "binde"`），这样运行时不需要"先查 id 再查 alias"两步
- `tools.<id>.path` 由 `modules/<id>/<entry>` 拼出
- `modules/<id>/` 下**只有可执行产物，没有 `module.json`**（此前设计中的运行时投影文件已删除）

### 5.3 稳定契约原则

`module.json` 的内部格式可以随 `index.sh` 的演进自由改动——只要 `index.sh` 产出**相同的 `modules.json` 结构**，`dk <id>`、`dk list`、`dk gui` 不受影响。**兼容性收敛到 `index.sh` 一个点上**。

## 六、`dk index`（`main/index.sh`）

```
dk index [--check-only]
  │
  ├─ 1. 扫 source-code/*/module.json，展开顶层工具 map
  │      （跳过 docs/ 下的模板；只处理 source-code/ 下）
  │
  ├─ 2. 校验：
  │      a. id 全局唯一（跨所有 source 目录）
  │      b. aliases 全局唯一（含不能撞其他 id）
  │      c. id + aliases 不能撞 main/*.sh 保留字
  │      任一失败 → 报错输出冲突双方 → 退出 1，不写索引
  │
  ├─ 3. --check-only 时到此为止（供 update.sh 预检用）
  │
  └─ 4. 写 modules.json（写临时文件 → 原子 rename）
         - generated_at = 当前 ISO 8601 时间
         - tools.<id>.path = modules/<id>/<entry>
         - alias_index 摊平 id + aliases
```

**冲突报错格式**：

```
error: reserved name conflict

  name: "list"
  reserved by: main/list.sh (builtin subcommand)
  claimed by: <module-id> (id or alias)

fix: rename in source-code/<source>/module.json, then run dk index again.
aborted: modules.json unchanged.
```

```
error: alias conflict

  name: "解包"
  claimed by: binde   (source: binde二进制解包)
  claimed by: ons     (source: ons解包go)

fix: rename one of the conflicting names, then run dk index again.
aborted: modules.json unchanged.
```

**手动重建语义**：`dk <id>` 运行时**不触发** `dk index`。用户改了 `module.json` 后必须手动跑 `dk index` 或 `dk update`。索引不存在时 `dk <id>` 报 "no index, run `dk index`"。

## 七、`dk update`（`main/update.sh`）

```
dk update [id]
  │
  ├─ 1. 调 index.sh --check-only 做 alias/保留字预检
  │      失败 → 退出，不编译任何东西
  │
  ├─ 2. 确保 modules/ 存在
  │
  ├─ 3. 遍历 source-code/*/module.json 的每个工具（或只处理指定 <id>）
  │     ├─ 读 modules.json 中该 id 的 version（索引不存在则视为需要编译）
  │     ├─ 一致 → 跳过
  │     ├─ 按 type 编译 → modules/<id>/<entry>（见第八节）
  │     ├─ 校验 entry 存在，否则记失败继续下一个
  │     └─ 清理构建垃圾
  │
  ├─ 4. 输出汇总：成功 / 跳过 / 失败
  │
  └─ 5. 有成功编译的 → 调 index.sh 重建索引
        全部跳过或全失败 → 不重建（索引保持旧值）
```

**失败隔离**：单模块失败不中断整体流程，记录失败继续下一个。失败模块的索引不更新，`dk list` 显示 `needs_build` / `broken`。

**预检的意义**：编译很贵，alias 冲突要在编译前就发现，避免"编译 20 个模块后在第 21 个才发现冲突"的浪费。`index.sh --check-only` 就是预检入口，复用 `dk index` 的校验逻辑，不重复实现。

## 八、编译规则

`dk update` 按 `type` 分派。`<source_dir>` = `$DK_ROOT/source-code/<source>`，`<work_dir>` = `<source_dir>` 或 `<source_dir>/<subpath>`（有 `subpath` 时）。

| type | 动作 |
|---|---|
| `go` | `cd <work_dir> && go build -o $DK_ROOT/modules/<id>/<entry> .` |
| `c` | `cd <work_dir> && gcc -o $DK_ROOT/modules/<id>/<entry> *.c` |
| `rust` | `cd <work_dir> && cargo build --release && cp target/release/<entry> $DK_ROOT/modules/<id>/<entry>` |
| `python` | `cp <work_dir>/<entry> $DK_ROOT/modules/<id>/<entry>` |
| `shell` | `cp <work_dir>/<entry> $DK_ROOT/modules/<id>/<entry> && chmod +x` |
| `binary` | `cp <work_dir>/<entry> $DK_ROOT/modules/<id>/<entry> && chmod +x` |

**Rust 产物名用 `entry`**：Cargo.toml 的 `[[bin]] name` 或 `[package] name` 与 `entry` 对齐（由模块作者在开发时取好）。编译后 `target/release/<entry>` 就是产物。

**多 crate / 非标准构建**：当前不支持 `build` 字段覆盖。如果某个 source 目录有特殊构建需求（如 `krkr-extract-termux` 的三个子 crate 各有 `Cargo.toml`），通过 `subpath` 指定子目录后每个工具有自己独立的构建上下文，`dk update` 逐个 `cd <work_dir>` 处理即可。

## 九、清理规则

**黑名单删除**（只删已知构建垃圾）：

- `target/`（Rust）
- `build/`（C 构建目录）
- `__pycache__/`（Python）
- `*.o`、`*.tmp`

**明确不碰**：

- `source-code/` 下所有源码与资源文件
- `modules/<id>/` 下除构建垃圾外的任何文件（`entry` 等产物）

**数据文件保护**：`source-code/<source>/` 下的非源码资源（如 `target.zip`、`穹.jpg`）属于源码目录内容，清理规则按黑名单机制天然不匹配，不会被误删。

## 十、`dk <id>` / `<alias>` 运行时（`main/run.sh`）

```
main/run.sh <name> [args...]
  │
  ├─ 1. 读 modules.json
  │      - 不存在 → "no index, run dk index"，退出 1
  │      - 解析失败 → "index corrupted, run dk index"
  │
  ├─ 2. alias_index[<name>] → canonical id
  │      - 找不到 → "unknown module: <name>"，退出 1
  │        （提示用 dk list 查看可用模块）
  │
  ├─ 3. tools[id].path → 拼接 $DK_ROOT/<path>
  │      - 文件不存在 → "entry missing, run dk update"
  │
  ├─ 4. 确认可执行位（chmod +x 如缺失）
  │      - 若为脚本，确认 shebang 存在（可选警告）
  │
  └─ 5. exec $DK_ROOT/<path> [args...]
         - 工作目录 = 用户当前 $PWD（不 chdir）
         - stdio 全部透传
         - 环境变量 DK_ROOT 注入
```

**`exec` 而非直接调用**——信号与退出码原样透传，不多一层进程。`dk <id>` 的 PID 空间直接变成用户模块进程。

**参数穿透**：`dk infile -i .` 中的 `.` 由模块自己解析成当前目录，`dk` 不修改路径。参数原样进 `argv`，不做任何转义或拦截。`--` 不需要特殊处理。

**`dk run <id>` 与 `dk <id>` 等价**：`dk run` 先命中内建 `main/run.sh`，然后 `run.sh` 解析 `<id>`。

## 十一、`dk list`（`main/list.sh`）

**数据源**：只读 `modules.json`。

```
dk list
  │
  ├─ modules.json 不存在或为空 → 提示 "no index, run dk index"
  │
  ├─ 读 tools，按 source 分组
  │
  └─ 输出表格：
       SOURCE                     ID          VERSION   TYPE    STATUS       DESCRIPTION
       binde二进制解包             binde       0.1.0     go      ready        binde 二进制解包工具
       krkr-extract-termux        krkr-pimg   0.1.0     rust    ready        krkr CG 合并
       krkr-extract-termux        krkr-tjs    0.1.0     rust    needs_build  tjs2 反编译
       菜单/AI类                   qwen2.5     0.1.0     shell   ready        Qwen2.5 本地推理
```

**状态判定**（`stat` 一次 `path`）：

| 状态 | 条件 |
|---|---|
| `ready` | `path` 文件存在 |
| `needs_build` | `path` 文件不存在（已登记索引但产物缺失） |
| `broken` | 索引中该条缺少 `path` 或 `path` 字段格式异常 |

`dk gui`（TUI）共用同一数据，颜色区分（绿/黄/红），支持选择模块查看详情与触发 `dk update <id>`。

## 十二、隔离原则（不可违反）

**必须隔离**：

- 每个模块的编译产物、依赖、运行状态独立
- `dk` 自身无 Cargo/Rust 项目，纯 Shell
- Rust 模块编译用 `cargo build --release`（在 `<work_dir>` 内），不共享 `Cargo.lock`、`target/`
- 模块崩溃、写坏数据不影响 `dk` 和其他模块（`exec` 进程级隔离）

**必须共享**：

- 入口约定：`modules/<id>/<entry>` 是 `dk` 与模块间唯一契约
- `modules.json` 结构（第五节的 schema）是 `dk` 与所有子命令之间的稳定契约
- 环境变量：`DK_ROOT` 注入给所有模块；`DK_VERSION` 可选

## 十三、新增一个用户模块

1. 在 `source-code/<source>/` 放源码与构建文件
2. 创建 `source-code/<source>/module.json`：
   - 单工具：顶层一个 key = 工具 id，value = `{ version, type, entry, ... }`
   - 工具集：顶层多个 key，每个 key 是工具 id，`subpath` 指向子目录
3. 跑 `dk update`（或 `dk update <id>`）编译并重建索引
4. 验证 `dk <id>` / `dk <alias>` 可调用
5. 验证 `dk list` 中显示 `ready`
6. 提交：只提交 `source-code/<source>/` 的改动（`module.json` 与源码），**不提交 `modules/` 和 `modules.json`**

## 十四、新增一个内建子命令

1. 创建 `main/<name>.sh`，`#!/usr/bin/env bash`，`chmod +x`
2. 若需要 `DK_ROOT`，按 `dk.sh` 的方式解析：`DK_ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"`
3. 无需注册——`dk <name>` 自动可用，`<name>` 自动进入保留字
4. 内建子命令不能被用户模块覆盖（内建优先，见 3.1 分发规则）

## 十五、`.gitignore`

```gitignore
/modules/
/modules.json
source-code/**/target/
source-code/**/build/
source-code/**/__pycache__/
source-code/**/*.o
source-code/**/*.tmp
```

## 十六、AI 助手操作规则

1. **改 `source-code/<source>/module.json` 时**：
   - 顶层直接是工具 map，**不要**包 `tools` 字段
   - 单工具只有 1 个顶层 key，工具集多个
   - 只动 `version` / `type` / `entry` / `subpath` / `aliases` / `description` / `passthrough`
   - **不要**加 `schema_version`
2. **不要手写 `modules.json`**——它由 `dk index` 生成，`.gitignore` 忽略
3. **不要提议把 `modules/` 加入 git**
4. **不要在 `modules/<id>/` 下创建 `module.json`**——运行时投影文件已删除
5. **新增 alias**：必须不撞现有 id、其他 alias、以及 `main/*.sh` 保留字，否则 `dk index` 报错
6. **新增内建子命令**：只加 `main/<name>.sh`，不改 `dk.sh`，`<name>` 自动成为保留字
7. **新增依赖**：只加在模块自己的 `go.mod` / `Cargo.toml` / `requirements.txt`，不动 dk 自身（无外部依赖）
8. **`dk.sh` 保持极薄**：所有业务逻辑在 `main/*.sh`；`dk.sh` 只做 `main/<cmd>.sh` 存在判断 + `exec`
9. **`modules.json` 结构是稳定契约**：改动 `module.json` 格式时只需改 `index.sh` 的解析逻辑，产出相同的 `modules.json` 结构即可；不要改 `modules.json` 的字段名或层级
10. **alias 冲突处理**：`dk index` 与 `dk update` 预检阶段发现冲突时**中断并报错**，输出冲突双方；不要在运行时做"多个 alias 命中让用户选择"的交互
11. **清理规则**：只删 `target/`、`build/`、`__pycache__/`、`*.o`、`*.tmp`；不碰 `source-code/` 下任何源码和资源；不碰 `modules/<id>/` 下除垃圾外的任何文件
12. **首次使用流程**：`git clone` → `ln -s dk.sh $PREFIX/bin/dk`（或 alias）→ `dk update` 首次生成 `modules/` 和 `modules.json` → `dk list` 验证