# Stage 73 / v0.2.40：航点直连礁圈净距

本地功能与两个独立入口的定向验证完成，完整集成待执行。指挥方给定 Stage 72 已发布基线 **85/85 检查、131880 断言**是继承证据；本轮 **5522** 是新增入口的实际定向实测，不与继承证据相加申报全量。

## 只读几何契约

新增 `src/navigation_clearance.gd`，stateless RefCounted 的 `project(public: Variant, selected: Variant) -> Dictionary` 仅消费公开 `position`、同次 Navigation.project 的活动 `point` 与 `hazards`。无场景／磁盘依赖，不读私有 Sim、舱位、声纳、速度、流场、经济或持久档案。

计算当前船位到所选点的**闭合有限线段**：圆心投影参数限制到 [0,1]，最近点距离减半径为有符号米制净距。包括两端点及端点外的圆；负数穿入圆内部、精确零相切／接触、正数分离，不以 epsilon 或近似比较改变分类。半径 0 合法；严格相同端点返回无段状态，正短段不归零。先检查 Vector2 差的有限性，再用实际存储坐标的标量差和 binary64 平方计算，避免 Vector2.length_squared 对极短段的下溢，并减少额外 Vector2 舍入；输入精度仍受官方引擎 Vector2 的 binary32 储存约束。中间差、平方、点积、参数、残差、距离和最终净距均受有限／有效守卫约束。

检查全部 hazard，没有前八项截断。数组元素须为 Dictionary，kind 须为 String；其他字符串 kind 不参与礁圈计算，也不读取其礁圈专用字段。reef 缺省 kind／name／radius 分别为 reef／公开礁／0.0；name 须为 String、position 须为有限 Vector2、radius 须为有限 int/float 且非负，bool 不作为数字。任何畸形元素或礁圈使整份结果不可用，避免报告不完整的统计。最小净距严格比较，相等保留原始数组中较早的 index。

守卫优先级为：活动选点 → 公开船位／选点坐标 → hazards 数组及全部元素 schema → 严格同点 → 线段算术 → 全部礁圈算术 → no_reefs／available。reason 分别为 selection、input、hazards、hazard、arithmetic；先校验全部发布数据再进入几何状态。无选择优先于所有其他坏输入，畸形发布优先于同点。

返回每次新建的字典，精确 schema 如下：

- unavailable：state、available=false、reason、text。
- coincident：state、available=false、text；无参考线段，不编造方位或净距。
- no_reefs：state、available=false、checked_reefs=0、text；显式空数组或只有其他 kind 的数组，区别于缺失／非数组发布。
- available：state、available=true、checked_reefs、penetrating_reefs、tangent_reefs、clearance_m、limiting_index、limiting_name、relation、text。relation 为 penetrating／tangent／separated；只有此状态包含净距和限制礁数据。

## Main、HUD 与生命周期

Main 在原 expedition running／paused 门内，用同一公开快照与同一 `hud_view.navigation` 派生 navigation_clearance，只加入 HUD 副本；不改 Sim 快照。legacy 与损管远征都可用，不要求／启用任何扩展。新增一项 wrapping 原生 Label，显示「航点直连几何」、穿入／相切／分离、已查圆数、穿入与相切数、限制礁名及带符号米数。0 < |净距| < 0.1 使用明确的 +<0.1／-<0.1 m 和正值／负值低于显示分辨率说明，避免格式化成零而丢失方向。说明仅指当前直连段／公开圈，非预测轨迹、船体净距或安全走廊。

每次正常 presentation 重新投影。HUD 在判断早退屏幕前替换／隐藏并清空仪表文本，暂停可消费同次冻结快照；原父面板可见性与暂停布局保留。路线选择／N／B／C、公开目标消失、终局、返坞、重读、重开和快玩切换不保留旧礁数据。没有新控制、报警、自动推进、自动驾驶、奖惩或历史写入。原导航、距变采样、相对运动、雷达和驾驶输入逻辑不改。Sim／State／Store／Catalog／Damage／Records／Review／v1、经济、工单、复盘／上航参考／手动航段均无生产改动。

