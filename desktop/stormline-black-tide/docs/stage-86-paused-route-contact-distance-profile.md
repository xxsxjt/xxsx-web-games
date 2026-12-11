# Stage 86 / v0.2.52：暂停航线累计里程接触剖面

mode=feature；2026-12-12。本地实现与两个 focused 入口通过；完整默认回归未执行，阶段完整验收待全量门禁。

## 功能与只读数据入口

原公开航线图示卡片追加「累计里程接触剖面」，保留唯一候选选择器、原 contacts.text、Stage85 上一／下一／清除定位及唯一页面 ScrollContainer。所有接触按原步骤／contact 顺序独立成行，普通 wrapping Label 显示完整名称、原步骤／hazard_index、原累计范围、原 span_m、穿入／相切及截取标志，原生按钮「定位此接触」支持 Tab／Enter。重名、重叠、跨步骤同礁及索引间隙全部保留，不排序、合并或求接触长度总和。

横轴始终是同次冻结船位起算的完整候选 0 至原 distance_m，单位米，与实际剩余导航明确区分。每行采用同一有效绘制宽度和左边距；步骤终点直接取原累计字段，零长步骤及每个原编号在普通文本中保留，重合图形边界可组合编号。穿入画区间带，亚像素或端点重合的正 span 仍用穿入圆点；相切独立菱形，圈内截取用方框。当前定位用轮廓加「已定位」文字，不只依赖颜色。公开几何不代表安全，无时间轴、ETA、预测或安全评级。

ChartView 原 _reproject 仍只调用一次 Contacts.project_layers，原 projected 内容及深所有权不变。只有基础图及接触投影均通过后，才从同一完整冻结 world／contact source 的对应候选建立深复制剖面缓存；未选末候选损坏同样整份拒绝。缓存显式绑定完整 world、原 contact source 和 route_id。Chart、Contacts、Preview、Passages、Clearance 及其 schema／reason／数值策略不改。

新增 navigation_route_contact_profile 是无场景／磁盘／Main／模拟器依赖的纯里程字段适配器，只组织、验证、归一化及投影既有字段，不重算长度、求交、净距、累计距离或 span；不要求 span 等于端点差。除法前区分合法零总长，严格拒绝非法类型、非有限值和范围错误；先除以总长再乘宽度，避免中间乘法溢出，不夹紧坏数据。

## 唯一定位状态、布局与清理

剖面按钮只发 route_id、原 number、原 hazard_index 三字段。ChartView 受守卫保护的直接选择复用原 Focus.select／_refresh_focus，原 Focus 仍为唯一身份状态源；剖面只派生轮廓和文字。行按钮更新原地图、完整详情及三个原按钮，原按钮也同步剖面。点击只读已验证缓存，剖面 resize 只做里程投影，无 compose／project_layers／Chart.project、快照采样、Main requested 或额外 projected。新增缓存和信号载荷深复制，行绘图仅持有自己的原记录及所需轴宽。

同内容重建与 resize 沿用 Stage85 身份；候选或任意完整源内容变化清除。尺寸不可用时清空剖面绘制并禁用／移除行按钮，零尺寸身份转移只沿 Stage85 已通过完整校验的 projection 路径，不借恢复放行坏源。合法零总长、零接触、无公开礁圈、空候选、距离不可用和非法源分别说明，不替代选中。

恢复驾驶、关闭检查页／HUD、终局、资格／部署变化、pending／conflict／confirmation、返坞、重读、成功重开、三快玩和节点移除均沿原守卫清缓存、行控件及高亮。控件世代与 HUD 原实例守卫拦截旧回调，沿用原 deferred 布局序号；行按钮使用原焦点 metadata／恢复及滚动夹紧，唯一页面滚动不变。长短 Unicode、多行及 markup-like 名称保留为普通文本，缩短后无旧空白。

未改 Main、Sim、State、Store、经济、工单、导航动作、观察器采样、暂停冻结、v1 字段、三合同成绩或 sidecar，不写玩家档，不自动为旧档启用损管。

## 实际验证

官方 Godot `4.3.stable.official.77dcf97d8`，headless／Dummy，原 runner 对两个新独立 SceneTree 入口显式指定 --log-file，日志为 .txt，隔离 profile／TMP／证据均在 tools/runtime。最终同次结果：

