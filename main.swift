import CryptoKit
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
let question=(args.isEmpty || args.first=="--bridge" ? String(data:FileHandle.standardInput.readDataToEndOfFile(),encoding:.utf8) ?? "" : args.joined(separator:" ")).trimmingCharacters(in:.whitespacesAndNewlines)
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
let bridge=args.first=="--bridge"
let resume=bridge ? ProcessInfo.processInfo.environment["GEMINI_MAC_RESUME"] : nil
func emit(_ frame:[String:String]){
    guard bridge else{return}
    var data=try! JSONSerialization.data(withJSONObject:frame)
    data.append(10)
    FileHandle.standardOutput.write(data)
}
func temporary(_ e:Element)->Bool {
    ["临时","temporary"].contains(where:str(e,"AXDescription").lowercased().contains)
}
func idle()->[Element]? {
    let all=nodes()
    guard let current=input(all),let draft=attr(current,"AXValue") as? String else{return nil}
    if !draft.isEmpty {fail("Gemini has a draft; leaving it untouched")}
    return all.contains(where:{id($0)=="stop_button"}) ? nil : all
}
func fresh()->Bool {
    guard waitFor(6,idle) != nil else {fail("Open an idle Gemini chat with an empty input")}
    shortcut(45)
    return waitFor(6,{()->Element? in
        guard let all=idle(),let box=input(all),temporary(box),
              !all.contains(where:{id($0)=="copy-button" || role($0)=="AXHeading"}) else{return nil}
        return box
    }) != nil
}
func heading(_ e:Element)->String{
    let d=str(e,"AXDescription")
    return d.isEmpty ? str(e,"AXValue"):d
}
func body(_ all:ArraySlice<Element>)->String{
    all.compactMap{ e -> String? in
        if id(e).contains("code-widget") {return str(e,"AXDescription")}
        if role(e)=="AXTextArea" && !str(e,"AXHelp").contains("Gemini") {
            return str(e,"AXValue").replacingOccurrences(of:"\u{fffc}",with:"")
        }
        return role(e)=="AXStaticText" ? heading(e):nil
    }.joined(separator:"\n").trimmingCharacters(in:.whitespacesAndNewlines)
}
// Bind the continuation to the actual foreground chat, not just the app process.
func fingerprint(_ all:[Element])->String? {
    guard let box=input(all),temporary(box),
          let h=all.lastIndex(where:{role($0)=="AXHeading"}),
          let end=all[(h+1)...].firstIndex(where:{id($0)=="copy-button"}) else{return nil}
    let value=[String(app.processIdentifier),heading(all[h]),body(all[(h+1)..<end])]
    let digest=SHA256.hash(data:try! JSONEncoder().encode(value))
    return Data(digest).base64EncodedString()
}
func stale()->Never {emit(["stale":"true"]);exit(75)}
if let expected=resume {
    guard waitFor(3,{idle().flatMap(fingerprint)})==expected else {stale()}
} else if !fresh() && !fresh(){fail("Could not start an empty temporary chat")}
if !profile.isEmpty {selectProfile(profile[0],profile[1])}
guard let before=idle(),let box=input(before),temporary(box) else {fail("Cannot verify temporary chat")}
if let expected=resume {
    guard fingerprint(before)==expected else {stale()}
} else if before.contains(where:{role($0)=="AXHeading"}) {fail("Chat changed before input")}
guard AXUIElementSetAttributeValue(box,"AXValue" as CFString,question as CFString) == .success else {fail("Cannot write input")}
guard let send=waitFor(4,{nodes().first{id($0)=="send_button"}}),
      str(box,"AXValue")==question,
      AXUIElementPerformAction(send,"AXPress" as CFString) == .success else {fail("Could not send verified prompt")}
var last=""
var completed=""
let answer=waitFor(120,{()->String? in
    let all=nodes()
    guard let h=all.lastIndex(where:{role($0)=="AXHeading"}),heading(all[h])==question else{return nil}
    let end=all[(h+1)...].firstIndex(where:{id($0)=="copy-button"})
    let text=body(all[(h+1)..<(end ?? all.endIndex)])
    guard !text.isEmpty else{return nil}
    if end==nil || all.contains(where:{id($0)=="stop_button"}) {
        completed=""
        if text != last {emit(["partial":text]);last=text}
        return nil
    }
    // A copy control can appear before the accessibility text has finished updating.
    if completed != text {completed=text;return nil}
    emit(["final":text,"fingerprint":fingerprint(all) ?? ""])
    return text
})
guard let answer else {fail("No verified text response within 120s")}
if !bridge {print(answer)}
