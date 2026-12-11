# 阶段 83 / v0.2.49：暂停图示航线逐礁接触标注

mode=feature；本地功能及两个 focused 入口通过，完整默认回归待执行。

## 玩家行为与数据边界

沿用 Stage82 原唯一 OptionButton、route_id 和原始候选顺序；最多12条，每条1–3点。查看候选时，同一卡片在完整折线上标出逐礁穿入区间、相切点及起终端截取，并用普通 wrapping Label 逐条列出原步骤号、原 hazard_index、完整名称、段内及完整候选累计米制范围、原 span_m、最小有符号净距。完整候选从同次冻结船位经第一点到末点，区别于 Stage78/79 的手动剩余路线；实际推进、完成或清空仍可查看。名称只用于原生普通文本，不进入绘制命令或富文本解析。

新增纯 navigation_route_chart_contacts 只在 Main 原 inspectable 守卫内消费已捕获 public 与同次 Stage81 comparison。先复用 Chart 验证完整列表、末行末点、唯一非空 ID、名称、严格 bool／有限数值、点数及完整公开礁规则，再以零进度适配器调用原 Preview／Passages。保留原 hazards 数组和索引空隙；无复制线圆相交算法、格式化文本反解析、额外 snapshot、观察器采样或模拟步骤。旧 Preview／Passages／Clearance／Comparison／Chart 源码及其数值策略、schema、校验优先级、文字保持原样。

源只保留白名单字段并深所有权；每步及平铺记录也独立所有权。按原步骤号、段内起距、原礁索引确定顺序。重叠／重名／同礁跨段及接点记录不合并、不累计重叠长度；重复点保留步骤号，零长步骤不生成记录。相切保持零长度；极小正 span 即使端点舍入重合仍是穿入。严格圈内的截取明确说明不是实际穿越边界。无礁、无接触、零长、空候选和计算不可用分别说明，不把无接触等同安全。

## 绘制、降级及生命周期

原 navigation_route_chart_view Control 同时绘制接触层；直接复用 Chart.project 的 center_world、统一正比例及原 _pixel 变换，不独立拟合接触范围，不改变基础图契约、比例或北向。橙红虚线表示穿入、菱形表示相切、方框表示圈内截取；亚像素或重合穿入用圆点，文字明确符号不代表实际区间长度。确定性绘制次序下的重叠记录仍逐条出现在明细。

投影先验证缓存全表、步骤坐标／序号、每个区间、排序、有限值及平铺记录一致性，并将源绑定到当前 Chart 世界源（含时间、船位、候选 ID／坐标及原礁）。失效 ID 不静默换线。坏 hazards／源／区间／溢出会清除相关标注并显示不可用；合法 distance_available=false 行保持不可用，不填零、不删除其他合法行。接触层失败独立于合法基础图、Stage81 对照和 Stage78/79 读数。

HUD 深缓存源，选择和 resize 只读缓存；同次暂停重绘保留图示 ID。沿用唯一 ScrollContainer、原延迟布局序号、焦点恢复与 scroll clamp；无嵌套滚动或新浮窗／快捷键／导航动作。恢复驾驶、关闭 HUD、资格丢失、pending／conflict／confirmation、终局、部署身份替换、返坞、重读、成功新建重开、三合同切换及节点移除沿原清理流程同步清空源、标注和文字；关闭后旧回调不能恢复旧接触层。

不改 Sim、Catalog、Damage、State、Store、Records、Review、经济、维修、工单、航段、上航参考或 v1 持久字段。旧档不自动启用损管，三合同与成绩／sidecar 保留。无时间／电量／成本估计、碰撞预测、路线排名／推荐、自动选线或自动驾驶。

## 实际 focused 验证

官方 Godot 4.3.stable.official.77dcf97d8 Compatibility，headless／Dummy，既有 runner 显式 --log-file 到 .txt、每次隔离用户目录。实际命令：

```sh
python -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage83_navigation_route_chart_contacts --suite stage83_navigation_route_chart_contacts_app --evidence-dir "$PWD/tools/runtime/stage83-focused"
python -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -q
```

| 本次入口 | 实测断言／测试 | 失败 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage83_navigation_route_chart_contacts | 170 | 0 | 0 |
| stage83_navigation_route_chart_contacts_app | 1285 | 0 | 0 |
| Python tools unittest | 12测试 | 0 | 不启动引擎 |

同一次 focused 共1455项断言；两个新增独立 SceneTree 入口，不调用或继承旧测试入口，也不把自然失败每步 Sim 对照重复计作新断言。原注册顺序及执行逻辑不变，仅在末尾各追加一次，现有100个唯一脚本入口（默认102项检查）。summary 实测 passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]，两个入口退出0，均有显式引擎日志且零诊断。证据仅在 tools/runtime/stage83-focused，读回后清理，不交付 profile、日志或构建产物。

纯规则采用独立解析预期：(0,0)至(10,0)、中心(5,0)半径2得[3,7]、长度4、净距-2，中心(5,2)半径2相切于5。另测起端内、终端内、整段在圈内、重叠重名、同礁跨段、重复点、零半径、极小正区间、原索引空隙、完整与剩余差异、12条／1–3点、合法空及坏末候选／末点、NaN／INF／错误类型、溢出、失效 ID、不可用行、缓存损坏、源绑定、确定性、输入不变及嵌套深所有权。像素预期使用独立标量中心／边距／统一比例，核对真实区间端点、北向、resize和退化符号。

应用入口真实实例化 MainScene，分别由旧格式 v1 和正式明确启用损管的 State／Store 实际付费开航。原生暂停和既有选择器逐条查看真实候选，核对同次源及各接触字段；查看／重绘／resize前后完整 Sim 快照、State、Store 脚本内存、导航进度／锚、全部观察器、主档／备份及成绩／sidecar 字节不变。独立等价 Sim 在查看前后接受相同合法输入，继续驾驶及自然失败各步结果一致。测试手动推进／完成／清空后的完整候选、P／Esc、持键防重放、返回船坞、重读、重开及三合同。

960×360、1280×360、960×480、1440×900下检查原生唯一滚动、最后一行可达、横向容纳、长短替换、焦点与 scroll clamp；Unicode／多行／markup-like 名称、重名重叠、12／1／0／3候选、损坏源、资格守卫、成功终局和节点移除是明确 synthetic 夹具，不冒称真实航行、真人渲染或桌面验收。

## 保留核验及未执行门禁

107份原 tests/*.gd／*.cjs、94份既有 docs（不含只追加的 task-plan）逐文件 SHA-256 不变；task-plan 精确保留原前缀。修改／新增仅 src、tests、tools、docs、project.godot、README.md，文本 UTF-8 LF，零不可见格式字符。最终 focused summary SHA-256：7237a7072473fc31b7abb8fcc1341792aeb76b8ae70b661fbc1a23662ff006b9。

按本轮短会话限制，只运行上述两个 Godot 入口；未跑相关旧导航独立入口、独立 editor import、完整默认回归或 PCK。完整默认回归真实总数本轮未知，必须在同一次实际运行中零失败／零引擎诊断且总 QA 断言 >=191417，并保留任何更高已验证基线；不能把1455、历史或重跑计数拼接代替该门禁。因此本轮不宣称完整阶段验收或整体完工。

未使用 git 命令、访问父目录、镜像／同步或发布；无远端 commit／树／逐文件 blob 读回证据，远端同步未完成。未启动图形游戏客户端、桌面自动化或游戏 EXE；未真人试玩、生成 EXE／ZIP、构建／重发网页或发布二进制。headless 验证不等于桌面试玩、可执行包或对外发布。
