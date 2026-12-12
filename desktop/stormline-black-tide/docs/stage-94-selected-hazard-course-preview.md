# Stage 94 / v0.2.57：选中危险圈60秒直航圈距预览

模式 feature。本阶段仅交付一个 HUD 预览、无状态纯几何 helper、两个独立回归入口与文档。project.godot 实际版本从0.2.56更新为0.2.57。

## 几何与来源

`radar_hazard_course_preview.gd` 是无状态 RefCounted，公开 `evaluate(selected: Variant, ship_position: Variant, ship_velocity: Variant)`。先复用原 HazardBoundary.evaluate 验证 selector 已解析的公开危险圈与船位，再严格要求当次有限 Vector2 地速。失败精确返回 `{"status":"unavailable","text":"直航圈距预览不可用"}`，不含身份、几何或时间字段。每次返回新字典，无输入容器修改或保留，无时钟、RNG、磁盘、场景或模拟依赖。

冻结当次公开圆心、半径和地速，在未来闭区间[0,60]秒内假定地速不变。各 Vector2 分量先转 float 再相减，p=ship-center。严格零速度取最早时刻t=0；非零速度以s=max(|vx|,|vy|)、q=v/s、n=hypot(q)、u=q/n、speed=s*n求方向与速度，候选时刻为 -(p·u)/speed，夹到[0,60]。实现将点积写成(p·q)/n后再除speed，使精确垂直标量能在方向归一化舍入前相消；不用epsilon把微小速度当静止。

内部最近点圆心距使用abs(px*uy-py*ux)，两个端点使用标量缩放hypot；不使用Vector2中间减法、长度平方或小量平方。检查消费值和结果有限，时间在闭区间、距离非负。minimum_signed_clearance_m=minimum_center_distance_m-radius，是整条有限线段中最小的有符号圈距。穿过圆心时其值为负半径；不会为求到圆周的最小绝对距离而改选首次进入时刻。圆心与零半径均有效，无需径向方向。

有效载荷含独立id/name标量、horizon_s=60.0、closest_time_s、minimum_center_distance_m、minimum_signed_clearance_m、relation、text、tooltip。relation按未舍入值严格分outside/boundary/inside；文案使用幅值和圈外／圈上／圈内，不显示负零，小正幅值显示<0.1，百万及以上使用有界科学计数。短文案显式带“60秒直航”与距圆心最近时刻。tooltip保留完整Unicode名称，说明保持当前地速、公开圆不动、最近点按圆心距离定义、圈距按船位点计算；不把结果解释为到达时间、碰撞判定、船体净距或安全路线。

## 接入、原模式与生命周期

Radar新增hazard_course_preview_readout()，只传原contact_readout()的当次结果及自有深快照中的原始position/velocity，不扫描hazards或建立第二套身份。原selector、picker、boundary helper、Stage93即时运动helper保持逐字节不变；中心读数、原两个tooltip、选择框、投影和披露不改，不绘制预测航迹或增加模拟输入。

原picker横行增加默认关闭的原生toggle“直航”，无快捷键。用户开启“直航”或原“运动”时，使用set_pressed_no_signal(false)关闭另一个，随后刷新一次；无递归用户操作、伪contact_changed或选择更改。均关闭时显示原边界结果。同一Label继续由原边界有效性控制，18px加6px间隔恒为24px，雷达只扣一次高度，无新行或卡片扩张。横行间距从6px改为4px，两个42px模式按钮各自样式左右内边距8px，保留picker至少120px、清除至少58px，两个模式完整可见。

唯一身份重排与暂停保留模式；当次快照改变即刷新，无计时器。危险圈有效而地速缺失、错型或非有限时，按钮仍开启，显示精确不可用文案并清除旧tooltip；有效地速恢复立即复原。清除、非危险联系人、身份或披露失效、直接上下文重置，以及原换航／重开／终局／返坞边界，均禁用新按钮并无信号复位、清除旧显示。旧弹窗回调仍无法覆盖新上下文的有效选择。原运动模式显示、互斥恢复与无信号重置沿用原逻辑。

Sim、Catalog、Damage、State、Store、Records、航次观察器及导航运动规则未修改；三快玩black-tide、needle-bank、cross-current、成绩及全部v1兼容语义保持，不新增持久字段、自动建档或启用损管。

## 实际定向验证

