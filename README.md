<p align="center"><img src="Resources/HUAN.png" width="128" alt="HUAN 图标"></p>
<h1 align="center">HUAN</h1>
<p align="center">在线视频下载工具 · macOS 14+ · Apple Silicon</p>
<p align="center">
  <a href="https://github.com/leonjianghao1900/HUAN/releases/download/v2.1/HUAN-2.1.dmg"><img src="https://img.shields.io/badge/下载%20HUAN%20v2.1-DMG-7044BA?style=for-the-badge&amp;logo=apple&amp;logoColor=white" alt="下载 HUAN v2.1 独立版 DMG" height="40"></a>
</p>
<p align="center">
  <a href="https://github.com/leonjianghao1900/HUAN/releases/download/v2.1/HUAN-2.1.dmg"><strong>直接下载 DMG（约 102 MB）</strong></a> · <a href="https://github.com/leonjianghao1900/HUAN/releases/latest">最新版本与校验值</a>
</p>

## 安装

适用于搭载 **Apple 芯片**、运行 **macOS 14 或更高版本** 的 Mac。独立版已内置所需组件，无需安装 Homebrew 或 Python。

1. 点击上方按钮，下载并双击打开 `HUAN-2.1.dmg`。
2. 将 **HUAN** 拖到 **Applications（应用程序）** 文件夹。复制完成后，推出磁盘映像。
3. 从「应用程序」打开 **HUAN**，粘贴视频链接，选择下载规格并点击「加入下载队列」。

> [!NOTE]
> v2.1 使用本机临时签名，未经 Apple 公证。macOS 可能会阻止首次打开。请先核对[发布页上的 SHA-256 校验值](https://github.com/leonjianghao1900/HUAN/releases/tag/v2.1)，确认文件来源可信后再决定是否继续。

## 关于 HUAN

HUAN 是用 SwiftUI 和 AppKit 编写的 Mac 应用。粘贴单个视频的播放页链接或媒体直链，选择清晰度、音轨和保存目录，再加入下载队列。应用名取自《山海经》里一目三尾、能作百声的神兽「讙」。

## 功能

- **四种模式**　完整视频、仅音频、仅画面、音视频分开保存。可用模式取决于源站提供的轨道。只有合并视频时，可以先下载原文件再提取音频。
- **规格选择**　显示可用的分辨率、帧率、编码、音频码率和预计大小。大小标注「约」时为估算值。
- **任务管理**　最多同时下载 3 个任务，支持暂停、继续、重试和查看历史。断点续传取决于下载源。
- **进度显示**　按选中轨道累计下载量，显示实时速度、进度和预计剩余时间。
- **独立运行**　内置 yt-dlp、Deno、FFmpeg 和 FFprobe。按 ⌘U 检查组件更新，应用菜单可恢复内置版本。

支持范围参见 [yt-dlp 站点列表](https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md)。部分页面需要登录或存在地区限制。当前按单条链接解析，不支持批量下载整个播放列表。请只下载有权保存的内容。

## 从源码构建

在 Apple 芯片 Mac 上安装 Xcode Command Line Tools，确保可以使用 Git、Swift 编译器和 macOS SDK。首次构建需要访问 GitHub Releases。

```sh
git clone https://github.com/leonjianghao1900/HUAN.git
cd HUAN
./scripts/build.sh test
./scripts/build.sh
open .build/HUAN.app
```

生成 DMG 时运行 `./scripts/build.sh dmg`，输出为 `.build/HUAN.dmg`。脚本使用本机临时签名，不包含 Apple 开发者签名或公证。

构建脚本按固定版本下载工具，核对 SHA-256 后打包。下载缓存保存在 `.build/cache/`。首次启动独立版 yt-dlp 可能需要一些时间。第三方组件的来源、许可和构建信息见 [Notices](Resources/Notices/Sources.txt)。

## 数据与更新

任务链接、标题、保存路径和历史记录保存在本机的 `~/Library/Application Support/Shiliu/tasks.json`。为了兼容旧版拾流，HUAN 保留原有目录和应用标识。下载文件默认保存在「下载」文件夹。移除历史记录会保留已下载的文件。

解析和下载时，yt-dlp 会访问链接对应的网站及相关媒体服务。手动检查更新时，应用会访问 GitHub Releases。组件更新保存在同一应用数据目录下的 `Components/`。主程序升级需要重新构建或安装新版应用。
