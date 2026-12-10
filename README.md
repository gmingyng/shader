# Slang 海岸光影实验室

Minecraft 光影包和离线 GPU 实验室共用一套 Slang 算法。修改调色、天空或水面的实现后，可直接渲染 PNG 对比效果。

## 克隆与更新

```sh
git clone --recurse-submodules git@github.com:gmingyng/shader.git
cd shader
```

已有工作副本可用 `git submodule update --init --recursive` 补齐参考源码。后续更新运行 `git pull --recurse-submodules`。

## 离线出图

需要 Python 和支持 Vulkan、D3D12 或 Metal 的硬件 GPU。在仓库根目录执行以下 Windows PowerShell 命令：

```powershell
python -m venv preview-lab/.venv
.\preview-lab\.venv\Scripts\python.exe -m pip install -r preview-lab/requirements.txt
.\preview-lab\.venv\Scripts\python.exe preview-lab/render_preview.py --scene all
```

Linux 和 macOS 用 `python3` 创建环境，后两条命令的解释器替换为 `preview-lab/.venv/bin/python`。四张 1920×1080 图片保存在 [preview-lab/outputs](preview-lab/outputs/)。

| 单独出图 | 检查内容 |
| --- | --- |
| `--scene color` | 比较左右两侧调色曲线对 HDR 高光、曝光灰阶和彩条的影响 |
| `--scene sky` | 比较同一镜头的正午、日落、日全食与深夜 |
| `--scene water` | 观察浅滩至深水的颜色吸收、折射与天空倒影 |
| `--scene debug` | 检查 HDR 超亮区、米制网格、双深度与异常值报警 |

## 从哪里改

[光影包](my-slang-pack/) 依次处理不透明 HDR、天空与雾、水面、后处理和诊断输出。首次练习可修改 [tonemap.slang](my-slang-pack/shaders/core/color/tonemap.slang) 中的 `CustomFilmic.map`，再运行 `--scene color`。左侧保留基线，右侧显示所选实现。

[预览实验室](preview-lab/) 直接编译光影包里的核心算法。[参考区](references/) 通过两个 Git 子模块锁定 Aperture 示例和 Eclipse 源码。各插槽的输入输出、参考文件和游戏内设置见[填槽手册](my-slang-pack/SKELETON_GUIDE.md)。

## 游戏部署

将 `my-slang-pack/shaders/` 打成 ZIP，确保包内路径为 `shaders/pack.js`，再将 ZIP 放入匹配版本 Aperture 游戏实例的 `shaderpacks/`。仓库已有构建好的 JS。修改 TypeScript 后，在 `my-slang-pack/` 依次运行 `npm ci` 和 `npm run build` 重建入口。

离线预览已在 RTX 4060 Laptop GPU 的 Vulkan 后端验证。五个游戏 Pass 已通过接口替身的编译链接检查，真实 Aperture 宿主加载与游戏内画面仍待验证。
