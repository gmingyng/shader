# 海岸光影实验室

从调色开始可以只改一个方法。打开 `shaders/core/color/tonemap.slang`，保留 `BaselineReinhard.map` 作为对照，在 `CustomFilmic.map` 修改高光肩部曲线。从工作区根目录运行下面的命令，打开 `preview-lab/outputs/preview_color.png`。两侧各有一条相同的 −4 到 +6 EV 灰阶，下方色卡从低饱和度连续过渡到高饱和度。

```powershell
.\preview-lab\.venv\Scripts\python.exe preview-lab/render_preview.py --scene color
```

Linux 和 macOS 对应的解释器为 `preview-lab/.venv/bin/python`。共享算法的改动在下次出图时直接编译。

## 插槽契约

所有颜色输入均为线性 RGB 辐射值，允许大于 1。色调映射输出显示线性 RGB，随后统一做精确分段 sRGB 编码。方向使用单位向量，距离单位为米。以下参考路径相对于同级的 `references/Eclipse-Shader/shaders/`。

| 切片与位置（`shaders/core/` 下） | 输入和返回值 | 从哪里阅读 Eclipse | 用哪张图判断 |
| --- | --- | --- | --- |
| 曝光、暗角、局部泛光 · `color/post_filter.slang` 的 `CustomPost.apply` | `PostContext` 给出原始 HDR、四邻域超过 1 的平均亮部、归一化 UV、曝光档。返回线性 HDR。Baseline 乘以 2 的 EV 次方。 | `dimensions/composite11.fsh` 中的曝光与 bloom 合成 | `color` 左右亮部过渡。用 `--ev 2` 将曝光提高两档。 |
| 色调曲线 · `color/tonemap.slang` 的 `CustomFilmic.map` | 输入滤镜输出的 HDR，返回 [0,1] RGB。菜单 `toneMode` 的 0、1、2 分别为 Reinhard、Custom、LinearClamp。 | `lib/color_transforms.glsl` 中按名称查找各条曲线 | `color` 的灰阶肩部与彩条。右侧默认带一条可替换的白点曲线。 |
| 天空、日食 · `atmosphere/sky_model.slang` 的 `CustomSky.radiance` | `SkyContext` 给出从眼睛向外的世界方向、日月方向、秒数和两颗天体的角半径。返回线性天空辐射。 | `lib/sky_gradient.glsl`、`lib/ROBOBO_sky.glsl` 中的日月夹角 | `sky` 四联图。默认 Custom 委托给 Baseline。改天空同时会改变水面倒影与雾的入射光。 |
| 大气透视 · `atmosphere/aerial_fog.slang` 的 `CustomFog.apply` | `FogContext` 给出表面辐射、空气散射颜色、眼睛相对位置、每米密度。返回混雾后的 HDR。Baseline 透射率为 exp(−密度 × 距离)。 | `lib/overworld_fog.glsl` | `sky` 中远山层次。初始 Custom 委托给指数雾。 |
| 波纹、吸收、倒影 · `water/water_surface.slang` 的 `CustomWater.normal` 和 `radiance` | `WaterContext` 给出表面 `posPWS`、几何法线、从表面指向眼睛的 `viewDirWS`、米制光程、折射背景 HDR 和天空参数。前者返回世界单位法线，后者返回水面 HDR。 | `lib/waterBump.glsl`、`dimensions/all_translucent.fsh` | `water` 中浅滩台阶、深水颜色与掠射倒影。Baseline 使用几何法线，Custom 附带可替换的波形斜率。 |

水面先求一次法线，把同一条法线交给折射采样和菲涅尔反射。调算法时保留接口方法及参数名即可。游戏折射读取可见的屏幕背景，离线场景沿折射射线与台阶求交，两端共用吸收、法线与天空反射算法。离线图用于比对算法输出，屏幕边缘与遮挡处的游戏采样需要在宿主中观察。

## 离线运行与新机器安装

新机器在工作区根目录创建本地虚拟环境。迁移工程后重新创建该环境。Windows PowerShell 可直接指定解释器，无需执行激活脚本。

```powershell
python -m venv preview-lab/.venv
.\preview-lab\.venv\Scripts\python.exe -m pip install -r preview-lab/requirements.txt
.\preview-lab\.venv\Scripts\python.exe preview-lab/render_preview.py --scene all
.\preview-lab\.venv\Scripts\python.exe preview-lab/verify_pack.py
```

```sh
python3 -m venv preview-lab/.venv
preview-lab/.venv/bin/python -m pip install -r preview-lab/requirements.txt
preview-lab/.venv/bin/python preview-lab/render_preview.py --scene all
preview-lab/.venv/bin/python preview-lab/verify_pack.py
```

`render_preview.py` 枚举宿主后端适配器，按硬件厂商、名称和后端排序，过滤已知虚拟或软件驱动，并按设备 LUID 创建设备。日志打印实际后端和 GPU。Windows 优先 Vulkan，同时支持 D3D12。Linux 使用 Vulkan，macOS 优先 Metal。各系统需要驱动和 SlangPy 支持相应的图形后端。

