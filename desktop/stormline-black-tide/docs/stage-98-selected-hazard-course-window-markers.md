# Stage 98 / v0.2.61：选中危险圈直航时窗标记

模式 feature。原「直航」仍是唯一激活控件且默认关闭。新增雷达内的淡青色空心标记消费 Stage97 的同一份60秒闭区间结果，不计算圆交点，不读取模拟模型、历史或墙钟。none 无新标记；instant 在 position + velocity × window_start_s 画空心菱形；span 在窗起画空心圆、窗末画空心方。端点只表示当前显示闭区间：0秒为当前窗起，60秒窗末仍可能在圈内；不是实际到达／离开、碰撞判定、安全通行或航行指令。原按钮 tooltip 字节不改。

## 实现与范围

src/radar_hazard_course_window_markers.gd 为小型呈现适配器与一个 radar-owned Control 子节点 HazardCourseWindowMarkers。storm_hud.gd 的原 contact refresh 只求一次 window readout，原 tooltip assignment 保留，把同一字典传给适配器；未启用时传空字典同步清除。没有新信号、输入、定时器、physics processing、scene ownership 或布局项；鼠标忽略、不获焦、全雷达矩形锚定，最多一个可复用子节点。保留名称若被不兼容节点占用，失败关闭、不修改／释放该节点。

严格验证 consumed timing 字段：status/window_kind 原生String；horizon_s、duration、有效端点只接受有限 int/float，拒绝bool与可转换字符串；horizon恰60、0≤start≤end≤60；none端点必须显式null且duration=0，instant同端点且duration=0，span严格start<end且duration=end-start>0。只读Radar深持有的有限原生Vector2 position/velocity，算术前分量提升binary64，保留标量世界端点。投影要求有限原生origin/center、有限正scale/radius/extent、radius≥18，center在控件内。投影算术非有限返回空描述，无旧像素缓存；构造绘图Vector2前验证有限和界内，构造后再检查完整glyph。控件任一边超过65536px失败关闭，确保极端输入绘图工作有界；普通四种尺寸不触及此保护。

固定淡青色RGBA(0.77,0.96,1.0,0.95)，描边1.5px，圆半径5px，方形10×10px，菱形对角线12px，compound为半径6px圆叠10×10px方。所有glyph为空心，完整描边须同时位于chart圆盘与Control边界；图外端点单独省略，不夹边、不改extent、不创造边缘代理。没有标记不代表区间不存在。

同一绘图Vector2锚点的span使用compound，保留span分类和两个原始端点时刻，不变成instant。不同锚点不移动。时间文字只用窗起／窗末／单时刻，10px字号、72×14px固定标签，compound两行72×28px；小正时刻显示<0.1以区别零。固定下方位置，在圆盘／控件中放不下、碰到glyph或已放标签时确定性省略，窗起优先；compound的双时刻仍留在分离描述中。最多2个glyph、2个标签矩形和32段圆弧，无按世界坐标距离循环。projected_markers() 返回深分离的实际绘制说明，含原分类／原时刻／duration、实际position、glyph、times_s、世界标量和label状态；有效none和图外省略仍保留区间身份。resize从标量重投影，暂停不推进时间。

关闭、运动互斥、清空、非危险／无效选择、终局、重开、context变化及直接Radar reset沿原刷新路径同步清除。坏／缺velocity保留原toggle，但清除标记；恢复立即读取当前深快照。none只清新标记，原黄色虚线最近圆心点预览仍在。没有改 radar_hazard_course_window.gd、HazardBoundary、HazardMotion、Stage94–96 preview、Radar、picker、原Label文字／tooltip、原按钮tooltip、卡片或24px行预算。三快玩／成绩、经济、历史、v1字段、可选扩展和控制不改，无保存或自动迁移。

## 实际定向验证

官方4.3.stable.official.77dcf97d8，headless／Dummy；只执行以下两个新Godot脚本，未加载／实例化main。最终同次命令：

    python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage98_hazard_course_window_markers --suite stage98_hazard_course_window_markers_app --evidence-dir "$PWD/tools/runtime/stage98-selected-hazard-course-window-markers/focused-final-geometry"

| 套件 | 断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage98_hazard_course_window_markers | 363 | 0 | 0 | 0 |
| stage98_hazard_course_window_markers_app | 216 | 0 | 0 | 0 |

