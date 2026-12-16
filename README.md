# D-Kaiser Dev (dk) 架构总结

## 1. 项目定位

`dk` 是一个 Termux 环境下的**模块调度器**。自身不做业务逻辑，只负责：

- 发现模块（读清单）
- 解析命令（id / alias）
- 调度执行（spawn 子进程，透传参数）
- 更新与编译（拉源码、按类型编译、投影元数据、清理垃圾）
- 展示（`dk list`、`dk gui`）

所有实际工作由 `modules/<id>/` 下的可执行入口完成，`dk` 只做调用器。

---

## 2. 目录结构

```
dk-dev/
├── Cargo.toml                  # dk 自身的 Cargo 项目，独立，不纳入模块 workspace
├── .gitignore                  # 忽略 modules/
├── LICENSE
├── README.md
├── docs/
│   ├── architecture.md
│   └── module-authoring.md     # 写新模块的指南
├── gui/                        # TUI 源码
├── src/
│   ├── main.rs                 # CLI 入口，子命令分发
│   ├── runner.rs               # 解析 id/alias，spawn 模块入口
│   └── update.rs               # 拉源码、编译、投影 module.json、清理
├── modules.json                # 【手写，git tracked】唯一真相源
├── source-code/                # 【git tracked】模块源码
│   ├── binde二进制解包/
│   │   ├── go.mod
│   │   └── main.go
│   ├── infile文件注入/
│   │   ├── infile.c
│   │   └── 穹.jpg
│   ├── ons解包go/
│   │   └── main.go
│   └── spark-mcp/
│       ├── Sparkdemo.go
│       ├── go.mod
│       └── go.sum
└── modules/                    # 【.gitignore，用户自编译】运行时目录
    ├── binde/
    │   ├── binde               # 编译产物（entry）
    │   └── module.json         # 投影生成
    ├── infile/
    │   ├── infile
    │   └── module.json
    ├── ons/
    │   ├── ons
    │   └── module.json
    └── spark-mcp/
        ├── sparkai             # entry 名跟 id 不同，由 entry 字段显式声明
        └── module.json
```

**关于 `install.rs`**：原 `dk install` 已删除，安装和更新合并为 `dk update`。原 `install.rs` 中的编译调度逻辑并入 `update.rs`，`install.rs` 移除。

---

## 3. 三层数据模型

| 层 | 位置 | 进 git | 职责 |
|---|---|---|---|
| **清单层** | 根 `modules.json` | ✅ | 手写，唯一真相源。声明模块 id、alias、版本、类型、entry、source |
| **源码层** | `source-code/<source>/` | ✅ | 各语言源码 + 构建文件，不放编译产物 |
| **运行时层** | `modules/<id>/` | ❌ | 由 `dk update` 生成：`module.json` 投影 + 可执行入口 |

**关键原则**：
- 手写文件只有根 `modules.json` 一份，其余都是派生产物
- `modules/<id>/module.json` 由 `dk update` **从根清单投影生成**，不是手写
- `modules/` 不 git，克隆仓库后首次跑 `dk update` 生成
- 模块自包含：单独打包 `modules/<id>/` 搬走仍可用（因为带了 `module.json`）

---

## 4. 根 `modules.json` 规范

### 4.1 字段定义

| 字段 | 必填 | 说明 |
|---|---|---|
| `schema_version` | ✅ | 清单格式版本，当前为 `1` |
| `modules` | ✅ | 对象，键为模块 `id` |
| `modules.<id>.aliases` | ❌ | 字符串数组，可选的别名列表 |
| `modules.<id>.version` | ✅ | 版本号，`dk update` 对比用 |
| `modules.<id>.type` | ✅ | `go` / `c` / `rust` / `python` / `shell` / `binary` |
| `modules.<id>.entry` | ✅ | `modules/<id>/` 下的产物相对路径，**必须显式写** |
| `modules.<id>.source` | ✅ | `source-code/` 下的目录名，允许中文 |
| `modules.<id>.description` | ❌ | 一句话描述，`dk list` 展示用 |
| `modules.<id>.passthrough` | ❌ | 默认 `true`，是否原样透传所有参数（目前都是 `true`） |

### 4.2 约束

