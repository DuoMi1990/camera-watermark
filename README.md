# camera-watermark

现场照片相机水印 Skill（「今日水印相机」风格）。基于 PowerShell + System.Drawing **确定性叠字**：不调用生成模型重绘照片，原图不拉伸、不变形；未提供的字段自动省略对应区块。

适用于货车装车 / 卸货、网点巡检、行车留痕等场景，在照片左下角留下车牌、时间、日期、星期天气、地点、海拔等信息。

## 功能特性

- 车牌蓝紫标签、大时间 + 橙色竖条 + 日期、星期天气行、地点行、海拔深色面板，按需组合
- 右下角默认「今日水印 · 相机真实可验」标识，可用 `-NoBrand` 关闭
- 左侧文字自动加深色半透明衬底，保证白字在浅色纸箱 / 地面上可读
- 字号、边距按图片宽度自适应（以 1225px 宽基准稿为参照，缩放范围 0.7–1.6）
- 输入支持本地图片路径或 http(s) 图片链接，输出 PNG

## 环境要求

- Windows + PowerShell 7（`pwsh`）
- .NET System.Drawing（Windows 桌面运行时自带）
- 微软雅黑字体（Windows 自带）

## 安装

将本目录复制到 Agent 的用户技能目录即可被识别：

```
.user_skills/camera-watermark/
├── SKILL.md
└── scripts/add_watermark.ps1
```

也可以直接命令行调用脚本，不依赖 Agent 环境。

## 快速开始

```powershell
pwsh scripts/add_watermark.ps1 `
  -InputImage "photo.jpg" -OutputImage "水印照.png" `
  -Plate "京ECX732" -Time "00:47" -Date "2026-12-05" `
  -Weekday "星期六" -Weather "轻度雾霾 15℃" `
  -Location "徐州市铜山区・徐州市工大三森科技有限公司" -Altitude "36.8米"
```

## 参数说明

| 参数 | 必填 | 说明 | 示例 |
|---|---|---|---|
| `-InputImage` | 是 | 输入图片，本地路径或 http(s) 链接 | `photo.jpg` / `https://...` |
| `-OutputImage` | 是 | 输出 PNG 路径，目录不存在会自动创建 | `水印照.png` |
| `-Plate` | 否 | 车牌；留空则不显示蓝色车牌标签 | `京ECX732` |
| `-Time` | 否 | 大字号时间 | `00:47` |
| `-Date` | 否 | 日期；留空则时间行不显示橙色竖条与日期 | `2026-12-05` |
| `-Weekday` | 否 | 星期，与 Weather 合并为一行 | `星期六` |
| `-Weather` | 否 | 天气与温度 | `轻度雾霾 15℃` |
| `-Location` | 否 | 地点全称 | `徐州市铜山区・徐州市工大三森科技有限公司` |
| `-Altitude` | 否 | 海拔数值加单位，脚本自动加「海拔: 」前缀；留空则无面板 | `36.8米` |
| `-NoBrand` | 否 | 开关；加上则不绘制右下角品牌标识 | — |

### 精简示例（仅时间与地点）

```powershell
pwsh scripts/add_watermark.ps1 -InputImage "photo.jpg" -OutputImage "out.png" `
  -Time "14:20" -Location "石家庄" -NoBrand
```

## 样式与自定义

- 左侧自上而下：车牌标签 → 时间日期行 → 星期天气行 → 地点行 → 海拔面板；右下角为品牌标识。
- 字号、边距、配色、衬底透明度集中在 `scripts/add_watermark.ps1` 顶部常量与缩放系数 `$s`，需要调整水印位置、字号或衬底深浅时修改对应常量即可。

## 目录结构

```
camera-watermark/
├── SKILL.md                  # Skill 元数据与 Agent 调用流程
├── scripts/
│   └── add_watermark.ps1     # 水印叠加脚本
├── README.md
└── LICENSE
```

## 许可证

[MIT](LICENSE)
