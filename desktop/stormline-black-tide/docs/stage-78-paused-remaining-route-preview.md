# 阶段 78 / v0.2.44：暂停剩余航线预览（mode=feature）

实际远征暂停，展开原「航点仪表」后，原生纵向 ScrollContainer 正文新增「剩余航线预览」。显示所选路线名称、原手动顺序／序号、各段米数、北基准方位及原公开礁圈净距。第一段从同次冻结快照船位到当前点，后续段连接剩余点；后续段及剩余直线参考总距明确标为几何参考。零距保留独立手动步骤并显示「同点／无方位」，全重合可合法总计 0 m，正的不足 0.1 m 显示 `<0.1 m`。

仍须手动驾驶并按 B 下一点；接近、暂停呈现均不推进或完成目标。没有新增快捷键、编辑操作、自动驾驶、雷达折线或运行中面板。预览不是已航距离、时间／电量需求、碰撞预测或安全走廊。原暂停标题、五组仪表和继续／放弃等操作保留。

## 投影与错误边界

新增 `src/navigation_route_preview.gd` 的 `project(public: Variant, navigation: Variant)` 是无状态纯投影；只读取已经捕获的公开船位／模拟时刻／hazards 和 Navigation.project 的所选路线几何。无 navigation_itinerary 依赖或捕获航线语义；不读取 cargo、私有接触、模型、磁盘、墙钟、视口或随机数。每次结果及嵌套步骤／净距字典新建，输入与输出、不同输出互不别名。

返回 `state/available/reason/text/route_id/route_label/index/count/time/steps`；有效结果另有 `total_m`。步骤带原 `number/label`、`origin/target`、`distance_m/coincident/geometric_reference/text/clearance`，仅非重合段有 `bearing_degrees`。路线必须唯一匹配 ID，有显式 bool active 和严格 int index（拒绝 bool／float），1–3 个完整非空标签与有限 Vector2 点，当前公开 point 必须等于索引点。不跳选、不截掉坏点、不补目的地，已过点损坏也拒绝。空选择为 unselected；唯一有效路线在 index 恰等于点数且 active=false 时为 finished；其他失效／越界为 unavailable。不可用总距与部分步骤均不发布，不保留旧读数。

船位／时刻缺失或非有限、原生 offset／length 溢出、标量长度或累加总距非有限，整份距离预览不可用；标量平方保留极小正长度。官方 4.3 的 Vector2 为 binary32，三个有限原生长度无法令 binary64 总和溢出，仍保留累加有限守卫；测试用超出 Vector2 范围的三点证明先拒绝非有限端点，不能声称在本平台制造了有限三段累加溢出。

每段复用原 `navigation_clearance.gd`，传该段端点与同一完整公开 hazards，保持原分类、容差、tie、源索引及不完整／不可用含义；只调整后续段文案，明确「后续直线参考段」。缺净距不改成零或安全结论，独立有效距离仍显示。

Main._present_expedition 仅在原 inspectable 守卫通过时计算独立字段 `navigation_route_preview`，复用原唯一 public 快照及 navigation；不新增 snapshot 调用，不改 NavigationInspection.compose schema 或运行观察顺序。HUD 深拷贝该字段，只在原展开正文增加普通 wrapping Label，复用已有 deferred 布局／scroll clamp，不新增滚动系统。无资格时字段清空，原 close／转场移除正文与交互引用。

Sim／Catalog／Damage／State／Store／Records／Review、公开导航选择推进、motion／clearance、经济、工单、航次观察器和 v1 字段全部未改；旧无损管档不自动启用、不自动写档。三快玩合同及其成绩／sidecar 保留。

## 实测与保留

仅原 runner 的两个新增独立入口，官方 **Godot 4.3.stable.official.77dcf97d8**、headless／Dummy、显式 `--log-file` 指向 `.txt`，新隔离 profile，未运行完整回归或 editor 导入。

