# Sing-box-Pre

VPS 节点安装与管理脚本，支持 Reality、Argo 隧道、Hysteria2、TUIC、WARP 分流和订阅管理，并可调用 [Pre-cfy](https://github.com/Pretic/Pre-cfy) 优选 Cloudflare 节点。

## 安装

使用 root 用户执行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Pretic/Sing-box-Pre/main/sing-box.sh)
```

安装后输入 `sb` 打开菜单。NAT VPS 可指定服务商分配的端口：

```bash
PORT=你的端口 bash <(curl -fsSL https://raw.githubusercontent.com/Pretic/Sing-box-Pre/main/sing-box.sh)
```

Reality 使用 `PORT`，HTTP 订阅使用 `PORT+1`，TUIC / HY2 使用 `PORT+2` / `PORT+3`。按实际启用的功能准备端口映射；Argo 无需额外开放入站端口。

## 更新

```bash
sb --update
```

更新管理脚本，保留节点配置。WARP 注册组件在实际需要时按架构下载并校验固定版本的 SHA-256；基础安装和管理脚本更新不依赖该组件，小机无需安装 Go 或现场编译。注意：`--update` 是更新，`-u` 是卸载。

已安装的 cfy 独立更新：

```bash
cfy --update
```

旧版更新入口异常时，可直接运行新版更新入口：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Pretic/Sing-box-Pre/main/sing-box.sh) --update
```

## 常用入口

| 命令 | 用途 |
| --- | --- |
| `sb` | 主菜单 |
| `sb -i` | 无交互安装 |
| `sb -c` | 查看节点和订阅 |
| `sb -r` | 刷新临时 Argo 隧道 |
| `sb --cfy` | Cloudflare 节点优选 |
| `sb --warp-health` | 检查 WARP IPv4 / IPv6 |
| `sb -h` | 帮助 |

WARP 在主菜单 `8` 中管理：

- `8 → 6`：尝试更换 IPv4，默认最多 5 个候选；正式出口与原 IP 不同才算成功，Ctrl-C 取消
- `8 → 8`：当前身份切换为 IPv4，不申请新身份、不更换 IP

## 订阅

推荐使用 **Cloudflare HTTPS 订阅**。已有固定 Tunnel 和自己的域名时，进入 `sb → 7 → 6`，可直接复用 Argo 域名。脚本完成公网内容验证后，节点展示和订阅转换链接优先使用 HTTPS。

没有固定 Tunnel 时，先进入 `sb → 4 → 4` 配置；原 HTTP 订阅可继续使用。HTTPS 通过 Tunnel 回源到本机 Nginx，NAT VPS 无需额外映射订阅端口，也无需在 VPS 安装 TLS 证书。

具体步骤见 [HTTPS 订阅](docs/HTTPS.md)。进入 `sb → 7 → 5` 查看订阅地址和详细状态。

“关闭节点订阅”关闭全部订阅；“关闭 Cloudflare HTTPS 订阅”仅关闭 HTTPS；“重新生成订阅密钥”使旧地址失效。

## 分流与优选

新安装默认直连，不预加载整套 WARP 远程规则。启用某项服务分流时才补充对应规则；已有自定义规则保留。升级后，在下一次初始化 WARP 或修改分流时清理不再引用的原内置规则。

`sb --cfy` 调用配套 Pre-cfy，默认生成来源中的全部双栈候选，保留 VLESS / VMess 参数并同步综合订阅。候选生成与客户端测速分开；需要 VPS 握手筛选时运行 `CFY_HEALTH_PROBE=1 cfy`。

## 使用注意

- 128 / 256 MB 主机自动采用串行检测，避免两个核心同时运行；检测及部分配置修改会中断代理，单个候选可能持续数十秒或更久，等待重试时恢复服务
- 换 IP 默认只尝试一批，180 秒后不再启动新候选；进行中的验证和恢复会继续收尾。限流、网络失败或恢复失败会停止并给出结果
- Cloudflare 决定出口地址，重新注册身份不一定获得新 IP；未成功验证时保留原身份和配置
- WARP 默认仅作用于命中分流规则的节点流量，不修改 VPS 系统默认路由
- 小机能否承载完整功能仍取决于系统、nginx、cloudflared 和实际负载；不保证所有 128 MB 环境都可用

更多设置与故障处理见 [WARP 使用说明](docs/WARP.md)。

## 致谢

基于 [eooce/Sing-box](https://github.com/eooce/Sing-box)；WARP 注册传输参考 [ViRb3/wgcf](https://github.com/ViRb3/wgcf)。相关许可见 [组件说明](warp-adapter/README.md)。
