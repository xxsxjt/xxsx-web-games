# Stage 95 / v0.2.58：雷达危险圈直航预览视觉加固

模式 feature。真实范围仅为原雷达直航预览增加一条虚线与精确tooltip；版本从0.2.57更新为0.2.58。所有既有阶段源码、测试和历史记录的保留边界延续，Stage94几何计算和返回schema不变。

## 实现与生命周期

`src/radar_hazard_course_preview.gd`增加可选静态`add_trend_indicator_line(map: Node, preview_data: Dictionary)`。HUD原`hazard_course_preview_readout()`分支得到的同次预览结果，在刷新末尾传入该helper；预览关闭传空字典，失效结果同样清除。只读Radar已有深快照中的当次船位和地速，终点为ship + velocity * closest_time_s，复用原[0,60]秒内最早最近圆心点，不重新求首次入圈点或最小绝对圆周距离。

一个由雷达拥有、无scene owner且忽略鼠标的Control子节点在自己的_draw中调用draw_dashed_line：Color(1.0, 0.8, 0.0, 0.7)、宽2px、虚线长度6px。世界端点保留float标量，按原chart origin／center／scale投影，先用标量裁剪到雷达矩形再构造Vector2，避免图外极端坐标造成超长虚线工作。节点随雷达缩放重投影，不改原图幅、接触选择框、船位、距离、航向或披露。裁剪后的线段仅是该有限航段可见部分，不作为拖缆或安全路线。

仅原“直航”开启且有效地速严格非零时启用绘制层；静止保留有效文字但不画线。最近时刻为0时端点重合，不画虚构方向。关闭、切到运动、清除、坏／缺失地速、联系人失效、上下文重置与终局均同步隐藏并清除旧绘制；恢复有效数据复用同一子节点。暂停保持同一冻结快照，无计时器、历史累积或持久化。无数据写入模拟或档案。

tooltip明确“60秒直航假设”、保持当前地速及公开圆不动。最小有符号圈距=最小圆心距−半径，圈外正、圈上零、圈内负；虚线终点按圆心距离定义，不把首次到圆周当作终点。完整Unicode名称及原船位点、碰撞／船体净距／安全边界说明保留。原短caption、单Label的18px+6px=24px预算、picker和两个模式的互斥toggle逻辑不变。

## 实际定向证据

最终执行（工作目录为本项目）：

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage95_hazard_course_preview_visual --suite stage95_hazard_course_preview_app --evidence-dir "$PWD/tools/runtime/stage95-radar-hazard-course-preview-visual-hardening/verified-clean"
```

官方Godot4.3.stable.official.77dcf97d8、headless／Dummy、每次显式--log-file到engine/*.txt，用户／数据／配置／缓存／临时目录隔离。只运行两个Stage95脚本，没有完整回归、完整editor导入或主场景实例化。

| 套件 | 断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage95_hazard_course_preview_visual | 1062 | 0 | 0 | 0 |
| stage95_hazard_course_preview_app | 1080 | 0 | 0 | 0 |

最终同次共**2142 focused断言**。已读回summary.json、stdout及引擎文本：passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]、desktop_playtested=false。全部证据仅位于tools/runtime/stage95-radar-hazard-course-preview-visual-hardening/；不是交付源码或玩家档。

单元测试用独立字面世界／像素预期，覆盖三平移×四缩放×四航向（圈外／相切／穿心／60秒端点）、实际绘制分派、颜色宽度、tooltip、有符号圈距、静止与当前点、20种坏预览、12种坏船位／速度、显式关闭、输入不变、节点复用及矩形裁剪。绘制分派用记录子类拦截，真实draw_dashed_line由应用中的实际节点执行；无窗口测试不证明屏幕像素效果。

应用套件使用真实StormHUD／Radar／原生picker与toggle信号，对black-tide、needle-bank、cross-current逐一交叉960×600、1280×720、1440×900、1920×1080及快玩／远征两种布局，共24格。检查原24px预算、卡片与控件不重叠、tooltip、真实投影端点、默认关闭、模式切换、静止、速度刷新、唯一身份重排、暂停、缺失／坏地速恢复、清除、终局和上下文重置。旧／显式损管v1 JSON往返合法，模拟和档案字节不变，不运行Store或建立玩家档。

开发首轮发现Godot4.3内嵌类不能直接调用外层静态裁剪函数，改为类内静态函数；次轮1062+1080断言无失败，但坏status类型与String直接比较触发引擎诊断。增加严格String／bool检查后最终两个入口同时零失败、零诊断。前两轮证据原样保留，不合并或重复计数。

## 保留、交付与未测边界

交付清单：

- src/radar_hazard_course_preview.gd：可选绘制适配器和tooltip；原evaluate几何及schema保留。
- src/storm_hud.gd：preload及刷新中的单次绘制／清理接线。
- tests/stage95_hazard_course_preview_visual_test.gd、tests/stage95_hazard_course_preview_app_test.gd：两个新增套件。
- tools/regression.py：仅在SCRIPT_SUITES末尾新[stage95]注释下追加两个入口。
- project.godot、README.md：当前版本和阶段链接。
- docs/stage-95-radar-hazard-course-preview-visual-hardening.md：本记录。
- docs/task-plan.md：仅追加Stage95记录。

实际输入注册表有118个脚本入口，加import／smoke_tool为120项默认检查。全部原入口原序保留；现在120脚本、122项默认检查，每条注册均有对应tests/*_test.gd。全部旧tests/*.gd、tests/*.cjs与既有docs Markdown逐文件SHA-256核验；task-plan原正文为完整前缀，src/radar.gd逐字节不变。runner移除本次新增的注释与两条入口后与原文件完全一致。保留结果见preservation-after.json；交付文本UTF-8 LF、无Unicode零宽／格式水印。

Sim／Catalog／Damage／State／Store／Records／导航／经济／history／v1兼容、三快玩合同和成绩语义不变。完整QA断言下界仍为**>=214121且不低于任何更高已验证基线**，不删除、削弱或跳过旧断言。本短会话未运行全量，不能声称已实测全量通过或总断言数；2142只属于本次两个focused套件。

未执行GUI／图形客户端、桌面自动化、真人试玩或视觉验收；未生成PCK／EXE／ZIP，未构建或发布网页。按本轮限制未运行Git、未访问父目录、未访问外部文件或远端同步，不宣称发布或同步完成。历史阶段文档和验收边界保留。
