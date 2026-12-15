# D-Kaiser Dev (dk) — 项目架构说明

> 本文档面向 AI 助手。阅读本文件后，你应当能够：
> 1. 理解项目分层与数据流
> 2. 正确读写 `modules.json` 与 `module.json`
> 3. 新增模块时知道该改哪几个文件
> 4. 不违反隔离原则和清理规则

## 一、项目定位

`dk` 是 Termux 环境下的**模块调度器**（Rust 编写）。自身不做业务逻辑，只做四件事：
- **发现**：读根 `modules.json` 与 `modules/*/module.json`
- **解析**：把用户输入的 id / alias 映射到具体模块
- **调度**：spawn 子进程执行 `modules/<id>/<entry>`，透传 argv，透传 stdio，原样返回退出码
- **更新**：`dk update` 从 `source-code/` 编译/复制产物到 `modules/`，投影生成 `module.json`

用户调用形如：`dk <name> [args...]`，`<name>` 可以是 id 或 alias，`args` 原样透传给模块。`dk` 不 chdir，工作目录保持用户当前 `$PWD`。

## 二、目录结构

```
dk-dev/
├── Cargo.toml                  # dk 自身的 Cargo 项目（独立，不纳入模块 workspace）
├── .gitignore                  # 忽略 /modules/
├── LICENSE
├── README.md
├── docs/
│   ├── module.json             # source-code/<source>/module.json 的示例/模板
│   └── modules.json            # 根 modules.json 的示例/模板
├── gui/                        # TUI 源码
├── src/
│   ├── main.rs                 # CLI 入口，子命令分发
│   ├── runner.rs               # 解析 id/alias，spawn 模块入口
│   └── update.rs               # 编译、投影、清理、校验
├── modules.json                # 【手写，git】全局索引
├── source-code/                # 【git】模块源码
│   └── <source>/               # 目录名可中文
│       ├── module.json         # 【手写，git】模块元数据
│       └── ...                 # 各语言源码与构建文件
└── modules/                    # 【.gitignore】运行时产物目录
    └── <id>/
        ├── module.json         # 投影生成
        └── <entry>             # 可执行入口
```

**关键约束**：`modules/` 不进 git；`source-code/` 与根 `modules.json` 进 git；`docs/` 下的两个 json 是示例模板，不参与运行时逻辑。

## 三、三层数据模型

```
┌─────────────────────────────────────────────────────────┐
│  层 1: 根 modules.json（手写，唯一全局真相源）            │
│  内容: id → { aliases, source }                          │
│  作用: 解析 dk <name>、确定模块源码位置                   │
└─────────────────────────────────────────────────────────┘
                          │  + 读取
                          ▼
┌─────────────────────────────────────────────────────────┐
│  层 2: source-code/<source>/module.json（手写，模块真相源）│
│  内容: version, type, entry, description, passthrough    │
│  作用: 编译调度依据、版本对比依据                          │
└─────────────────────────────────────────────────────────┘
                          │  合并投影（dk update 时）
                          ▼
┌─────────────────────────────────────────────────────────┐
│  层 3: modules/<id>/module.json（生成，运行时真相源）      │
│  内容: 层 1 + 层 2 合并 + generated_at                    │
│  作用: dk run / dk list / dk gui 的唯一读取对象            │
└─────────────────────────────────────────────────────────┘
```

## 四、根 `modules.json` 规范

**手写，git tracked，只放"注册信息"**，不放版本、类型等模块内部元数据。

### 字段

| 字段 | 必填 | 说明 |
|---|---|---|
| `schema_version` | ✅ | 固定为 `1` |
| `modules` | ✅ | 对象，键为模块 `id`（ASCII 短名） |
| `modules.<id>.aliases` | ❌ | 别名数组，用户可直接 `dk <alias>` |
| `modules.<id>.source` | ✅ | `source-code/` 下的目录名，允许中文 |

### 约束

- 所有 `id` + `aliases` 合起来**全局唯一**
- 冲突时 `dk update` 报错并中断，输出冲突双方的 `id` 和冲突名
- `id` 本身也是一个可解析名，别的模块的 alias 不能撞它

### 示例

