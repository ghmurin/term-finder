import Foundation

struct CommandPreset: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let command: String
    let category: String
    let tags: String

    static let categories: [String] = [
        "全部", "Node.js", "查看", "空间清理", "查找", "压缩打包", "系统"
    ]

    static let builtIn: [CommandPreset] = [
        // Node.js
        CommandPreset(title: "安装依赖 (pnpm)", command: "pnpm install", category: "Node.js", tags: "node npm pnpm install 依赖"),
        CommandPreset(title: "启动开发服务", command: "pnpm dev", category: "Node.js", tags: "node npm pnpm dev server 启动"),
        CommandPreset(title: "生产构建", command: "pnpm build", category: "Node.js", tags: "node npm pnpm build 打包"),
        CommandPreset(title: "查看依赖体积", command: "du -sh node_modules", category: "Node.js", tags: "node_modules size 空间 体积"),
        CommandPreset(title: "清理 node_modules", command: "rm -rf node_modules", category: "Node.js", tags: "node_modules clean 删除 清理"),
        CommandPreset(title: "查看可用 scripts", command: "node -p \"Object.entries(require('./package.json').scripts)\"", category: "Node.js", tags: "package.json scripts 脚本"),
        CommandPreset(title: "Node / pnpm 版本", command: "node -v && pnpm -v", category: "Node.js", tags: "node version 版本"),
        CommandPreset(title: "快速运行脚本", command: "node index.mjs", category: "Node.js", tags: "node run js mjs 执行"),

        // 查看
        CommandPreset(title: "列出全部文件", command: "ls -lah", category: "查看", tags: "list hidden 隐藏 详情"),
        CommandPreset(title: "目录树结构", command: "find . -maxdepth 2", category: "查看", tags: "tree 结构 层级"),
        CommandPreset(title: "统计代码行数", command: "find . -type f -name '*.swift' | xargs wc -l", category: "查看", tags: "wc lines 行数"),

        // 空间清理
        CommandPreset(title: "按体积降序", command: "du -sh * | sort -hr", category: "空间清理", tags: "disk size 空间 大小 排序"),
        CommandPreset(title: "找大文件 (>50M)", command: "find . -type f -size +50M", category: "空间清理", tags: "large big 清理 空间"),
        CommandPreset(title: "清理 .DS_Store", command: "find . -name '.DS_Store' -delete", category: "空间清理", tags: "clean 隐藏 垃圾"),
        CommandPreset(title: "查看磁盘剩余", command: "df -h /", category: "空间清理", tags: "disk free 硬盘 剩余"),

        // 查找
        CommandPreset(title: "搜文件名", command: "find . -iname '*关键词*'", category: "查找", tags: "search file 找文件"),
        CommandPreset(title: "搜文件内容", command: "grep -rn '关键词' .", category: "查找", tags: "search text grep 内容"),

        // 压缩打包
        CommandPreset(title: "打包当前目录", command: "zip -r archive.zip . -x '*.DS_Store'", category: "压缩打包", tags: "zip 压缩 归档"),
        CommandPreset(title: "批量解压 ZIP", command: "for f in *.zip; do unzip \"$f\"; done", category: "压缩打包", tags: "unzip 解压"),

        // 系统
        CommandPreset(title: "在 Finder 打开", command: "open .", category: "系统", tags: "finder 打开 窗口"),
        CommandPreset(title: "复制当前路径", command: "pwd | pbcopy", category: "系统", tags: "copy path 路径 剪贴板"),
        CommandPreset(title: "查看端口占用", command: "lsof -i :3000", category: "系统", tags: "port 端口 网络")
    ]
}
