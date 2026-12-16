import {buildToolBridgeInstruction} from './node_modules/gemini-mcp-bridge/lib/tool-bridge.mjs'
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
  if(tools.length && toolChoice!=='none') sections.push('Use the exact client_tool_call XML format above for tool calls. File paths must be absolute and inside the requested workspace. Do not claim to have read, edited or executed anything until a tool result confirms it.')
  return sections.join('\n\n')
}
export function localTitle({system,turns,tools}){
  if(tools.length || !system.trimStart().startsWith('You are a conversation title generator.'))return null
  const line=turns.find(t=>t.role==='user')?.text.replace(/<[^>]+>/g,' ').trim().split('\n').find(l=>l.trim())
  return Array.from(line||'New conversation').slice(0,48).join('')
}
