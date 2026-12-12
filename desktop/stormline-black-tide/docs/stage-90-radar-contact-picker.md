# 阶段 90 / v0.2.56：公开雷达接触选择器

## 实现范围

本阶段只改 src/radar.gd、src/radar_contact_readout.gd、src/storm_hud.gd、project.godot、README.md、tools/regression.py，新增两套 Stage90 测试与本文，docs/task-plan.md 只追加。无新增辅助模块、场景、模型或持久字段。Sim / Catalog / Damage / State / Store / Records / Review / 航段观察器实现保持。三快玩合同仍精确为 black-tide、needle-bank、cross-current；不改成绩、经济、时钟、RNG、采样或 v1 存档／history／sidecar。

海图标题下增加原生 OptionButton 和「清除」，均沿用 FOCUS_NONE 与鼠标交互，不增加快捷键。原雷达高度减少该行的 38 个逻辑像素，保留卡片边界。选项固定为港口、当前公开目标、原数组顺序的合格危险圈；扫描前为信号区中心，扫描后为回收舱／舱迹。导航点、潮站、风暴标记与未扫描舱不进入列表。危险圈使用一开始的公开列表序号（从 1 起）和完整名称，不显示内部 ID 或上下文代数。闭合控件允许省略号且不按最长项扩张，原生弹窗项与 tooltip 保留完整 Unicode 名称。

## 选择与所有权

StormRadar.contact_choices() 只从原 _snapshot 深拥有快照派生独立行与句柄；ContactReadout.choices() 使用独立探针复用 Stage89 select/readout 校验，不调用活选择器 select，不保留输入引用或泄露内部容器。scanned、target_visible 各自必须为 bool，任意坏值先拒绝全部选项（包括港口）；缺键仍为 false / true。危险圈遵守原策略：存在任何坏身份条目时所有危险圈不可用，重复完整元组只使该身份歧义，其余唯一身份仍可选。精确 unavailable 字典仍为 {"status":"unavailable","text":"接触读数不可用"}；Stage89 原公开方法及距离／北基准方位／同位／舱迹意义保留。

危险圈行持有 kind / name / Vector2 position / 规范化浮点 radius 的标量元组副本，不记忆 hazard:index；该索引仅在激活时由当前快照的唯一匹配即时求出。重排／缩短仍可找到原身份；消失、替换、元组任一字段改变、坏数据或重复匹配不得选中旧槽的新占用者。港口与当前目标仍由原 selector 验证。

弹窗打开时行及其绑定回调保持冻结，刷新仍同步所选项和 tooltip；激活时重验冻结行的句柄，关闭后才更新列表。若全部选项不可用（含任意坏披露标志）或雷达直接重置上下文，立即关闭旧弹窗并更新为空。闭合状态内容相同的刷新不重建，不自动选中，不发出 item_selected。图上点选、列表和清除均走原 radar 选择权威，底行和雷达 tooltip 共用同一 readout；列表 tooltip 同步有效读数。清除调用原空选择，不推进导航或目标。

HUD 观察现有 screen、phase、contract_id、expedition_token、offer_id、expedition_ui 和模拟 time 的回退，以及有效扫描从已锁定回到未扫描的重置信号。普通 running / paused 刷新保留上下文。既有非航行、终局、重读／换航及可观察的重开边界关闭旧弹窗、清空快照与选择、提升本地上下文代数，断开旧回调。旧回调即便被延迟投递，也携带旧上下文；其拒绝结果不覆盖新上下文已有的有效选择。完全相同且没有任何可观察边界的快照刷新按同一上下文处理，不引入 Main 写入或持久 ID。

选中接触增加 18×18 的中性细线框，仅表示选择。港口／信号中心／危险圈沿用原线性绘制位置，舱沿用原 cargo.plotted（包含图外边缘标记）；图过小、不可用或对应位置未画入 Control 时不画选择框，clip_contents 保留。不改导航环、拖线和危险圈符号，不表示安全航路或危险清除。

## 定向验证（实际执行）

