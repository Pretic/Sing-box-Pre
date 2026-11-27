# HTTPS 订阅

使用已有固定 Cloudflare Tunnel 和自己的域名提供 HTTPS 订阅。客户端访问 Cloudflare 的 HTTPS 地址，Tunnel 转发到本机 Nginx；无需在 VPS 申请证书或开放 443 端口，NAT VPS 也不需要为订阅额外映射公网端口。

## 开启

1. 更新脚本：`sb --update`。
2. 已有固定 Tunnel 时，进入 `sb → 7 → 6`。
3. 选择“复用现有固定 Argo 域名”，或填写独立订阅域名。
4. 按提示完成路由配置。脚本验证公网返回的内容与本机订阅一致后，才保存并显示 HTTPS 订阅链接。

还没有固定 Tunnel 时，先进入 `sb → 4 → 4` 配置固定隧道。临时 `trycloudflare.com` 域名会变化，不作为本工具的固定 HTTPS 订阅地址。

交互安装或切换固定 Tunnel 后，脚本默认推荐继续配置 HTTPS；无交互安装不会增加输入步骤。已有固定域名会尽量自动读取，仍需完成路由和内容验证。

本地 JSON 凭据管理的 Tunnel 由脚本调整本地规则；Token 运行的远程管理 Tunnel 可选择 Cloudflare API 自动配置，或按脚本显示的值在控制台配置。

## 在 Cloudflare 控制台配置

进入 Cloudflare 的 **Networking → Tunnels**，打开当前 Tunnel，在 **Routes / Published applications** 中添加路由。使用脚本当场显示的域名、路径和端口：

| 字段 | 内容 |
| --- | --- |
| Hostname | 已有固定 Argo 域名，或自己的独立订阅域名 |
| Path | 脚本显示的完整表达式，例如 `^/sub/订阅密钥$` |
| Service type | `HTTP` |
| Service URL | `http://127.0.0.1:订阅端口`；若界面已单独选了 HTTP，则 URL 框填写 `127.0.0.1:订阅端口` |

复用 Argo 域名时，把订阅的精确路径规则放在原有同域名、无路径的节点规则之前。原有节点规则继续保留，仍转发到原节点端口。

独立域名还需指向当前 Tunnel 的已代理 DNS 记录。脚本的 API 配置方式可以处理这一步；手动配置时在控制台核对。

完成后回到脚本继续验证。最终复制的是 `https://域名/路径`，本机回源使用 HTTP 不影响客户端通过 HTTPS 获取订阅。

## 后续使用

- `sb -c` 或 `sb → 7 → 5` 查看 HTTPS 订阅和最近验证时间。
- `cfy` 的优选结果仍同步到同一综合订阅，客户端更新原 HTTPS 地址即可。
- 更改本地订阅端口后，公网 HTTPS 地址保持不变，Tunnel 回源端口随配置流程更新。
- 重新生成订阅密钥后，需要把新 HTTPS 地址更新到客户端。
- 关闭节点订阅会停止 HTTP 与 HTTPS 返回；只关闭 HTTPS 时保留原 HTTP 订阅。
- 开启或重启订阅时，会重新校验 HTTPS 返回内容。服务原先已停止而校验失败时，恢复停止状态；服务原先运行中时保留运行，并显示失败原因。
- 服务停止期间更改回源端口，会保留最近一次成功验证的时间；这不是新的验证结果，重新启动时再验证当前回源。

从旧版升级后，可进入 `sb → 7` 开启或重启订阅。脚本只对自己生成的旧 Nginx 配置进行兼容升级，关闭订阅位置的文件缓存，让 CFY 原子更新后的内容立即可见；不会接管自行编写的 Nginx 配置。单独执行 `sb --update` 不会重启服务或改写 Nginx。

从固定 Tunnel 切回临时 Tunnel 时，会先关闭固定 HTTPS 订阅，再切换节点。如果后半段切换失败，脚本恢复原固定隧道和节点，HTTPS 保持关闭；可在订阅管理中重新启用。这样可避免本机显示 HTTPS 已启用，但 Cloudflare 上的对应路由已经移除。

API 自动配置使用有相应 Tunnel 配置权限的 **Cloudflare API token**；Tunnel 的安装 Token 只用于运行连接，不能代替管理 API token。令牌在终端隐藏输入，不写入订阅链接。

Cloudflare 路由说明见[官方文档](https://developers.cloudflare.com/tunnel/get-started/)。