最终实际命令（工作目录为本项目）：

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage94_hazard_course_preview --suite stage94_hazard_course_preview_app --evidence-dir "$PWD/tools/runtime/stage94-hazard-course-preview/verified"
```

官方4.3.stable.official.77dcf97d8、headless/Dummy；原runner为每个引擎调用显式指定--log-file至engine/*.txt，并使用原隔离用户／数据／配置／缓存／临时目录流程。没有工作区.log或.tmp文件。仅执行这两个测试入口，没有完整回归或主游戏场景实例。

| 套件 | 断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage94_hazard_course_preview | 569 | 0 | 0 | 0 |
| stage94_hazard_course_preview_app | 1573 | 0 | 0 | 0 |

最终同次focused合计2142项。已读回summary.json、stdout和engine文本：passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]、desktop_playtested=false。证据只在tools/runtime/stage94-hazard-course-preview/，不进入交付。

开发首轮focused发现垂直向量归一化使应为0的时刻出现微小正值，以及新增按钮挤窄picker，共25个断言失败；修正点积顺序、局部按钮内边距和横行间距。中间final运行纯569项通过，应用因局部变量state重名产生解析错误；以相同隔离流程执行一次--check-only --script res://src/storm_hud.gd（显式日志parse/engine.txt）定位并改为button_state。最终上述两个入口完整重跑均通过；此前次数不拼入最终计数。

纯套件使用独立字面预期：半径3时(10,5)/(-1,0)得t10/d5/c2；(10,0)得t10/c-3；(10,3)得t10/c0；(100,0)得t60/d40/c37。另覆盖当前点、恰60秒、内部、静止、起始圈内、圆心、零半径、平移／旋转、微小非零及subnormal速度与时间、极大有限坐标／速度／最大有限半径、格式边界、Unicode、错误类型、NaN/INF、精确关闭与输入／返回值所有权，不调用生产helper生成预期。

应用使用真实StormHUD.present、Radar及原生toggle／列表／清除信号，在隔离headless SubViewport中检查默认关闭、双向互斥、关闭恢复边界、仅地速刷新、坏／缺失地速清旧值与恢复、深快照、无额外用户信号、唯一身份重排／失效／披露、旧回调、暂停和上下文清理。三真实合同逐一对960x600、1280x720、1440x900、1920x1080及快玩／远征布局检查按钮／picker、卡片界限和无重叠、24px预算及投影不变。旧格式及显式损管v1 JSON往返与经济/history不变，模拟快照前后相同。headless几何与合成输入不等于桌面视觉或真人验收。

## 精确交付与保留

交付文件仅以下10项；runtime证据、隔离profile和缓存不在清单中：

- src/radar_hazard_course_preview.gd（新增纯helper）
- src/radar.gd（单一读取接口）
- src/storm_hud.gd（原横行toggle、互斥和同Label读数）
- tests/stage94_hazard_course_preview_test.gd（新增）
- tests/stage94_hazard_course_preview_app_test.gd（新增）
- tools/regression.py（注册表末尾各一次追加新入口）
- project.godot（实际版本0.2.57）
- README.md（当前版本与阶段链接）
- docs/stage-94-selected-hazard-course-preview.md（本文件）
- docs/task-plan.md（仅追加本阶段）

全部既有tests/*.gd、tests/*.cjs与历史阶段文档逐文件SHA-256保持；原116脚本注册原序、默认逻辑和门禁保持，runner除末尾两条注册外原字节不变。现118唯一脚本、120个默认配置检查，每条注册均有对应文件。task-plan原字节为完整前缀。交付文本UTF-8 LF，无Unicode格式／零宽水印；保留核验见runtime内preservation-after.json。

## 未执行与门禁边界

供应方Stage93发布回执118/118、211943断言仅为提供的保留基线。本短会话禁止完整长回归，故完整默认回归未测、总断言实际值未测；完整阶段门禁仍须一次独立默认全量运行，实际总断言>=211943且不低于任何更高已验证基线，新增套件真实执行、全部旧套件保留、零失败／引擎诊断／意外玩家档。不以本轮focused、历史或重复运行拼接宣称完整通过。

未执行其他旧独立回归、完整editor import、GUI／图形客户端／桌面自动化／真人试玩；不生成PCK／EXE／ZIP，不构建或发布网页。依本轮明确限制未运行Git、访问父目录或远端同步；不存在逐文件远端读回证据，不宣称同步完成。后续源码镜像仍仅按本子目录显式清单，保留总仓历史与LICENSE，不复制runtime、缓存、凭据或玩家档。
