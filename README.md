# DefaultBrowser - 默认浏览器管理

一款 macOS 默认浏览器管理工具，轻松切换系统默认浏览器。

## 功能特性

- **浏览器扫描**: 自动扫描 /Applications 目录中已安装的浏览器
- **显示当前默认**: 读取系统 LaunchServices 配置显示当前默认浏览器
- **一键切换**: 快速设置任意已安装浏览器为默认浏览器
- **浏览器图标**: 显示浏览器图标和名称
- **已知浏览器识别**: 支持 Safari、Chrome、Firefox、Edge、Brave、Opera、Vivaldi 等

## 技术实现

- 使用 `defaults read` 读取系统 LaunchServices 配置获取当前默认浏览器
- 扫描 /Applications 目录识别浏览器应用 (通过 Bundle ID 和应用名称)
- 使用 `defaults write` 写入新的默认浏览器设置
- 使用 `lsregister` 刷新 LaunchServices 缓存

## 系统要求

- macOS 12.0+

## 安装使用

```bash
flutter pub get
flutter build macos --release
```

## 主题颜色

主色调: #9C27B0 (Material Purple)