- 所有 `id` + `aliases` **合起来必须全局唯一**，任何两个模块之间不能共享同一个名字
- `id` 本身也占用一个可解析名，别的模块的 alias 不能撞另一个模块的 `id`
- 冲突时 `dk update` **中断并报错**，输出冲突双方和具体冲突名

### 4.3 完整示例

```json
{
  "schema_version": 1,
  "modules": {
    "binde": {
      "aliases": ["binde解包", "解包"],
      "version": "0.1.0",
      "type": "go",
      "entry": "binde",
      "source": "binde二进制解包",
      "description": "binde 二进制解包工具",
      "passthrough": true
    },
    "infile": {
      "aliases": ["文件注入"],
      "version": "0.1.0",
      "type": "c",
      "entry": "infile",
      "source": "infile文件注入",
      "description": "infile 文件注入工具",
      "passthrough": true
    },
    "ons": {
      "aliases": ["ons解包"],
      "version": "0.1.0",
      "type": "go",
      "entry": "ons",
      "source": "ons解包go",
      "description": "ONS 脚本解包工具",
      "passthrough": true
    },
    "spark-mcp": {
      "aliases": ["spark"],
      "version": "0.1.0",
      "type": "go",
      "entry": "sparkai",
      "source": "spark-mcp",
      "description": "Spark MCP 服务",
      "passthrough": true
    }
  }
}
```

注意 `spark-mcp` 的 `entry` 是 `sparkai`，跟 `id` 不同——这就是为什么 `entry` 必须显式写而不能约定成 `bin/<id>` 或 `<id>`。

---

## 5. `modules/<id>/module.json` 规范

### 5.1 性质

- **派生文件**，由 `dk update` 从根清单投影生成，**不手写**
- 运行时 `dk` / `dk list` / `gui` **只读这个文件**，不再回头读根清单
- `modules/` 不 git，因此每次克隆仓库后都要 `dk update` 一次生成

### 5.2 字段

投影时保留根清单中该模块的**全部元数据字段**，另加两个生成信息：

| 字段 | 说明 |
|---|---|
| `schema_version` | 模块清单格式版本，当前为 `1` |
| `id` | 模块 id（冗余写入，方便 `dk` 只读一个文件就拿到全部信息） |
| `aliases` | 从根清单投影 |
| `version` | 从根清单投影 |
| `type` | 从根清单投影 |
| `entry` | 从根清单投影 |
| `description` | 从根清单投影 |
| `passthrough` | 从根清单投影 |
| `generated_at` | 生成时间（ISO 8601），`dk update` 写入 |
| `source_version` | 生成时的根清单版本（等于 `version`，冗余便于校验） |

**`source` 字段不投影**——运行时不需要知道源码在哪，`dk` 只认 `modules/<id>/` 下的产物。

### 5.3 示例：`modules/binde/module.json`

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
  "generated_at": "2026-12-16T12:00:00+08:00",
  "source_version": "0.1.0"
}
```

### 5.4 示例：`modules/spark-mcp/module.json`

```json
{
  "schema_version": 1,
  "id": "spark-mcp",
  "aliases": ["spark"],
  "version": "0.1.0",
  "type": "go",
  "entry": "sparkai",
  "description": "Spark MCP 服务",
  "passthrough": true,
  "generated_at": "2026-12-16T12:00:00+08:00",
  "source_version": "0.1.0"
}
```

---

## 6. `dk update` 流程

```
┌──────────────────────────────────────────────┐
│  dk update [id]                              │
└──────────────────────────────────────────────┘
                    │
                    ▼
1. 读根 modules.json
   - 解析失败 → 报错退出，不改任何状态
                    │
                    ▼
2. 校验 id/alias 唯一性
   - 冲突 → 报错，输出双方 id + 冲突名，退出
                    │
                    ▼
3. 确保 modules/ 目录存在
   - 不存在则创建
                    │
                    ▼
