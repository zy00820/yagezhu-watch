# 压个注

面向 **iQOO Watch GT（390×450 方屏 / watch-square）** 的 BlueOS 手表小游戏应用，包名 `com.yage.yagezhu`。

- 初始 500 积分，每局消耗 10 积分，答对奖励 20 积分
- 脑力挑战玩法：心算（加 / 减 / 乘）与数列规律题，胜负由计算结果决定
- 登录可选：未登录直接以**游客模式**进入，本地保存进度
- 支持恒擎云账号扫码 / 账号密码登录，登录态本地持久化
- 在线排行榜、昵称设置、激活码兑换积分
- 配套 GitHub Pages 辅助激活页，支持网页授权登录、兑换激活码，以及**恒擎云超级管理员生成激活码**

## 当前版本

- 版本：`2.1.0`（versionCode `11`）
- Release 安装包：[`dist/com.yage.yagezhu.release.2.1.0.rpk`](dist/com.yage.yagezhu.release.2.1.0.rpk)
- gh-proxy 下载：
  `https://gh-proxy.com/https://raw.githubusercontent.com/zy00820/yagezhu-watch/main/dist/com.yage.yagezhu.release.2.1.0.rpk`
- 辅助激活页：`https://zy00820.github.io/yagezhu-watch/`

## 功能说明

### 手表端

- **首页**：显示当前积分、脑力挑战题目与四个选项、答题结果与正确率。
- **排行榜**：展示在线最高积分 TOP 8。
- **设置**：
  - 查看 / 刷新当前积分
  - 修改昵称
  - 输入激活码兑换积分（需登录恒擎云账号）
  - 开发者：xbo / 开发团队：雷神团队
  - 游客模式显示「登录恒擎云账号」；已登录显示「退出登录」
- **登录（可选）**：
  - 扫码登录：手表生成二维码与 6 位配对码，手机扫码打开辅助页并用恒擎云账号授权
  - 账号登录：直接输入恒擎云账号与密码
  - 登录页可点「暂不登录，游客体验」返回游客模式
- **账号持久化**：登录成功后本地保存会话，重启应用自动恢复登录态并后台静默刷新资料；退出登录后回到游客模式。
- **游客模式**：使用本地固定游客 ID，积分与昵称本地保存，重启不丢失；不可兑换激活码，可正常答题与查看排行榜。

### 网页辅助激活页（`docs/index.html`）

- 恒擎云账号登录（账号或邮箱）
- 授权手表扫码登录（`approve_watch_pair`）
- 输入激活码实时核销并同步积分
- 恒擎云超级管理员（`level = 超级管理员`）登录后可生成激活码：
  - 体验码 100 积分 / 标准码 500 积分 / 进阶码 1000 积分 / 豪华码 5000 积分 / 至尊码 10000 积分 / 自定义积分（1–1000000）
  - 单次可批量生成 1–100 个，格式 `YZ-XXXX-XXXX`，支持一键复制
  - 后端通过 UID 白名单校验权限，非超管调用会被拒绝

## 项目结构

```
yagezhu-watch/
├── src/
│   ├── manifest.json            # 应用配置（包名、版本、设备类型、权限）
│   ├── app.ux                   # 应用入口
│   ├── config-watch.json        # watch 配置
│   ├── config-watch-square.json # watch-square 配置（designWidth 390）
│   ├── sitemap.json
│   ├── common/
│   │   ├── hq.js                # 恒擎云 RPC 封装、辅助页地址、二维码接口
│   │   ├── api.js               # 压个注 Supabase RPC 封装
│   │   └── supabaseConfig.js    # Supabase 项目地址与 anon key
│   └── pages/Main/index.ux      # 单页应用：登录/首页/排行榜/设置
├── docs/
│   └── index.html               # GitHub Pages 辅助激活页
├── supabase/
│   └── setup.sql                # 数据库表、RPC、权限与超管生成激活码 SQL
├── dist/                        # 构建产物 rpk（debug / release）
├── sign/                        # OpenSSL 签名密钥与证书（已 gitignore）
└── package.json
```

## 技术栈与后端

- **应用框架**：BlueOS（`hap-toolkit@2.1.1`），单页结构，`designWidth: 390`
- **设备**：`deviceTypeList: ["watch", "watch-square"]`，`minPlatformVersion: 1070`
- **模块**：`@blueos.network.fetch`、`@blueos.storage.storage`
- **权限**：`system.permission.INTERNET`
- **账号体系**：恒擎云 Supabase（登录、扫码配对授权、账号资料）
- **业务数据**：压个注 Supabase（`activation_codes`、`leaderboard`、`watch_accounts` 及对应 RPC）

### 主要 RPC

| 函数 | 说明 |
| --- | --- |
| `redeem_activation_code_account` | 激活码兑换并累加到账号积分 |
| `get_watch_account` | 查询账号积分 |
| `update_watch_account_points` | 更新账号积分（答题结算） |
| `submit_score` | 提交排行榜成绩 |
| `get_leaderboard` | 获取排行榜 |
| `admin_generate_codes` | 恒擎云超管批量生成指定类型激活码 |
| `create_watch_pair` / `watch_pair_status` / `approve_watch_pair` | 手表扫码配对登录（恒擎云） |
| `watch_password_login` / `watch_profile` | 手表账号密码登录与资料（恒擎云） |

数据库初始化脚本见 [`supabase/setup.sql`](supabase/setup.sql)。

## 本地开发与打包

环境要求：Node.js、`hap-toolkit@2.1.1`。

```bash
npm install

# 生成调试包
npx hap build

# 使用 OpenSSL 证书签名生成发布包
npx hap release
```

- `hap release` 会自动读取 `sign/private.pem` 与 `sign/certificate.pem` 进行签名（该目录已加入 `.gitignore`）。
- 产物输出到 `dist/`：
  - `com.yage.yagezhu.debug.2.1.0.rpk`
  - `com.yage.yagezhu.release.2.1.0.rpk`

## 网页部署

辅助激活页位于 `docs/index.html`，仓库已启用 GitHub Pages（`main` 分支 `/docs` 目录），推送后自动更新：

`https://zy00820.github.io/yagezhu-watch/`

## 开发者

- 开发者：xbo
- 开发团队：雷神团队