## 独立覆盖

两个新脚本各自继承 SceneTree，不继承或调用旧套件，无生产测试钩子、sleep 或断言填充。

纯几何入口以字面预期覆盖四个基准方向、对角、两端外圆心、端点相切／在圈内、整段在圈内、穿越、零半径、binary32 坐标与 binary64 半径的非零邻界、极短正段和 Vector2 最小正 subnormal、同点、默认字段、多礁统计与稳定 ties、current 忽略及第 13 项礁圈。另含全部缺失／畸形形状、bool-as-number、负半径、非有限输入、有限 Vector2 差溢出守卫、巨大有限半径／坐标、交错状态的精确 schema、确定性、输入字节及返回隔离和隐藏 cargo／无关字段独立性。平移／旋转仅用精确整数平移和直角旋转，符号断言与数值容差分开。

应用入口加载真实 MainScene／原生 HUD，经 State／Store 的真实付费保存开航覆盖 legacy 与损管档；以独立端点点积及三角形面积几何 oracle，对比同次公开快照的仪表显示。覆盖原生选择、N／B／C、走完整条路线、未选／不可用选点、焦点丢失、暂停冻结与持键防重放、返回船坞、重开／重读及三合同快玩；发布数组移除的夹具仅用于 Main 的目标消失／无礁替换，并恢复完整模型，不在夹具上驾驶。真实合法输入与独立 Sim 实例逐步比较，损管分支自然失败经原终局 State／Store 结算，**3959 个后续合法步、132.567 秒模拟时钟**；不是成功路线、最优策略或平衡验收。presentation／选点期间完整 State、Store、成绩与 sidecar 字节不变，暂停不改变旧观察器历史。

原生控件在 960×600、1280×720、1440×900、1920×1080 检查长礁名、低于显示分辨率的负值和同显导航／距变／运动／损管／电量／航段／靠港卡片的换行、包含、互不遮挡和按钮焦点。几何夹具只验证 headless 原生 Control 布局，不代表桌面渲染或真人试玩。

## 实际命令与结果

工作目录为本项目根目录，无 Git 操作或父目录访问。Python 以 subprocess 等价 argv 执行单测，三个临时目录变量均指向该 runtime 内新建 python-temp；引擎由原 selected-suite runner 调用：

```sh
mkdir -p tools/runtime/stage73-waypoint-reef-clearance/python-temp
TMPDIR="$PWD/tools/runtime/stage73-waypoint-reef-clearance/python-temp" TMP="$PWD/tools/runtime/stage73-waypoint-reef-clearance/python-temp" TEMP="$PWD/tools/runtime/stage73-waypoint-reef-clearance/python-temp" python3 -B -m unittest discover -s tools -p test_regression.py -v
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage73_navigation_clearance --suite stage73_navigation_clearance_app --evidence-dir "$PWD/tools/runtime/stage73-waypoint-reef-clearance/focused"
```

官方 **4.3.stable.official.77dcf97d8**、headless／Dummy，两个引擎入口均显式 `--log-file`，全新隔离 user-profile。

| 入口 | 实测断言 | 失败 | 引擎诊断 | 退出码 |
| --- | ---: | ---: | ---: | ---: |
| stage73_navigation_clearance | 1089 | 0 | 0 | 0 |
| stage73_navigation_clearance_app | 4433 | 0 | 0 | 0 |
| 定向合计 | 5522 | 0 | 0 | 0 |

Python runner **7 项通过**。首次两个 Godot 入口均通过，无引擎修复／重跑；开发写入时一次 Python write_text 的 newline 参数不兼容在文件写入前报错，已改为 UTF-8 write_bytes，未影响游戏运行。summary.json 为 passed=true、sources_unchanged=true，unexpected_player_files 与 isolated_profile_score_files 均为空。记录后清理本轮 runtime 内生成的日志、profile、夹具及机器证据；文档保留实际数字及命令。