4. 遍历每个模块（或指定的单个 id）
   ┌─────────────────────────────────────┐
   │ 4.1 读 modules/<id>/module.json     │
   │     - 不存在 → 视为"未编译"          │
   │     - 存在 → 比较 source_version    │
   │       vs 根清单 version              │
   │     - 一致 → 跳过                    │
   └─────────────────────────────────────┘
                    │ 需要编译
                    ▼
   ┌─────────────────────────────────────┐
   │ 4.2 按 type 分派编译：              │
   │   go    → go build -o <out> <pkg>   │
   │   c     → gcc -o <out> <src>        │
   │   rust  → cargo build --release     │
   │           cp target/release/<bin>   │
   │   python/shell → 复制源码到 modules/<id>/ │
   │   binary → 复制预编译文件           │
   └─────────────────────────────────────┘
                    │
                    ▼
   ┌─────────────────────────────────────┐
   │ 4.3 校验 entry 存在                 │
   │   - modules/<id>/<entry> 不存在 →   │
   │     报错，标记该模块失败，继续下一个 │
   └─────────────────────────────────────┘
                    │
                    ▼
   ┌─────────────────────────────────────┐
   │ 4.4 投影写 modules/<id>/module.json │
   │   - 原子写：写临时文件 → rename      │
   └─────────────────────────────────────┘
                    │
                    ▼
   ┌─────────────────────────────────────┐
   │ 4.5 清理构建垃圾                    │
   │   - 删：target/ build/ __pycache__/ │
   │     *.o *.tmp                       │
   │   - 不碰：source-code/ 下任何文件   │
   │   - 不碰：modules/<id>/data/        │
   └─────────────────────────────────────┘
                    │
                    ▼
5. 输出汇总：成功 N 个，跳过 M 个，失败 K 个
```

**失败处理**：
- 单个模块失败**不中断**整体流程，记录失败继续下一个
- 失败模块的 `module.json` **不更新**（保持旧值或不存在），`dk list` 会显示 `needs_build` / `broken`
- 全部结束后输出汇总，有失败则以非零退出码结束

---

## 7. `dk` 运行时流程

```
dk <name> [args...]
     │
     ▼
1. 解析 <name>
   - 先按 id 精确匹配根清单（不读 modules/ 下的，因为根清单是真相源）
   - 再按 aliases 匹配
   - 都不匹配 → 报错 "unknown module: <name>"
     （提示用 dk list 查看可用模块）
     │
     ▼
2. 定位入口
   - 读 modules/<id>/module.json
   - 不存在 → 报错 "module <id> not built, run dk update"
   - 读 entry
     │
     ▼
3. 校验入口文件存在
   - modules/<id>/<entry> 不存在 → 报错 "entry missing"
     │
     ▼
4. spawn 子进程
   - argv = [modules/<id>/<entry>, ...args]
   - 工作目录：保持用户当前 $PWD（不 chdir）
   - stdio：全部透传
   - 环境变量：可选注入 DK_VERSION、DK_HOME
     │
     ▼
