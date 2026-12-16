# D-Kaiser Dev (dk)

Termux 环境下的模块调度器。一个 `dk` 命令，统一调用几十个零散的小工具。

```
dk binde -i archive.bin          # 调用 binde 解包
dk krkr-pimg unpack.psb          # 调用 krkr CG 合并
dk 临时邮箱                      # 用 alias 调用
dk list                          # 看看有哪些工具
```

---

## 特性

- **零编译**：纯 Shell 实现，`git clone` 后即可用
- **统一入口**：`dk <工具名>` 调用所有工具，不用 `cd` 进目录找脚本
- **工具集支持**：一个源码目录可产出多个独立工具（如 `krkr-extract-termux` 出 3 个工具）
- **别名灵活**：`dk binde` / `dk binde解包` / `dk 解包` 指向同一个工具
- **参数透传**：`dk infile -i .` 中的 `.` 就是你的当前目录，`dk` 不 chdir
- **版本对比**：`dk update` 只重编版本变动的模块，不动其他
- **冲突早失败**：alias / 保留字冲突在编译前就报错，不浪费编译时间
- **隔离**：模块之间、模块与 `dk` 之间完全隔离，互不影响

---

## 快速开始

### 依赖

- Termux（或任何有 bash 的环境）
- `jq`：`pkg install jq`
- 各模块的构建工具（Go / GCC / Cargo 等，按需安装）

### 安装

```bash
# 1. 克隆仓库
git clone https://github.com/D-kaiser-neko/D-kaiser-dev.git ~/dk-dev
cd ~/dk-dev

# 2. 权限
chmod +x dk.sh main/*.sh

# 3. 全局可调用（二选一）
ln -s ~/dk-dev/dk.sh $PREFIX/bin/dk
# 或
alias dk=~/dk-dev/dk.sh

# 4. 首次构建所有模块并生成索引
dk update

# 5. 验证
dk list
```

### 第一次用

```bash
dk                      # 显示 logo 与用法
dk list                 # 列出所有工具
dk binde --help         # 调用具体工具
```

---

## 命令

| 命令 | 说明 |
|---|---|
| `dk <name> [args...]` | 调用工具（`<name>` 是 id 或 alias） |
| `dk list` | 列出所有已注册工具及状态 |
| `dk index` | 重新扫描 `source-code/`，重建 `modules.json` |
| `dk update [id]` | 编译版本变动的工具（省略 `id` 则全部检查） |
| `dk build <id>` | 强制重编指定工具（不看版本） |
| `dk clean [id]` | 删除 `modules/`（全部）或 `modules/<id>/`（单个） |
| `dk logo` | 显示 logo 与用法（无参数时的默认行为） |

### `dk list` 输出的状态

| 状态 | 含义 |
|---|---|
| `ready` | 工具已编译，可直接调用 |
| `needs_build` | 已注册但产物不存在，跑 `dk update` 修复 |

### 示例

```bash
# 查看当前有哪些工具
dk list

# 调用 binde 解包 archive.bin 到当前目录
dk binde -i archive.bin

# 用中文别名
dk 解包 archive.bin

# 查看某个工具是否已编译
dk list | grep krkr

# 更新所有版本变动的工具
dk update

# 只更新一个
dk update krkr-pimg

# 强制重编（不管版本）
dk build binde

# 清掉所有产物（索引保留）
dk clean
```

---

## 目录结构

```
dk-dev/
├── dk.sh                       # 入口，极薄分发器
├── docs/
│   ├── AI初始化提示.md          # 面向 AI 助手的完整架构说明
│   ├── module.json             # 单工具 module.json 模板
│   ├── module-toolset.json     # 工具集 module.json 模板
│   └── modules.json            # modules.json 模板
├── main/                       # 内建子命令（文件名即命令名）
│   ├── build.sh
│   ├── clean.sh
│   ├── index.sh
│   ├── list.sh
│   ├── logo.sh
│   ├── run.sh
│   └── update.sh
├── source-code/                # 【git】模块源码
│   ├── binde二进制解包/
│   │   ├── module.json
│   │   ├── go.mod
│   │   └── main.go
│   ├── krkr-extract-termux/
│   │   ├── module.json
│   │   ├── krkr_pimg_CG_merge/
│   │   ├── talk_to_voice/
│   │   └── tjs2Decompiler/
│   └── 菜单/
│       └── AI类/
│           ├── module.json
│           └── *.sh
├── modules/                    # 【.gitignore】运行时产物
│   └── <id>/
│       └── <entry>
└── modules.json                # 【.gitignore】运行时索引
```

三层职责：

| 层 | 文件 | 手写 | git | 职责 |
|---|---|---|---|---|
| 1 源码声明 | `source-code/<source>/module.json` | ✅ | ✅ | 声明工具 id、版本、类型、入口、别名 |
| 2 运行时索引 | `modules.json` | ❌ | ❌ | `dk index` 生成，`dk <name>` 查表用 |
| 3 运行时产物 | `modules/<id>/<entry>` | ❌ | ❌ | 编译产物，可执行文件 |

**手写只有层 1**，其余全部派生。`modules/` 和 `modules.json` 在 `.gitignore` 里，克隆仓库后跑一次 `dk update` 即可。

---

## 新增一个工具

### 场景 A：单工具

在 `source-code/<目录>/` 放源码和 `module.json`：

