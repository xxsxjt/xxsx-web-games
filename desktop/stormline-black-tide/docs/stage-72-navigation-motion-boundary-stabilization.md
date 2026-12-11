# Stage 72 / v0.2.39：导航运动边界稳定化

本地最小重构与定向验证完成，完整集成待执行。指挥方提供的 Stage 71 已发布结果为 **84/84 检查、131551 断言**，仅作为继承证据，不是本阶段执行结果；本轮不将定向数量与继承基线相加申报全量。

## 重构与契约

`src/navigation_motion.gd` 将 heading 约减后和 bearing-minus-heading 的两处相同严格边界分支，提取为同脚本显式类型私有函数 `_fold_bounded_angle(angle: float) -> float`。前提仅为调用方已经产生有限且位于 `[-TAU, TAU]` 内的值；只执行原来的 `< -PI`／`>= PI` 比较及一次原加减，不是任意角度归一化工具。原 heading 位置的有符号 `fmod`、bearing 与角度计算顺序、验证短路顺序及最终有限检查保留。

`project(public, selected)` 签名、全部键／值类型、reason、中文显示文本及 available／coincident／unavailable 区分不变。精确半周仍为中性正后方，邻近值保持真实左右，微小有符号 heading 不归零。Vector2 计算和精度保持原样，无 wrapf、近似比较、epsilon 吸附、格式化变化或警告抑制。

Sim／State／Store／Catalog／Damage／Main／HUD／场景、导航采样、经济、控制和生命周期未改；三合同快玩、成绩／sidecar、legacy／损管远征和 v1 持久字段保留，无迁移或新增玩法／依赖。

## 独立边界覆盖

新入口 `tests/stage72_navigation_motion_stability_test.gd` 独立继承 SceneTree，不继承或调用旧套件，也不调用生产私有函数。通过明确 IEEE-754 binary64 位模式构造正负 PI／TAU 的前驱、精确值和后继；以正北轴向几何及字面方向预期分别断言严格规范范围、精确角度与左右决策。另含有符号零、最小非零 subnormal／其他微小 heading、正负最大有限 scalar 与 `2^1023`、巨大整周倍数；巨大值预期来自精确整数余数，而非复制生产折叠分支。

轴向位置与速度分量在 binary32 和 binary64 均精确；近正后方夹具使用 binary32 可精确表示的横向分量，并从实际存入的 Vector2 分量计算独立角度量级，不假定 Vector2 为双精度。数字容差仅用于度转换和几何量级，规范范围、非零与方向决策均单独严格断言。

守卫覆盖无效／未激活选点优先于坏公开输入、坏公开字段优先于同点、有效同点精确省略数字与 reason。交错 available／unavailable／coincident／available 后核验精确 schema／reason／文本、输入序列化字节不变、返回字典互不别名、无残留字段和确定性恢复；有限坐标相减溢出保持原 arithmetic 原因。

## 实际验证

运行命令如下，全部在项目根目录执行；runtime 目录须不存在后重跑。Python 的三个临时目录变量也指向该隔离目录。

```sh
mkdir -p tools/runtime/stage72-audit-fix/python-temp
TMPDIR="$PWD/tools/runtime/stage72-audit-fix/python-temp" TMP="$PWD/tools/runtime/stage72-audit-fix/python-temp" TEMP="$PWD/tools/runtime/stage72-audit-fix/python-temp" python3 -B -m unittest discover -s tools -p test_regression.py -v
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage71_navigation_motion_app --suite stage72_navigation_motion_stability --evidence-dir "$PWD/tools/runtime/stage72-audit-fix/focused"
```

实际由 Python subprocess 执行以上等价 argv，未改 runner 限时、诊断检查、指纹检查或玩家文件检查。官方引擎 **4.3.stable.official.77dcf97d8**，headless／Dummy，runner 为每个引擎入口显式提供 `--log-file`，本次 evidence-dir 使用全新隔离 profile。

- Stage 71 应用入口：**4873 项，0 失败，0 引擎诊断**；原记录的自然终局仍为 3917 个合法步、133.567 秒，仅 headless 原生控件几何，无桌面渲染。
- Stage 72 新入口：**329 项，0 失败，0 引擎诊断**。
- 本次两个入口共 **5202 项**，退出码均为 0；Python runner **7 测试通过**。5202 仅为定向实测数。
- runner summary 为 passed=true、sources_unchanged=true，隔离 profile 的 unexpected_player_files 和成绩文件列表均为空。

遵守本轮最多两个 Godot 脚本入口的限制，**Stage 71 纯规则独立入口本轮未运行**，其旧测试完整保留；需后续与全部注册入口一并集成验证。本轮不运行完整回归或独立 editor 导入。

## 范围与保留核验

最终仅七个允许路径变更：navigation_motion、新 Stage 72 测试、regression 末尾一次 suite 注册、project 版本行、本阶段文档、task-plan 追加和 README 当前阶段行。89 个既有 tests/*.gd／tests/*.cjs 逐文件 SHA-256 相同，所有既有 docs 文件除计划追加外均逐字节保留，旧计划为精确前缀；既有注册及顺序不变、所有注册有对应文件。没有删改、弱化、跳过或重排旧断言，继承 **131551** 棘轮门槛保留。修改文本 UTF-8 LF，无不可见格式／水印字符。

生成证据始终位于 `tools/runtime/stage72-audit-fix/`；既有 `.gitignore` 的 `runtime/` 目录规则在任意层级匹配，且没有取反规则，已静态核验，未运行 Git。没有新增 `.gdignore`、忽略配置或 baseline 源码镜像。完成核验后清理本轮全部 runtime 生成物，最终不交付日志、JSON 证据、缓存、profile、玩家文件或 workspace `.log`／`.tmp`。

完整集成必须实际运行所有注册套件，零失败、零引擎诊断且至少 **131551 断言**，保留任何更高实测基线；本阶段未宣称已通过。未执行 GUI／桌面自动化／真人试玩、导出／EXE／ZIP、网页构建／部署、Git、父目录访问或远端源码同步／commit-tree／blob 读回，不宣称完整阶段验收、发布或游戏整体完工。
