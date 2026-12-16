import {createHash} from 'node:crypto'
import {extractToolCallsFromText} from './node_modules/gemini-mcp-bridge/lib/tool-bridge.mjs'
import {compactSystem,pack} from './prompt.mjs'

function sorted(_,v){
  return v && typeof v==='object' && !Array.isArray(v)
    ? Object.fromEntries(Object.keys(v).sort().map(k=>[k,v[k]])):v
}
const digest=v=>createHash('sha256').update(JSON.stringify(v,sorted)).digest('hex')
function turnKey({role,text}){
  if(role==='assistant'){
    const parsed=extractToolCallsFromText(text)
    if(parsed.toolCalls.length){
      try{return digest([role,parsed.text.trim(),parsed.toolCalls.map(c=>[c.name,JSON.parse(c.arguments)])])}catch{}
    }
  }
  if(role==='tool')text=text.replace(/^<client_tool_result id="[^"]*">/,'<client_tool_result>')
  return digest([role,text.trim()])
}
export function context(parsed,scope=null){
  return {scope:digest(scope),system:digest(compactSystem(parsed.system)),tools:digest([parsed.tools,parsed.toolChoice]),
          turns:parsed.turns.map(turnKey)}
}
export function remember(request,answer,fingerprint){
  if(!fingerprint)return null
  return {...request,turns:[...request.turns,turnKey({role:'assistant',text:answer})],fingerprint}
}
export function plan(previous,current,parsed){
  let reason='initial'
  if(previous){
    const count=previous.turns.length
    const mismatch=previous.turns.findIndex((k,i)=>k!==current.turns[i])
    reason=['scope','system','tools'].find(k=>current[k]!==previous[k])
    if(!reason && mismatch>=0)reason='history-'+mismatch
    const added=parsed.turns.slice(count)
    if(!reason && (!added.length || added.some(t=>t.role==='assistant')))reason='branch'
    if(!reason)return {prompt:pack({...parsed,system:'',tools:[],turns:added}),resume:previous.fingerprint,reason:'delta'}
  }
  return {prompt:pack(parsed),reason}
}

// Hold back the changing tail and any possible tool markup until final verification.
export function liveText(onDelta){
  let last='',sent=''
  return {
    update(text){
      if(!onDelta || !text.startsWith(sent))return
      const safe=last.split('<')[0]
      if(safe.length>sent.length && text.startsWith(last) && safe.startsWith(sent)){
        onDelta(safe.slice(sent.length))
        sent=safe
      }
      last=text
    },
    finish(text){
      if(!sent)return
      if(!text.startsWith(sent))throw Error('Gemini revised the streamed text')
      if(text.length>sent.length)onDelta(text.slice(sent.length))
    }
  }
}

// Opt in only for prose. One extra Gemini turn at most; never continue a tool result.
export function segmented(parsed){
  const last=parsed.turns.at(-1)
  if(!parsed.stream || last?.role!=='user' || parsed.toolChoice==='required')return false
  const user=last.text.match(/<USER_REQUEST>([\s\S]*?)<\/USER_REQUEST>/i)?.[1] ?? last.text
  return /^分段流式[：:]/.test(user.trimStart())
}
export const firstPart='\n\n[Delivery for this text answer only] 此轮分两次输出。现在只写前一半，在自然段结束后另起一行写 MACCONTINUE 并停止。收到续写指令再写剩余内容。不要使用工具。'
export const secondPart='[User]\n请接着输出后一半，直到完成。不要重复前文、不要写 MACCONTINUE，不调用任何工具。'
export function splitPart(text){
  if(/<client_tool_call/i.test(text))return null
  const match=text.match(/^([\s\S]+?)\n\s*MACCONTINUE\s*$/)
  return match?.[1].trimEnd()||null
}
