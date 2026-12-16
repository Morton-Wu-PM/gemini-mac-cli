import AppKit
import ApplicationServices

func fail(_ message:String)->Never {
    FileHandle.standardError.write(Data((message+"\n").utf8))
    exit(1)
}
typealias Element = AXUIElement
func attr(_ element:Element,_ name:String)->CFTypeRef? {
    var result:CFTypeRef?
    AXUIElementCopyAttributeValue(element,name as CFString,&result)
    return result
}
func str(_ e:Element,_ k:String)->String { attr(e,k) as? String ?? "" }
func children(_ e:Element)->[Element] { attr(e,"AXChildren") as? [Element] ?? [] }
func tree(_ e:Element,_ depth:Int=0)->[Element] {
    if depth>16 || ["AXOutline","AXMenuBar","AXList","AXToolbar"].contains(str(e,"AXRole")) {return []}
    return [e]+children(e).flatMap{tree($0,depth+1)}
}
func id(_ e:Element)->String {str(e,"AXIdentifier")}
func role(_ e:Element)->String {str(e,"AXRole")}
func waitFor<T>(_ seconds:Double,_ test:()->T?)->T? {
    let deadline=ProcessInfo.processInfo.systemUptime+seconds
    repeat {
        if let found=test(){return found}
        Thread.sleep(forTimeInterval:0.3)
    } while ProcessInfo.processInfo.systemUptime<deadline
    return nil
}
var args=Array(CommandLine.arguments.dropFirst())
if args.first=="--help" { print("gemini-mac-cli [--doctor | --profile hydrogen|neon low|medium|high] [QUESTION]   (or pipe UTF-8 via stdin)");exit(0) }
guard AXIsProcessTrusted() else { fail("Enable Accessibility for the calling app in System Settings.") }
let lock=open(NSHomeDirectory()+"/.gemini-mac-cli.lock",O_CREAT|O_RDWR,0o600)
guard lock>=0,flock(lock,LOCK_EX|LOCK_NB)==0 else {perror("lock");fail("Gemini CLI busy")}
func runningGemini()->NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier:"com.google.GeminiMacOS").first
}
let launched=runningGemini()==nil
if launched {
    let launch=Process()
    launch.executableURL=URL(fileURLWithPath:"/usr/bin/open")
    launch.arguments=["-g","-j","-a","Gemini"]
    try launch.run()
    launch.waitUntilExit()
}
guard let app=waitFor(8,runningGemini) else {fail("Cannot start Gemini in the background")}
let root=AXUIElementCreateApplication(app.processIdentifier)
func nodes()->[Element] {
    guard let w=(attr(root,"AXWindows") as? [Element])?.first(where:{str($0,"AXSubrole")=="AXStandardWindow"}) else{return []}
    return tree(w)
}
func input(_ items:[Element])->Element? {
    items.first{role($0)=="AXTextArea" && (str($0,"AXHelp").contains("Gemini") || str($0,"AXDescription").contains("临时对话"))}
}
if launched {
    guard waitFor(15,{input(nodes())}) != nil else {fail("Gemini is not ready. Check sign-in and the main window.")}
}
if args.first=="--doctor" {
    let initial=nodes()
    print("input:",input(initial) != nil,"controls:",initial.map(id).filter{!$0.isEmpty}.prefix(25),"roles:",Set(initial.map(role)))
    exit(input(initial)==nil ? 1:0)
}
var profile:[String]=[]
if args.first=="--profile" {
    guard args.count>=3 else {fail("Expected --profile MODEL LEVEL")}
    profile=Array(args[1...2]);args.removeFirst(3)
}
let question=(args.isEmpty ? String(data:FileHandle.standardInput.readDataToEndOfFile(),encoding:.utf8) ?? "" : args.joined(separator:" ")).trimmingCharacters(in:.whitespacesAndNewlines)
guard !question.isEmpty,question.utf8.count<=131072 else {fail("Expected 1–131072 UTF-8 bytes")}
func shortcut(_ key:CGKeyCode){
    for down in [true,false] {
        let event=CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:down)
        event?.flags=[.maskCommand,.maskShift]
        event?.postToPid(app.processIdentifier)
    }
}
// The popover cannot open while Gemini is hidden. Its native Next Model
// shortcut cycles through model/effort pairs even in a hidden window.
func selectProfile(_ model:String,_ level:String){
    let labels=["low":"低","medium":"中","high":"高"]
    guard let label=labels[level],["hydrogen","neon"].contains(model) else {fail("Unknown model or effort")}
    let expected=model+(level=="low" ? "" : " "+label)
    func current()->String? {
        guard let selector=nodes().first(where:{id($0)=="tab_stop_model_selector"}) else{return nil}
        let name=str(selector,"AXDescription").lowercased()
        guard name.hasSuffix("，选择模型") else{return nil}
        return String(name.dropLast("，选择模型".count))
    }
    guard let start=waitFor(3,current) else {fail("Cannot read Gemini model")}
    var value=start
    var seen=Set<String>()
    while value != expected {
        guard seen.count<12,seen.insert(value).inserted else {fail("Gemini does not offer "+expected)}
        shortcut(30) // Command Shift ]
        guard let next=waitFor(3,{()->String? in
            guard let updated=current(),updated != value else{return nil}
            return updated
        }) else {fail("Gemini did not change model")}
        value=next
    }
    guard current()==expected else {fail("Model changed during selection")}
    FileHandle.standardError.write(Data("Verified Gemini Mac \(model) \(level) hidden=\(app.isHidden) active=\(app.isActive)\n".utf8))
}

