# 阶段 81 / v0.2.47：暂停公开航线对照

本阶段为 feature。本地实现与两个独立 focused 入口已通过；完整默认回归及远端源码同步未执行，不声称阶段完整验收或发布。

## 玩家功能与计算口径

真实远征暂停后的「航点仪表」在原剩余航线预览、逐礁接触区间之后增加「公开航线对照」。原序展示 Navigation.project 的全部公开候选，最多 12 条，每条保留 1–3 点、重复点与零长步骤。每行显示名称、点数、完整航点顺序与坐标、明确终点、完整折线总距、穿入／相切记录数及涉及的不同公开礁圈数。当前路线严格按 route_id 标记，重名不影响身份。

所有候选均从同次冻结船位，经该候选第一点至末点，明确标注「完整候选几何」；原剩余预览继续按当前手动序号计算，已手动完成或清空也不会删除公开候选。不同终点、不同点数不能用总距排名；较短不表示更优。同点明确无方位、无参考线段，不编造穿越记录。

卡片只有普通 wrapping Label，无新按钮或快捷键，不选线、不推进。原 N 换线／B 下一点／C 清空仍须手动操作；距离与接触统计仅是公开参考折线，不提供时间、电量、成本估计、碰撞预测或安全保证。

## 纯投影与真实集成

`navigation_route_comparison.gd` 是无场景、无磁盘、无可变状态的 RefCounted，入口为 `project(public: Variant, navigation: Variant) -> Dictionary`。先验证完整候选容器、数量、唯一非空 ID、名称和全部航点；末候选损坏也整份停用，合法空列表显示「无公开候选」。只提取公开航点 label／position，其他输入字段不进入输出。

每个候选以仅供投影的 index=0 选择调用现有 NavigationRoutePreview，再调用 NavigationReefPassages。不维护第二套路线路册，不复制几何、区间、相切或排序算法，不修改旧 schema。总距直接来自完整可用 Preview；接触摘要仅聚合完整可用 Passages.contacts，穿入与相切按记录计数，同礁多段保留多次，不同礁圈按 hazard_index 去重，重名及重叠不合并，不累加接触长度。

列表可用与每行读数可用分开：每行独立提供 distance_available／distance_m／distance_reason 和 contacts_available／contacts_reason；不可用距离、penetrating_count、tangent_count、reef_count 为 null，不能冒充零。坏 hazards 下合法距离仍显示，运算溢出保留候选行；合法零接触明确「无接触记录」。公开数值有限，所有输出嵌套容器独立拥有，重复输出确定且不修改输入。

Main 在原 `_present_expedition` inspectable 守卫内使用现有同次 public 与 navigation，沿原 present 通路传独立 navigation_route_comparison；无额外 snapshot、模拟步或观察器采样。HUD 将第四份载荷纳入原 eligibility／Dictionary／深复制流程，沿用唯一 ScrollContainer、延迟布局、绘制序号、extent 重算与滚动夹紧。恢复驾驶、失焦暂停相关生命周期、终局、返坞、重读、替换远征、三快玩切换及 pending／conflict／confirmation／部署身份不匹配均沿原守卫清理。

不修改模拟、合同、经济、Catalog、Damage、State、Store、Records、sidecar、航次观察器、保存语义或 v1 字段；旧档不自动启用损管。导航进度、航段锚、接近读数、手动段、上航参考、复盘、工单均只读。

## focused 实测与保留证据