5. 等待退出，原样返回退出码
```

**参数穿透**：`dk infile -i .` 中 `.` 由模块自己解析成当前目录，`dk` 不 chdir。`-i` 等参数原样进 `argv`，不做任何转义或拦截。

**为什么解析用根清单而不是 modules/**：
- 根清单是唯一真相源，alias 冲突在校验阶段已拒绝
- 如果某模块未编译，`dk <id>` 仍应给出明确提示（"未编译，跑 dk update"）而不是"未知模块"
- `dk list` / `gui` 读 `modules/` 是因为要展示编译状态，运行时解析需要的是"这个模块存在吗"而非"它当前是什么状态"

---

## 8. `dk list` 与 `dk gui`

### 8.1 `dk list` 数据流

```
1. 扫 modules/*/module.json
   - 目录不存在或为空 → 输出提示 "no modules built, run dk update"
     │
     ▼
2. 对每个 module.json：
   a. 解析 JSON（失败 → 标记 broken）
   b. stat modules/<id>/<entry>
      - 存在 → ready
      - 不存在 → needs_build
      │
     ▼
3. 输出表格
   ID          ALIASES          VERSION   TYPE   STATUS       DESCRIPTION
   binde       binde解包, 解包   0.1.0     go     ready        binde 二进制解包工具
   infile      文件注入          0.1.0     c      ready        infile 文件注入工具
   spark-mcp   spark            0.1.0     go     needs_build  Spark MCP 服务
```

### 8.2 状态判定

| 状态 | 条件 |
|---|---|
| `ready` | `module.json` 解析成功且 `entry` 文件存在 |
| `needs_build` | `module.json` 存在但 `entry` 文件不存在（可能被清理了或编译失败） |
| `broken` | `module.json` 解析失败或缺失关键字段 |

### 8.3 `dk gui`（TUI）

- 读 `modules/*/module.json`，跟 `dk list` 同一套数据
- 用颜色标注状态：ready 绿 / needs_build 黄 / broken 红
- 支持选择模块 → 查看详情（完整 `module.json` + `--help` 输出）
- 支持触发 `dk update <id>`（子进程调用，显示进度）
- 不写任何状态文件，全部操作通过调用 `dk` 子命令完成

---

## 9. 隔离原则

### 9.1 必须隔离

- **编译产物**：每个模块自己的 `target/`、`build/`，编译后清理，不共享
- **依赖**：模块的 `go.mod`、`Cargo.toml`、`requirements.txt` 各自独立，不跟 `dk` 合并
- **运行状态**：模块崩溃、写坏数据不影响 `dk` 和其他模块（进程级隔离）
- **版本**：模块升级不要求 `dk` 升级，反之亦然

### 9.2 必须共享

- **入口约定**：`modules/<id>/<entry>` 这个位置是 `dk` 和模块之间的唯一契约
- **清单格式**：`module.json` 的 schema 是共享的
- **环境变量**（可选）：`DK_VERSION`、`DK_HOME`，模块可选读取，不读也能跑

### 9.3 `dk` 与 Rust 模块的关系

- `dk` 自身是独立 Cargo 项目，**不把 `modules/` 下的 Rust 模块纳入 workspace**
- 每个 Rust 模块单独 `cargo build --manifest-path source-code/<source>/Cargo.toml --release`，产物复制到 `modules/<id>/<entry>`，然后清掉 `source-code/<source>/target/`
- 避免 workspace 导致的"改一个模块触发全量重编译"

### 9.4 清理规则

**黑名单删除**（只删已知构建垃圾）：

- `target/`（Rust）
- `build/`（C 构建目录）
- `__pycache__/`（Python）
- `*.o`、`*.tmp`
- `.staging/`（如果存在）

**明确不碰**：

- `source-code/` 下所有源码和资源文件
- `modules/<id>/` 下除构建垃圾外的任何文件（包括 `module.json`、`entry`、`data/`）

---

## 10. Alias 冲突处理

### 10.1 冲突检测

在 `dk update` 阶段、投影写 `module.json` 之前执行：

```rust
// 伪代码
fn check_alias_conflicts(modules: &Map<String, ModuleSpec>) -> Result<(), ConflictError> {
    let mut seen: HashMap<String, String> = HashMap::new();  // name -> owner id

    for (id, spec) in modules {
        // id 本身也占用一个可解析名
        if let Some(prev) = seen.insert(id.clone(), id.clone()) {
            return Err(ConflictError {
                name: id.clone(),
                owner_a: prev,
                owner_b: id.clone(),
                kind: ConflictKind::IdVsId,  // 正常不会发生，防御性检查
            });
        }

        for alias in &spec.aliases {
            if let Some(prev) = seen.insert(alias.clone(), id.clone()) {
                return Err(ConflictError {
                    name: alias.clone(),
                    owner_a: prev,
                    owner_b: id.clone(),
                    kind: ConflictKind::AliasVsAliasOrId,
                });
            }
        }
    }
    Ok(())
}
```

注意 `id` 也进 `seen`——防止某个模块的 alias 撞了另一个模块的 `id`（比如 `binde` 的 alias 写了 `ons`）。

### 10.2 冲突报错输出

```
error: alias conflict detected

  name: "解包"
  claimed by: binde  (aliases = ["binde解包", "解包"])
  claimed by: ons    (aliases = ["ons解包", "解包"])

fix: rename one of the conflicting aliases in modules.json,
     then run `dk update` again.