使用已有 runner 校验的官方 Godot 4.3.stable.official.77dcf97d8；工作目录为本项目根。精确 shell 命令：

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage90_radar_contact_picker --suite stage90_radar_contact_picker_app --evidence-dir "$PWD/tools/runtime/stage90-radar-contact-picker/focused-1"
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage90_radar_contact_picker --suite stage90_radar_contact_picker_app --evidence-dir "$PWD/tools/runtime/stage90-radar-contact-picker/focused-2"
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage90_radar_contact_picker --suite stage90_radar_contact_picker_app --evidence-dir "$PWD/tools/runtime/stage90-radar-contact-picker/focused-3"
```

runner 的每个脚本命令均为 `/usr/local/bin/godot4 --headless --audio-driver Dummy --path <项目绝对路径> --log-file <证据绝对路径>/engine/<suite>.txt --script res://tests/<suite>_test.gd`。版本探针亦使用显式 --log-file；HOME / XDG / APPDATA / TEMP 等由 runner 的隔离 profile 指定。未额外运行 editor 导入、其他旧套件或完整默认回归；未向工作区写 .log / .tmp。

第一次结果：纯规则 228 检查／1 失败，应用 518／12 失败，runner 退出 1。原因是新增重叠夹具误造相同完整元组，以及发出 gui_input 信号不会自动调用 _gui_input 虚函数。修正新增夹具为不同 radius，应用改为显式调用已有 _gui_input 入口，准确标注为本地合成鼠标事件。保留首次失败证据，不以其作为通过证据。

focused-2：纯规则 230／0、应用 518／0，748 断言、零失败／引擎诊断。随后补强打开弹窗遇到坏标志或雷达直接上下文重置时立即关闭的边界，新增对应断言；最终 focused-3：纯规则 **230／0**、应用 **539／0**，共 **769 断言、零失败、零引擎诊断**，runner 退出 0。已实际读回三份 summary.json；最终 passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]，两入口 exit_code=0、diagnostic_count=0。证据位于 tools/runtime/stage90-radar-contact-picker/focused-{1,2,3}/，临时 user-profile 均在读回后清除；summary 与 .txt 日志保留。

纯覆盖含字面预期顺序、前后扫描／舱迹、两标志分别及组合坏值、缺键默认、重叠／同名不同几何／重复歧义、重排／缩短／移除／替换／逐字段改变、坏身份数据、当前快照解析、旧上下文拒绝且保留新选择、清除与输入／嵌套结果所有权。

应用在真实 HUD.present 的 headless SubViewport 中使用全部三个真实快玩模型快照，检查前后模拟快照字节指纹不变；原生 item_selected／清除 pressed 为程序化信号分派，雷达 _gui_input 为程序化本地事件，重叠／回退／延迟 callback 明确为合成故障注入。覆盖打开的原生 PopupMenu 行映射冻结与重验、旧回调失效、pause / resume、非航行／terminal 清空、读数／tooltip 同步、边缘舱及小图选择框投影。1440×900、1280×720、960×600（现有最小夹具）、1920×1080 均检查面板不重叠、控件边界和长 Unicode 名称；这只是程序化几何断言。旧／显式启用 damage_control 的 v1 JSON 往返、字段集合及原状态字节保持亦有检查。

## 保留与待验

118 个既有 tests/*.gd 或 tests/*.cjs 文件 SHA-256 全部保持；没有删改旧函数或断言。109 个原脚本注册原序保持，仅在末尾各追加一次 stage90_radar_contact_picker 与 stage90_radar_contact_picker_app，111 个唯一脚本均有对应文件；默认配置为 113 检查，注册数不是已执行数。runner 其余逻辑不变。历史 docs 逐文件哈希不变，task-plan 原字节前缀保留。改动与新增源码／文档严格 UTF-8 LF，零 Unicode Cf 隐形格式字符。

用户提供 Stage89 发布回执 **111/111 检查、206335 断言**，是本阶段必须保留的已报告基线，取代历史较低文档下限；不是本轮执行或远端读回证据。**完整验收仍待一次实际默认回归，断言 >=206335 且不低于任何更高已验证基线，零失败／引擎诊断。** 本轮按短会话要求不运行此门禁，769 定向数、历史回执或重复运行不能拼成完整数，不宣称完整阶段验收。

本轮没有 Git 命令、父目录访问、远端操作、GUI 客户端、桌面交互、真人试玩、渲染验收、导出／PCK／EXE／ZIP、网页构建、同步或发布；以上均未测／未执行。源码变更与定向 headless 通过不等于发行或整体游戏完成。
