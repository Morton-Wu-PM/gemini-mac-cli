import {isDeepStrictEqual} from 'node:util'
import {buildToolBridgeInstruction,extractToolCallsFromText} from './node_modules/gemini-mcp-bridge/lib/tool-bridge.mjs'
// Omit bulky discovery material from large Antigravity templates.
// Keep the safety, environment and user-provided sections and all prior turns.
export function compactSystem(system){
  if(!system.startsWith('<identity>') || (!system.includes("The user does not have any active workspace.") && system.length<20000))return system
  return system.replace(/^<(featured_plugins|skills|subagents|slash_commands)>[\s\S]*?^<\/\1>\s*/gm,'')
}
export function pack(request) {
  const {turns,system,tools,toolChoice}=request
  const sections=[]
  if(system) sections.push('[System Instructions]\n'+compactSystem(system))
  if(tools.length && toolChoice!=='none') sections.push(buildToolBridgeInstruction(tools,toolChoice,{compact:true}))
  for(const turn of turns) {
    const label={user:'User',assistant:'Assistant',tool:'Tool Result'}[turn.role]
    sections.push('['+label+']\n'+turn.text)
  }
  if(tools.length && toolChoice!=='none') sections.push('Use the exact client_tool_call XML format above for tool calls. File paths must be absolute and inside the requested workspace. Do not claim to have read, edited or executed anything until a tool result confirms it. Never repeat a completed write. For literal backticks in JSON string arguments use the JSON escape \\u0060 to preserve them through Markdown rendering. Prefer ordinary quoted strings in JavaScript.')
  return sections.join('\n\n')
}
export function localTitle({system,turns,tools}){
  if(tools.length || !system.trimStart().startsWith('You are a conversation title generator.'))return null
  const line=turns.find(t=>t.role==='user')?.text.replace(/<[^>]+>/g,' ').trim().split('\n').find(l=>l.trim())
  return Array.from(line||'New conversation').slice(0,48).join('')
}

// Compare tool payloads, ignoring generated call IDs. A new user turn resets the guard.
export function guardWrites({turns,tools,toolChoice},text){
  if(!tools.length || toolChoice==='none' || !text.includes('write_file'))return text
  const recent=[]
  for(let i=turns.length-1;i>=0 && recent.length<2;i--){
    const turn=turns[i]
    if(turn.role==='user')break
    if(turn.role!=='assistant')continue
    const calls=extractToolCallsFromText(turn.text).toolCalls
    if(calls.length!==1 || calls[0].name!=='write_file')break
    recent.push(calls[0])
  }
  if(recent.length!==2)return text
  for(const call of extractToolCallsFromText(text).toolCalls){
    if(call.name!=='write_file')continue
    try{
      const args=JSON.parse(call.arguments)
      if(recent.every(prev=>isDeepStrictEqual(JSON.parse(prev.arguments),args))){
        return '已暂停连续重复的写入请求。请先读取目标文件，核对实际内容后再决定是否修改。'
      }
    }catch{ /* Leave malformed calls to the protocol validator. */ }
  }
  return text
}
