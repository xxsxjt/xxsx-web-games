# 阶段 82 / v0.2.48：暂停公开航线示意图

本阶段实现 feature，并完成两个新增 focused 入口的本地验证。完整默认回归与远端源码镜像未执行，阶段完整验收仍受下述门禁约束。

## 玩家可见功能

真实远征的暂停「航点仪表」在 Stage81 公开航线对照后增加「公开航线示意图」，使用原唯一 ScrollContainer；原五组读数、剩余预览、逐礁区间、对照和暂停动作保留。原生 OptionButton「图示候选（仅查看）」一次看一条完整候选，最多12条，每条1–3点，顺序和唯一 route_id 来自 Stage81 rows，重名不作查找键。紧凑单行项以原序区分，完整 Unicode／多行／markup-like 名称均以普通 wrapping Label 原样呈现，不解释为绘制指令。

首次进入合格暂停，当前导航 ID 若仍在候选中则默认查看它，否则第一条。本次暂停重绘／resize 保留图示 ID；所选 ID 随后消失时清空图并显示不可用，保留其他有效选项供明确手选，不静默替换。合法空列表明确「无公开候选」并禁用选择。恢复同 ID 数据可重新显示；新暂停重新按当前导航初始化。

图例分列「图示候选」与「当前导航」，以 ID 和原序识别。查看不调用实际导航 select／cycle／advance／clear，不改变 `_nav_route`／`_nav_index`、航段锚或观察器。N／B／C、P／Esc、暂停动作和持键防重放仍走原路径。

完整候选从同次冻结船位，经第一点至末点；Stage78 剩余预览仍按手动进度，两者口径不同。手动完成或清空导航不移除公开候选。图显示船 S、原序编号航点、完整参考折线、原始 hazard_index 的公开礁 Rn、北箭头及米制比例尺。重复同点合并编号，完整文字逐点列出；零长步骤不增加线段或方向。同名或重叠礁圈不合并，图例显示完整名称、原始坐标和原始半径。零半径及亚像素半径用点符号，并明确符号不是实际圈边界。

图只表达公开参考几何，不公开舱位、拖缆、环境流、预测轨迹、安全走廊或时间／电量／成本估计，不排名、推荐、自动驾驶或自动推进。图例的模拟时刻仅标识同次冻结来源。

## 纯函数、边界及生命周期

新增 `src/navigation_route_chart.gd`，无场景、磁盘或可变状态。`compose(public, comparison)` 严格验证所消费完整列表（含末候选／末航点）、唯一非空身份、名称、bool、1–3点／最多12条及有限坐标／距离，不能仅信任 available。只有白名单字段进入独立所有权图源。单行 distance_available=false 只令该图不可用，不把距离转零或自动查看其他行。公开礁验证直接沿用 Clearance.validate_hazards：非礁条目跳过但保留后续原始索引；非负有限半径，合法无礁与坏 hazards 区分。船位、时间、礁数据坏则整幅不可用，Stage81 的距离／接触可用性原逻辑不变。

`project(world, id, size)` 再检查缓存 schema，按船位、全部候选点及所有礁圈完整外缘拟合。统一正的 px/m，北固定 -Y、东 +X，不随船艏旋转；边缘左右各32px、上下各42px，留标记、北箭头和比例尺空间。横纵跨度分别至少40m，仅用于绘图；比例取两轴可用尺寸／跨度的较小值，世界中心居中。比例尺取容纳范围内1／2／5×10的幂米数。边界、变换、圆半径及最终像素均验证有限；不足96×116px、非有限或算术溢出显式不可用，输出不含旧部分图。输入不改，相同输入确定，嵌套输出容器独立。

Main 只在原 inspectable 守卫内用同次 public 和已算 `navigation_route_comparison` 生成源，不重建另一本路线，不复制接触区间算法，不额外采样。HUD 深复制 `navigation_route_chart`，选择和 resize 仅投影这份缓存。新增 `navigation_route_chart_view.gd` 是原生 Control，自己绘制数字标记、圆、线、北箭头和比例尺，不将不可信名称传入绘制命令。

图示 ID／初始化标记只在 HUD 内存。恢复驾驶、HUD.close、失去资格、pending／conflict／confirmation／终局、部署身份变化、返坞／重读／替换远征／新建重开／切快玩沿原守卫清空源及ID、选项和绘制载荷。重建先同步清空旧绘制、弹窗，沿用原绘制序号、延迟布局及 scroll clamp；节点移除清空源，关闭后排队回调不能恢复旧图。原生 OptionButton 的 PopupMenu 挂在 HUD 覆盖层、随页面重建清理，避免将其内建滚动节点计作页面嵌套滚动。选择焦点跨原重绘恢复。

