# 阶段 74 / v0.2.40：暂停航点仪表（mode=feature）

本阶段增加实际远征暂停页的「查看航点仪表／收起航点仪表」原生按钮。每次新暂停默认关闭，只在实际活动部署、没有待存交易、确认或冲突时可用。标题、开关、继续驾驶、放弃、声音和退出在滚动内容外；滚动内容按所选公开航点、航段参考、取样接近读数、相对运动、直连礁圈净距分组，显示实际模拟时刻并明示暂停冻结。米制、北基准、船首角与所有原仪表单位／方向／不可用文本沿用原规则。无新快捷键，不选择航线、推进航点、开始航段、改装或保存，也不自动驾驶或完成目标。

## 快照来源与生命周期

`main._present_expedition()` 在暂停呈现时只捕获一次 `sim.snapshot()`；同一份公开快照用于 voyage、Navigation.project 与 NavigationInspection.compose。组合器无状态，只深复制选点与已有 leg／approach 视图，调用原 navigation_motion／navigation_clearance；不复制公式，不改原 helper 的 schema、分类、文本、守卫顺序或 tie 规则。缺少／失活选点立即替换为明确不可用内容，不能残留上个目标的航段、接近、运动或礁圈读数。时刻缺失／非有限时也明确不可用。

运行 HUD 同样从一次公开快照与选点派生 motion／clearance，补齐已有 clearance Label 的输入；保留 expedition 和 running／paused 门及 running-only leg 更新顺序。逐物理步观察器顺序不变。暂停开关／滚动／呈现只读观察结果，不 observe、clear、begin 或重新锚定。没有向 Sim 快照、State、Store、v1 或持久投影添加字段。

普通重复呈现和静音保留同一暂停内的打开状态、焦点上下文与滚动位置；主动收起再打开从顶部开始。原生继续驾驶和 P／Esc 均经原 Main 动作关闭并清空 UI；下次暂停默认关闭。确认、待存／冲突、终局、返坞、重读、替换远征、快玩和隐藏页面清除仪表内容及交互引用。离开页面的原生控件从树中移除，隐藏控件不接收指针输入。失焦暂停及既有持键抑制保留，无新按键轮询或 UI 内模拟更新。

## 原生布局

复用远征暂停页受视口限制的 ScrollContainer，禁用横向滚动并裁剪。所有可变来源文字位于滚动内容，使用普通 Label 的 WORD_SMART 换行，正文 18 号；不解析 markup、不删 Unicode、不截断名称或换行。窗口尺寸采用实际逻辑视口与原界面主题，不修改运行驾驶台布局或原导航控件。

每次内容替换／缩放创建新的正文容器，布局排序后根据实际子控件底边重新计算正文最小高度与实际高度，允许先前高度下降，随后夹紧原生滚动条。只设置 size 会被 ScrollContainer 的缓存最小高度覆盖；单向保留较大高度也会留下空白滚动区。因此协调使用实际子矩形，排除自身旧高度下限，并在延迟布局后恢复／夹紧位置。开发中 1280×720 的 30 像素末尾不可达复现由原断言捕获，修复后保留该断言；早期错误高度下限造成的空白也已由同组用例捕获并修正。

## 独立覆盖与本轮实测

两个新增 SceneTree 入口不继承或调用旧套件：