新增两个独立入口，在原 SCRIPT_SUITES 末尾各追加一次；原 94 个脚本顺序及执行逻辑保留。当前 96 个唯一脚本均有对应文件，默认注册共 98 项检查（含 import 与 smoke_tool）。保留全部既有 tests/*.gd、tests/*.cjs 与历史 docs 文件字节，task-plan 仅末尾追加；未删除、替换、削弱既有断言，也未重复注册或继承执行旧套件来凑计数。

纯规则使用 3-4-3 全程 10 m／剩余 8 m、往返 40 m（穿入 4／相切 4／不同礁 4）、端点截取及相切等解析夹具，并用独立标量最近点圆测试核对。覆盖原序 12 条及 1–3 点边界、不同终点、重名身份、零长、无候选／无礁、重叠与同名礁、零半径、同礁跨段、错误类型／缺失字段／重复身份／坏末候选／坏末航点、非有限／溢出、坏 hazards 时距离独立、null 不冒充零、深所有权与确定性。

应用入口执行真实 MainScene／State／Store 付费开航，分别读取原格式档案及正式新建损管远征，核对同次真实候选与独立计算的完整总距和接触数，保留原剩余预览，覆盖手动推进、完成、清空、换线。通过等价 Sim 的逐步输出、完整 State／Store 内存、档案与备份／成绩 sidecar 字节、观察器及导航锚指纹验证开关、重绘、resize 不推进或写入。原生按钮、P／Esc、失焦、持键防重放、自然失败结算、返坞、重读、重开和三合同切换都实际调用；成功终局、异常守卫是明确的 synthetic 夹具。

长 Unicode、多行、markup-like 礁名、长短替换、12 候选、960×360／1280×360／960×480／1440×900 窗口与 resize-only 是 synthetic 原生布局夹具。检查唯一滚动、完整 wrapping Label、横向容纳、无重叠及残留空白、滚动夹紧、末行可达、原暂停动作、关闭后旧 deferred 绘制失效。headless 几何检查不等于真人渲染验收。

最终执行使用官方 Godot 4.3 headless／Dummy，显式引擎 `.txt` 日志、独立用户目录及 `/tmp` 外置证据目录，未在工作区写入 `.log` 或 `.tmp`：

```sh
python -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage81_navigation_route_comparison --suite stage81_navigation_route_comparison_app --evidence-dir /tmp/stage81-cand0-1797014944721-verified
python -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -q
```

| 最终入口 | 断言／测试 | 失败 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage81_navigation_route_comparison | 191 | 0 | 0 |
| stage81_navigation_route_comparison_app | 5203 | 0 | 0 |
| Python tools unittest | 12 测试 | 0 | 不启动引擎 |

同一次最终 focused 执行为 **5394 项断言／0 失败／0 引擎诊断**；Python 计数独立。summary 读回 passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]，两个 engine 日志均存在且退出码 0。临时证据不列入源码交付。

开发首轮纯规则 190／0，应用 4959／6：新增应用断言错误地假定完整与剩余距离必差超过 1 m。改为独立解析核对两种口径，保留纯规则 10 m／8 m 的显式差异夹具；进一步追加已完成／清空／换线和公开字段白名单覆盖。没有修改原有测试。中间一个目标目录已存在，runner 在启动引擎前拒绝，该次无测试计数；最终使用全新目录。历史或重跑计数不并入最终 5394。

## 未执行项与门禁

按本轮短会话要求，只执行上述两个 Godot 脚本入口及 Python 工具自测，**未运行完整默认回归、独立 editor import 或其他旧套件**。Stage80 已发布基线为 96/96、180381 项；Stage81 同一次完整默认回归仍须零失败、零引擎诊断且总断言数 **>=180381 及任何更高已验证基线**。本轮最终全量断言数未测，不能将 focused 与历史拼接作为达标证据。

本轮明确禁止 git 命令及父目录访问，因此未 fetch／推送／远端 commit 与文件树读回／逐文件 Git blob 比较，**远端同步未完成**。仅交付本阶段限定的十个路径：新增投影、两个测试及本文档，修改 Main、HUD、runner、project.godot、README、task-plan。未操作其他源码、父目录、根文件、LICENSE、网页或归档。

未启动图形客户端、桌面自动化、GUI 或真人试玩，未导出 PCK／EXE／ZIP、构建或发布网页、发布二进制；不称游戏整体完工。
