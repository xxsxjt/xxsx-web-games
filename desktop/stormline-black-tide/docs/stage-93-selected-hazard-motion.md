# Stage 93 / v0.2.56：选中危险圈即时运动读数

模式 feature；仅新增选中公开危险圈的即时径向／切向运动分解。原中心读数、选择框、雷达与选择器的两个 tooltip、圈边界纯几何及披露／身份校验保持原语义。实际 project.godot 从 0.2.55 更新为 0.2.56。

## 来源、公式与关闭载荷

新增无状态 RefCounted `src/radar_hazard_motion.gd`，公开 `evaluate(selected, ship_position, ship_velocity)`。先调用原 HazardBoundary.evaluate 验证已解析联系人与几何，再要求有限 Vector2 地速。Radar 仅传 contact_readout() 的当次答案、自有深快照中的原始 position／velocity；不另解析 hazards、保存槽位或联系人，不从 heading／油门／风推算速度。HUD 仅当当次 view 实际含 velocity 键时原样透传，包括坏类型；不补零或保留旧值。HUD 原有三处使用 Vector2 的仪表增加类型／有限保护以容纳坏输入，这个局部保护值不传给新运动投影。

分别将船位与圆心各分量转成 float 后相减，dx=ship.x-center.x、dy=ship.y-center.y；令 s=max(abs(dx),abs(dy))，非同位时 d=s*sqrt((dx/s)^2+(dy/s)^2)。outward=(dx/d,dy/d)，radial_mps=outward.x*vx+outward.y*vy，tangential_speed_mps=abs(outward.x*vy-outward.y*vx)。以标量缩放 hypot 避免 Vector2 减法／length_squared／normalized 的中间溢出或下溢；消费值与计算结果均检查有限。

径向正数表示离心、负数表示向心，切向是非负大小；半径与船首朝向不参与分解。按原始未舍入值分类，无 epsilon、平滑或历史采样。严格同位返回 valid／center，两项速度均为 null，即使零半径也不伪造零速度；仍先要求有限地速。其他可计算状态 valid／resolved，包含独立 id／name 标量、两项原始速度、text 和 tooltip。失败精确返回 `{"status":"unavailable","text":"圈运动读数不可用"}`，无联系人、速度或几何字段。

短文案为“向心／离心 … m/s · 切向 … m/s”，径向恰零使用中性“径向 0.0”。正幅值不足 0.1 使用 <0.1，不把微小非零当零或显示负零；百万及以上使用有界科学计数。独立 tooltip 保留完整 Unicode 名称并解释当前船舶地速相对公开圆心的分解，无 ETA、未来轨迹、碰撞判断、安全建议或环境流归因。helper 无时钟、RNG、场景、磁盘或模拟依赖，不修改或持有输入容器，每次返回新字典。

## 原生模式与生命周期

picker 横行新增小型原生 toggle“运动”，默认关闭，无快捷键。清除与选择器保持可用宽度。关闭沿原边界 Label／tooltip／雷达尺寸路径；开启同一 Label 显示独立运动读数。有效危险圈但地速缺失／坏类型／非有限时显示明确不可用文案并清除旧 tooltip，不沿用旧速度。

行是否占空间仍只由原边界读数有效性决定：18px Label 加原6px间隔占24px，雷达只扣一次。无有效危险圈时按钮禁用并以 set_pressed_no_signal(false) 复位；清除、非危险联系人、选择失效与上下文重置清空模式及旧文案。原唯一身份重排保留选择与模式；半径改变仍依原身份元组规则失效，重新选择后同样速度的分解不因半径改变。暂停保留模式并消费调用方原冻结快照；每次原 contact_changed 刷新，无计时更新。换航、重开、终局、返坞沿原上下文清理，旧回调仍不能覆盖新上下文有效选择。

## 本轮定向证据

实际执行命令：

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage93_hazard_motion --suite stage93_hazard_motion_app --evidence-dir "$PWD/tools/runtime/stage93-selected-hazard-motion/focused"
```

官方 `4.3.stable.official.77dcf97d8`、headless、Dummy 音频，runner 明确指定每个引擎的 --log-file，并隔离用户／数据／配置／缓存／临时目录。仅运行这两套新增入口，不实例化主游戏场景；无独立 editor import 或额外长套件。

| 套件 | 实际断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage93_hazard_motion | 335 | 0 | 0 | 0 |
| stage93_hazard_motion_app | 1435 | 0 | 0 | 0 |

本次合计1770项，仅为同次 focused。已读取 summary.json、两套 stdout 及 engine/*.txt：passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]、desktop_playtested=false。运行证据仅在 `tools/runtime/stage93-selected-hazard-motion/focused/`，不列入交付文件；不在工作区写 .log／.tmp。

纯规则以独立字面预期覆盖四轴／四象限、3-4-5、纯径向／切向／静止、圈外／上／内及不同半径、圆心 null 与零半径、极小非零、大有限坐标／速度和先转标量相减、显示舍入／科学计数、Unicode、缺失／错误类型／NaN／INF、精确关闭与输入／返回值所有权。应用使用真实 StormHUD.present、Radar、原生切换／列表／清除信号与合成图点选，在无窗口 SubViewport 覆盖默认距离、仅地速变化、错误地速清理、重排／失效／旧上下文、暂停／换航／重开／终局与返坞；三真实快玩合同、旧／显式损管 v1 JSON往返及对象指纹保持。对960x600、1280x720、1440x900、1920x1080逐合同／快玩与远征检查24px预算、卡片边界、长 Unicode 与切换几何。这些是 headless 几何及合成输入，非桌面视觉或真人验收。

## 保留与待验

交付仅 radar.gd、storm_hud.gd、新 helper、两套新测试、runner 元组末尾各一次注册、本阶段文档、README、task-plan 追加及实际版本修正。原123个测试逐文件哈希保持；114原套件注册顺序及 runner 其他字节保持，新增后116唯一脚本／118默认配置检查，全部脚本文件齐全。历史阶段文档不变；task-plan 只追加。交付文本 UTF-8 LF，无不可见格式／零宽水印。Sim、Catalog、Damage、State、Store、Records、档案／history／经济与默认建档行为不变。

供应方 Stage92 发布回执116/116、210137断言仅是提供的基线，非本轮实测。短会话未启动完整默认回归，完整实际断言总数未测；正式验收仍须在允许长回归的环境单次默认全部套件实际 >=210137 且不低于任何更高已验证基线，保留全部旧套件、零失败／引擎诊断／意外玩家档。不得拼接 focused、历史值或重复运行计数，不宣称完整阶段验收。

本轮未运行 GUI、图形游戏客户端、桌面自动化或真人试玩，未生成 PCK／EXE／ZIP、构建／重发网页；未运行 Git 命令、访问父目录、远端同步或发布。
