# Stage 71 / v0.2.38：航点相对运动仪表

本阶段完成本地实现与定向验证。完整集成、远端源码镜像／读回、桌面试玩和二进制发行仍未验证。继承 Stage 70 的全量实测基线 **121657** 断言，本轮没有运行完整回归，不把定向断言与基线相加申报实测总数。

## 几何与公开数据契约

纯函数 `NavigationMotion.project(public: Variant, selected: Variant) -> Dictionary`（src/navigation_motion.gd）只读取公开快照的 position、heading、velocity，以及同次 Navigation.project 的严格 bool active 和 Vector2 point。所有字段先验证类型再转换；bool 不能充当数字。无场景、节点、磁盘、Input、墙钟、隐藏目标、环境流或模拟器内部依赖。不修改或保留输入，每次新建返回字典。

坐标为米，+X 东、-Y 北；heading 是弧度，零北、顺时针正。`d = point - position` 有限且非零时，`u = d / |d|`、`right = (-u.y, u.x)`。瞬时朝点速度 `velocity.dot(u)` 正朝点、负离点；横向速度 `velocity.dot(right)` 正视线右侧、负左侧。左右参照船至航点方向，不归因环境流、水速或漂移。用双精度标量平方和开方计算长度，避免 Vector2 平方长度把微小正距离下溢为同点；原 8 米近点半径不替代此规则。减法、长度、归一化、角度和点积逐项检查有限结果。

heading 先经有符号 fmod(TAU) 及严格边界比较归一化到 **[-PI, PI)**；视线角 `atan2(u.x, -u.y)` 减 heading 后同样用严格比较归入此区间。正为船首右侧、负左侧，精确 -PI 显示中性“正后方”；精确零显示“船首方向”，不推断船正在朝点航行。避免 wrapf 的近端点近似吸附；接近半周和微小非零 heading 保留真实方向，不用生产 epsilon 抹零。

返回数字 distance_m、angle_radians、angle_degrees、toward_mps、transverse_mps 与 bow／独立显示字符串分离；非零不足显示精度的量用带左右／朝离标签的 `<0.1`，速度均标 m/s。精确零显示 0.0，避免负零和误导的舍入零。停船仍有有效船首方向及零速度投影。所有输入有效且精确同点时返回 state=coincident，明确无径向／船首角／速度投影并省略全部数字；无选点、走完、缺失／null／错误类型／非有限和派生算术溢出返回 state=unavailable，无旧数字，不回退港口、先前点或隐藏舱位。后续有效调用直接恢复。

## Main 与原生 HUD

Main 在远征 running／paused 的原 HUD 发布中，从同一公开快照和已生成的 Navigation.project 结果派生 navigation_motion，仅写 HUD 副本。无模拟步进、第二采样器、存档、历史事件、新控制、自动切点或驾驶动作。原北基准方位／船距、航段几何、NavigationApproach 的实际测距间隔、手动 B 和参考说明保留。新增“船首相对”与“当前快照投影”明确瞬时世界速度投影，不能当作实测区间闭合速度或预计到达。

新增一个可换行 Label，沿用 400 逻辑像素导航卡、现有自动纵向排版和界面缩放，无需改动其他控件布局。N／选择／B 立即使用新点；C／最终 B 立即清除旧读数。暂停及失焦冻结真实模拟与既有观察器；重复发布确定且不采样。档案／船坞预选、取消、被拒绝、实际 Store 失败或 CAS 冲突出航不显示运行仪表。非航行生命周期与快玩主动清空隐藏新 Label，终局／返坞／重读／重开不保留旧显示。

Sim／Catalog／Damage／State／Store／经济／工单／复盘／参考／手动航段／原导航采样均未修改；没有新增 v1 字段或自动启用损管。legacy v1 和正式新建损管远征均通过真实 State／Store 付费保存开航；三快玩合同、成绩、备份与完整性 sidecar 字节保留。

## 专项验证