| 模式 | 图中可检查的信号 |
| --- | --- |
| `--scene color` | 相同的场景输入，两套后处理结果。用 `--mask 0 --tone 1` 单独比较色调映射。 |
| `--scene sky` | 正午、日落、日全食、深夜使用同一镜头。传入 `--moon-offset 0.035` 将日食改为偏食。 |
| `--scene water` | 两侧保持相同曝光与色调曲线。改 `--time` 可观察波纹对折射和反射的影响。 |
| `--scene debug` | 左上为 HDR 热力图，右上为 1 米坐标网格，左下用红色表示线性距离、绿色表示水中光程，右下三个注入块依次为 NaN、负值、正无穷。脚本会回读实际 GPU 像素校验报警色。 |

`--split` 的范围为 0 到 1，表示 Baseline 占画面的比例。命令行 `--mask` 是右侧开关之和，后处理为 1、天空为 2、雾为 4、水面为 8，默认 15。`--tone` 单独选择曲线。四张图片都是 1920 × 1080。Python 负责编排、标注与 PNG 编码，几何、双深度、照明、折射、调色和诊断均在 GPU 上执行。

## 游戏管线与 A/B 分屏

根目录的 `pack.ts` 和 `pipeline/options.ts` 是开发入口。修改 TypeScript 后，在光影包目录运行 `npm ci` 与 `npm run build`。Windows PowerShell 如限制 npm 脚本，可使用 `npm.cmd ci` 和 `npm.cmd run build`。构建从参考区读取官方声明，生成自包含的 `shaders/pack.js` 和 `shaders/options.js`。用于游戏的包以 `shaders/` 为顶层，只需打包该目录。

| 时机 | 读取 | 写入 |
| --- | --- | --- |
| 不透明、裁切、实体、手持、粒子 | 宿主顶点、材质与光照贴图 | 画布 A 线性 HDR；宿主执行深度测试与写入 |
| `PRE_TRANSLUCENT` | A、原生 `solidDepthTex` | B。背景像素生成天空，表面像素混雾。之后 B 复制到 A，保留无水区域。 |
| 半透明 | 冻结的 B、底面深度、本片元的 `SV_Position.z` | A。水标签走折射与吸收，其余透明物体走带雾的材质混合。 |
| `POST_RENDER` | A 和相邻亮部 | B。RGB 存显示编码，A 通道保存滤镜数值健康标志。 |
| 最终组合 | A 原始 HDR、B 显示颜色和健康标志、宿主的两张最终深度 | 屏幕。根据 debugMode 输出正常画面或探针。 |

两张画布均为 RGBA16F。写水面时当前片元深度就是即将参与深度测试的水面深度。用投影逆矩阵分别重建底面、水面的视图位置，两个眼距相减得到米制光程。最终探针才读取已完成的 `mainDepthTex`。游戏的深度差也会包含写入主深度的其他半透明物体。离线测试台只在真实水面交点记录水深。

`bridge/spaces.slang` 集中处理 OpenGL 纹理深度 [0,1] 到 NDC [−1,1] 的转换以及矩阵运算。`posVS` 为眼空间坐标，`posPWS` 以眼睛为原点并沿世界轴，`dirWS` 为世界单位方向。网格探针在原地转头时附着于几何，移动眼睛则会改变相对坐标。游戏设置中的 `splitX`、各 Custom 开关、曝光和 `debugMode` 通过每帧更新的 32 字节缓冲传递；探针 0 到 4 依次为正常、HDR、双深度、网格、异常值。采样时限制左右边界，以免折射与邻域高光串到对照组。

## 版本和验收记录

光影包和 preview-lab 共用根仓库。首次克隆使用 git clone --recurse-submodules，更新使用 git pull --recurse-submodules。首次克隆后按上文重建虚拟环境，并在开发机重新设置参考文件的只读属性。

| 源码 | 本次锁定的提交 |
| --- | --- |
| 官方 Aperture 示例的 `slang` 分支 | `0e4816dce559ac7d6f00092fab190eae1178e2af` |
| Eclipse-Shader 的 `Unstable` 分支 | `e89e6c6eda248ae946480bd131db1b2a0a0f5c9e` |

两个浅克隆在工程外的 `references/`。Windows 已递归设置并检查只读属性；该属性可由文件所有者清除。Unix 系统对应命令为 `chmod -R a-w references`。TS 类型与阶段签名取自官方示例。示例只演示了部分宿主字段，双深度重建、日月视图方向和材质标签另与同代 Slang 光影包核对。[官方示例](https://github.com/IrisShaders/Aperture-Example-Pack/tree/0e4816dce559ac7d6f00092fab190eae1178e2af) · [Arc-3 API 使用位置](https://github.com/Null-MC/Arc-3/tree/2cfd84a1db3c340b412f3f89e04631e72c9827da/shaders)

本次在 Windows 物理 GPU 的 Vulkan 后端完成四组离线渲染。八个核心模块通过实际编译及零引擎依赖扫描。五个游戏 Pass 的七个入口另以临时接口替身做了 Slang 编译链接检查。官方示例没有随包导出内置 `aperture` 模块，真实宿主的资源绑定、设置交互和进游戏画面仍待匹配版本的运行时验证。取得真实导出模块后，可在同一虚拟环境执行 `python verify_pack.py --aperture-dir <模块所在目录>` 复查链接；验证脚本会打印实际使用的模块路径。
