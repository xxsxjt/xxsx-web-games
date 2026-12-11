# Stage 70 / v0.2.37：已验证备份恢复预览

模式：feature。实现和两个新增定向入口验证完成；完整集成尚未执行。

- **只读预览。** `Store.preview_backup_restore()` 复用有界严格 UTF-8／JSON 读取和原 State 校验，返回独立深复制的有效备份状态及纯内存 quote。quote 覆盖主档存在性／大小／SHA-256、备份大小／SHA-256；不含原始字节，不写主档、备份、归档或临时文件，也不调用 `_observe()` 或重置观察基线。重复预览相同字节结果稳定。已观察冲突、有效主档、无效／缺失备份、不可完整读取或超过 1 MiB 保留上限的主档均拒绝；失败有明确消息且没有可用 quote。保留 Stage56 的 `primary_newer_schema`：可识别未来信封即使超过 98,304 字节，只要在有界读取范围内也禁止回滚；未来 state 不按 v1 解读。
- **绑定恢复。** `restore_backup(expected_quote)` 保留省略参数的原 API；显式空、null、畸形或不匹配 quote 不会降级到无绑定恢复。来源先通过 quote 和原安全规则，再写恢复产物。坏主档须完整归档并读回核验；replacement 写完并验证后，最终再次读取主档、备份和所需坏档归档，核对实际字节及指纹，随后才 rename。变化返回 conflict，仅移除此轮 replacement，保留胜出来源及别轮临时文件。已验证坏档归档可能在冲突后保留，不承诺文件系统回滚。原归档阻塞、有界保留、有效主档／未来架构拒绝和写后读回保护保留；`save_state()` 未改。
- **Main 与原生 HUD。** Archive 的 Restore 每次新预览，只有 ready 才打开确认。Main 私有保存 quote，HUD 只收到由有效备份生成的独立字符串，不接收原始字节或 quote。显示缩写远征 ID、revision、交付数／6、海区／航段、状态、资金、材料、船体、电池；仅实际存在 damage_control 时显示保存破口与封堵包。活动部署明确说明继续后还须单独确认中断返港及原损失。说明候选是上一份备份，可能较旧，不从坏主档推断进度对比或保证最新。沿用原布局、明确确认／取消及取消默认焦点。
- **生命周期。** Cancel、Escape、确认完成或失败、Reload、离开 Archive 和 teardown 清空预览。确认只能消耗打开该对话框时的 quote，不重新取候选、不调用无参数恢复。缺失预览不能授权写入。来源变化显示实际 Store 错误及原重读控件；只有显式 Reload 才承认外部主档，不自动采用外部进度。恢复失败保留已载入远征，成功只安装实际读回验证的备份状态，停在 Archive；Continue 沿用原中断部署确认与救援扣损，不自动开航。
- **持久边界。** v1 信封、字段、既有有效档、旧档未启用损管、经济、工单、遥测和三合同快玩／成绩规则不变。预览／取消无保存、启用扩展、资源花费或修订变化；恢复保留备份原 revision 和完整字节。检查缩小可检测竞争窗口，仍不是跨进程原子锁；最终检查与 rename 之间仍有窗口。

本轮实测官方 Godot `4.3.stable.official.77dcf97d8`，仅通过原 selected-suite runner 启动两个新增脚本，使用 headless／Dummy、每次调用显式 `/tmp` 日志、隔离用户 profile，以及 TMP 内的显式 expedition／records 夹具路径：

```sh
python3 -B -m unittest discover -s tools -p test_regression.py -v
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage70_backup_recovery_preview --suite stage70_backup_recovery_preview_app --evidence-dir /tmp/stormline-stage70-focused-1
```

| 定向检查 | 实测断言／测试 | 失败 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage70_backup_recovery_preview | 374 | 0 | 0 |
| stage70_backup_recovery_preview_app | 206 | 0 | 0 |
| 两个 Godot 入口合计 | 580 | 0 | 0 |
| Python runner 单测 | 7 测试 | 0 | 不适用 |

证据：`/tmp/stormline-stage70-focused-1/summary.json`，`passed=true`、`sources_unchanged=true`、`full_regression=false`，隔离 profile 无意外玩家档案。

Store 覆盖缺失／损坏主档、旧／损管备份、dock／active／retreated 状态、完整预览文案、重复无写入、深隔离、观察基线、拒绝矩阵、有界超大和未来信封、合法绑定恢复、逐字节主档／备份／归档、不增 revision、空／畸形 quote、预览至确认间主档／备份替换／等长改动／删除／损坏。确定性测试通过原 `_write_checked()` seam 在 replacement staging 期间替换／删除主档、备份和坏档归档，验证最终重查保留胜出来源、清除本轮临时文件；无 sleeps、进程竞争或生产测试开关。

应用以真实 State 动作与 Store 保存轮换出有效备份，驱动真实 MainScene／原生 Archive、Restore、Cancel、Escape、Confirm、Reload、Continue 和返回任务台，验证可见事实、取消默认焦点、加载状态不变、缺失／失效预览、冲突重读、新候选重新审阅、成功／重复确认、活动部署中断扣损、旧档不启用损管、真实归档阻塞和未来架构错误、四个快玩成绩／sidecar 文件逐字节不变。没有伪造 Store 成功响应或修改模拟器制造结局；这些是应用与持久性检查，不是自然驾驶或桌面试玩。

既有 `tests/*.gd`／`tests/*.cjs` 和历史阶段文档按本轮开工 SHA-256 保留，未删除、弱化或重排断言。原注册及顺序保留，末尾只新增两个唯一注册，脚本均存在；task-plan 原文保留为精确前缀。改动文本 UTF-8 LF，无不可见格式／水印字符。源码改动仅 Store／Main／ExpeditionHUD、新增两套测试、runner 注册、project 版本、README 当前版本行、本记录和计划追加。保留核验证据：`/tmp/stage70-preservation-result.json`。

全量集成仍须运行所有注册入口，确认零失败／零诊断并实测至少 **121077** 项断言。本轮 **580** 是定向实测数，不与继承下限相加申报全量。遵守 worker 短会话限制，未运行完整回归或独立 editor import，也未做 GUI／真人检查、PCK／EXE／ZIP、网页构建／部署、Git／远端同步或发布。所有新夹具、日志、profile 和核验证据在 `/tmp`，不进入源码镜像。本阶段定向通过不代表完整集成、真人验收、发行或整体完工。
