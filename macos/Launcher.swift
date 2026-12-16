import SwiftUI
import ApplicationServices

@MainActor
final class Setup: ObservableObject {
    @Published var trusted = false
    @Published var gemini = false
    @Published var installed = false
    @Published var busy = false
    @Published var online = false
    @Published var message = ""
    let workspace = NSWorkspace.shared
    let contents = Bundle.main.bundleURL.appendingPathComponent("Contents")
    let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/gemini-mac-cli")
    let desktop = URL(fileURLWithPath: "/Applications/Antigravity.app/Contents/MacOS/Antigravity")
    var server: Process?
    var desktopProcess: Process?
    var pipe: Pipe?
    var ready: Pipe?
    func refresh() {
        trusted = AXIsProcessTrusted()
        gemini = workspace.urlForApplication(withBundleIdentifier:"com.google.GeminiMacOS") != nil
        installed = FileManager.default.isExecutableFile(atPath: desktop.path)
    }
    func authorize() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
        workspace.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    func switchOriginal(geminiMac: Bool) {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier:"com.google.antigravity")
        guard apps.count <= 1 else {
            message = "有多个 Antigravity 窗口正在运行，请先分别退出。"
            return
        }
        if let app = apps.first {
            let alert = NSAlert()
            alert.messageText = "退出并重新打开 Antigravity？"
            alert.informativeText = "请先保存工作并等待任务结束。若 Antigravity 弹出退出确认，请选择 Quit。"
            alert.addButton(withTitle:"继续")
            alert.addButton(withTitle:"取消")
            guard alert.runModal() == .alertFirstButtonReturn else {return}
            guard app.terminate() else {message = "请先用 ⌘Q 退出 Antigravity。"; return}
        }
        busy = true
        message = "正在等待原进程退出…"
        Task {
            defer {busy = false}
            for _ in 0..<120 {
                if apps.first?.isTerminated ?? true {
                    if geminiMac {useTerminal(original:true)}
                    else {
                        message = workspace.open(desktop.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()) ? "已请求按默认配置打开 Antigravity。" : "无法打开 Antigravity。"
                    }
                    return
                }
                try? await Task.sleep(nanoseconds:250_000_000)
            }
            message = "未完成退出，渠道未切换。请用 ⌘Q 退出后重试。"
        }
    }
    func useTerminal(original: Bool = false) {
        let script = contents.appendingPathComponent(original ? "Resources/Original.command" : "Resources/Terminal.command")
        let terminal = URL(fileURLWithPath:"/System/Applications/Utilities/Terminal.app")
        workspace.open([script],withApplicationAt:terminal,configuration:NSWorkspace.OpenConfiguration()) { _, error in
            DispatchQueue.main.async {
                self.message = error == nil ? "请查看终端窗口。终端模式下可关闭本启动器。" : "未能打开终端，请检查应用是否完整。"
            }
        }
    }
    func openGemini() {
        if let url = workspace.urlForApplication(withBundleIdentifier:"com.google.GeminiMacOS") {
            workspace.open(url)
        } else { workspace.open(URL(string:"https://gemini.google/desktop/")!) }
    }
    func log(_ name: String) throws -> FileHandle {
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories:true)
        let url = home.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath:url.path) {
            FileManager.default.createFile(atPath:url.path, contents:nil, attributes:[.posixPermissions:0o600])
        }
        let handle = try FileHandle(forWritingTo:url)
        try handle.seekToEnd()
        return handle
    }
    func start() {
        refresh()
        guard trusted && gemini && installed && !busy && !online else {return}
        busy = true
        message = "正在检查 Gemini 输入框…"
        let check = Process()
        check.executableURL = contents.appendingPathComponent("Helpers/gemini-mac-cli")
        check.arguments = ["--doctor"]
        check.standardOutput = FileHandle.nullDevice
        check.terminationHandler = { p in
            DispatchQueue.main.async {
                if p.terminationStatus == 0 { self.startServer() }
                else { self.failed("未找到 Gemini 输入框。请登录并打开简体中文主窗口，检查辅助功能授权后重试。") }
            }
        }
        do {try check.run()} catch {failed("无法运行内置 CLI，请重新下载完整应用。")}
    }
    func failed(_ reason:String) {
        busy = false
        online = false
        message = reason
        ready?.fileHandleForReading.readabilityHandler = nil
        ready = nil
        pipe = nil
        if let p=server,p.isRunning { p.terminate() }
        server = nil
    }
    func startServer(){
        message = "正在启动本机网关…"
        let p = Process(), input = Pipe(), output = Pipe()
        p.executableURL = contents.appendingPathComponent("Helpers/node")
        p.arguments = [contents.appendingPathComponent("Resources/gateway.mjs").path,"--desktop"]
        p.standardInput = input
        p.standardOutput = output
        server = p
        pipe = input
        ready = output
        do {
            p.standardError = try log("gateway.log")
            p.terminationHandler = { child in
                DispatchQueue.main.async {
                    guard self.server === child else { return }
                    self.failed("网关未运行。请退出旧版网关或检查 14339 端口，再重试。")
                }
            }
            try p.run()
            output.fileHandleForReading.readabilityHandler = { handle in
                let data=handle.availableData
                handle.readabilityHandler=nil
                DispatchQueue.main.async {
                    guard self.server === p, data == Data("READY\n".utf8) else {return}
                    self.openDesktop()
                }
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+15){
                if self.server === p && self.busy {self.failed("启动超时，请查看 gateway.log。")}
            }
        } catch {failed("网关启动失败，请检查应用文件和数据目录权限。")}
    }
    func openDesktop(){
        let p = Process()
        p.executableURL = desktop
        p.arguments = ["--user-data-dir="+home.appendingPathComponent("data").path]
        var env = ProcessInfo.processInfo.environment
        env["HOME"] = home.path
        p.environment = env
        do {
            let file = try log("app.log")
            p.standardOutput = file
            p.standardError = file
            p.terminationHandler = { child in
                DispatchQueue.main.async {
                    if self.desktopProcess === child {
                        self.desktopProcess=nil
                        self.failed(child.terminationStatus == 0 ? "独立窗口已退出，网关已停止。" : "Antigravity 已退出，请检查 app.log。")
                    }
                }
            }
            desktopProcess = p
            try p.run()
            busy=false
            online=true
            message="已启动。请保留本应用，退出独立 Antigravity 后网关会自动停止。"
        } catch {failed("请将 Antigravity 安装到「应用程序」后重试。")}
    }
}