两个新增入口独立 extends SceneTree，不继承或执行旧套件。纯规则用独立标量算式检查八方向与对角、前进／倒行／横行及两横向符号、停船、朝向绕回、对齐／正后／近正后、平移坐标、微小正距离、同点、微小有符号 heading／低精度速度、畸形／bool／非有限／有限算术溢出、后续恢复、输入不可变、返回隔离及重复确定性。容差只用于断言，生产不截断近零值。

应用测试加载真实 MainScene／原生 HUD，通过 N/B/C 输入边界与原生选项／按钮覆盖选点、改点、完成／清空、重复发布、暂停失焦及持键防重放。legacy 与损管档都以原 State／Store 准备，实际付费开航后 90 步合法短驾驶，每步与独立未修改 Sim 完全相等并独立计算显示投影。还覆盖真实备份阻塞失败／竞争 Store 提交冲突、取消／拒绝开航、返坞／重读／远征重开与三个快玩合同短驾驶。导航行为及重复发布前后完整档案字节、快玩成绩和 sidecar 一致。损管航次继续合法控制，额外 **3917 步**后自然失败，模拟总时刻 **133.567 秒**，由原 State／Store 实际结算；没有伪造终局、模拟字段或成功 Store 响应。

四尺寸 **960x600、1280x720、1440x900、1920x1080** 检查原生控件矩形、Label 最小高度、选项／按钮边界与驾驶焦点，以及导航／航段／停泊和其他可见信息的分离。长标签、进水／能耗／停泊同时显示使用独立 HUD 展示夹具，未改真实 Sim；无效／同点显示替换也由独立展示夹具覆盖。这些是 headless 控件几何检查，**不验证桌面渲染，不是真人试玩**。

最终命令（下列路径是项目内忽略证据，不交付生成文件；重跑需使用未存在的新 evidence-dir）：

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage71_navigation_motion --suite stage71_navigation_motion_app --evidence-dir "$PWD/tools/.stage71-runtime/verified"
TMPDIR="$PWD/tools/.stage71-runtime/python-temp" TMP="$PWD/tools/.stage71-runtime/python-temp" TEMP="$PWD/tools/.stage71-runtime/python-temp" python3 -B -m unittest discover -s tools -p test_regression.py -v
```

最终官方 Godot 4.3 headless／Dummy：纯规则 **5013**、应用 **4873**，共 **9886 项／0 失败／0 引擎诊断**，两入口退出 0。原 runner 保留诊断拒绝、源码指纹、120 秒超时、profile 隔离及意外玩家产物检查；verified/summary.json 显示源码指纹前后一致、profile 无意外玩家文件。Python runner **7 测试通过**。

开发轮记录保留在同一 runtime 内：第一轮应用 12 项夹具失败，原因是船坞自动选约后错误假设没有报价而进入确认页，后续按钮检查连带失败；改用档案页真实拒绝开航。补充边界后纯规则捕获 1 项近正后方方向失败，确认 wrapf 吸附端点后以严格归一化修复并加入微小 heading 覆盖。最终双入口通过；旧失败及重跑不重复计覆盖。

## 保留与待集成边界

编辑前 preservation-before.json 与最终 preservation-after.json 核验全部既有 tests/*.gd、tests/*.cjs 和历史 stage 文档逐字节不变；task-plan 原文是精确前缀。80 个原注册及其顺序不变，只末尾新增两个唯一且有脚本的注册，共 82 项；runner 其他内容逐字节保留。改动／新增文本 UTF-8 LF，零不可见格式／水印字符。

所有新 scratch、fixture、日志、profile、证据与 Python 临时根均在 tools/.stage71-runtime/，内部 * 忽略规则和 .gdignore 排除生成内容及 Godot 扫描；显式引擎日志均为 --log-file 指定路径，未在其他项目位置写 .log／.tmp。新套件不继承任何旧断言或人为修改计数。

**121657 是继承完整基线，9886 是本次定向实测**，两者不拼接申报完整运行。后续完整集成必须运行所有注册套件，实测零失败／零诊断且至少 121657 断言，保留届时任何更高实测总数。本轮未运行全量、独立 editor 导入、远端镜像同步／读回、Git、父目录访问、GUI／桌面自动化／真人、独立导出、PCK／EXE／ZIP、网页构建、部署或发布；不宣称阶段完整集成、整体完工或发行。
