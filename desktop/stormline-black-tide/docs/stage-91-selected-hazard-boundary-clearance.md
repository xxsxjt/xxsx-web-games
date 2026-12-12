# 阶段 91 / v0.2.56：选中危险圈边界净距

本地实际库存有 Stage90 联系人选择器／中心读数，无圈边界 helper；本阶段新增纯展示功能，不以其他检出的审计推定本地已有缺陷。仅改本阶段允许的源码、两套新增测试、runner 末尾注册、当前 README／版本及本文；task-plan 仅追加。原测试、历史阶段文档、selector／picker 文件原样保留。

## 几何与选择权威

`radar_hazard_boundary.gd` 是无状态 RefCounted：`evaluate(selected, ship_position)` 仅消费已经解析的 valid 联系人。要求真实 String 状态／名字／kind、规范 `hazard:N`（非负十进制规范ID）、有限 Vector2 圆心／船位，以及有限非负 int／float 半径，bool 不算数字。ID 仅校验语法及原int64表示范围，绝不解析数组槽或记忆身份。kind 不改变公式。坏输入精确返回 `{"status":"unavailable","text":"圈边界读数不可用"}`，没有接触或几何字段；每次结果容器独立，不保存／修改调用方容器。

坐标分量先转 GDScript float，再逐项相减：dx=float(cx)-float(sx)，dy=float(cy)-float(sy)。非同位时 m=max(abs(dx),abs(dy))，d=m*sqrt((dx/m)^2+(dy/m)^2)，c=d-radius，边界距离=abs(c)。不用 Vector2 减法／length／length_squared／normalized；按实际scalar差判断同位，保留1e-25可表示偏移，避免float32中间平方下溢／溢出。检查全部消费类型和最终数值有限性。

c的未取整正／零／负分别为圈外／圈上／圈内，无容差或gameplay epsilon。外部最近点朝圆心，内部最近点背离圆心。方向以北零、顺时针atan2(dx,-dy)，归一到[0,360)，显示取整后再次模360，不显示360°／负零。正距离不足0.1米显示 `<0.1 m`，不假报零。圈上最近点是船位本身，方向为null；正半径圆心最近点不唯一，方向也为null，但保留半径距离并用不同文案解释。零半径同位是圈上/null，非同位为圈外及有效方向。此项只测船位点与公开圆周，不是船体净距、碰撞安全或安全通道。

雷达 `hazard_boundary_readout()` 只读原 `contact_readout()` 及雷达深拥有快照船位。既有selector仍独占身份、披露、重排／消失／歧义／重现拒绝、clear、上下文和旧回调判定。新几何不绕过旧中心读数的任何可用性边界；纯helper大坐标通过不意味着旧selector的中心距离接受范围被改变。原读数字典、精确unavailable、中心距离文本、雷达tooltip、picker tooltip、选择框与所有权保持原路径。

## 固定布局

同chart card的原生picker正下方新增单行Label。18逻辑像素行高加原VBox的6像素分隔，固定24像素；初始及每次HUD雷达高度都扣同24像素。空读数清空文本及tooltip，保留行占位。使用10px字形、单行、clip/ellipsis，完整Unicode名称和边界说明在独立tooltip。原中心读数／survey／ranges行不复用；原工具提示不改。只经现有contact_changed刷新链更新，包括snapshot-only移动、列表、合成点图、清除、暂停继续与上下文。

## 定向验证与边界

最终同次定向执行（官方 `4.3.stable.official.77dcf97d8`）：

```bash
python -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage91_hazard_boundary_clearance --suite stage91_hazard_boundary_clearance_app --evidence-dir "$PWD/tools/runtime/stage91-hazard-boundary-clearance/verified"
```