| 入口 | 实际断言 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage86_navigation_route_contact_profile | 118 | 0 | 0 |
| stage86_navigation_route_contact_profile_app | 3278 | 0 | 0 |

合计 **3396 项、零失败**；Python test_regression.py **7 测试通过**。最终 summary passed=true、sources_unchanged=true、unexpected_player_files=[]；退出码、全部标准输出及引擎日志已读回。开发重跑不相加：首轮新夹具遇原生布局尚未结算及最小宽度约束，随后清理测试误读已清空数组；最终上述同次完整入口均实际执行，无诊断或跳过。

纯规则独立手算 10＋0＋20 m：步骤终点 10/30、10/30、1，接触 [2,4] 和 [15,20] 的归一化与 300 px 坐标；相切、重叠、索引间隙、跨步骤同礁、零长／零总长、正 span 端点重合、截取、空候选／无礁／无接触、错误身份、完整绑定变化、坏末候选、NaN／INF／类型／范围、巨大有限量及输入／输出／信号所有权均覆盖。图示选择与剖面 resize 不增原地图投影；零尺寸恢复不可绕过坏源。

真实 Main／State／Store 的旧格式与显式损管两条付费开航，每条实际 8 候选、3 接触，原生 pressed 逐行选择真实接触，双向同步原地图／详情／控制，真实无接触候选无行按钮并给出准确状态。完整 Sim、State、Store、导航、既有观察器及主备档／成绩／sidecar 字节指纹逐项比对，合法驾驶与恢复各 6 步和独立 Sim 相同，未复制长旅程灌数。真实返坞、重读、成功重开和三快玩继续覆盖。

明确标注 synthetic 的重叠／相切／坏源／守卫／长短多行名称及旧回调补充夹具，在 **960×360、1280×360、960×480、1440×900** 核对共轴对齐、普通 wrapping Label、唯一滚动／候选、原生焦点恢复、底部可达、卡片不重叠及缩短后无旧空白；这些仅是 headless 原生布局检查，不是桌面渲染或真人验收。

最终 summary SHA-256：`86f56179d9fdc486c9080d4305d96d957b406786d52786c4aa935ca407d7b521`。

- 纯规则引擎日志 SHA-256：`a64070b86e216cc9519dfbf293b0a81d8b177f7c01a3389b44e3f0a0fa43628b`
- 应用引擎日志 SHA-256：`da0b115a6f95deab98ef4759efd225cf504a72522f06d76c170c2f250ee6134a`

## 保留与未执行门禁

原 111 个 tests 文件及 97 个历史 docs 逐文件 SHA-256 不变，未删除、重命名、截断、弱化或跳过原测试／断言／容差；task-plan 原 130211 字节只追加。runner 原注册顺序及执行逻辑保持，末尾各追加一个存在的新入口一次，现 104 个唯一 suite。

- 原 tests manifest SHA-256：`878bf6fc704756967e9cf79eadf350bd52492261e2603e505f5737bf23d7faca`
- 历史 docs manifest SHA-256：`83126d81eeaec747af6077240b82e469d1519bfc8b4dcf959abd5a07310512a4`
- task-plan 原前缀 SHA-256：`7d9703288dab6b7976ffa2cf48dc953fb336c50625984227fd6373b24dfb0a90`
- runner 去除两行追加注册后 SHA-256：`062e10ab2f73283d1d166a1526b824451310cbfec546cc5c248e601f9c3c5189`

按本轮短会话指令，**未运行完整默认回归**，全量实际总断言数未测。正式门禁仍必须在单次默认回归实际达到 **>=194224，且不低于任何更高已验证基线**，零失败／零引擎诊断；不能把 focused、历史基线或重复运行相加冒称全量达标，不宣称阶段完整验收或游戏整体完工。

所有交付文本 UTF-8 LF，无不可见格式／零宽水印。临时日志、summary、隔离 profile 及夹具读回核验后清理，不交付运行产物或玩家档。未运行 Git、访问父目录、同步外部镜像或远端；未独立 editor 导入／PCK／EXE／ZIP、GUI／桌面自动化／真人试玩、网页构建或发布。
