# ZWRT-auto-build

自动跟踪 [`fxfall/ZWRT`](https://github.com/fxfall/ZWRT) 的 `master` 分支，编译全部 ZTE 平台型号固件并发布到 GitHub Releases。

## 工作方式

- 每天北京时间 **08:00**（UTC 00:00）运行一次，检查 `fxfall/ZWRT` 的最新 commit。
- 如果该 commit 还没有对应的 Release，则拉取该 commit 并编译：
  - `zx279133` 子目标下全部设备（含 `-nowifi` 变体）
  - `zx279132` 子目标下全部设备（含 `-nowifi` 变体）
- 每个子目标使用 `CONFIG_TARGET_MULTI_PROFILE=y` + `CONFIG_TARGET_ALL_PROFILES=y`，并根据每个设备自己的软件包集合生成独立的 rootfs，避免不同型号的固件混入其他型号的插件。
- 编译成功后在同一个 Release 中上传全部固件、initramfs、manifest、`profiles.json` 以及校验文件 `SHA256SUMS`。
- 任意一个子目标编译失败时不会发布该次 Release，下一次定时任务会重新尝试。

## 手动触发

在 Actions 页面选择 `Build ZWRT Firmware` → `Run workflow`。

- 默认行为与定时任务一致：如果当前上游 commit 已有对应 Release 则跳过。
- 勾选 `force` 可强制重新编译并更新当前 commit 对应的 Release。

## 缓存与权限

- 使用 `actions/cache` 缓存 `zwrt/.ccache` 与 `zwrt/dl`，按子目标分别保存，后续增量编译更快。
- 只需要仓库自带的 `GITHUB_TOKEN`，不需要额外配置 Secrets；工作流已声明 `contents: write` 权限用于创建 Release。
- Release 标签格式：`zwrt-<日期>-<12位commit>`，例如 `zwrt-20261231-c30d78536dc1`。

## 修改编译内容

如需增减内置软件包，编辑 `.github/workflows/build-all.yml` 中 `Generate all-profiles config` 步骤里的 `.config` 片段即可。上游新增子目标时，在 `build` 任务的 `matrix.subtarget` 中追加对应子目标名称。
