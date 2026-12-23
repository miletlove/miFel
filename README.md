# miFel

轻量、简洁的 macOS 原生每日随记、计划与日程桌面应用（SwiftUI + AppKit + AVFoundation + EventKit，零第三方依赖）。

## 功能概览

- **每日时间线随记**：文字随记、本机 `.m4a` 录音（附回放进度条与简短描述）、照片/图片（选图 / 拖拽 / 剪贴板粘贴），支持 `#标签` 与全库搜索（`⌘F`）。
- **系统日历联动**：直连 macOS 原生「日历（EventKit）」，同屏查看当日日程并快速新建日程写回系统日历。
- **日 / 周计划**：同屏管理当日与本周待办，支持随记一键转为计划/日程、点击关联计划跳回来源随记，以及将过往未完成日待办一键顺延至今日。
- **整洁本地文件库**：默认存放于 `~/Documents/miFelData/`（可在设置中切换目录）：
  ```text
  miFelData/
  ├── entries/YYYY/YYYY-MM-DD.json
  ├── plans/plans.json
  └── media/YYYY-MM/
  ```
  删除随记或移除附件时自动清理磁盘对应文件及空目录，不留孤儿垃圾。

## 构建与安装

```bash
bash scripts/build-app.sh
```

默认输出并签名至 `~/Applications/miFel.app`，完成后自动清理临时构建产物，保持源码目录洁净。
如需在多次重编译后保持 macOS 麦克风/日历 TCC 授权不失效，可传入本地自签证书名称：

```bash
MIFEL_SIGN_IDENTITY="miFel Dev" bash scripts/build-app.sh
```

## 常用快捷键

- `⌘N`：聚焦速记输入框
- `⌘↩`：保存随记
- `⌘R`：开始 / 停止录音
- `⌘F`：全库搜索
- `⌘T`：回到今天
- `⌘\`：显示 / 隐藏右侧日程计划栏
- `⌘,`：打开设置
