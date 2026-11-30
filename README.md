# Lilac

本项目为 windows 下 [mpv](https://github.com/mpv-player/mpv) 播放器的配置文件，应放入 `mpv.exe` 所在目录的 `portable_config` 文件夹内，用 Lua 重写了一个悬浮式控制条，配合 [thumbfast](https://github.com/po5/thumbfast) 显示进度条缩略图。

![预览](docs/preview.png)

## 目录结构：

```text
mpv/
├─ mpv.exe
└─ portable_config/
   ├─ mpv.conf             画质、播放、字幕、界面、缩略图设置
   ├─ input.conf           快捷键
   └─ scripts/
      ├─ lilac_osc.lua     悬浮控制条
      └─ thumbfast.lua     缩略图生成（第三方脚本）
```

## 操作

### 鼠标

| 操作 | 效果 |
|---|---|
| 左键单击 | 暂停 / 继续 |
| 滚轮 | 音量 ±1 |
| 右键 | 无（已关闭右键菜单） |

### 键盘

| 按键 | 效果 |
|---|---|
| Space | 暂停 / 继续 |
| Enter | 全屏 / 退出全屏 |
| Esc | 退出 |
| Tab | 显示 / 隐藏播放统计 |
| ↑ / ↓ | 音量 +5 / −5 |
| M | 静音 / 取消静音 |
| ← / → | 后退 / 前进 3 秒 |
| Ctrl + ← / → | 后退 / 前进 10 秒 |
| Home | 回到开头 |

`input.conf` 里没有改动的按键，保持 mpv 的默认功能。

## 配置

控制条的选项写在 `scripts/lilac_osc.lua` 开头的 `opts` 表里，可以直接修改默认值。不想改脚本的话，也可以在 `mpv.conf` 里覆盖，例如：

| 选项 | 默认值 | 说明 |
|---|---|---|
| `seek_back` | `30` | 播放键左侧按钮后退的秒数 |
| `seek_forward` | `30` | 播放键右侧按钮前进的秒数 |
| `hide_timeout` | `1500` | 鼠标静止多少毫秒后隐藏 |
| `fade_duration` | `320` | 淡入淡出时长（毫秒），`0` 表示不做动画 |
| `min_scale` | `0.75` | 缩放下限 |
| `max_scale` | `2.0` | 缩放上限 |
| `min_width` | `640` | 窗口宽度（像素）小于该值时不显示控制条 |
| `volume_step` | `1` | 在音量条上滚动滚轮时每格调整的音量 |
| `speeds` | `0.5,0.75,1,1.5,2,3` | 倍速面板里的选项 |
| `playlist_rows` | `7` | 播放列表面板一次显示的行数 |
| `sub_avoid` | `yes` | 控制条显示时把字幕上移 |
| `font` | `Microsoft YaHei UI` | 文字字体 |
| `icon_font` | `Segoe Fluent Icons` | 图标字体 |

## 致谢

- [mpv](https://github.com/mpv-player/mpv)
- [thumbfast](https://github.com/po5/thumbfast)：`scripts/thumbfast.lua` 原样来自该项目，使用 MPL-2.0 许可证。
- 界面设计部分参考 [IINA](https://github.com/iina/iina)，但是本项目不包含 IINA 的代码。
