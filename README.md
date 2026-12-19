# MEND

**只抹去你圈中的那一小块。** MEND 是一个极简的本地照片修补工具：选一张照片，直接用手指涂过不想保留的内容，LaMa 在你的 iPhone 上重绘这条轨迹覆盖的区域。不需要账号、云端服务或网络连接。

[![Build MEND IPA](https://github.com/TipcyTi/IPA-Photo-Editor/actions/workflows/build.yml/badge.svg)](https://github.com/TipcyTi/IPA-Photo-Editor/actions/workflows/build.yml)

> **安装包是未签名的。** 仓库与 CI 不包含任何证书或描述文件，免费 Apple ID 自签即可安装。请阅读[自签安装](#自签安装到-iphone)。

| 首页 · 浅色 | 首页 · 深色 |
|:---:|:---:|
| ![MEND 首页浅色模式](docs/screenshots/01-home-light.jpg) | ![MEND 首页深色模式](docs/screenshots/07-home-dark.jpg) |

## 功能

- **任意轨迹就是蒙版。** 没有矩形、圆形或预设修复区域。每段从落笔到抬笔的轨迹都被栅格化为带圆头的连续笔刷覆盖；粗细可调，可连续叠加多笔。
- **真正的设备端 LaMa。** 开源 LaMa 模型以 Core ML 格式随 IPA 编译、随应用分发。推理只在本机，照片不会上传。
- **只改涂抹范围。** 在笔迹包围盒周围取带上下文的方形窗口交给模型；输出缩回原坐标后，仅按实际笔迹覆盖率合成。未被笔迹覆盖的像素保持逐字节不变。
- **完整编辑流程。** 相册选图、换图、自由涂抹、修补、撤销/重做、原图/结果切换、无损 PNG 存入相册。
- **黑白灰、无多余提示。** 应用界面只使用 R=G=B 的中性颜色；图标、排版和控件直接表达功能。照片内容本身不被去色。所有界面色随系统浅色/深色模式即时切换。
- **离线可用。** 生产源码中没有网络客户端、远程 URL 或网络能力。没有登录、广告、分析 SDK、订阅或远程模型下载。首次运行也不需要下载权重。

## 界面

应用只有两个主要状态：一张可点击的选择照片卡片，以及编辑器。编辑器上方保留图片、原图/结果对比和换图入口；下方是笔刷大小、撤销、重做、修补和保存。关闭有未保存内容时会询问一次，保存权限和真正的错误才使用系统对话框。没有教程弹窗、引导蒙层、营销横幅或多余通知。

以下截图由 XCUITest 在真实 App 中自动截取（iPhone 16 Pro / iOS 18.5 Simulator）。浅色与深色通过切换 Simulator 的系统外观获得，不是后期换色。演示照片只用于测试，见[测试素材说明](Tests/MendUITests/Fixtures/README.md)。

| 手指涂抹的轨迹 | 本机 LaMa 重绘结果 |
|:---:|:---:|
| ![自由涂抹两笔和局部补充后的蒙版](docs/screenshots/03-freehand-mask-light.jpg) | ![只修补涂抹区域后的照片](docs/screenshots/04-result-light.jpg) |

| 编辑界面 · 深色 | 修补结果 · 深色 |
|:---:|:---:|
| ![MEND 深色编辑界面](docs/screenshots/08-editor-dark.jpg) | ![MEND 深色模式下的修补结果](docs/screenshots/10-result-dark.jpg) |

## 模型与许可

| 项目 | 详情 |
|---|---|
| 原始研究 | [LaMa: Resolution-robust Large Mask Inpainting with Fourier Convolutions](https://arxiv.org/abs/2109.07161)，Samsung AI 研究团队 |
| 原始仓库 | [advimman/lama](https://github.com/advimman/lama)，Apache License 2.0 |
| Core ML 转换与上游模型卡 | [mlboydaisuke/LaMa-CoreML](https://huggingface.co/mlboydaisuke/LaMa-CoreML)，固定修订 `5ed76e3799ab4cad31381750d29880c267477e18`；模型元数据与上游模型卡把转换归功于 john-rocky（Daisuke Majima） |
| 本项目在 GitHub 下载的源 | [VaderChen/LaMa-CoreML 的 GitHub Release 备份](https://github.com/VaderChen/LaMa-CoreML/releases/tag/lama-5ed76e3)，标签 `lama-5ed76e3`，归档 `LaMa.mlpackage.zip` |
| 许可 | Apache-2.0；完整许可、上游模型卡和校验值（`LaMa-Apache-2.0.txt`、`LaMa-Model-Card.md`、`LaMa-SHA256SUMS.txt`）随应用打包在 `.app` 根目录 |
| Core ML 接口 | MLProgram，规范版本 6；`image`（RGB 800×800）、`mask`（Grayscale 800×800）→ `output`（RGB 800×800） |
| 最低系统 | iOS / iPadOS 17.0（这是该 Core ML 包的要求）；本应用成品为 iPhone arm64 |
| 计算单元 | `.all`，与转换后验证过的配置一致 |

需要说清楚来源边界：**LaMa 的原始研究和模型来自 Samsung AI，Apple Core ML 格式是社区完成的转换，并不是三星官方发布的 Core ML 包。** 本项目没有改权重；下载的是保留原始文件的 GitHub Release 备份，并在构建前同时核验归档、模型描述、权重文件的大小与 SHA-256。第三方备份仓库不是上游官方镜像，许可证与完整来源保存在应用和仓库中。

固定下载地址与三个文件的 SHA-256 记录在 [`models.lock.json`](models.lock.json)：

- 归档 SHA-256：`a9770746e299a643aa754cde9985ddbcb2be02593a48d092481c7ec33d963b90`
- `model.mlmodel` SHA-256：`06a100ef99e0fd16326a3a8c4a687d13f7b26f544ea906a75338932d8554f953`
- `weight.bin` SHA-256：`d0541f6044a94cd4982bfdac074fc1ccfe11d8f1f590c299d6b5071b501fc184`

## 实现细节

### 从照片到局部蒙版

1. ImageIO 按 EXIF 方向解码并转为 sRGB。为给约 600 MB 峰值的模型留出内存，工作图最长边限制为 3072 像素；较大照片在进入编辑器前高质量缩小，未涂抹的输出区域仍是该工作图的逐字节原样。
2. 拖动产生归一化到照片坐标的路径点，并记录相对于照片宽度的笔刷直径。UI 预览和真实蒙版共用同一份路径与宽度，不会出现“看到的笔迹”和“实际重绘区域”不一致。
3. `MaskRasterizer` 把每个相邻路径点间扫过的圆盘并集写为 8 位覆盖率；单次点击是一个圆形落点，连续涂抹是被圆角连接的多段轨迹。边界用解析覆盖率做约一像素的抗锯齿，不做膨胀或大面积羽化。
4. `CropRegion` 围绕真实蒙版包围盒选取带上下文的方形窗口。只要笔迹能放进短边，窗口就留在图内并尽量使用完整短边；极宽/极高的笔迹使用边缘像素扩展的虚拟方形，而不是把照片非等比压扁。
5. 800×800 RGB 输入与单通道灰度蒙版分别写入 `32BGRA` 和 `OneComponent8` 像素缓冲区；白色（255）表示需要合成的位置。LaMa 的预测结果为 800×800 RGB。
6. 合成时将预测双线性缩回工作图坐标，只访问覆盖率非零的像素，以笔迹覆盖率作为 alpha 与原图混合。覆盖率是 0 的像素甚至不参与写回。

### 撤销、重做与保存

每次修补保存的是 **800×800 预测块 + 窗口 + 原始笔迹**，不是又一张数千万像素的照片。撤销/重做从原始工作图按顺序重放这些小块，因而可以保留多步历史而不线性增加内存。撤销正在编辑的蒙版时先移除最后一笔，再往前才回退已完成修补；撤销后重新修补会丢弃旧的重做分支。

保存使用 ImageIO 编码无损 PNG，再经 PhotoKit 的仅添加权限写入照片图库。保存成功只把保存图标变为勾，不弹出成功提示。未修补时保存按钮不可用；已保存后继续编辑会重新变为可保存状态。

### 离线边界

- `LaMa.mlpackage` 在 CI 由 Xcode 编译成 `Mend.app/LaMa.mlmodelc` 并放进 IPA，不由应用运行时下载。
- `Mend/Sources` 不导入 `Network`，不使用 `URLSession`、`WKWebView`、远程地址或任何服务器 API；`Scripts/check_offline.sh` 在每次 CI 中检查。
- `PrivacyInfo.xcprivacy` 声明不追踪、不收集数据。应用不声明网络、推送、iCloud 或关联域名能力。
- 从相册取图由系统 `PhotosPicker` 完成；只有尚未下载到本机的 iCloud 照片可能由系统先取回原件。修补、撤销、对比和保存本身都不依赖网络。保存需要照片图库“添加”权限，这由 iOS 管理。
- 已通过模拟器对随包 Core ML 模型执行真实推理，并验证涂抹外像素完全不变；真实 iPhone 的安装仍需你用自己的 Apple ID 自签。

## 由 GitHub Actions 构建

工作流：[`Build MEND IPA`](.github/workflows/build.yml)。在公开仓库使用 GitHub 提供的免费 `macos-15` Runner，不提交机器、不上传签名资产、不配置证书或描述文件。

工作流可以手动触发，也会在推送 `v*` 标签时运行并创建/更新 GitHub Release：

```bash
gh workflow run build.yml --ref main
gh run watch
# 发版：先有通过验证的 main，再打标签
git tag v1.0.0
git push origin v1.0.0
```

步骤如下：

1. 检出源码并报告 Xcode、Swift、Simulator 运行时。
2. 从固定 GitHub Release 下载 LaMa Core ML 备份包，核验归档/模型/权重 SHA-256。
3. 安装 XcodeGen、生成工程。
4. 静态检查生产源码的离线边界。
5. 在可用 iPhone Simulator 上运行单元测试和**真实 LaMa 推理集成测试**。
6. 用 `xcodebuild` 以 `Release`、`generic/platform=iOS`、`CODE_SIGNING_ALLOWED=NO` 构建，移除/禁止所有签名身份与团队，生成 arm64 的 `Mend.app`。
7. 用 `ditto` 和 `zip` 组装 `Payload/Mend.app` 为 `dist/Mend-unsigned.ipa`，检查没有 `_CodeSignature`、`embedded.mobileprovision`、证书或网络能力，确认模型、许可与隐私清单均已在包内。
8. 上传 IPA、SHA-256 和验证报告为 Actions Artifact；标签构建另把这些文件附到 GitHub Release。

`GITHUB_TOKEN` 仅由 Actions 自动签发并用于给标签构建上传 Release 资产；它不在仓库中。应用构建本身不读取任何密钥。

### 本地复现（macOS）

需要 Xcode 16.4 或更新、Python 3、XcodeGen。

```bash
bash Scripts/fetch_model.sh
xcodegen generate
bash Scripts/check_offline.sh
bash Scripts/run_simulator_tests.sh
bash Scripts/build_ipa.sh
# 产物：dist/Mend-unsigned.ipa；校验：dist/SHA256SUMS
```

## 自签安装到 iPhone

**未签名 IPA 不能仅凭文件本身直接装到未越狱 iPhone。** “无需签名及证书”指的是仓库构建不需要它们；Apple 的 iOS 仍要求最终在设备上运行的 App 有一份由某个 Apple 开发者身份签发的签名。使用自己的免费 Apple ID 在本机完成这一步，不需要把账号或密码交给本仓库。

### Sideloadly（Windows / macOS）

1. 在 iPhone 上打开 **设置 → 隐私与安全性 → 开发者模式**（iOS 16 及以上），打开并重启。用数据线连接电脑并在 iPhone 上信任这台电脑。
2. 从 [Sideloadly 官网](https://sideloadly.io/) 安装桌面端；这里只把它当作自签工具，不从本仓库提供第三方二进制。
3. 把发布页或 Actions Artifact 下载到的 `Mend-unsigned.ipa` 拖入 Sideloadly，选择连接到电脑的 iPhone，输入**你自己的 Apple ID**。免费 Apple ID 生成的个人团队即可；若工具提示 Bundle ID 冲突，用工具的可选 Bundle ID 字段改成你自己的唯一反向域名，无需改动源码。
4. 开始签名并安装，按工具提示完成 Apple 的双重验证。自签工具会把临时描述文件和开发签名注入一份本地副本；原始 IPA 不被修改。
5. 首次启动若提示不受信任，打开 **设置 → 通用 → VPN 与设备管理**，在“开发者 App”下信任你的 Apple ID 对应条目，再打开 MEND。
6. 第一次点保存时允许 MEND 添加照片。随后可开飞行模式并关闭无线局域网/蜂窝网络，重新修补并保存以确认离线使用。
7. 免费个人团队的签名通常 **7 天后失效**；到期前把同一 IPA 用同一 Apple ID 重签，或在 Sideloadly 中启用自动刷新。付费开发者账号有效期更长，但不是必须的。重签可能覆盖或保留应用数据，取决于工具设置。

[AltStore Classic](https://altstore.io/) 也可安装 IPA，需要在其桌面端 AltServer 的同一网络/数据线下刷新；原理同样是个人团队自签。任何自签工具都可能是闭源/第三方软件，请只从你信任的官方渠道获取并输入凭据。本项目不会索取你的 Apple ID。

## 验证记录

2026-12-19 的最终验证在 GitHub 提供的 `macos-15` Runner 上完成：发布标签 `v1.0.0`、提交 `46885d4d` 的 [Actions run 50504835793](https://github.com/TipcyTi/IPA-Photo-Editor/actions/runs/50504835793) 全部步骤成功。环境为 Xcode 16.4（16F6）、Swift 6.1.2、iPhone 16 Pro / iOS 18.5 Simulator；[v1.0.0 Release](https://github.com/TipcyTi/IPA-Photo-Editor/releases/tag/v1.0.0) 由该工作流自动发布。

- **22 个单元与集成测试全部通过。** 覆盖笔迹几何、归一化坐标方向、方形上下文裁切、BGRA/单通道像素缓冲、只写回涂抹像素、抗锯齿 alpha、无损 PNG 往返、历史分支与重放。
- **真实 Core ML 推理通过。** `LaMa.mlmodelc` 从测试宿主 App 的包内加载，800×800 输出有效；本次 CI 模拟器上推理约 **19.90 秒**。1807 个完全覆盖像素中 1782 个被模型改写，蒙版外像素逐字节等于原图。
- **真实 App 的浅色与深色 UI 流程均通过。** 两个端到端 XCUITest 分别用时 48.53 秒和 45.99 秒。脚本用 `simctl ui … appearance` 切换 Simulator 的真实系统外观；App 随后启动，注入测试照片，多次自由拖动，点“修补”，等待真模型完成，切换原图/结果，再点保存并处理系统相册权限。截图见[界面](#界面)。
- **最终包验证通过。** `Mend-unsigned.ipa` 为 arm64、196,663,909 字节；内含编译后的 `LaMa.mlmodelc`（约 207 MiB）、Apache-2.0 许可、隐私清单；`codesign` 确认**没有代码签名**，无描述文件、无证书。SHA-256：`e9ff33df41907de5341badf56f1bfa621c1f046b27f2acc85a8f1b523dbbd9ab`。

构建日志、实际截图和最终发版记录见 [GitHub Actions](https://github.com/TipcyTi/IPA-Photo-Editor/actions) 与 [Releases](https://github.com/TipcyTi/IPA-Photo-Editor/releases)。验证环境是官方托管 macOS Runner 上的 iPhone 模拟器；没有物理 iPhone 可用于本次真机安装测试，因此这里不把它描述为已做真机测试。

## 目录

```text
Mend/Sources/Model/      图像、笔迹、蒙版、裁切、推理、历史、保存
Mend/Sources/Views/      首页、编辑器、照片画布、SwiftUI 生命周期
Mend/Sources/Design/     黑白灰主题、蒙版预览、工具控件
Mend/Resources/          灰度 App 图标、启动色、隐私清单、第三方许可
Tests/MendTests/         蒙版/裁切/像素缓冲/合成/历史/真实模型推理
Tests/MendUITests/       真实 App 的浅深色、涂抹、修补、对比、保存流程
Scripts/                 模型取回核验、离线审计、模拟器测试、无签名打包
models.lock.json         模型来源、修订、接口与哈希锁定
project.yml              XcodeGen 工程定义（工程文件由 CI 生成，不入库）
```

## 许可

应用源码采用 [MIT License](LICENSE)。LaMa 原始研究与模型权重采用 Apache License 2.0；对应许可与署名在 [`Mend/Resources/Licenses`](Mend/Resources/Licenses) 并随 IPA 一起分发。界面测试照片只存在于测试目标，不进入 IPA，来源见 [`Tests/MendUITests/Fixtures/README.md`](Tests/MendUITests/Fixtures/README.md)。
