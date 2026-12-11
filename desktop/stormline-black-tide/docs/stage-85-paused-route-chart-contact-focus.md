# Stage 85 / v0.2.51：暂停航线图示逐礁接触定位

mode=feature；2026-12-12。本机 focused 实现通过；完整默认回归及阶段完整验收尚未执行。

## 玩家操作与呈现

Stage83 原图示卡片保留唯一候选 OptionButton、原完整 RouteChartContactsText 和唯一页面 ScrollContainer，追加三个原生 Button「上一接触」「下一接触」「清除定位」及普通 wrapping Label。首次打开、换候选及源改变均未定位；未定位时下一取首条、上一取末条，选中后到首尾停止并禁用越界按钮，不循环。清除只复位定位，不改图示候选或实际手动导航，无新增全局快捷键或 Main 动作。

按当前完整候选原步骤及各步骤原 contact 顺序逐条定位，身份仅 route_id、原 number、原 hazard_index。零长步骤保留序号，索引间隙、同名不同礁、跨步骤同礁及重叠记录均独立。详情显示序号／总数、原步骤／礁索引、完整名称、穿入／相切、段内及完整候选累计范围、原 span_m、有符号净距、起终端圈内截取。数值直接 str 原字段，不重算 span 或合并重叠；Unicode／多行／markup-like 名称均是普通 Label 文本。合法零接触、无公开礁圈、空候选和不可用各有说明，按钮按状态禁用；无接触不代表安全，不自动选替代记录。

同一个原生图示 Control 追加白色开放角括号标识定位接触端点，并在对应原 hazard_index 公开礁圈外画四向短线和索引文字；形状区别不依赖颜色。原相切菱形、穿入虚线、亚像素／重合正 span 穿入圆点及圈内截取方框在定位叠层后绘制，保留原符号可辨性。端点和礁圈坐标分别直接取当前已验证 contacts.from/to 与基础图 reefs；不改变 fit、北向、统一米制比例尺或基础图，不自动平移／缩放，不复制求交、插值、净距和比例算法。

## 绑定、生命周期及兼容边界

新增 navigation_route_contact_focus 为私有内存选择／格式化 helper，无快照、场景或磁盘依赖。完整绑定 route_id、冻结 world 和原始 contact source，深复制输入／输出／恢复状态和新 focus_changed 信号载荷。相同内容 present、布局重建、连续 resize 保留原身份；HUD 仅在同步重建中转移身份及完整绑定，不保留旧像素。零尺寸重建仅在 Stage84 已完整验证且 reason=projection 时，从原验证记录恢复身份，禁用按钮、保持空标记；当前投影可用后重新取坐标。

换候选或冻结源任何绑定内容改变均清除，包括同时间同船位的候选点、名称、礁信息及其他字段变化，不保存每候选定位。原始 source 校验失败（含未选末候选损坏／非有限数据）清空定位、绑定和标记，合法基础图及原不可用说明独立保留。Contacts、Chart、Preview、Passages、Clearance 文件不改，Stage84 校验及 reason 优先级原样保留。

每次重投影仍只调用一次既有 Contacts.project_layers，且只发一次原 projected 深复制信号。定位按钮仅消费这次已验证层，不 compose／Chart.project／project_layers、不读取快照、不额外发 projected；新 focus_changed 也深复制载荷。恢复驾驶、检查页／HUD 关闭、终局、失去资格、pending／conflict／confirmation、部署身份改变、返坞、重读、成功重开、三快玩及节点移除同步清除定位身份／绑定／详情／绘制载荷，旧 deferred 布局不复活；沿用原布局序号、原生焦点恢复及滚动夹紧。

Sim、State、Store、经济、工单、观察器采样、导航推进、暂停冻结、三合同成绩／sidecar 及 v1 存档不改，不增加 Main snapshot 或持久字段，不触发存档写入。旧档不自动启用损管。

## 本轮定向实测

只运行两个新增独立 SceneTree 入口，未执行任何旧长旅程或完整默认回归。官方 `4.3.stable.official.77dcf97d8` Compatibility／headless，Dummy 音频，既有 runner 显式 --log-file，隔离 profile／TMP 与所有临时证据均在 tools/runtime 下，日志后缀 .txt。最终同次结果：

| 入口 | 断言 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage85_navigation_route_contact_focus | 112 | 0 | 0 |
| stage85_navigation_route_contact_focus_app | 1009 | 0 | 0 |

共 1121 项、零失败；Python `test_regression.py` 7 测试通过，临时夹具同样置于 tools/runtime。最终 summary passed=true、sources_unchanged=true、unexpected_player_files=[]，真实退出码及全部引擎日志已读回。summary SHA-256：`17030382bd55a734c95977bfc8752ccaa3ffcc750099be651ca5c076f301c41e`。引擎日志 SHA-256：