```json
{
  "mytool": {
    "version": "0.1.0",
    "type": "go",
    "entry": "mytool",
    "aliases": ["我的工具"],
    "description": "一个示例工具"
  }
}
```

顶层 key `mytool` 是工具 id，用户 `dk mytool` 直接调用。

### 场景 B：工具集

一个 source 目录产出多个工具时，用 `subpath` 指向各自的子目录：

```json
{
  "krkr-pimg": {
    "version": "0.1.0",
    "type": "rust",
    "entry": "krkr-pimg",
    "subpath": "krkr_pimg_CG_merge",
    "aliases": ["krkr-CG"],
    "description": "krkr CG 合并"
  },
  "krkr-tjs": {
    "version": "0.1.0",
    "type": "rust",
    "entry": "krkr-tjs",
    "subpath": "tjs2Decompiler",
    "aliases": ["tjs2"],
    "description": "tjs2 反编译"
  }
}
```

### 场景 C：同目录多脚本（shell 工具集）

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

省略 `subpath`，`entry` 为脚本文件名。

### 字段参考

| 字段 | 必填 | 说明 |
|---|---|---|
| 顶层 key | ✅ | 工具 id（ASCII 短名，全局唯一，不撞保留字） |
| `version` | ✅ | semver，`dk update` 对比依据 |
| `type` | ✅ | `go` / `c` / `rust` / `python` / `shell` / `binary` |
| `entry` | ✅ | `modules/<id>/` 下的产物名；也是 Go/Rust 编译产物名 |
| `subpath` | ❌ | 工具集内子目录，省略时默认 source 根目录 |
| `aliases` | ❌ | 别名数组，全局唯一 |
| `description` | ❌ | 一句话描述 |

### 完成后

```bash
dk update            # 编译新工具 + 重建索引
dk list              # 验证显示 ready
dk mytool --help     # 调用验证
```

然后提交：**只提交 `source-code/` 的改动**，`modules/` 和 `modules.json` 在 `.gitignore` 里不进 git。

---

## 保留字

`main/*.sh` 的文件名是内建子命令，也是保留字。当前保留字：

```
build  clean  index  list  logo  run  update
```

任何工具的 `id` 或 `aliases` 都不能占用保留字，否则 `dk index` 报错中断。内建子命令优先于用户模块——`dk list` 永远走 `main/list.sh`，不会被用户模块劫持。

---

## 工作流程

### `dk update` 做了什么

```
1. 预检：扫 module.json，检查 alias / 保留字冲突
   └─ 冲突 → 报错中断，不编译任何东西
2. 逐工具对比版本（modules.json 里的 version vs module.json 的 version）
   └─ 一致且产物存在 → 跳过
3. 按 type 编译：
   go     → go build -o modules/<id>/<entry> .
   c      → gcc -o modules/<id>/<entry> *.c
   rust   → cargo build --release && cp target/release/<entry>
   python → cp <entry>
   shell  → cp <entry> && chmod +x
   binary → cp <entry> && chmod +x
4. 清理构建垃圾（target/、build/、__pycache__/、*.o、*.tmp）
5. 重建 modules.json 索引
```

### 为什么需要 `dk index`

`dk index` 手动重建索引，`dk <name>` 运行时不触发重建。这样：

- `dk <name>` 永远 O(1) 查表，不扫目录、不解析 JSON
- 用户改了 `module.json` 后自己跑 `dk index` 或 `dk update`
- 避免"每次调用都重新扫描"的性能开销

---

## 隔离原则

- **模块之间隔离**：各自独立构建、独立版本、独立产物，互不影响
- **`dk` 与模块隔离**：`dk` 不依赖模块，模块不依赖 `dk` 的内部实现
- **唯一契约**：`modules/<id>/<entry>` 这个路径是 `dk` 和模块之间唯一的约定
- **无全局状态**：`dk` 不写任何配置文件，全部状态在 `modules.json`

---

## 常见问题

**Q: `dk <name>` 报 "entry missing"？**
A: 索引里登记了但这个工具的产物不存在。跑 `dk update <id>` 编译它。

**Q: `dk list` 显示 `needs_build`？**
A: 同上。产物缺失（可能被 `dk clean` 删了，或首次克隆还没编译）。

**Q: 改了 `module.json` 但 `dk list` 没变？**
A: 需要跑 `dk index` 或 `dk update` 重建索引。索引不是自动更新的。

**Q: alias 冲突了怎么办？**
A: `dk index` 会报错指出冲突双方。改掉其中一个的 alias 后重跑 `dk index`。

**Q: 我想加一个内建子命令（比如 `dk status`）？**
A: 加一个 `main/status.sh` 即可，`chmod +x`。`dk.sh` 自动分发，`status` 自动成为保留字，不需要改其他文件。

**Q: Rust 模块的产物名跟 `entry` 不一致怎么办？**
A: 改模块自己的 `Cargo.toml`，让 `[[bin]] name` 或 `[package] name` 跟 `entry` 一致。这是模块作者开发时取好的名字。

---

## 文档

- [`docs/AI初始化提示.md`](docs/AI初始化提示.md)：完整架构说明，面向 AI 助手和模块开发者
- [`docs/module.json`](docs/module.json)：单工具 `module.json` 模板
- [`docs/module-toolset.json`](docs/module-toolset.json)：工具集 `module.json` 模板
- [`docs/modules.json`](docs/modules.json)：索引结构参考

---

## License

[MIT](LICENSE)