struct Panel: View {
    @StateObject var setup = Setup()
    func row(_ name:String, _ ok:Bool, _ action:String, _ click:@escaping ()->Void) -> some View {
        HStack(spacing:12){
            Image(systemName:ok ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(ok ? Color.green : Color.secondary)
            Text(name)
            Spacer()
            Button(action,action:click)
        }.frame(height:34)
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14){
            HStack(spacing:14){
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:58,height:58)
                VStack(alignment:.leading,spacing:5){
                    Text("Gemini Mac CLI " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")).font(.title.bold())
                    Text("选择 Antigravity 的窗口和模型渠道").foregroundStyle(.secondary)
                }
            }
            Divider()
            VStack(spacing:5){
                row("Gemini Mac · 请先登录",setup.gemini,setup.gemini ? "打开 Gemini" : "获取 Gemini"){setup.openGemini()}
                row("Antigravity 桌面版",setup.installed,setup.installed ? "已安装" : "前往下载"){
                    setup.workspace.open(URL(string:"https://antigravity.google/download")!)
                }.disabled(setup.installed)
                row("辅助功能 · 控制 Gemini 窗口",setup.trusted,setup.trusted ? "已授权" : "去授权"){setup.authorize()}.disabled(setup.trusted)
            }
            Text("使用简体中文 Gemini，保留空闲的主窗口，可按 ⌘H 隐藏。对话、代码和命令输出可能发送给 Google，请勿输入密钥。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            GroupBox("原窗口 · 沿用项目和历史，切换时重启") {
                VStack(alignment:.leading,spacing:6) {
                    HStack {
                        Button("Gemini Mac（终端）"){setup.switchOriginal(geminiMac:true)}
                            .disabled(!setup.gemini).buttonStyle(.borderedProminent)
                        Button("恢复默认渠道"){setup.switchOriginal(geminiMac:false)}
                    }
                    Text("Gemini Mac 模式下所有模型都走本机网关。请保留终端窗口，直接重开 Antigravity 可恢复默认渠道。")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.padding(4)
            }.disabled(setup.busy || setup.online || !setup.installed)
            HStack {
                Button("独立窗口（终端）"){setup.useTerminal()}.disabled(setup.busy || setup.online || !setup.gemini || !setup.installed)
                Text("仅在已信任终端时使用。此模式依赖终端的辅助功能权限，升级本应用通常无需重新授权。")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Text(setup.message.isEmpty ? (setup.trusted ? "直接启动时请保持此窗口打开。" : "若升级后开关已开但仍未授权，请从辅助功能列表移除旧条目，再添加当前应用。") : setup.message)
                .font(.callout).frame(height:40,alignment:.topLeading)
            HStack {
                Button("重新检查"){setup.refresh()}
                Button("使用说明"){setup.workspace.open(URL(string:"https://github.com/Morton-Wu-PM/gemini-mac-cli#readme")!)}
                Spacer()
                if setup.busy {ProgressView().controlSize(.small)}
                Button(setup.online ? "网关运行中" : "独立窗口"){setup.start()}

                    .disabled(setup.busy || setup.online || !setup.trusted || !setup.gemini || !setup.installed)
            }
        }.padding(26).frame(width:494)
        .onAppear{setup.refresh();NSApp.activate(ignoringOtherApps:true)}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in setup.refresh()}
    }
}
@main struct Launcher: App {
    var body: some Scene {
        Window("Gemini Mac CLI",id:"launcher"){Panel()}.windowResizability(.contentSize)
    }
}