同次579项focused断言；不与历史或开发重跑相加申报全量。summary及stdout/engine/*.txt已读回：passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]。原runner显式--log-file及隔离profile，所有新证据仅 tools/runtime/stage98-selected-hazard-course-window-markers/，排除源码交付；未在工作区写.log或.tmp。

adapter套件使用独立字面区间与像素预期：r=3、v=(-1,0)，(10,0)→[7,13]及(3,0)/(-3,0)，(10,3)→单时刻10及(0,3)，(10,4)→none，(3,0)→[0,6]，(62,0)→[59,60]且末端(2,0)仍圈内。覆盖静止内／上、零半径、重合compound、微小正区间、近邻不移位／标签取舍、单端图外、省略全部仍span、完整glyph同时受圆盘／控件限制、标签边缘、严格shape/type、缺键／非有限、整数、投影overflow与极大有限native坐标、标量resize、重复复用、返回深分离、输入不变、valid-invalid-valid和不兼容保留节点。

app套件复用Stage97公开HUD测试流程形成新增独立入口，不修改原文件。真实HUD/Radar位于SubViewport，原生picker/toggle/clear信号；覆盖互斥、none仍保留虚线、暂停、重排与过期回调、坏／缺velocity与恢复、清空／非危险／无效／终局／重开／context／直接reset。三份真实快玩模型快照仅在分离的显示封装加入screen=running，原快照／模型不变；公开几何夹具跨960×600、1280×720、1440×900、1920×1080检查真实投影、唯一child、原caption、精确tooltip、虚线参数与行为、卡片／24px行和原生控件可用。旧／显式损管v1夹具经State.validate及JSON往返，整个state／JSON／源snapshot／model字节不变，因此经济和history不变。合成显示夹具不冒称实际驾驶。

开发记录：首次编辑工具JavaScript解析及本机Python Path.write_text(newline=...)不支持，均未写入；随后用apply_patch成功。focused-01 adapter346/0，app212项中3失败：模型snapshot没有应用screen字段，HUD默认briefing；仅在测试的深分离包装加入running，未改生产逻辑。focused-02 adapter361项中2失败，app215/0；新增instant端点断言以Array[int]比较生产Array[float]，Godot原生严格Array比较失败。focused-debug只重跑同一adapter入口，打印确认diamond／0或60时刻／位置均正确（361项中2失败），把预期显式转float；没有移除断言。新增card尺寸断言后focused-final为361+216零失败。失败轮诊断为runner捕获FAIL行，无GDScript解析／引擎错误；不累计任何重跑计数。上述focused-01、focused-02、focused-debug命令与最终相同选项，evidence-dir分别为同一runtime目录下同名目录，debug只有--suite stage98_hazard_course_window_markers。

最终描边复核将方形四角扩为包括横纵两侧半描边的外角，菱形90度接点按miter半径约束；circle/compound保留自身半径检查。新增两条独立圆盘边缘断言：square中心(184.08,100)的外描边角(189.83,105.75)超出以(100,100)为心的90px圆盘，应省略；中心(183,100)完整适配，保持真实位置。focused-final-rim中首个测试误取中心184，其外角仍在圆盘内，363项中1失败、app216/0；只改新增夹具为上述184.08后focused-final-geometry最终363+216=579项零失败／引擎诊断。旧断言全部保留，计数不累加；该两轮命令均为最终双suite命令的同名evidence-dir。

## 保留核验与待执行验收

现有所有tests/*.gd、tests/*.cjs逐文件SHA256保留；所有历史docs保持，task-plan只追加本节。原124个SCRIPT_SUITES顺序与runner执行／计数／flags／断言政策保留，两新入口各在Stage97之后注册一次，当前126唯一脚本入口存在，加import/smoke_tool共128项默认配置检查。version只更新既有project.godot与README现行面；改动文本UTF-8 LF，无隐形／零宽格式字符。保留清单和source-delivery.json仅为runtime证据。

完整默认回归未执行，真实全量断言数未知；完整验收必须在外层单次运行原runner，实测>=217566且不低于更高已验证基线，全部零失败／引擎诊断，保持隔离／源码不变／意外玩家档拒绝。不得用本轮focused579与历史数拼接宣称达标。外层完整验收待执行命令（本worker禁止全量，未执行）：

    python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --evidence-dir "$PWD/tools/runtime/stage98-selected-hazard-course-window-markers/full-acceptance"

独立editor导入、所有旧入口复跑、完整默认QA、桌面视觉／真人试玩均未执行。headless几何不能替代桌面验收。未启动GUI／桌面自动化、未实例化main、未生成PCK／EXE／ZIP、未构建／部署网站、未发布二进制。遵守用户本轮范围，不运行Git、不访问父目录、不做远端同步；没有远端读回不能称同步完成。当前为定向实现通过、完整阶段验收待外部QA。
