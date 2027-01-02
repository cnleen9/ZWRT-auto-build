# ZWRT-auto-build

自动跟踪 [`fxfall/ZWRT`](https://github.com/fxfall/ZWRT) 的 `master` 分支，按目标分别编译并发布 ZTE 平台固件到 GitHub Releases。

## 工作方式

仓库按目标拆成 3 个独立的 GitHub Actions 工作流，共用同一个可复用工作流 `.github/workflows/build-target.yml`：

| 工作流 | 目标 | 状态文件 | Release 标签 |
| --- | --- | --- | --- |
| `Build ZWRT Firmware (zx279133)` | `zte/zx279133`（全部设备，含 `-nowifi` 变体） | `last-build-commit/zx279133.txt` | `zwrt-zx279133-<日期-时间>-<12位commit>` |
| `Build ZWRT Firmware (zx279132)` | `zte/zx279132`（全部设备，含 `-nowifi` 变体） | `last-build-commit/zx279132.txt` | `zwrt-zx279132-<日期-时间>-<12位commit>` |
| `Build ZWRT Firmware (zx279128s)` | `zx279128/generic`（ZXHN Z500） | `last-build-commit/zx279128s.txt` | `zwrt-zx279128s-<日期-时间>-<12位commit>` |

每个工作流独立运行、独立记录状态、独立发布 Release：某个目标编译失败不会影响另外两个目标，也可以单独重跑失败的目标。

- 由轻量的 `Schedule Trigger` 工作流统一负责定时触发：每天北京时间 **11:17、12:41、14:07**（UTC 03:17、04:41、06:07）各尝试一次，均为非整点且避开 UTC 00 点前后的调度高峰。每次触发完成后通过 `workflow_run` 级联三个目标工作流；同一天后面的尝试在检查到状态文件已更新后会自动跳过，既提高定时触发的命中率，也不会重复编译。GitHub Actions 的 `schedule` 事件存在延迟、丢失甚至连续不触发的情况，建议配合外部定时调用 `workflow_dispatch` 兜底（见下文“外部定时触发”）。
- 每次运行先读取对应目标的 `last-build-commit/<slug>.txt`，再查询 `fxfall/ZWRT` 的 `master` 最新 commit：
  - 两者一致：跳过编译。
  - 两者不一致：拉取最新 commit 并编译；该目标编译并发布 Release 成功后，只把该目标的 commit id 写回自己的状态文件并提交。
- 每个目标使用 `CONFIG_TARGET_MULTI_PROFILE=y` + `CONFIG_TARGET_ALL_PROFILES=y`，并根据每个设备自己的软件包集合生成独立的 rootfs，避免不同型号的固件混入其他型号的插件。
- 配置固定使用 `firewall4`（nftables），避免全型号集合同时选中旧版 `firewall`（iptables）导致依赖冲突。
- 编译前会检查仓库内的 `patches/pr807-mt76-mt7996-backports-6.18.patch`：上游还未合并对应修复时自动应用以解决 mt7996 与 mac80211 6.18.67 的编译兼容问题，上游已包含该修复时自动跳过。
- `zx279128` 编译前会把仓库内的 `patches/zx279128-wed-provider-caps.patch` 放到 `zx279128` 的 patches 目录（上游目标已有该补丁时跳过）：mt76 的 Direct-WFDMA 改动需要新版 WED 头文件声明，补丁中的无 WED 分支使用 static inline 空实现，避免宏丢弃参数导致 mt76 `dma.c` 报 unused-variable 编译错误。上游合并对应修复后该步骤会自动跳过。
- 编译成功后发布该目标独立的 Release，包含固件、initramfs、manifest、`profiles.json`、`Config-*.txt`、`build-info.txt` 以及校验文件 `SHA256SUMS`。Release 先创建为 draft，上传后逐文件核对 GitHub 侧的 SHA256 摘要，全部一致才发布。仓库只保留最近 **3 天**创建的 Release：发布成功后会自动清理超过 3 天的 Release 及对应 tag，另外每天北京时间 **12:53、15:29** 由 `Clean Up Old Releases` 工作流再定时清理一次，即使上游长时间没有新提交也不会堆积旧 Release。只有该目标的 Release 发布成功后才会更新它自己的状态文件；失败时不会更新，下一次运行会重试。
- 编译目录放在 `/mnt/build_wrt`；使用 runner 自带 Go，关闭 host Python PGO，并统一使用宿主 LLVM 作为 BPF 工具链，减少无关的宿主工具编译时间。
- 每次编译会收集并上传 `build-reports` artifact（保留 7 天），包含构建时间日志、ccache 统计、宿主编译环境、配置文件和依赖信息。

> 旧的全局 `last-build-commit.txt` 已废弃，迁移为按目标拆分的 `last-build-commit/<slug>.txt`。

## 手动触发

在 Actions 页面选择对应目标的工作流（`zx279133` / `zx279132` / `zx279128s`）→ `Run workflow`。

- 默认行为与定时任务一致：如果最新上游 commit 已经记录在该目标的状态文件中则跳过。
- 勾选 `force` 可强制重新编译该目标当前最新 commit 并更新对应 Release。

## 缓存与权限

- 按目标分别用 `actions/cache` 缓存 `zwrt/.ccache`、`staging_dir/host`、交叉工具链 `staging_dir/toolchain-*`、Go/Perl 宿主编译产物和 Rust 下载包；工具链/宿主工具缓存键基于相关 Makefile 与 `.config` 符号生成，不随上游 commit 失效。
- ccache 以 `${WRT_HASH}` 作为代际键并从旧代际恢复，编译成功后保存；`cache-rollover` job 会在新代际可见后清理该目标的旧 ccache 缓存，避免缓存无限增长。
- 只需要仓库自带的 `GITHUB_TOKEN`，不需要额外配置 Secrets；工作流已声明 `contents: write`（发布 Release、更新状态文件）和 `actions: write`（清理旧 cache）权限。

## 外部定时触发

GitHub Actions 的 `schedule` 事件存在延迟、丢失甚至连续不触发的情况（仓库内实测添加每 5 分钟探针工作流后也没有任何 `schedule` run）。可用外部定时任务调用 `workflow_dispatch` 兜底：

- Windows：用任务计划程序每天北京时间 11:17、12:41、14:07 执行 `scripts/trigger-ci.ps1`。脚本会从 `GITHUB_TOKEN` 环境变量或本机 `git credential fill` 读取 token，然后触发三个目标工作流。
- Linux / fnos：在 crontab 中配置（按系统时区换算，UTC 03:17 / 04:41 / 06:07 = 北京时间 11:17 / 12:41 / 14:07）执行 `scripts/trigger-ci.sh`，并提前通过环境变量或受保护的 env 文件提供 `GITHUB_TOKEN`。

工作流仍保留 `schedule` 触发，外部触发只是兜底；重复触发时 `last-build-commit/<slug>.txt` 会避免重复编译。也可以在 Actions 页面手动运行 `Schedule Trigger`，它完成后同样会级联三个目标工作流。

## 修改编译内容

如需增减内置软件包，编辑 `.github/workflows/build-target.yml` 中 `Generate all-profiles config` 步骤里的 `.config` 片段即可。上游新增目标时，在 `.github/workflows/` 下新增对应的目标工作流并传入 `target`、`subtarget`、`slug`，同时在 `last-build-commit/` 下创建对应状态文件。