runner对每个引擎调用指定 `--headless --audio-driver Dummy --log-file <evidence>/engine/<suite>.txt`，用户／数据／配置／缓存／临时目录隔离于同一证据根下的user-profile。两个套件输出分别 `checks=377 failures=0`、`checks=1219 failures=0`，实际同次定向 **1596断言**；两退出码均0，engine与stdout日志均无诊断。summary读回 `passed=true`、`full_regression=false`、`sources_unchanged=true`、`unexpected_player_files=[]`、`desktop_playtested=false`。计数逐日志提取正整数，并非空wrapper；未合并失败轮或历史值。

已读回 `verified/summary.json`、两套stdout和engine日志及 `verification.json`；120个原测试文件逐字节保持，全部历史docs不变，task-plan原内容为严格前缀。109原默认suite顺序保留、两新suite各追加一次为111套／113默认检查，全部注册脚本存在；runner除末尾两行注册外逐字节保持（执行／诊断／解析／源码与profile保护不变）。源码与交付文本UTF-8 LF，无Unicode格式／零宽水印字符。正式4.3同时解析两新脚本、HUD及radar，无独立editor导入；不把脚本解析称为全项目import验收。

此前实际定向命令均只使用上述两个新套件，完整原始回执保留在runtime：

```bash
python -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage91_hazard_boundary_clearance --suite stage91_hazard_boundary_clearance_app --evidence-dir "$PWD/tools/runtime/stage91-hazard-boundary-clearance/focused"
python -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage91_hazard_boundary_clearance --suite stage91_hazard_boundary_clearance_app --evidence-dir "$PWD/tools/runtime/stage91-hazard-boundary-clearance/focused-final"
python -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage91_hazard_boundary_clearance_app --evidence-dir "$PWD/tools/runtime/stage91-hazard-boundary-clearance/layout-diagnostic"
```

纯规则覆盖轴向外／上／内、3-4-5和四象限、内部反向、圆心、零半径、极小／大坐标、未取整符号、显示舍入、Unicode、坏类型、NaN/INF及所有权。应用套件使用真实HUD.present／雷达／原生信号和SubViewport；覆盖三真实快玩、合成移动／重排／删除／重复身份／坏披露／非危险联系人／clear／暂停继续／终局与非live／旧回调，独立原selector对照原字典及两个旧tooltip、模型指纹与旧／显式损管v1 JSON。

布局检查覆盖960x600、1280x720、1440x900、1920x1080，三合同各自的快玩与合成远征（含cross-current），长Unicode名称、24px占位、选中前后及清除后尺寸、雷达半径、panel边界和分离。headless Control几何、合成快照／鼠标事件／延迟回调不代表桌面渲染、碰撞玩法或真人验收。

初轮记录保留：`focused/` 纯规则377断言通过但超长ID转整数有2条引擎诊断，应用脚本因Python旧版write_text API差异未写入、加载失败；不视为通过。改为转换前检查int64文本边界并修正写入后，`focused-final/` 纯377通过，应用1219断言中48项布局断言失败；`layout-diagnostic/` 同一应用套件定位12px字形在当前系统中文字体下撑高至20px，空行19.5px，卡片随选择增高。最终采用10px字形与18px固定下限，保留所有断言，重新验证。失败／诊断证据不计入最终通过断言，不与最终计数拼接。

`full_regression=false`，完整默认回归断言总数 **未测**。完整阶段验收仍待独立默认全量实际单次运行：保留实际109原脚本注册原序，追加两套为111脚本／113配置检查，所有既有测试不改；总断言 **>=206407 且不低于任何更高已验证基线**，零失败、零引擎诊断。不得拼接定向、历史或重复计数，也不能以定向通过宣称完整阶段完成。此worker明确不跑full gate。

本轮不运行GUI、不实例化主游戏场景、不生成PCK／EXE／ZIP、不部署／发布／同步、不执行Git、不访问父目录。模拟、时钟、RNG、导航、观察器、经济动作、记录／sidecar、历史、三合同及可选v1扩展均不改；无持久字段或玩家文件写入。runtime证据、缓存和隔离profile不纳入交付。
