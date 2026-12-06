# NULL_ROOM 衣柜替换交接说明

当前状态：两个新源模型已上传到仓库根目录。`scripts/build_wardrobe_model.py` 会在 CI 中把柜体与单扇门板组装成完整双开门 GLB；Godot 场景继续保留原有碰撞、交互和动画接口。生成模型尚需通过 Godot 导入与运行时回归验收。

## 衣柜相关文件与代码位置

### 1. 主逻辑
文件：`.github/workflows/main_world.gd`

- 常量：`WARDROBE_MODEL_PATH`、`WARDROBE_MODEL_SCALE`（文件顶部常量区）。
- 状态变量：`wardrobe_is_open`、左右门轴、动画 Tween、导入模型引用。
- 导入模型适配：`_setup_native_wardrobe_model()`、`_setup_imported_wardrobe_visual()`。
- GLB 几何/门板适配：`_find_wardrobe_meshes()`、`_wardrobe_*()`、`_fit_wardrobe_doors_to_carcass()`、`_replace_native_wardrobe_hinge()`。
- 临时占位柜：`_activate_animated_wardrobe_fallback()`、`_setup_animated_wardrobe_cabinet()`、`_add_wardrobe_box()`、`_move_wardrobe_component()`。
- 开合：`_set_wardrobe_visual_state()`、`_toggle_wardrobe_interaction()`、`_set_legacy_wardrobe_state()`。
- 交互反馈：`_show_wardrobe_panel()`。
- 音效配置：`ROOM_SFX_MAX_DURATION["wardrobe"]` 与 `ROOM_AUDIO_FILES["wardrobe"]`。

不要为了替换模型而删除整段交互、碰撞和动画状态代码。新模型接入后，优先替换导入适配部分。

### 2. 场景节点与占位网格
文件：`.github/workflows/main_world.tscn`

- `BedroomFurniture/Wardrobe`：衣柜 StaticBody3D、场景变换和永久碰撞。
- `BedroomFurniture/WardrobeInteraction`：射线交互 Area3D 与碰撞形状。
- `WardrobeDoorLeft`、`WardrobeDoorRight`、把手、门板装饰：临时占位门视觉。
- `WardrobeMesh`、`WardrobeCollisionShape`、`WardrobeUseShape` 等 SubResource：占位外形与碰撞资源。

新模型完成前保留这些节点作为占位。不要删除 `Wardrobe` 根节点或 `WardrobeInteraction`。

### 3. 门控制器
文件：`.github/workflows/WardrobeDoorController.gd`

这是旧模型的独立门控制器，可作为参考。它查找 `WardrobeLeftDoorPivot`、`WardrobeRightDoorPivot`，并提供 `set_both_open()`。若新 GLB 继续使用该控制器，需保持这些节点名与方法契约。

### 4. 回归测试
文件：`.github/workflows/tests/godot/imported_wardrobe_curtains_smoke.gd`

衣柜部分已改为两种路径：
- 新 GLB 存在时，继续验证导入模型、门轴、碰撞、闭合缝隙与开合动画。
- 新 GLB 不存在时，验证临时占位柜的交互和双门动画；窗户/窗帘测试仍继续执行。

### 5. 新模型生成流程

- 源柜体：`20261206155806_678e54e3.glb`。
- 单扇门板：`20261206160453_f8aaa67e.glb`。
- 生成脚本：`scripts/build_wardrobe_model.py`。
- 输出路径：`.github/workflows/assets/furniture/Operable_Double_Door_Wardrobe.glb`。
- 输出节点：`Wardrobe_Body`、`Door_Left_Pivot/Door_Left_Mesh`、`Door_Right_Pivot/Door_Right_Mesh`。
- 当前目标：柜体高 1.96 m、两扇门高 1.70 m、底部净空 60 mm、顶部净空约 200 mm；中心接缝和外侧边缘由实测 bounds 拟合。
- 不再使用旧模型专用的 `_close_wardrobe_body_center_join()` 固定顶点坐标修补。

### 6. 已移除的旧模型
旧文件：`.github/workflows/assets/furniture/Operable_Double_Door_Wardrobe.glb`

旧 GLB 已从 `release/3d-latest` 删除。不要再把旧模型恢复为默认模型。

## 新模型交付契约

建议新 GLB 至少满足：

1. 根节点为 Node3D，可整体缩放、定位。
2. 柜体主体独立命名为 `Wardrobe_Body`。
3. 左右门分别独立建模，命名为 `Door_Left_Mesh`、`Door_Right_Mesh`。
4. 左右门分别放在 `Door_Left_Pivot`、`Door_Right_Pivot` 节点下。当前适配器会根据门板 bounds 重新推导外侧铰链位置，因此源 pivot 可以先放在模型原点；门板几何必须完整、左右分明，不能把门板合并进柜体。若新模型直接把 pivot 放在真实铰链轴上，也要同步检查适配器，避免重复偏移。
5. 模型本地坐标保持 X=柜体宽度、Y=高度、Z=深度；底面尽量落在 Y=0。
6. 门板闭合时应贴合柜体正面，左右门中缝、上下边缘和外侧边缘不能留明显裂缝。
7. 门板与柜体应为可独立控制的网格；不要把整柜合并成单一不可拆网格。
8. 优先交付移动端优化版本，保留清晰 UV、材质和贴图；避免无意义高面数。

接入时需要重新测量模型 bounds，再设置缩放与门轴，不要沿用旧 GLB 的固定坐标修正或旧尺寸断言。旧 GLB 专用的中心拼缝顶点修正 `_close_wardrobe_body_center_join()` 不应直接套到新模型。柜体外形和门板比例以新模型实际视觉验收为准。