- `tests/stage74_navigation_inspection_test.gd`：**65 断言**。字面北向几何独立已知值（10 米、朝点 3 m/s、横向右 2 m/s、净距 +3 米），全部即时可用状态、腿段不可用／接近采集和实测状态、缺失时刻、输入 bytes、深层返回隔离、当前目标替换，以及 Unicode／换行／markup-like 原文。
- `tests/stage74_navigation_inspection_app_test.gd`：**5056 断言**。真实 MainScene、原生按钮、State／Store 实际付费开航，legacy v1 与显式损管各一条旅程；合法步进与独立未接仪表 Sim 逐步比较，暂停前后及自然失败终局相同。比对完整 State、Store 观察基线、所有档案／备份和预置三合同成绩／sidecar bytes，以及 review／segments／voyage_reference／navigation_approach／storm_markers／leg／导航身份。覆盖失焦、反复开关、普通及静音重呈现、原生和 P／Esc 恢复、持键不重放、恢复后换线、选点消失、确认／待存／冲突优先及所有离页清理。
- 应用中另有明确标识的合成布局／缺失公开目标／guard fixtures，不将它们当成真实驾驶。布局使用 960×600、1280×720、1440×900、1920×1080，长无空白 Unicode → 短名 → 320 行礁名、再缩放循环；实际全局矩形、视口限制、裁剪、文本高度、各段不重叠和外置动作可达均核验。通过原生 VScrollBar.value 交互滚到最后一节、返回顶部，再留在底部后替换内容；没有给 UI 私有 offset 赋值。另测已打开后只缩放、不主动重新呈现的末尾可达。

官方 **4.3.stable.official.77dcf97d8**，Compatibility 项目，headless／Dummy，显式 `--log-file`，runner 为每次运行分配隔离的用户／临时目录。最终两个入口 **5121 定向断言，0 失败，0 引擎诊断，退出 0**；Python runner 单测 **7 项通过**。重复修复运行不重复计数，失败开发轮不算最终通过。命令在项目目录执行：

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage74_navigation_inspection --suite stage74_navigation_inspection_app --evidence-dir "$PWD/tools/runtime/stage74-paused-navigation-inspector/final"
TMPDIR="$PWD/tools/runtime/stage74-paused-navigation-inspector/unit-temp" python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

runner 自身生成的各 Godot 命令均带 `--headless --audio-driver Dummy --path <当前项目> --log-file <证据目录>/engine/<suite>.txt --script res://tests/<suite>_test.gd`。最终 summary 源码前后指纹相同，隔离 profile 无意外玩家文件。日志、profile、夹具、保留核验仅写入已忽略的 `tools/runtime/stage74-paused-navigation-inspector/`，记录结果后清理本轮生成物；无工作区 .log／.tmp 交付物。

## 保留核验与集成边界

本次开始时的 **92 个既有测试文件**与历史 docs SHA-256 均保留，task-plan 原内容为精确前缀。原有 **83** 项 SCRIPT_SUITES 原顺序保留，末尾仅追加两个唯一且存在的 Stage74 入口，现 **85** 项；runner 其余行为及计数不改。旧未注册测试仍完整保留，不额外导入其他候选套件。修改／新增文本为 UTF-8 LF，无不可见格式水印。三合同、成绩／sidecar、旧／损管资格、经济、工单、观察器及 v1 规则不改。历史 Stage73 版本记录保持原文；本阶段按指定元数据使用 v0.2.40。

**完整集成待执行**：保留指挥方断言下限 **131880**，或更高已实测基线；仍须实际运行全部注册套件，零失败／零引擎诊断且总断言达到下限。本轮只跑两个独立新入口，不把 5121 加到继承数声称全量总数，也不累计重复执行。未运行 full tools/regression.py、独立 editor import、GUI／真人桌面试玩、源码远端同步／读回、PCK／EXE／ZIP、二进制发布、网页构建／部署。无 Git 命令、父目录访问或仓库操作；本轮用户边界优先于原阶段同步约定。

原生 headless 几何不证明实际桌面渲染／真人可读性；既有运行卡片溢出、礁圈相切审计问题不在此功能范围，不宣称已修复或游戏整体完成。

本阶段精确交付路径：`src/main.gd`、`src/expedition_hud.gd`、`src/navigation_inspection.gd`、`tests/stage74_navigation_inspection_test.gd`、`tests/stage74_navigation_inspection_app_test.gd`、`tools/regression.py`、`project.godot`、`README.md`、`docs/task-plan.md`、`docs/stage-74-paused-navigation-inspector.md`。
