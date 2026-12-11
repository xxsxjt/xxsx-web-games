# 阶段 79 / v0.2.45：暂停航线逐礁接触区间（mode=feature）

实际远征暂停并展开原「航点仪表」，在 Stage78 剩余航线预览后新增普通 wrapping Label 卡片「逐礁接触区间」。复用唯一 ScrollContainer、deferred 布局和 scroll clamp，原五组仪表、继续／放弃及全部快捷键保留。不新增运行中面板、导航操作或雷达折线。

## 纯投影契约

`NavigationReefPassages.project(public: Variant, preview: Variant)` 只读取同一次捕获的公开船位、模拟时刻、完整 hazards 与 NavigationRoutePreview 结果。无场景、模型、磁盘、墙钟、随机数、视口、cargo、未公开目标、流场或接触私有状态依赖。不改变模拟、经济、工单、存档、导航选择／手动推进或观察器。

有效预览必须为 available，路线 ID／标签非空、index/count 严格整数、count 为 1–3，完整剩余步骤数量为 count-index。每步原序号连续，首段 origin 等于公开船位，后续 origin 等于前段 target；点为有限 Vector2，距离与有限线段实算值一致、coincident/geometric_reference 为严格 bool，方位有限且在 [0,360)，总距一致，预览时刻等于 public.time。整份 hazards 沿用 Clearance 默认字段（kind=reef、name=公开礁、radius=0）与非 reef 跳过规则；非 reef 的 kind 仍须 String。先验证整份，再计算全部所需区间；坏容器／字段／非有限／不连续／运算失败一律整份 unavailable，清空 steps/contacts，不发布部分累计总距。独立有效 Stage78 距离预览仍可显示。

报告字段：state/available/reason/text、route_id/route_label/index/count/time、steps/contacts；有效时另有 checked_reefs/reference_total_m。每个剩余手动步骤保留 number/label/origin/target/distance_m、reference_start_m/reference_end_m/state/text/contacts。状态区分 coincident（同点／无参考线段）、no_reefs（完整公开数据无礁圈）、no_contact（有礁圈、本段无接触）、contacts。重复点不去重，零长段不制造穿越记录；未选、完成和不可用状态保持区别与可用路线身份，完成不发布虚构步骤或总距。

每条接触记录包含原 number、hazard_index、name、最小有符号 clearance_m、penetrating/tangent、段内 start_m/end_m、沿冻结船位起算的剩余折线 reference_start_m/reference_end_m、单圈 span_m 和 start_clipped/end_clipped。区间截取在有限闭段 [0,段长]；起点／终点严格在圈内时明确标注截取，不能称为真实穿越边界。原航段顺序内按接触起距、原 hazard 索引排序；重名、重叠和同礁多段分别保留。扁平 contacts 与各步 contacts 也独立拥有，不互相别名；所有输出不持有输入容器引用，重复投影确定一致。

区间仅为船位点与公开圆的米制几何关系。显示明确冻结快照／剩余折线几何参考，不累加重叠接触长度作为实际航程或风险，不提供时间、电量估计、碰撞预测、安全结论、安全走廊或自动驾驶。正的不足 0.1 m 长度显示 `<0.1`；即使相近区间端点显示相同，微小正 span 和未舍入几何分类仍保留。仍须手动驾驶／B 下一点，到点不自动推进或完成目标。

## 两项依赖修正与应用集成

Clearance 提取完整 hazards 验证和纯单礁 reef_geometry helper，两个投影共享距离与分类。内段用标量行列式计算垂距，避免 `offset - fraction * segment` 的共线抵消；投影在线段外时直接用原坐标算端点距离。保留原 project schema、验证优先级、coincident/no_reefs/unavailable、原索引优先的严格最小值 tie 和非有限／溢出守卫，无宽容差。独立验证 (0,0)→(49,0)、中心 (1,0)：半径 0 为 tangent，1e-17 为 penetrating。弦长使用因子化 (r-d)(r+d)，有限正乘积先 sqrt，极小／溢出时回退 sqrt 因子相乘，避免精确整数弦长不必要的舍入；分类始终来自原始净距。

NavigationRoutePreview finished 分支 merge 显式覆盖默认值，保留真实 route_id/route_label/index/count，仍不发布 total_m 或步骤。

Main._present_expedition 仅在原 inspectable 守卫通过时，用现有同一 public 与 route_preview 生成独立 navigation_reef_passages 字段；没有新增 snapshot 调用、改变捕获顺序、重采样／重锚或改变 NavigationInspection.compose schema。HUD 深复制新字段，沿用原资格守卫和生命周期清理。开关／重复／无效恢复／恢复驾驶／确认／pending／conflict／终局／active 丢失／返坞／重读／替换远征／快玩均按原守卫处理。

