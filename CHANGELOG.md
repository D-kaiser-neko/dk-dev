# Changelog

本文件记录 `dk` 框架的重要变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/)，版本号遵循 semver。

## [0.2.0] - 2026-12-28

架构重构：从「扁平 `main/*.sh` + 混合注释元数据」升级为「薄入口 + 分层库 + 目录化命令 + 函数复用 + 元数据 JSON/注释统一 + 稳定 modules.json 契约」。本次为框架级重构，**移仓库默认只保留框架代码与 `source-code/test/` 回归测试源**。

### Added（新增）

- **`main/_lib/` 全局共享库**（只定义函数，永不直接 exec）：
  - `common.sh`：颜色 / 显示宽度 / `pad_to` / `trunc_to`，新增 `err / warn / info / ok / have / require`。
  - `logo.sh`：`show_logo [--no-color] [--font <name>]`，TTY 三色渐变 figlet，非 TTY 单行降级。
  - `meta.sh`：`load_metas [group]` / `meta_field` / `load_metas_from_comments`（meta.json 权威 + 扁平注释回退）。
  - `tools.sh`：`get_tool_id / get_tool_field / get_tool_path / list_tool_ids / tool_exists` 查询 API（无 UI 输出）。
- **目录化命令**（`meta.json + main.sh + 查找/显示` 数据/UI 分离）：
  - `list/`：`dk list [all|help]`，表格 + 全字段详情，未知参数 exit 1。
  - `build/`：`main.sh` + `_lib/{progress,build_tool,clean_junk}.sh`；进度 API 参数化 label，TTY/non-TTY 退化，Rust 流式 + `PIPESTATUS[0]`，`-f/-v`，失败日志。
  - `clean/`：`main.sh` + `清理.sh` + `白名单.json`。
  - `status/`：五节检查（依赖/索引/冲突/仓库/磁盘）+ 退出码 0/1/2。
  - `update/`：`main.sh` + `下载.sh` + `检测.sh` + `version.json`（4 条 gh-proxy 前缀配置化）。
- **`module/` 分组完善**：
  - `main.sh` 路由（`""/help/list` → help exit 0；未知 → error+hint+help exit 1）。
  - `meta.json` + 子命令 `auto/edit/trans/create.meta.json`。
  - `create.sh`：`dk module create -i <path> -name <id> [-alias <a>]` 一键创建（复制源码 → 扫描 → 校验 → index → build）。
  - `_lib/{定位,校验,扫描}.sh`：`resolve_source` / `validate_module_json` / 目录扫描（auto 与 create 复用）。
- **`meta.json` 元数据**：目录命令统一 `{name,usage,desc,order,version}`，`name` 须与物理名一致，`usage` 纯 ASCII。
- **`source-code/test/`**：唯一内建回归测试源（c/go/python/rust/shell/t 六工具），`test-go/go.mod` 为 `module dk/go`。
- **`install.sh`**：首次安装（递归赋权 + 软链 `dk` + 初始 index），Termux 软链到 `$PREFIX/bin`，其他环境到 `~/.local/bin`。
- **`CHANGELOG.md`**：本文件。

### Changed（变更）

- **`dk.sh` 重写**：目录优先两级分发（`main/<cmd>/<sub>.sh` → `main/<cmd>/main.sh` → `main/<cmd>.sh` → `run.sh`）；未知子命令改由分组 `main.sh` 路由（不再在入口吞退出码）；新增含路径分隔符名字的防目录穿越处理。
- **`index.sh`**：一次 `jq -s` 扫描；**补齐保留字冲突校验**（原版收集了保留字却未实际比对）；新增 id 字符集校验与 `meta.name` 一致性校验；冲突输出双方并中断不写索引。
- **`run.sh / info.sh / which.sh / edit.sh / logo.sh`**：改用 `_lib` API；`logo` 分组折叠动态列出子命令（排除 help）；`run` 按 type 分派解释器。
- **双模式脚本**：`module/help.sh`、`module/edit.sh`、`module/trans.sh` 用 `BASH_SOURCE[0] == $0` 守护入口。
- **`edit_module_json`**：自动 build 改调 `main/build/main.sh`；校验抽到 `_lib/校验.sh`。
- **`auto.sh`**：扫描函数拆到 `_lib/扫描.sh`；预填补 `description:""`；`resolve_source` 用 `pwd -P`（兼容符号链接）。
- **README.md / docs**：重写以匹配新架构（`docs/AI初始化提示.md` 架构规范、`docs/模板教程.md` 教程、`docs/modules.json` 索引参考更新为 test 工具）。
- 内部命令互调统一用 `bash <script>` 显式调用，避免 GitHub 网页上传丢失可执行位导致的 Permission denied。

### Fixed（修复）

- `info` / `list` 空字段错位：bash `IFS=$'\t' read` 会合并连续 tab 导致空 description/aliases 串位，改用非空白分隔符 `\x1f`。
- `index` alias 冲突报告：`group_by(.name)` 后每组为数组，`.name` 取值报错，改 `.[0].name`。
- `index` meta 一致性检查 `jq` 缺 `-r`，输出 JSON  quoted 字符串导致明细无法解析。
- `build` 流式编译在 `set -euo pipefail` 下失败会中断而非计数，改用 `|| rc=${PIPESTATUS[0]}`。

### Removed（移除）

- **全部旧业务工具源码**移出仓库默认树：`binde二进制解包`、`github加速`、`infile文件注入`、`krkr-extract-termux`、`ons解包go`、`spark-mcp`、`临时邮箱`、`other`（含 `流量起飞.py`）。按新定位，业务工具经 `dk module create` / `dk module auto` 进入，不再随框架仓库分发。
- 旧扁平脚本 `main/{build,clean,list,status,update}.sh`（已目录化）。
- 误提交的运行时索引 `modules.json`（应由 `dk index` 生成，`.gitignore` 忽略）。

### Notes（说明）

- `modules.json` 顶层结构（`generated_at` / `tools.<id>.{path,version,type,description,aliases,source}` / `alias_index`）为稳定契约，本次未改动。
- 退出码约定：一般失败 1；`dk status` 0/1/2；未知子命令 1（stderr error+hint，stdout help）。
- 回归：`bash -n` 全通过；6 工具构建+调用全部通过；`dk t` 5/5；`dk module auto` 扫出 6 工具；四类冲突校验均正确 exit 1；`dk`≈0.22s、`dk list`≈0.05s（<0.5s 目标）；非 TTY 无 ANSI。
- 外部 `dk install` 暂搁置（计划中），不预建目录。

## [0.1.x] - 2026-12

- 初始框架：扁平 `main/*.sh` 调度器、`dk index/build/list/info/which/status/update/clean/logo`、交互式 `module` 编辑、gh-proxy 多线路更新、`source-code/test` 回归源。