```json
{
  "schema_version": 1,
  "modules": {
    "binde": {
      "aliases": ["binde解包", "解包"],
      "source": "binde二进制解包"
    },
    "infile": {
      "aliases": ["文件注入"],
      "source": "infile文件注入"
    },
    "ons": {
      "aliases": ["ons解包"],
      "source": "ons解包go"
    },
    "spark-mcp": {
      "aliases": ["spark"],
      "source": "spark-mcp"
    }
  }
}
```

## 五、`source-code/<source>/module.json` 规范

**手写，git tracked，跟源码同 commit，放"模块自身元数据"**。

### 字段

| 字段 | 必填 | 说明 |
|---|---|---|
| `schema_version` | ✅ | 固定为 `1` |
| `version` | ✅ | 版本号（semver），`dk update` 对比依据 |
| `type` | ✅ | `go` / `c` / `rust` / `python` / `shell` / `binary` |
| `entry` | ✅ | `modules/<id>/` 下的产物相对路径，**显式写**，不约定成 `<id>` |
| `description` | ❌ | 一句话描述，`dk list` 展示 |
| `passthrough` | ❌ | 默认 `true`，是否原样透传所有参数 |

### 示例：`source-code/binde二进制解包/module.json`

```json
{
  "schema_version": 1,
  "version": "0.1.0",
  "type": "go",
  "entry": "binde",
  "description": "binde 二进制解包工具",
  "passthrough": true
}
```

### 示例：`source-code/spark-mcp/module.json`

注意 `entry` 可以跟 `id` 不同（`sparkai`），所以 `entry` 必须显式写。

```json
{
  "schema_version": 1,
  "version": "0.1.0",
  "type": "go",
  "entry": "sparkai",
  "description": "Spark MCP 服务",
  "passthrough": true
}
```

## 六、`modules/<id>/module.json` 规范（投影生成）

**由 `dk update` 自动生成，不手写，不进 git**。内容 = 根清单该 id 的 `aliases` + source-code 模块元数据的全部字段 + `generated_at` + `id`。

### 字段

| 字段 | 来源 |
|---|---|
| `schema_version` | 固定 `1` |
| `id` | 根清单的 key |
| `aliases` | 根清单 |
| `version` | source-code module.json |
| `type` | source-code module.json |
| `entry` | source-code module.json |
| `description` | source-code module.json |
| `passthrough` | source-code module.json |
| `generated_at` | `dk update` 生成时间，ISO 8601 |

**不投影 `source` 字段**——运行时不需要知道源码位置。

### 示例：`modules/binde/module.json`

```json
{
  "schema_version": 1,
  "id": "binde",
  "aliases": ["binde解包", "解包"],
  "version": "0.1.0",
  "type": "go",
  "entry": "binde",
  "description": "binde 二进制解包工具",
  "passthrough": true,
  "generated_at": "2026-12-16T12:00:00+08:00"
}
```

## 七、`dk update` 流程（src/update.rs）

```
dk update [id]
  │
  ├─ 1. 读根 modules.json，解析失败则退出
  │
  ├─ 2. 校验 id + aliases 全局唯一性
  │     冲突 → 报错输出双方 id 和冲突名 → 中断，不写任何 module.json
  │
  ├─ 3. 确保 modules/ 存在
  │
  ├─ 4. 遍历模块（或指定单个 id）：
  │     ├─ 4a. 读 source-code/<source>/module.json
  │     ├─ 4b. 读 modules/<id>/module.json（若存在）对比 version
  │     │      一致 → 跳过
  │     ├─ 4c. 按 type 编译/复制 → modules/<id>/<entry>
  │     ├─ 4d. 校验 entry 存在，否则标记失败继续下一个
  │     ├─ 4e. 原子写 modules/<id>/module.json（临时文件 + rename）
  │     └─ 4f. 清理构建垃圾
  │
  └─ 5. 输出汇总：成功 / 跳过 / 失败
```

**失败隔离**：单个模块失败不中断整体，记失败后继续；失败模块的 `module.json` 不更新。

**编译规则**：

| type | 编译/处理 | 产物位置 |
|---|---|---|
| `go` | `go build -o <out> .`（在 source 目录内） | `modules/<id>/<entry>` |
| `c` | `gcc -o <out> *.c` | `modules/<id>/<entry>` |
| `rust` | `cargo build --release` + `cp target/release/<bin> <out>` | `modules/<id>/<entry>` |
| `python` | 复制 `*.py` 到 `modules/<id>/` | `modules/<id>/<entry>` |
| `shell` | 复制 `*.sh` 到 `modules/<id>/`，`chmod +x` | `modules/<id>/<entry>` |
| `binary` | 复制预编译二进制 | `modules/<id>/<entry>` |

