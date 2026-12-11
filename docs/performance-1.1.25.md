# 地图与模型加载排查（1.1.25）

在 Medium_Phone_API_37.0、720×1600 / density 280 上用 Flutter profile 模式运行 integration_test/loading_performance_test.dart。测试只解码模型、显示公共坐标地图，不登录、不请求车辆数据、不发送车控。

## 发现与修改

- 驾驶舱、座椅、门窗、底盘为本地 WebP。单次 precache 的普通缓存可能在内存压力下失效。改为根 App 提前解码并为四个共享 ImageProvider 保留监听；总解码内存约 18MB，dispose 时释放。ImageInfo 的临时引用及时 dispose。
- 地图已经使用固定浅色样式，但 SDK ready 和主题变化又重复 setMapStyle。去掉这条重复刷新路径。
- 删除额外后台预热 WebView，避免与首页、图片解码同时创建多个引擎。
- 首页小地图仅在地图区域即将可见时创建，并通过 keep-alive 保留已经打开的组件；车辆/账号变化仍按原有 key 隔离。

## 测量与局限

最初默认 GPU 后端的一次基线：驾驶舱冷解码 1031ms，座椅 231ms，门窗 169ms，底盘 99ms；缓存命中 0ms。地图首开 2476ms，第二次 1281ms。

默认 GPU 后端后续运行有大量 GFXSTREAM / GL 同步报错、跳帧与 GC 停顿，地图曾波动到 13–23 秒；这些结果不能用于证明 App 的前后提速比例。

切换模拟器为 swiftshader 并重启后，最终测试：

| 项目 | 冷解码 | 缓存命中 | clear 普通缓存后的保留缓存 |
| --- | ---: | ---: | ---: |
| 驾驶舱 | 548ms | 0ms | 0ms |
| 座椅 | 715ms | 0ms | 0ms |
| 门窗 | 155ms | 0ms | 0ms |
| 底盘 | 169ms | 0ms | 0ms |

地图首开 SDK ready 2701ms、首批瓦片完成 4508ms；第二次 SDK ready 1020ms、瓦片完成 2244ms。模型缓存策略的复用已验证；地图的 SDK 与瓦片网络耗时仍存在，不能声称已实现秒开或同比提速。

127 项 Flutter 功能测试、静态分析、地图脚本检查和正式 APK 验证资源检查均通过。手机已覆盖安装 1.1.25。
