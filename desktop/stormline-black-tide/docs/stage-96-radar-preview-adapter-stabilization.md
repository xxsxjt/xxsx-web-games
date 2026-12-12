# Stage 96 / v0.2.59：雷达预览适配器稳定化

模式 stabilization。本阶段只加固 Stage95 已有的雷达直航绘制适配器：统一有限整数／浮点校验，保护标量裁剪中的差值和端点算术，及保留名称子节点的兼容复用。`evaluate()`、`unavailable()`、60 秒最近圆心几何、颜色、虚线尺寸、tooltip、picker／互斥开关、24px 预算、模拟、经济、三快玩、成绩和 v1 档案均保持不变；`src/radar.gd` 与 `src/storm_hud.gd` 未修改。

## 实现边界

`TrendIndicator` 使用本地有限数谓词，严格接受 `int`／`float` 的有限值，拒绝 bool、字符串和其它 Variant；状态仍要求精确 String，active 仍要求 bool，缺失 active 继续默认为 true。差值溢出属于代码检查发现；没有复现为实际游戏故障。矩形裁剪在构造 `Vector2` 前检查 `x1-x0`、`y1-y0`、交点算术、边距和最终端点；有限端点但差值溢出时返回空结果。正常方向、边界、反向、水平／垂直及退化段仍使用原 Liang–Barsky 结果。

保留名称 `HazardCourseTrendIndicator` 若被非 `TrendIndicator` 子节点占用则立即失败并保持该节点的父级、owner、属性、子树和输入状态；不删除、改写、重挂、重命名或创建替代节点。兼容节点继续同步隐藏／激活并复用一个实例，坏投影没有 drawable points，恢复有效数据沿用该实例。

新增 `stage96_hazard_course_preview_stabilization_test.gd` 覆盖 malformed chart/projection、严格数值边界、状态／active 类型、有限端点差值溢出、独立字面裁剪期望、恢复、重复调用、输入不变和不兼容子节点。新增 `stage96_hazard_course_preview_stabilization_app_test.gd` 使用真实 HUD/Radar、原生 picker/toggle 和 headless SubViewport，在 960×600、1280×720、1440×900、1920×1080 间调整已选且启用的预览，覆盖暂停、坏速度恢复、清除和上下文重置。

## 验证记录

本短会话仅运行以下定向命令，证据位于 `tools/runtime/stage96-radar-preview-adapter-stabilization/focused-02/`，不会写入源码目录的日志或临时文件：

```sh
python3 -B -X utf8 tools/regression.py \
  --godot /usr/local/bin/godot4 \
  --suite stage96_hazard_course_preview_stabilization \
  --suite stage96_hazard_course_preview_stabilization_app \
  --evidence-dir "$PWD/tools/runtime/stage96-radar-preview-adapter-stabilization/focused-02"
```

最终同次两个定向套件实测如下；这不是完整默认回归：

| 套件 | 断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage96_hazard_course_preview_stabilization | 563 | 0 | 0 | 0 |
| stage96_hazard_course_preview_stabilization_app | 62 | 0 | 0 | 0 |

同次 **625 focused 断言**。实际读回 `summary.json`、stdout 与显式 engine/*.txt 日志：官方 `4.3.stable.official.77dcf97d8`、headless／Dummy、隔离 HOME／用户／数据／配置／缓存／临时目录，`passed=true`、`sources_unchanged=true`、`full_regression=false`、`unexpected_player_files=[]`、`isolated_profile_score_files=[]`。没有 warnings、engine errors 或测试失败。参数和隔离逻辑沿用原 runner；未实例化 main 场景。

首轮 `focused-01` 的两个新套件各有一条测试期望错误：GDScript 十进制 parser 把极小 subnormal literal 解析为 signed zero，改用明确 IEEE binary64 字节构建并确认正负非零；真实 HUD 首次展示另发一次原 context reset 通知，修正初始 contact 信号数为三（reset、snapshot、selection），后续不额外放宽。首轮 562／62 断言各一失败原证据保留，不计入最终通过次数。注册／文档更新脚本首次使用当前 Python 不支持的 `Path.write_text(newline=...)`，在写入前即停止；修正后完成，未运行引擎。两轮只执行同两份 Stage96 测试，没有其它脚本测试或全量执行。

保留证据为 `preservation-before.json` 与 `preservation-after.json`：129 份既有 tests 文件逐文件 SHA-256 不变；除适配器外全部既有 src（包括 Radar/HUD）与 scenes 不变；全部历史 docs 不变，task-plan 原 151348 字节前缀保留；runner 精确删除本轮追加的注释与两条注册后 SHA-256 与输入完全相同。122 个当前脚本注册均有对应测试文件，124 个默认检查仅为配置数量。全部交付文本通过 UTF-8、LF 与无 Unicode Cf 格式字符核验。

提供的 Stage95 发布结果 **122/122 检查、216263 断言**只是完整回归基线，本阶段不把 focused 或历史数值相加冒充全量。完整默认回归、Stage95 重跑、桌面试玩、导出、PCK／EXE／ZIP、网页构建、Git 和远端同步均未在本 worker 执行。

## 交付与保留

交付只包含本阶段允许的适配器、两份 Stage96 测试、runner 末尾两项注册、版本／README、本文档和 task-plan 追加项。所有既有测试文件和既有 runner 注册保持原字节与原顺序；历史 Stage95 文档及 task-plan 前缀保留。断言门禁保持 **>=216263**，不得用 focused 结果降低或替换该基线。

本 worker 的短会话约束明确禁止完整 `tools/regression.py`，且最多两份定向脚本，因此没有执行技术规格第6项所列 Stage95复跑／完整editor导入／完整默认回归。阶段状态为**实现及定向验证完成，完整验收未完成**。外层须使用未改 flags/counting 的原 runner 另行执行：

```sh
python3 -B -X utf8 tools/regression.py \
  --godot /usr/local/bin/godot4 \
  --suite stage95_hazard_course_preview_visual \
  --suite stage95_hazard_course_preview_app \
  --suite stage96_hazard_course_preview_stabilization \
  --suite stage96_hazard_course_preview_stabilization_app \
  --evidence-dir "$PWD/tools/runtime/stage96-radar-preview-adapter-stabilization/focused-with-stage95"
python3 -B -X utf8 tools/regression.py \
  --godot /usr/local/bin/godot4 \
  --evidence-dir "$PWD/tools/runtime/stage96-radar-preview-adapter-stabilization/full-acceptance"
```

以上是未执行的后续命令。完整默认回归必须单次124/124检查通过、断言至少216263（若存在更高已验证基线则不得低于它）、零失败／引擎错误／警告、sources_unchanged=true且无意外玩家文件；不得合并本次625或历史发布总数冒充一次完整执行。所有 runtime 证据只保留于 tools/runtime/stage96-radar-preview-adapter-stabilization/ 并排除源码交付。源码镜像及远端读回由 orchestrator 负责，本 worker 未运行 Git 或访问父目录。
