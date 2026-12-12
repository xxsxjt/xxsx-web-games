# Stage 99 / v0.2.62：雷达选中危险圈直航时窗标记

模式 feature。本轮提供的 Stage98 基线已经包含所需呈现适配器和 HUD 接线，因此直接复用 `src/radar_hazard_course_window_markers.gd` 及 `src/storm_hud.gd` 的原路径，不重复增加绘制层。`project.godot` 更新为 0.2.62，新增两份 Stage99 定向套件并在原 runner 末尾注册，历史测试与阶段文档保持原样。

## 范围与语义

仅现有「直航」开关启用且当前地速为有限原生 Vector2 时，消费同一份 Stage97 时窗 readout；tooltip 与标记共用此结果，不重新计算交点。none 不画标记；instant 以该时刻的冻结直航位置画空心菱形；span 在窗起画空心圆、窗末画空心方。固定淡青色 RGBA(0.77,0.96,1.0,0.95)、1.5px 描边，保持原空心绘制、重合圆方表达与边界省略规则；不夹边、不移动真实端点。

沿用原 picker、互斥开关、按钮及 Label tooltip、黄色虚线预览、卡片尺寸和 24px 行预算。关闭、失效、清空、换上下文与终局沿原刷新路径清除；暂停无墙钟推进，resize 从原世界标量重投影。没有新碰撞／到达语义，也没有模型、history、档案、timer、输入或自动驾驶变更。全部 src 文件逐文件 SHA-256 保持。

## 实际定向验证

只运行两个新增 Godot 脚本，官方 `4.3.stable.official.77dcf97d8`，headless／Dummy，显式 `--log-file` 和隔离用户目录。命令：

    python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage99_hazard_course_window_markers --suite stage99_hazard_course_window_markers_app --evidence-dir /tmp/stormline-stage99-course-window-markers

| 套件 | 断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage99_hazard_course_window_markers | 363 | 0 | 0 | 0 |
| stage99_hazard_course_window_markers_app | 216 | 0 | 0 | 0 |

同次合计 **579 断言，0 失败**。`summary.json`、两个 stdout 和两个 engine `.txt` 均已读回：`passed=true`、`full_regression=false`、`sources_unchanged=true`、`unexpected_player_files=[]`、`isolated_profile_score_files=[]`。证据只在上述 `/tmp` 目录，不纳入交付，工作区不写 `.log` 或 `.tmp`。

两份新入口沿用 Stage98 的独立字面几何与真实 HUD/Radar 流程，额外约束固定淡青色／描边以及无自主 process／physics process。adapter 覆盖 none／instant／span、静止与重合、0／60 秒边界、极小区间、端点独立省略、完整描边、严格类型／非有限值、溢出恢复、resize、重复复用和保留节点。app 覆盖原生选择／开关／清空信号、坏速度恢复、暂停、重排及旧回调、终局／重开／context reset、三快玩与四种尺寸、旧／显式损管 v1、源快照／模型／经济／history 不变。新文件未削弱或修改任何既有断言。

## 保留与验收边界

135 份既有 tests 文件及全部历史 docs 逐文件 SHA-256 保持；`docs/task-plan.md` 只追加本阶段。runner 原 126 入口及顺序、执行与计数政策保留，追加后为 128 个唯一且文件齐全的脚本入口，连同 import／smoke_tool 共 130 项默认配置检查；库存数不等于已运行数。修改及新增文本为 UTF-8 LF，无隐形／零宽格式字符。

完整默认回归未执行，**单次完整 QA 仍必须 >=218145 断言，且不低于任何更高已验证基线**。本轮 579 focused 断言不与历史结果相加冒称完整达标。独立 editor 导入、旧套件复跑、桌面视觉及真人试玩未测。无 GUI、main 场景实例、导出包、EXE／ZIP、网页构建或部署；遵守本轮范围，不运行 Git、不访问父目录、不做远端同步或发布。当前为 Stage99 定向验证通过。