aborted: no module was built or modified.
```

### 10.3 冲突时行为

- **中断整个 `dk update`**，不写任何 `module.json`
- 保持 `modules/` 状态一致（要么全部成功，要么全部未动）
- 用户改完 `modules.json` 重跑即可

### 10.4 运行时不做冲突回退

由于 `dk update` 已保证全局唯一，运行时 `dk <name>` 的解析是**单义**的：id 精确匹配 → aliases 匹配 → 找不到报错。不做"多个 alias 命中时让用户选择"的交互。

---

## 11. 模块类型与构建方式

| type | 编译/处理 | 产物位置 | 说明 |
|---|---|---|---|
| `go` | `go build -o <out> <source>/*.go` | `modules/<id>/<entry>` | 源码目录有 `go.mod` |
| `c` | `gcc -o <out> <source>/*.c` | `modules/<id>/<entry>` | |
| `rust` | `cargo build --release` + `cp` | `modules/<id>/<entry>` | 独立 Cargo 项目，非 workspace 成员 |
| `python` | 复制 `source-code/<source>/*.py` 到 `modules/<id>/` | `modules/<id>/<entry>` | 入口是复制后的 `.py` |
| `shell` | 复制 `source-code/<source>/*.sh` 到 `modules/<id>/` | `modules/<id>/<entry>` | 入口是复制后的 `.sh` |
| `binary` | 复制预编译二进制 | `modules/<id>/<entry>` | 无编译步骤，直接复制 |

**共同点**：处理后 `modules/<id>/<entry>` 必须存在且可执行（对 binary 类型；python/shell 需要有 `#!/usr/bin/env` 或由 `dk` 用 `python3`/`bash` 调用——建议统一走可执行文件 + shebang，`dk` 直接 spawn 不区分解释器）。

---

## 12. `.gitignore` 内容

```gitignore
# 运行时产物目录，由 dk update 生成
/modules/

# 构建垃圾（如果某些模块编译到源码目录）
source-code/**/target/
source-code/**/build/
source-code/**/__pycache__/
source-code/**/*.o
source-code/**/*.tmp

# Rust
target/

# 临时文件
*.swp
*.swo
*~
```

---

## 13. 首次使用流程

```
1. git clone <repo>
2. cd dk-dev
3. cargo build --release          # 编译 dk 自身
4. ./target/release/dk update     # 首次生成 modules/
5. ./target/release/dk list       # 查看模块
6. ./target/release/dk binde ...  # 使用模块
```

`dk list` 在 `modules/` 为空时的输出：

```
no modules built yet.
run `dk update` to build all modules from source-code/.
```

---

## 14. 模块开发流程（新增模块）

1. 在 `source-code/<source>/` 下放源码和构建文件
2. 在根 `modules.json` 的 `modules` 对象里加一条：`id`、`aliases`、`version`、`type`、`entry`、`source`、`description`
3. 跑 `dk update`（或 `dk update <id>`）编译并生成 `modules/<id>/`
4. 验证 `dk <id> ...` 可用
5. 提交：只提交 `source-code/<source>/` 和根 `modules.json` 的改动，**不提交 `modules/`**

---

## 15. 与初版架构的差异（备忘）

| 项 | 初版 | 现版 | 原因 |
|---|---|---|---|
| `dk install` | 存在 | **删除** | 与 `update` 合并 |
| `install.rs` | 存在 | **移除**，逻辑并入 `update.rs` | 合并后无独立安装流程 |
| 清单位置 | 根 `modules.json` 手写 + 模块内手写 | 根手写 + 模块内**投影生成** | 消除双写 |
| 模块目录 | 源码与产物混放 | `source-code/` 源码 / `modules/` 产物 | 隔离，产物不进 git |
| `modules/` | 进 git | **.gitignore** | 二进制不进仓库 |
| 入口路径 | 约定 `bin/<id>` | 显式 `entry` 字段 | 支持 `sparkai` 这种异名入口 |
| 参数工作目录 | 未定 | 用户 `$PWD`，`dk` 不 chdir | 参数穿透语义清晰 |
| alias 冲突 | 运行时回退 | `dk update` 阶段报错中断 | 早失败，简单可预测 |

---

这套架构现在可以直接落地写代码了。`src/update.rs` 是最重的文件（编译调度 + 投影 + 清理 + 校验），`runner.rs` 相对薄（解析 + spawn），`main.rs` 负责子命令分发。需要的话下一步可以按这个文档勾出 `main.rs` 的子命令签名和 `update.rs` 的关键函数。