Sim、Catalog、Damage、State、Store、Records、Review 与观察器文件均不修改。三合同快玩及成绩／sidecar、v1 兼容、旧未启用损管档原格式与不自动写档行为保留。

## 本轮实际验证（2026-12-12，本地时区）

遵守短会话限制，仅执行两个新增独立 SceneTree 入口（修复后复验同两个入口），没有执行完整默认回归、旧导航入口或 editor 导入。官方 4.3.stable.official.77dcf97d8，headless／Dummy、显式 --log-file 指向 .txt、新隔离用户目录。命令：

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage79_navigation_reef_passages --suite stage79_navigation_reef_passages_app --evidence-dir "$PWD/tools/runtime/stage79-reef-passages/focused"
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage79_navigation_reef_passages --suite stage79_navigation_reef_passages_app --evidence-dir "$PWD/tools/runtime/stage79-reef-passages/final"
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

- 最终纯规则 **2074 项／0 失败／0 引擎诊断**。解析 [3,7] m／-2 m 与 [5,5] m 相切，端点／整段圈内与截取、端点相切、有限段外、零半径／零长、反向、6/8/10 斜线、平移／正交旋转、微小正负净距／49 m 共线；1–3 点全部索引／完成元数据、累计偏移、同礁多段、重名／重叠／混合原索引／tie、默认字段、坏容器／类型／时刻／不连续／NaN／无穷／原生溢出、整份拒绝与 Stage78 独立保留、确定性／输入不变／深所有权。无继承或重跑旧测试入口，无空循环或计数器改写。
- 最终应用 **5439 项／0 失败／0 引擎诊断**。真实 MainScene／State／Store 的旧格式与明确启用损管远征分别保存并付费开航，独立等价 Sim 比较合法步及完整快照直到真实自然失败结算；完整 State、Store 脚本状态、观察器及导航身份、档案／备份／成绩／sidecar bytes 对照。实际报告按独立二次方程几何核对；暂停冻结、开关、重复／滚动／mute、恢复与持键抑制、手动选线／下一／清空／完成、确认、返坞／重读／替换／三快玩生命周期验证。
- 布局及异常公开数据／资格标志为明确 synthetic 夹具。960×600、1280×720、1440×900、1920×1080 和返回尺寸循环，Unicode／原样 markup／多行长短替换、字段深拷贝、仅 resize；普通 Label 换行、无横向溢出／重叠、旧最小高度收缩、末行可滚动到达、原操作可达。仅 headless 控件几何，非真人渲染验收。
- 同一次最终 selected-suite 执行 **7513 项**，两个入口退出 0、passed=true、sources_unchanged=true、unexpected_player_files=[]、full_regression=false。runner 自测 **7 项通过**。

首轮纯规则 2074 项有 13 失败：因 `sqrt(a)*sqrt(b)` 的舍入导致解析相等起距的排序与精确端点断言失败；生产弦长改为有限正乘积先 sqrt，并保留极小／溢出回退，原断言未削弱。首轮应用 5439 项通过；纯规则日志 3 条去重 FAIL 诊断，没有 SCRIPT ERROR／ERROR／WARNING。最终两入口均零失败／零诊断；不把首轮与复验数量相加。

验证前后源码清单 SHA-256（按路径排序，每行 `path sha256\n`）：`ac66ff539904788b15a00cc18e2716b5be8ecbe2efb9cfec8e6ed2b72d2a78e2`。全部 **101 个既有测试文件**、**90 个历史 docs 文件**字节不变；task-plan 全部原文精确前缀。原 runner **92** 注册顺序与执行逻辑逐字保留，末尾仅追加两个存在且唯一的入口，共 **94 脚本／96 默认检查**。最终只交付 **12 个允许路径**；文本 UTF-8 LF、无不可见格式水印。运行证据生成于原忽略 tools/runtime/stage79-reef-passages，读回 summary 和日志后清理，不交付任何 runtime/profile/cache/产物路径。

## 尚未执行的门禁

**本阶段未完成完整回归验收。** 短会话明确禁止 worker 运行完整注册回归并限制 1–2 个入口，优先遵守；相关既有导航独立入口、完整默认注册回归仍待集成实际执行。总 QA 断言门槛保持 **>=170685，且不得低于任何更高已测基线**；必须实际完整注册零失败／零引擎诊断。本轮 7513 不是全量数量，不与历史拼接；既有测试／函数／断言／门禁全部保留。

未执行 GUI、游戏 EXE、桌面自动化、真人试玩、PCK／EXE／ZIP、网页构建／部署、Git／父目录访问／远端同步／发布。此为本地源码与定向验证交付，不能推断阶段完整验收、桌面渲染验收、源码同步或游戏整体完成。