**清理规则（黑名单删除）**：只删已知构建垃圾目录 `target/`、`build/`、`__pycache__/`、`*.o`、`*.tmp`。**不碰** `source-code/` 下任何源码和资源，**不碰** `modules/<id>/` 下除垃圾外的任何文件。

## 八、`dk` 运行时流程（src/runner.rs）

```
dk <name> [args...]
  │
  ├─ 1. 解析 <name>
  │     - id 精确匹配根 modules.json
  │     - 否则在 aliases 中查找
  │     - 找不到 → "unknown module: <name>"，退出
  │
  ├─ 2. 读 modules/<id>/module.json 取 entry
  │     - 缺失 → "module <id> not built, run dk update"
  │
  ├─ 3. 校验 modules/<id>/<entry> 存在
  │     - 缺失 → "entry missing, run dk update"
  │
  ├─ 4. spawn [modules/<id>/<entry>, ...args]
  │     - 工作目录 = 用户当前 $PWD（不 chdir）
  │     - stdio 全部透传
  │     - 环境变量：DK_VERSION、DK_HOME（可选）
  │
  └─ 5. 退出码原样返回
```

**参数穿透**：`dk infile -i .` 中的 `.` 由模块自己解析成当前目录，`dk` 不修改路径。`--` 不需要特殊处理，参数原样进入 `argv`。

## 九、`dk list` 与 `dk gui`

**数据源**：只读 `modules/*/module.json`。

- `modules/` 为空或不存在 → 提示 "no modules built, run `dk update`"
- 每个模块做一次 `stat` 检查 `entry`：
  - 存在 → `ready`
  - 不存在 → `needs_build`
  - 清单解析失败 → `broken`

`dk gui`（TUI）与 `dk list` 共用同一套数据，颜色区分状态（绿/黄/红），支持选择模块查看详情和触发 `dk update <id>`。

## 十、隔离原则（不可违反）

**必须隔离**：
- 每个模块的编译产物、依赖、运行状态独立
- `dk` 自身 Cargo 项目不把 `modules/` 下的 Rust 模块纳入 workspace
- Rust 模块编译用 `cargo build --manifest-path source-code/<source>/Cargo.toml --release`，不共享 `Cargo.lock`

**必须共享**：
- 入口约定：`modules/<id>/<entry>` 是 `dk` 与模块间的唯一契约
- 清单 schema：本文件第四节、第五节定义的字段格式

## 十一、新增一个模块的步骤

1. 在 `source-code/<source>/` 放源码与构建文件
2. 创建 `source-code/<source>/module.json`（填 version / type / entry / description）
3. 在根 `modules.json` 的 `modules` 下加一条：`"<id>": { "aliases": [...], "source": "<source>" }`
4. 跑 `dk update`（或 `dk update <id>`）验证编译产物与投影生成
5. 验证 `dk <id>` / `dk <alias>` 可调用
6. 提交：只提交 `source-code/<source>/` 和根 `modules.json` 的改动

## 十二、`.gitignore` 必含项

```gitignore
/modules/
source-code/**/target/
source-code/**/build/
source-code/**/__pycache__/
source-code/**/*.o
source-code/**/*.tmp
target/
```

## 十三、AI 助手操作规则

1. **修改 `modules.json` 时**：只增删 `id`/`aliases`/`source`，不往里加 version/type/entry
2. **修改 `module.json` 时**：先判断层级——`source-code/<source>/module.json` 是手写层，`modules/<id>/module.json` 是生成层（不要手写它）
3. **新增别名**：只改根 `modules.json`，确保不与现有 id 或 alias 冲突
4. **新增 entry 字段**：只改 `source-code/<source>/module.json`
5. **不要提议修改 `modules/` 下的文件**：那是产物目录，每次 `dk update` 会覆盖
6. **不要提议把 `modules/` 加入 git**
7. **不要建议把模块纳进 dk 的 Cargo workspace**
8. **新增依赖**：只加在模块自己的 `go.mod` / `Cargo.toml` / `requirements.txt`，不动根 `Cargo.toml`