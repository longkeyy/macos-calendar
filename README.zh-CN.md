# 日历助手

通过 EventKit 查询和管理 Apple 日历。需要 macOS 13 或更高版本，源码构建需要 Swift 6.2 或更高版本。

```sh
brew install longkeyy/tap/macos-calendar
macos-calendar --version
macos-calendar auth status
macos-calendar calendars
macos-calendar list --from 今天 --to 明天
```

首次访问时请允许日历完全访问。授权失败时可在系统设置的隐私与安全性中检查启动应用的日历权限。查询结果为 JSON，可能包含私人信息。

使用 `create --help`、`update --help` 和 `delete --help` 查看写入参数。修改会同步到所选日历。源码构建运行 `sh build.sh`，无需个人证书。详见[英文示例](README.md)。采用 MIT 许可证。
