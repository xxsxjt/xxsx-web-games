# 阶段 92 / v0.2.56：雷达选择校验稳定化

mode=stabilization。范围只有 src/radar_contact_readout.gd、新增 tests/stage92_radar_selection_validation_test.gd、tools/regression.py、本文、README.md 与 task-plan 末尾追加。未改其他生产文件、原测试或历史阶段文档。审阅确认 readout()／resolve_handle() 有重复的全数组身份扫描，select() 原先在明确 int64 范围检查前调用 to_int()；属于检查发现的转换风险，未声称已观察到游戏运行故障。

## 有界重构与原合同

一个私有无状态 _unique_hazard_index() 复用 _hazard_identity()，返回当次唯一身份的索引或-1，不持有数组、快照或槽位缓存。仍以 kind／name／有限Vector2位置／float规范化半径的标量元组比较。找到候选后继续检查余项；任意坏项或第二个同身份条目均拒绝，前后顺序无例外。其他身份重复仍不妨碍唯一候选。空／缺失／非Array、身份消失、同槽替换、重排及重现须重新显式选择等原行为保留。choices()仍调用原selector；resolve_handle()先规范化句柄并唯一查找，再走原probe.select()验证，无第二选择权威。

hazard:N在转换前要求1–19个ASCII数字、除0外无前导零，19位时用字典序检查不大于9223372036854775807。随后且仅随后调用to_int()，再按原数组范围检查。空、正负号、空白、Unicode数字、小数／指数、超长串和溢出不会触发引擎转换诊断；int64最大值虽通过语法／范围检查，但超过实际数组仍返回不可用。披露双标志真实bool及缺键false／true默认在dispatch／转换前检查，拒绝仍清空直接选择，精确关闭载荷仍是 {"status":"unavailable","text":"接触读数不可用"}。

所有有效字段、中心Vector2距离算术、北基准方位、同位null、文本、排序／标签、深快照和返回值所有权保持。radar_hazard_boundary.gd未改，其独立几何合同、HUD固定24px边界行、tooltip、选择框和旧上下文回调由未改Stage91应用套件定向核验。不改Sim、经济、三合同、导航、损管或v1持久语义，不新增玩法、屏幕、子系统或存档字段。

## 新增纯套件与注册

纯SceneTree只调用select()、readout()、choices()、resolve_handle()公开入口；不调用私有helper、不实例化主场景、不创建档案。独立字面预期检查完整有效字典、精确关闭字典、Unicode标签／身份、规范0／1／2／10、int64最大及相邻溢出、4096位串、各种非规范suffix、有效→拒绝→显式恢复。覆盖重排／缩短／消失／每个元组分量变化、int／float半径、候选前后坏条目和重复匹配、错误容器、披露优先级／默认、无关坏hazards下港口／搜索中心／舱与舱迹、句柄拒绝及输入／结果所有权。

本地实际runner原109个注册止于Stage89，已有Stage90／Stage91四个测试文件却未注册。仅末尾依原阶段顺序补登这四套，然后一次追加Stage92，成为114个唯一脚本／116个默认配置检查；所有脚本存在。原109注册原序与所有执行、诊断检测、计数处理、profile／source保护字节不变。此配置数量不冒充供应方发布回执口径。122个原tests/*.gd／*.cjs逐字节保留；不删函数、断言、容差或计数器。task-plan旧内容为严格前缀，历史docs原样保留。

## 实际定向验证

实际唯一一次runner命令（官方Godot 4.3）：

```bash
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage92_radar_selection_validation --suite stage91_hazard_boundary_clearance_app --evidence-dir "$PWD/tools/runtime/stage92-radar-selection-validation/focused"
```

runner按注册顺序先执行未改Stage91应用，再执行新增Stage92纯规则；未跑完整默认回归、其他长套件、独立editor导入或Python工具全测。全部Godot调用均带 --headless --audio-driver Dummy --path 和明确 --log-file（engine/*.txt）；用户／数据／配置／缓存／TEMP／TMP由原runner在同一user-profile下隔离。未写工作区.log或.tmp文件。精确引擎版本4.3.stable.official.77dcf97d8。

| 定向入口 | 实际断言 | failures | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage91_hazard_boundary_clearance_app（未改） | 1219 | 0 | 0 | 0 |
| stage92_radar_selection_validation（新增） | 1365 | 0 | 0 | 0 |

同次focused共2584断言仅描述这两入口，不是全量门禁。实际读回focused/summary.json、两套stdout和engine日志（四个文本文件），均无失败／诊断；summary的passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、desktop_playtested=false。Stage91使用真实HUD／radar／原生信号、无窗口SubViewport和合成几何／移动／回调，覆盖原24px预算；这不等于实际桌面渲染或真人试玩。

临时证据只在tools/runtime/stage92-radar-selection-validation/，包括修改前逐文件SHA-256、原runner／task-plan字节副本、focused日志／summary／隔离profile及最终preservation.json。runtime/已在现有.gitignore内，排除交付；未修改忽略规则。交付六份文本使用UTF-8 LF，无Unicode格式／零宽水印字符。

## 基线与未执行门禁

供应方提供的Stage91发布回执为111/111套、206407断言，是提供的基线证据，不是本轮Stage92执行、远端读回或本地完整验证。不能将它与2584 focused或任何历史／重复计数相加来宣称全量通过。

完整验收仍待一次真实完整默认回归，保留所有旧套件，实际同次断言至少206407且不低于任何更高已验证基线，零失败、零引擎诊断、sources_unchanged=true、无意外玩家文件。本短会话明确禁止运行该长门禁，因此本轮全量实际总数未测，完整阶段验收待独立执行。供之后授权环境使用的命令如下，本轮未执行：

```bash
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --evidence-dir "$PWD/tools/runtime/stage92-radar-selection-validation/full-acceptance"
```

本轮未启动GUI／图形游戏客户端、未实例化主游戏场景、未桌面自动化、未实际桌面渲染或真人试玩、未PCK／EXE／ZIP导出、未网页构建／发布、未Git命令／父目录访问或远端同步。focused通过只证明所列无窗口检查，不代表游戏整体完工、二进制发行或源码同步。