- `stage85_navigation_route_contact_focus`：`bd6c514c5926cd639867450c7bf090b5be4168ff48864bd96ea439f08f09eef8`
- `stage85_navigation_route_contact_focus_app`：`4fec47f605d66b1f9703713f340ebe8732e345c5c9e87469bb6b1d486b516be4`

交接续核仅重跑同两个 Stage85 入口，最终仍为 112／1009、退出码各 0、零失败／零引擎诊断；Python runner 自测仍为 7 项通过。上述 summary 指纹已更新为交接续核回执，不叠加开发重跑次数。109 个原测试、96 个历史文档、任务计划原前缀及去除两行追加注册后的 runner 均再次匹配原指纹。

纯规则用独立手算夹具核对原顺序、边界、未知／错误类型身份、完整文本字段、解析范围和标记坐标；覆盖零长、相切、重叠、两端截取、极小正 span 而像素重合、完整源失效及深所有权。原生 Control 验证投影信号次数、定位不重投影／不改原载荷、零尺寸身份转移及非法源不能借恢复绕过 Stage84 校验。

应用入口通过真实 Main／State／Store 创建旧格式和显式损管两条付费开航；每条实际 8 候选、3 接触，原生 pressed 定位真实记录，无接触候选验证实际禁用状态。少量合法驾驶和恢复步骤（各 6 步）与独立 Sim 比较，不复制长时间模型旅程灌数；完整 Sim、State、Store、导航、既有观察器、主档／备份与成绩／sidecar 字节指纹保持。真实返坞／重读／成功重开及三快玩清理均覆盖。多接触／重叠／长名／异常源／终局与身份守卫用明确标注 synthetic 冻结 HUD 夹具补足，不篡改真实航行制造接触。

布局覆盖 960×360、1280×360、960×480、1440×900，含长短 Unicode／多行／markup-like 名称替换、重复 present、连续 resize、唯一选择器／滚动、按钮不越界、原生焦点恢复、详情／底部可达、卡片不重叠及文本缩短无旧空白。这些是 headless synthetic 原生布局几何检查，不是真人渲染或桌面试玩验收。

开发重跑仅限同两个新入口：首轮新增夹具把原图中心／str 数字文本预期写错，并暴露零尺寸重建身份丢失；随后补齐原生布局等待和关闭状态清理。修正不改任何旧测试或旧门槛。最后调整绘制顺序，让原符号覆盖定位轮廓，并增加恢复不能绕过坏源的断言；最后一对实测如表，早先结果不重复累计。

## 保留指纹与完整门禁

109 个原 tests 文件及 96 个历史 docs（不含任务计划）逐文件 SHA-256 均与修改前一致，原测试正文、断言、容差、顺序和计数不改。以下 manifest 摘要的输入为路径排序后的 UTF-8 `sha256  相对路径\n` 串（仅上述原文件，新 Stage85 文件不计入）：

- 原 tests manifest SHA-256：`dcac3a8483226302fb1c0165669026f82349ace36d7c19eead8542d367688fe9`
- 历史 docs manifest SHA-256：`c0066eb7e03ec7c97b9f6d6d09050bcee00b4ee69bd41f9690abaa5ed57b20c1`
- docs/task-plan.md 原 127703 字节前缀 SHA-256：`5fc7f7e02545d0b99bb567eab9adb818e71e50d32ee7fa328c86aa86c1bf3539`，本阶段仅追加。
- tools/regression.py 原 SHA-256：`b60855a1ffa93782dd1f98eb8ac809a795cd752ad9e8056d09d17472e2da0e0d`；去掉末尾新增两行 suite 注册后字节一致。现 102 个脚本唯一且入口文件齐全；原顺序、执行逻辑和错误检查不改，默认 import／smoke_tool 仍保留。

本轮未跑完整默认回归，最终全量总数未复测。已发布 Stage84 基线 **193103** 保留；后续正式门禁必须在单次默认回归实际达到 **>=193103 及任何更高已验证基线**，零失败／零引擎诊断。不能用继承数、focused 数或重跑次数相加冒充全量，不能称阶段完整验收或游戏整体完工。

临时 summary／日志／隔离 profile／夹具与保存文件在读回及保留核验后清理，不交付缓存／凭据／玩家档案。所有交付文本 UTF-8 LF，无不可见格式／零宽水印。未运行 Git、访问父目录、同步远端；无远端 commit／文件树／逐文件 blob 读回，不称同步完成。未启动 GUI／桌面自动化／真人试玩，未执行独立 editor 导入、PCK／EXE／ZIP 导出、网页构建或任何发布。
