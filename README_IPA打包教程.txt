Manna v6.8.6 无签名 IPA 自动打包工程说明
========================================

本压缩包已从 Manna_v6.8.6.apk 提取全部离线经文、书库目录与网页应用资源（打包为单个 WebAssets.zip，避免网页端上传超过 GitHub 100 个文件上限），并附带完整 iOS Swift WKWebView 壳工程与 GitHub Actions 配置文件。

方式一：没有 Mac 电脑，用 GitHub Actions 免费云端打包（约 2~3 分钟）
1. 解压本压缩包（Windows 请在文件资源管理器顶部点击“查看 -> 显示 -> 隐藏的项目”，确保能看到 .github 文件夹）。
2. 登录 GitHub，新建一个仓库（Public 或 Private 均可）。
3. 在空白仓库页面点击 "uploading an existing file"，把解压出来的全部文件和文件夹（含 .github、Sources、Resources、WebAssets.zip、project.yml、build-ipa.sh）一起拖入上传，点击 "Commit changes"。
   * 若网页拖拽时系统未自动包含 .github 目录，上传完成后点击 Add file -> Create new file，文件名填 .github/workflows/build-ipa.yml，再将本地 build-ipa.yml 的内容复制粘贴并提交。
4. 提交后 GitHub Actions 会自动开始打包；也可点仓库顶部的 Actions -> 左侧 "Build Unsigned IPA" -> 右侧 "Run workflow" 手动触发。
5. 等待约 2~3 分钟构建完成变为绿色对勾，点进本次运行记录，拉到页面最底部的 Artifacts 区域下载 "Manna_v6.8.6_unsigned_ipa"。
6. 解压得到 Manna_v6.8.6_unsigned.ipa，即可导入 SideStore / AltStore / Sideloadly / 爱思助手 / 轻松签 / 巨魔（TrollStore）自签安装。

方式二：有 Mac 电脑（已装 Xcode）
1. 解压本压缩包，在终端进入解压目录。
2. 运行：./build-ipa.sh
3. 完成后当前目录会直接生成 Manna_v6.8.6_unsigned.ipa。
