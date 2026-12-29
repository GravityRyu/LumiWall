# LumiWall

FreeBSD 上的 KDE Plasma 6 原生视频壁纸。选择本地 MP4，静音循环播放。插件由 Plasma 加载，无需启动独立播放器。

[下载 FreeBSD 15 amd64 安装包](https://github.com/GravityRyu/LumiWall/releases/download/v0.1.0/plasma6-lumiwall-0.1.0.pkg) · [版本说明与校验文件](https://github.com/GravityRyu/LumiWall/releases/tag/v0.1.0) · [BSD 2-Clause 许可](LICENSE)

![KDE 壁纸设置中的 LumiWall，展示两段测试视频和暂停选项](docs/LumiWall-KDE.png)

## 使用

右键桌面，打开「桌面和壁纸」或在系统设置中搜索「壁纸」。在「壁纸类型」中选择 **LumiWall · 视频壁纸**，点「添加 MP4…」或将文件拖入列表。点击缩略图选择视频，然后点「应用」。

- 可以多选导入。星号用来收藏，× 仅从列表移除。插件只记录文件地址，移动源文件后请重新导入。
- 等比裁剪会填满屏幕。完整显示保留画面边缘，比例不符时会留黑边。拉伸铺满可能改变比例。
- 全屏、最大化、锁屏暂停可分别关闭。暂停约 30 秒后销毁播放器，尽量保留一张静帧。恢复时尝试跳转到原进度。
- 每个屏幕独立配置。全屏判断依赖 Plasma 窗口标记，部分无边框游戏可能需要同时勾选最大化暂停。

## 安装与构建

随附本地包适用于 FreeBSD 15 amd64。目标机应已安装 Plasma 6 与 qt6-multimedia。用 root 运行 `pkg add ./plasma6-lumiwall-0.1.0.pkg`。如果设置窗口已经打开，关闭后重新打开。

从源码构建时，在匹配的 FreeBSD 桌面上以普通用户进入本目录，运行 `sh build-pkg.sh`。生成的包位于 `dist/`。依赖版本来自本机 pkg 数据库。使用 Qt 6.9 或更高版本提供的 KeepLastFrame，验证环境为 Plasma 6.7.5 与 Qt 6.11.2。

## 硬件解码

Qt 的默认后端因系统而异。测试机默认使用 GStreamer，切换到 FFmpeg 后，H.264 视频启用了 VAAPI。MP4 是封装格式，具体编码能否硬解还取决于驱动和 Qt 构建。

如需为当前用户的 Plasma 桌面选择 FFmpeg，以普通用户运行 `lumiwall-backend enable`，下次登录生效。该命令复制系统的 plasmashell 自启动项到用户配置目录，并为启动命令添加 QT_MEDIA_BACKEND=ffmpeg。这个选择会影响同一个 plasmashell 进程中的其他多媒体组件。已有用户覆盖时工具会拒绝替换。它不会修改系统自启动项。

运行 `lumiwall-backend disable` 后重新登录即可恢复默认后端。若升级 Plasma 后系统自启动项有变化，可以先停用再重新启用。手动编辑过的覆盖文件会保留。

## 卸载

先切回普通图片壁纸并应用。若启用过 FFmpeg 启动配置，以原桌面用户执行 `lumiwall-backend disable`，再由 root 执行 `pkg delete plasma6-lumiwall`。

## 验证

在 FreeBSD 15.1 的隔离 KWin Wayland 会话中验证了安装包、KDE 壁纸设置、缩略图、收藏、移除、三种画面模式、H.264 循环、错误恢复、长暂停卸载和恢复。2560×1440、30 fps 的 H.264 测试片在 130% 缩放的虚拟输出上使用了 VAAPI。

锁屏测试使用独立 D-Bus 模拟服务。多屏筛选使用了额外的模拟屏幕坐标。未对真实锁屏、物理双屏、Wine 游戏或整机重新登录进行验证，也没有逐帧证明所有片源都能无黑帧循环。qmllint 会对运行时加载的对象和 Plasma 提供的屏幕属性报告静态类型警告。

测试文件放在 tests/ 下。复测时将它们复制到临时工作目录，与 package/ 并列。准备 test.mp4（2 秒横向彩条）和 test2.mp4（1 秒竖向彩条）。用 qml6 分别加载 GalleryTest.qml、PlaybackTest.qml、LifecycleTest.qml。PauseTest.qml 需要有 Plasma 窗口管理协议权限的独立 Wayland 测试环境。LockTest.qml 配套 mock-lock.cpp，只应在隔离的 D-Bus 会话中运行。测试工具不会装入插件。