## 保留与待集成边界

全部 **90 个既有测试文件**与历史 docs SHA-256 不变，task-plan 精确追加。**83 个原脚本注册原序保留**，末尾只新增两个唯一且有对应文件的入口；其余 runner 字节保持不变。最终仅十个允许文件变化：新 helper、Main、HUD、两新测试、runner 注册、project 版本、README 当前信息、task-plan 追加、本阶段文档。修改／新增文本为 UTF-8 LF，无不可见格式／零宽水印。原测试未删除、改名、改断言、跳过或重排；不引入无关候选套件或降低 runner 门禁。

既有 `.gitignore` 的 `runtime/` 规则在任意层级匹配，且无取反规则，已静态核验，无忽略配置编辑或 Git 命令。所有本轮临时文件只在 `tools/runtime/stage73-waypoint-reef-clearance/`，未在工作区创建 .log／.tmp，无意外玩家文件。只清理本轮创建的产物，保留原有内容。

完整集成仍必须实际测量**每个注册套件**，全部零失败／零引擎诊断且总断言 **>=131880**，保留任何更高实测基线。5522 不与继承结果拼接成新全量数字。本轮未执行原套件、完整回归、独立 editor 导入、导出／PCK／EXE／ZIP、GUI／桌面自动化／真人试玩、网页构建、远端同步／读回、发布或部署；不宣称完整集成、发行或游戏整体完成。


## 2026-12-11 审计路径修复与定向复核

静态范围审计指出上轮 `tools/runtime/short-session-cockpit-fix/` 下五个遗留产物不在本任务指定的证据目录：`engine/expedition_app.txt`、`engine/stage73_navigation_clearance_app.txt`、`expedition_app.txt`、`stage73_navigation_clearance_app.txt` 和 `summary.json`。本轮仅清理这些生成物及其空目录；没有删除、重命名、清空或修改任何测试，也没有改动生产源码、runner、配置、README 或历史阶段文档。现有 Stage73 实现保留。

复核命令与上文所列相同；Python 单测由 subprocess 设置 TMPDIR／TMP／TEMP 到指定 runtime 的 python-temp，两个 Godot 入口经原 selected-suite runner 执行，未执行任何旧 Godot 套件。官方 Godot `4.3.stable.official.77dcf97d8` headless／Dummy，显式 `--log-file` 与本轮新建隔离 profile：纯几何 **1089**、应用 **4433**，共 **5522 项／0失败／0引擎诊断**，退出码均 0；Python runner **7项通过**。应用再次实测自然失败前 3959 个合法步、132.567 秒模拟时钟。这是独立复核，不重复累计为新覆盖或全量断言数；本轮没有失败或引擎诊断。

以本轮开始时内容建立 SHA-256 保留清单，运行后 **92 个现有测试文件（含两个 Stage73 入口）**、**84 个历史文档**与 **123 个源码指纹**逐项一致；runner 整文件不变，85 个脚本注册保持原序且各有唯一入口，Stage73 两项各一次。该比对证明本轮保留，不代替 Stage72 发布版本的独立历史比对。两个当前阶段文档仅追加记录，原内容保留。全部十个 Stage73 交付文本核验为 UTF-8 LF、无不可见格式／零宽字符。既有 `runtime/` 忽略规则和无取反规则仅静态读取，无配置改动。runner 的 sources_unchanged=true，隔离 profile 和项目玩家文件扫描均为空。

本轮日志、profile、夹具及保留清单只生成在 `tools/runtime/stage73-waypoint-reef-clearance/`，读取并记录上述结果后全部清理；审计列出的五个路径均不再存在。不执行 Git、父目录访问、完整回归、独立 editor 导入、GUI／真人试玩、导出／EXE／ZIP、网页或远端操作。完整集成仍待所有注册套件实际测量为零失败／零诊断且总断言 **>=131880**，保留更高实测基线，不以 5522 加继承证据申报全量。