- 纯投影 **751 项／0 失败／0 引擎诊断**。独立 30／40／30 m、0／90／180°、总计 100 m，所有 1–3 点／索引、实际船位重算、平移／正交旋转、八方向／北绕回、微小正距、重复／同点／完成；独立圆净距 +2／+9／+32 m、分离／相切／穿入／tie、坏 hazards；错误容器／类型／缺字段／身份歧义／点不符／NaN／无穷／原生长度及 offset 溢出，确定性、输入字节不变、深所有权、隐藏目标独立。
- 应用／原生布局 **5333 项／0 失败／0 引擎诊断**。独立 MainScene、真实 State／Store，旧／明确启用损管实际保存付费开航；合法物理步骤与独立等价 Sim 全快照对照，直至真实自然失败结算。完整 State、Store 脚本基线、观察器私有脚本字段、导航身份、档案／备份／records／sidecar bytes 对照；暂停、重复、滚动、开关、mute、手动选择／推进／清空／完成、恢复／P／Esc、失焦、持键抑制、确认、终局、返坞、真实重读、替换远征和三快玩转场。
- 坏公开选择／pending／conflict／active 丢失／终态 guard 为明确 synthetic 夹具；布局公开输入也为 synthetic，不声称由实际驾驶产生。960×600、1280×720、1440×900、1920×1080 及返回尺寸循环、Unicode／markup 原文／多行长短替换与仅 resize，实测普通 Label 换行、无横向溢出／重叠、旧最小高度可收缩、原操作可达与末行原生滚动可达。此为 headless 原生控件几何，非桌面渲染或真人试玩。
- 同一次最终 selected-suite 执行合计 **6084 项**，`passed=true`、`sources_unchanged=true`、`unexpected_player_files=[]`、`full_regression=false`，两入口退出 0。Python runner **7 测试通过**。不继承或执行旧入口、不把开发重复算作新增覆盖。

实际命令（从本项目目录执行）：

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage78_navigation_route_preview --suite stage78_navigation_route_preview_app --evidence-dir "$PWD/tools/runtime/stage78-route-preview/focused-1"
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage78_navigation_route_preview --suite stage78_navigation_route_preview_app --evidence-dir "$PWD/tools/runtime/stage78-route-preview/focused-2"
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage78_navigation_route_preview --suite stage78_navigation_route_preview_app --evidence-dir "$PWD/tools/runtime/stage78-route-preview/final"
TMPDIR="$PWD/tools/runtime/stage78-route-preview" python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

首轮纯投影 744 项有 2 个夹具失败：极小十进制字面量在 GDScript 解析后成为零，改科学计数法并新增 1e-30／1e-45 正距离；生产算法未为此修改。首轮应用 5321 项有 8 个夹具失败：真实重读停在 archive，补按原 continue 后再测 retreat／restart。首轮 runner 报 2／3 个去重诊断均为断言 FAIL 文本，没有 SCRIPT ERROR／ERROR／WARNING；不算通过证据。开发写入脚本曾使用本机 Python 不支持的 write_text newline 参数，在写前 TypeError 退出，已改标准 UTF-8 写入。第二轮 748＋5333 全通过。最终审阅发现后续段全局文案替换可能改动含相同词句的礁名，改为仅替换 helper 的生成标题／结尾并增 3 项独立名称保真断言；最终相同两个入口 751＋5333 全通过，不叠加早轮计数。

开始前对既有源码／测试／文档留 SHA-256，最终逐文件核验：**99 个既有 tests 文件**、**89 个历史 docs 文件**字节不变；task-plan 原始全文精确前缀；原 runner 全部 90 项原序注册及其余字节不变，仅末尾增加两个存在的唯一入口，共 92 脚本／94 默认检查。测试清单摘要 SHA-256（按路径排序，每行 `path sha256\n`）：`8fdbe439c054abaaaecee232965236988b3bd826fb21ffa9e450701dac62842f`；历史文档清单摘要：`53c9748c7062cee12aef05bbdcaa2842b71c4cbb54ee9b5753ae027369e2afed`。最终仅十个指定源码／测试／配置／文档路径变化，所有新增／修改文本 UTF-8 LF、无 Unicode Cf 水印。运行证据全部在既有忽略的 tools/runtime/stage78-route-preview，读回 summary／日志及保留核验后清理，不交付生成物、cache、profile 或夹具。

## 未执行与集成门禁

本轮短会话明确禁止 worker 执行全注册回归，并限制为两个 Godot 脚本入口，优先遵守该限制。完整默认注册回归仍须集成侧实测 **零失败、零引擎诊断、总断言 >=164580 且不低于任何更高已建立基线**；该门槛原样保留，未删除／降低既有测试或阈值。6084 是本次定向实测，不能加历史数字拼成全量结果；尚无本阶段实测全量计数，不声称满足全量验收。

未执行 GUI／桌面自动化／真人试玩、导出／PCK／EXE／ZIP、网页构建／部署／Tailscale、Git／父目录访问、远端同步／发布，未升级依赖。源码同步、二进制发行、桌面验收和游戏整体完成均不能由本轮 headless 结果推断。