if !profile.isEmpty && question=="--check-profile" {selectProfile(profile[0],profile[1]);exit(0)}
// Retry only before writing or sending anything. Recheck for a user draft each time.
func startTemporaryChat() -> Bool {
    // Hidden windows can briefly return an incomplete accessibility tree.
    guard waitFor(6,{()->Bool? in
        let all=nodes()
        guard let current=input(all),let draft=attr(current,"AXValue") as? String else{return nil}
        if !draft.isEmpty {fail("Gemini has a draft; leaving it untouched")}
        return all.contains(where:{id($0)=="stop_button"}) ? nil : true
    }) != nil else {fail("Open an idle Gemini chat with an empty input")}
    shortcut(45) // Command Shift N
    return waitFor(6,{()->Element? in
        let all=nodes()
        guard let e=input(all),(attr(e,"AXValue") as? String) == "",
              !all.contains(where:{id($0)=="copy-button" || role($0)=="AXHeading"}),
              ["临时","temporary"].contains(where:str(e,"AXDescription").lowercased().contains) else{return nil}
        return e
    }) != nil
}
if !startTemporaryChat() {
    FileHandle.standardError.write(Data("Temporary chat not ready; retrying before input\n".utf8))
    guard startTemporaryChat() else {fail("Could not start an empty temporary chat")}
}
if !profile.isEmpty {selectProfile(profile[0],profile[1])}
guard let box=input(nodes()),str(box,"AXValue").isEmpty,AXUIElementSetAttributeValue(box,"AXValue" as CFString,question as CFString) == .success else {fail("Cannot write input")}
guard let send=waitFor(4,{nodes().first{id($0)=="send_button"}}),
      str(box,"AXValue")==question,
      AXUIElementPerformAction(send,"AXPress" as CFString) == .success else {fail("Could not send verified prompt")}
let answer=waitFor(120,{()->String? in
    let all=nodes()
    guard !all.contains(where:{id($0)=="stop_button"}),
          let copy=all.firstIndex(where:{id($0)=="copy-button"}),
          let heading=all[..<copy].firstIndex(where:{role($0)=="AXHeading" &&
              [str($0,"AXDescription"),str($0,"AXValue")].contains(question)}) else {return nil}
    let parts=all[(heading+1)..<copy].compactMap{ e -> String? in
        if id(e).contains("code-widget") {return str(e,"AXDescription")}
        // Answers with filename links or list formatting use a read-only AXTextArea.
        if role(e)=="AXTextArea" && !CFEqual(e,box) {
            return str(e,"AXValue").replacingOccurrences(of:"\u{fffc}",with:"")
        }
        if role(e)=="AXStaticText" {let raw=str(e,"AXDescription");return raw.isEmpty ? str(e,"AXValue"):raw}
        return nil
    }
    let text=parts.joined(separator:"\n").trimmingCharacters(in:.whitespacesAndNewlines)
    return text.isEmpty ? nil:text
})
guard let answer else {fail("No verified text response within 120s")}
print(answer)
