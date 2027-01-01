# ZWRT-auto-build

自动跟踪 [`fxfall/ZWRT`](https://github.com/fxfall/ZWRT) 的 `master` 分支，编译全部 ZTE 平台型号固件并发布到 GitHub Releases。

## 工作方式

- 仓库根目录的 `last-build-commit.txt` 记录上一次成功编译并发布 Release 的 `fxfall/ZWRT` commit id。
- 每天北京时间 **08:00**（UTC 00:00）运行一次，并增加 **08:30** 的兜底定时以防整点任务被 GitHub 丢弃；先读取 `last-build-commit.txt`，再查询 `fxfall/ZWRT` 的 `master` 最新 commit：
  - 两者一致：跳过编译。
  - 两者不一致：拉取最新 commit 并编译；全部子目标编译并发布 Release 成功后，自动把新的 commit id 写回 `last-build-commit.txt` 并提交到仓库。
- 编译范围：
  - `zte/zx279133` 子目标下全部设备（含 `-nowifi` 变体）
  - `zte/zx279132` 子目标下全部设备（含 `-nowifi` 变体）
  - `zx279128/generic` 子目标下全部设备（ZX279128S / ZXHN Z500）
- 每个子目标使用 `CONFIG_TARGET_MULTI_PROFILE=y` + `CONFIG_TARGET_ALL_PROFILES=y`，并根据每个设备自己的软件包集合生成独立的 rootfs，避免不同型号的固件混入其他型号的插件。
- 配置固定使用 `firewall4`（nftables），避免全型号集合同时选中旧版 `firewall`（iptables）导致依赖冲突。
- 编译前会检查仓库内的 `patches/pr807-mt76-mt7996-backports-6.18.patch`：上游还未合并对应修复时自动应用以解决 mt7996 与 mac80211 6.18.67 的编译兼容问题，上游已包含该修复时自动跳过。
- `zx279128` 编译前会将上游 `zte` 目标已有的 `282-net-mediatek-wed-generic-provider-caps.patch` 复制到 `zx279128` 的 patches 目录：mt76 的 Direct-WFDMA 改动需要新版 WED 头文件声明，上游尚未给 `zx279128` 携带该补丁时自动补齐，已有则跳过。
- 编译成功后在同一个 Release 中上传全部固件、initramfs、manifest、`profiles.json` 以及校验文件 `SHA256SUMS`。只有 Release 发布成功后才会更新 `last-build-commit.txt`。
- 编译失败或 Release 发布失败时不会更新 `last-build-commit.txt`，下一次定时任务会重新尝试。

## 手动触发

在 Actions 页面选择 `Build ZWRT Firmware` → `Run workflow`。

- 默认行为与定时任务一致：如果最新上游 commit 已经记录在 `last-build-commit.txt` 中则跳过。
- 勾选 `force` 可强制重新编译当前最新 commit 并更新对应 Release。

## 缓存与权限

- 使用 `actions/cache` 缓存 `zwrt/.ccache` 与 `zwrt/dl`，按子目标分别保存，后续增量编译更快。
- 只需要仓库自带的 `GITHUB_TOKEN`，不需要额外配置 Secrets；工作流已声明 `contents: write` 权限用于创建 Release 和更新 `last-build-commit.txt`。
- Release 标签格式：`zwrt-<日期>-<12位commit>`，例如 `zwrt-20261231-c30d78536dc1`。
## 修改编译内容

如需增减内置软件包，编辑 `.github/workflows/build-all.yml` 中 `Generate all-profiles config` 步骤里的 `.config` 片段即可。上游新增目标或子目标时，在 `build` 任务的 `matrix.include` 中追加对应 `target`、`subtarget` 和 `slug`。