未改变 Sim、Catalog、Damage、State、Store、Records、Review、Preview、Comparison、Passages、Clearance、导航观察器或驾驶雷达规则；无经济／保存／v1字段变更，旧档不自动启用损管，三合同和成绩／sidecar保留。

## focused 实测

两个新增独立 SceneTree 入口末尾各注册一次，原96脚本注册顺序和执行逻辑保留；现为98脚本、默认100项检查（含import和smoke_tool）。原 tests/*.gd／*.cjs 和历史 docs 原样保留，task-plan只在末尾追加；不继承运行旧套件，不重复注册或重复计数，不削弱旧断言。

纯规则173项采用独立标量预期：3-4-3完整10m、明确中心和统一比例、北／东方向、非正方形窗口、独立1／2／5枚举比例尺、平移／resize、全圆外缘入框、12条和1–3点、单点／重复／零长、零半径／亚像素、同名重叠及非礁索引空隙。另验证失效ID、合法空、坏末行／末点、错误类型、NaN／INF／负半径、溢出／零尺寸、不可用距离、白名单、输入不变、深所有权及确定性。

应用5307项实际实例化 MainScene，分别读取旧格式与正式新建损管，使用真实 State／Store 付费开航。原生暂停与 OptionButton 查看多条真实候选，复核同次公开源；选择、重绘、resize保持模型快照、完整State、Store脚本内存、导航ID／进度／锚、全部观察器、主档／备份及真实成绩sidecar字节。独立等价Sim在查看前后接受相同合法输入，逐步输出一致；损管旅程自然失败并实际结算。覆盖失焦、P／Esc、持键、继续、返坞、重读、重开及全部三快玩；成功终局与异常资格守卫是明确synthetic。

960×360、1280×360、960×480、1440×900和resize-only为原生headless几何检查；长Unicode／多行／markup-like、重名、12／1／0／3长短替换、失效／不可用恢复、焦点、关闭时排队重绘、节点移除都是synthetic布局夹具。检查唯一页面滚动、横向容纳、无段落重叠／残留空白、滚动夹紧、末行可达和暂停按钮。这些不代表真人渲染或驾驶验收。

最终执行官方Godot `4.3.stable.official.77dcf97d8`，headless／Dummy、显式 `--log-file`，外置 `/tmp` 证据及隔离用户目录：

```sh
python -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage82_navigation_route_chart --suite stage82_navigation_route_chart_app --evidence-dir /tmp/stage82-focused-final
python -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -q
```

| 最终入口 | 断言／测试 | 失败 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage82_navigation_route_chart | 173 | 0 | 0 |
| stage82_navigation_route_chart_app | 5307 | 0 | 0 |
| Python tools unittest | 12测试 | 0 | 不启动引擎 |

同一次最终focused为5480项断言，零失败／引擎诊断，两个engine日志存在且退出码0。已读取 summary：passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]。Python独立计数。无workspace `.log`／`.tmp`，临时证据／profile不属于源码交付。

首轮173／0，应用5307／38：新测试把OptionButton弹窗内部滚动计入页面、设置末端滚动后未等待帧、以及持键测试第二次发送包含松键的新按下。修正为原生弹窗置于HUD覆盖层（保持页面唯一滚动）、等待原布局及真正重复未松键事件；全部原断言和旧测试保留。只重跑同一对入口，历史／重跑计数不相加。

## 未执行门禁与交付边界

短会话显式禁止完整 runner。本轮未运行完整默认回归、旧导航／暂停独立入口或editor import；新的应用入口已加载Main和新增脚本，但不能代称独立import或完整回归。最终完整默认回归仍必须同一次至少185852项，且不低于任何更高已验证基线，零失败、零引擎诊断、sources_unchanged及无意外玩家档。本轮全量计数未知，不用5480或历史拼接冒充。

本轮禁止git命令与父目录访问，未fetch／推送／读取远端commit及文件树／逐文件Git blob比较，因此远端源码同步未完成，不称阶段完整通过。保留既有同步门禁，不建公共仓库。源码交付仅本项目允许路径：两个新src、两个新tests及本文档，修改Main／HUD／runner／project版本／README，task-plan末尾追加。

未启动图形游戏客户端、桌面自动化或抢前台，未真人试玩、PCK导出、生成EXE／ZIP、网页构建／重发或二进制发布；不宣称游戏整体完工。
