# Sing-box-Pre

VPS 一键安装与管理 sing-box，支持 Reality、Argo 隧道、Hysteria2、TUIC、WARP 分流和 HTTPS 订阅，可搭配 [Pre-cfy](https://github.com/Pretic/Pre-cfy) 优选 Cloudflare 节点。

## 安装

在 VPS 上使用 root 执行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Pretic/Sing-box-Pre/main/sing-box.sh)
```

NAT VPS 可指定服务商分配的端口：

```bash
PORT=你的端口 bash <(curl -fsSL https://raw.githubusercontent.com/Pretic/Sing-box-Pre/main/sing-box.sh)
```

`PORT` 用于 Reality，后面三个端口依次用于 HTTP 订阅、TUIC、HY2。按启用的协议配置端口映射。

## 常用命令

```bash
sb              # 打开管理菜单
sb -c           # 查看节点和订阅链接
sb --update     # 更新脚本
sb -r           # 刷新临时 Argo 隧道
sb --cfy        # Cloudflare 节点优选
sb -h           # 查看帮助
```

WARP 在主菜单 `8` 中管理，`8 → 6` 更换 IPv4 出口。详细设置见 [WARP 使用说明](docs/WARP.md)。

## HTTPS 订阅

准备自己的域名和固定 Cloudflare Tunnel。已有固定 Argo 域名可以直接复用。

| 菜单 | 用途 |
| --- | --- |
| `sb → 4 → 4` | 配置固定 Tunnel |
| `sb → 7 → 6` | 开启 Cloudflare HTTPS 订阅 |
| `sb → 7 → 5` | 查看订阅地址 |

把生成的 HTTPS 链接导入客户端即可。CFY 优选结果也会更新到这条订阅。

域名和路由填写方法见 [HTTPS 订阅设置](docs/HTTPS.md)。

## 致谢

基于 [eooce/Sing-box](https://github.com/eooce/Sing-box)；WARP 注册传输参考 [ViRb3/wgcf](https://github.com/ViRb3/wgcf)。相关许可见 [组件说明](warp-adapter/README.md)。
