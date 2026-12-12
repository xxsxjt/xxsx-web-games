# Stage 97 / v0.2.60：选中公开危险圈直航时窗

模式 feature。原 picker 选定公开危险圈且原「直航」按钮启用／按下时，仅该按钮的原生 tooltip 增加闭区间 [0,60] 秒内船位点落在公开圆（含边界）的时窗。区分窗内无交集、边界单一时刻、非零闭区间；显示端点和持续秒数，并明确从当前时刻起算及 60 秒显示范围。假设冻结当前地速、公开圆心／半径静止；端点不是实际到达或离开预测、碰撞判定、船体净距或安全路线。

## 实现与保留

新增无状态 RefCounted `src/radar_hazard_course_window.gd`，先复用未改的 HazardBoundary 验证已解析公开联系人，再严格要求当次有限 native Vector2 地速。各分量先转 binary64，之后才做减／乘。缩放 norm 不把极小非零速度当静止；精确零才静止。解析计算不采样、不逐帧、不读取历史／模拟／私有联系人。使用误差展开保留点积、叉积和判别式符号，避免近切点被舍入成精确触碰；稳定 q 与 C/q 根避免近根相消。通过原点的极小半径单独处理，最大有限半径先用端点包含与凸性证明整个区间，避免半径平方溢出。末端关系通过标量展开保留小于坐标 ulp 的实际非零运动，精确端点关系约束根裁剪。无法表示的正区间返回 unavailable，不宣称精确切点。

成功结果仅含 status、id、name、horizon_s、window_kind、window_start_s、window_end_s、window_duration_s、initial_relation、final_relation、text、tooltip。none 的端点 null、duration 为 0.0；instant 同端点／0.0；span 严格 start<end，duration=end-start。失败精确为 `{'status':'unavailable','text':'60秒圈内时窗不可用'}`。每次返回新字典，不保留或修改输入／旧结果；小正值用 <0.1 与零区分，数字显示有界，Unicode 名称完整。

Radar 增加只读方法，将 contact_readout() 与自有深快照的原始 position／velocity 直接传入 helper。HUD contact refresh 仅写原「直航」按钮 tooltip；关闭、运动模式、清除、非危险／无效选择、终局／重开／上下文切换清空。有效边界但坏／缺地速保留按下状态，仅显示精确 unavailable 文案；恢复读当前数据。暂停沿用同一快照，无 timer 或新信号。

未改 HazardBoundary、HazardMotion、HazardCoursePreview（含 Stage96 adapter）、picker 身份权威、互斥按钮、边界 Label 文案／tooltip、原最近圆心点虚线和单行 24px 预算。无新按钮／快捷键／叠层／模型或持久字段，不改三快玩／成绩、远征规则、v1、保存、经济或控制。旧 tests 全部逐文件 SHA-256 保持，历史 docs 不改，task-plan 仅追加。runner 原注册／计数／flags 和顺序不变，仅在 Stage96 后各追加一次两新套件。

## 定向验证（实际执行）

只运行两份新增脚本，没有执行完整默认回归。最终同次命令：

```sh
python3 -B -X utf8 tools/regression.py \
  --godot /usr/local/bin/godot4 \
  --suite stage97_hazard_course_window \
  --suite stage97_hazard_course_window_app \
  --evidence-dir "$PWD/tools/runtime/stage97-selected-hazard-course-window/focused-04"
```

| 套件 | 断言 | 失败 | 退出码 | 引擎诊断 |
| --- | ---: | ---: | ---: | ---: |
| stage97_hazard_course_window | 555 | 0 | 0 | 0 |
| stage97_hazard_course_window_app | 123 | 0 | 0 | 0 |

同次 **678 focused 断言**。实际读取 summary、stdout 和 engine/*.txt：官方 `4.3.stable.official.77dcf97d8`，headless／Dummy，显式 --log-file，原 runner 隔离用户／profile／临时目录；passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]。运行证据仅 tools/runtime/stage97-selected-hazard-course-window/，排除源码交付；无 workspace .log／.tmp 文件。

纯套件用独立字面值验证指定八例、静止内／上／外、零半径、平移／旋转、非轴向切点、极小非零速度、极小正时长、极大有限坐标、最大有限半径、严格类型／缺键／非有限输入、近切点半径上下界、不可表示正区间、端点根舍入、Unicode、输入不变、结果分离与 valid-invalid-valid。应用套件用真实 HUD/Radar、原生 picker／toggle 信号和字面 tooltip 夹具，覆盖互斥、暂停、重排／旧行映射、坏速度／缺键恢复、清除／非危险／坏圈、上下文／成功／失败／时间回退／直接 reset 和过期回调。三真实快玩模型的只读快照配合公开几何夹具跨四尺寸（960×600、1280×720、1440×900、1920×1080），检查原 caption／Label tooltip、24px 预算、既有虚线和控件可用；旧／显式 damage-enabled v1 夹具与 JSON 投影及模型／快照字节不变。

开发过程证据保留：focused-01 中纯测试常量 Window 与 native class 冲突而解析失败，app 123 通过；改名 CourseWindow 后 focused-02 的两条初始切点用例发现 helper 未专门处理边界垂直运动，补显式切点分支，focused-03 为 527／123 零失败。随后加端点关系保护和两条非轴向 60 秒字面用例，focused-04 为最终 555／123；所有轮次均只执行同两份新脚本，次数不叠加。另修正新夹具对合法 String 字段的错误类型预期，没有改动任何旧测试。

## 验收与未执行边界

所有旧注册保留，目前 124 唯一脚本、加 import／smoke_tool 共 126 默认检查；这是配置数量，不是本轮完整执行数。断言门禁保持 **>=216888 且不低于任何更高已验证基线**。完整验收待外层 QA 使用未改计数／flags 的原 runner 单次实际完整默认调用；不能把 focused 与历史断言相加宣称全量。

```sh
# 外部 QA 待执行，本 worker 未执行：
python3 -B -X utf8 tools/regression.py \
  --godot /usr/local/bin/godot4 \
  --evidence-dir "$PWD/tools/runtime/stage97-selected-hazard-course-window/full-acceptance"
```

完整 editor import、所有旧套件复跑、完整默认 QA、桌面渲染验收与真人试玩尚未执行；headless 布局／合成信号不能替代桌面验收。不实例化 main 场景、不启动 GUI／桌面自动化、不生成 PCK／EXE／ZIP、不构建网页、不发布。按本轮约束未运行任何 Git 命令或访问项目父目录，未同步远端；无远端读回证据，不宣称同步或完整阶段验收。
