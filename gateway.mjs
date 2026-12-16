import {createInterface} from 'node:readline'
import {context,plan,remember,liveText,segmented,firstPart,secondPart,splitPart} from './session.mjs'
import http from 'node:http'
import {spawn} from 'node:child_process'
import {randomBytes} from 'node:crypto'
import {homedir} from 'node:os'
import fs from 'node:fs'
import {fileURLToPath} from 'node:url'
import {parseGenaiRequest,GENAI_PATH} from './node_modules/gemini-mcp-bridge/lib/genai.mjs'
import {executeProtocolRequest} from './node_modules/gemini-mcp-bridge/lib/translator.mjs'
import {pack,localTitle,guardWrites} from './prompt.mjs'
import {list,profile} from './models.mjs'
process.umask(0o077)
const base=homedir()+'/.local/share/gemini-mac-cli'
const config=base+'/.gemini/config/config.json'
fs.mkdirSync(base+'/.gemini/config',{recursive:true})
const terminal=process.argv.includes('--terminal')
const original=process.argv.includes('--original')
if(original && !terminal)throw Error('--original requires --terminal')
const packaged=terminal || process.argv.includes('--desktop')
const executable=packaged
  ? fileURLToPath(new URL('../Helpers/gemini-mac-cli',import.meta.url))
  : homedir()+'/.local/bin/gemini-mac-cli'
const port=original?0:14339
const apiKey=!original && fs.existsSync(config)?JSON.parse(fs.readFileSync(config)).gateway.apiKey:randomBytes(32).toString('hex')
if(!apiKey)throw Error('Missing key')
const log=packaged?console.error:console.log
let active=null
function runMac(args,prompt,resume,signal,onPartial){
  return new Promise((resolve,reject)=>{
    const env={...process.env}
    delete env.GEMINI_MAC_RESUME
    if(resume)env.GEMINI_MAC_RESUME=resume
    const child=spawn(executable,[...args,'--bridge'],{env,timeout:165000,signal})
    let frame,failed
    const lines=createInterface({input:child.stdout})
    lines.on('line',line=>{
      try{
        const item=JSON.parse(line)
        if(item.partial)onPartial(item.partial)
        else frame=item
      }catch(e){failed=e;child.kill()}
    })
    child.stderr.pipe(process.stderr,{end:false})
    child.stdin.on('error',()=>{})
    child.on('error',reject)
    child.on('close',code=>{
      if(failed)return reject(failed)
      if(code===75 && resume && frame?.stale)return resolve(null)
      if(code!==0 || !frame?.final)return reject(Error('Gemini Mac CLI failed'))
      resolve(frame)
    })
    child.stdin.end(prompt)
  })
}
const driver=(args,parsed,scope,signal)=>({async runPrompt(_,{onDelta}={}){
  const started=Date.now()
  const current=context(parsed,scope)
  const next=plan(active,current,parsed)
  active=null
  let chunks=0
  const split=onDelta && segmented(parsed)
  const push=text=>{
    if(!chunks++)log('first delta ms',Date.now()-started)
    onDelta(text)
  }
  const stream=liveText(!split && onDelta && push)
  async function send(prompt,resume,reason){
    signal.throwIfAborted()
    // A per-turn nonce distinguishes repeated questions and otherwise identical chats.
    const input='[Turn '+randomBytes(10).toString('hex')+']\n'+prompt
    log(reason,'turns',parsed.turns.length,'bytes',Buffer.byteLength(input),'stream',parsed.stream)
    return runMac(args,input,resume,signal,stream.update)
  }
  const hint=split ? firstPart : ''
  const frame=await send(next.prompt+hint,next.resume,next.reason) ?? await send(pack(parsed)+hint,null,'stale-replay')
  const prefix=split && splitPart(frame.final)
  if(prefix && frame.fingerprint){
    push(prefix+'\n\n')
    const rest=await send(secondPart,frame.fingerprint,'continue')
    if(!rest || /<client_tool_call/i.test(rest.final))throw Error('Segmented answer interrupted')
    const suffix=rest.final.replace(/\s*MACCONTINUE\s*$/,'')
    if(!suffix)throw Error('Empty final segment')
    push(suffix)
    frame.final=prefix+'\n\n'+suffix
    frame.fingerprint=rest.fingerprint
  }
  const text=guardWrites(parsed,frame.final)
  stream.finish(text)
  log('complete ms',Date.now()-started,'chunks',chunks,'calls',Array.from(text.matchAll(/<client_tool_call [^>]*name="([a-z_]+)"/g),m=>m[1]).join(',')||'-')
  if(text===frame.final && !signal.aborted)active=remember(current,text,frame.fingerprint)
  return {text,transport:'mac'}
}})
let busy=false
const server=http.createServer(async(req,res)=>{
  const url=new URL(req.url,'http://localhost')
  const reply=(status,obj)=>res.writeHead(status,{'Content-Type':'application/json'}).end(JSON.stringify(obj))
  if(req.headers['x-goog-api-key']!==apiKey && req.headers.authorization!=='Bearer '+apiKey && url.searchParams.get('key')!==apiKey)return reply(401,{error:'unauthorized'})
  if(req.method==='GET'&&url.pathname.endsWith('/models')){
    if(original)log('Antigravity 已连接 Gemini Mac 网关')
    return reply(200,{models:list.map(({modelId,displayName})=>({name:'models/'+modelId,displayName}))})
  }
  const match=url.pathname.match(GENAI_PATH)
  if(!match||req.method!=='POST')return reply(404,{error:'unsupported route'})
  let locked=false
  try{
    let raw=''
    req.setEncoding('utf8')
    for await(const chunk of req){raw+=chunk;if(raw.length>2000000)throw Error('body limit')}
    const body=JSON.parse(raw)
    const args=profile(match[1],body)
    if(!args)return reply(400,{error:{message:'Unsupported Gemini Mac model or thinking level'}})
    const parsed=parseGenaiRequest(body,match[1],match[2]==='streamGenerateContent')
    const title=localTitle(parsed)
    if(!title){
      if(busy)return reply(429,{error:'busy'})
      busy=locked=true
    }
    const ac=new AbortController()
    res.once('close',()=>{if(!res.writableEnded)ac.abort()})
    const scope=[req.headers['x-conversation-id'],req.headers['x-session-id'],body.sessionId,body.conversationId]
    const source=title ? {runPrompt:()=>({text:title,transport:'local-title'})} : driver(args,parsed,scope,ac.signal)
    const response=await executeProtocolRequest(parsed,source,{signal:ac.signal})
    res.writeHead(response.status,Object.fromEntries(response.headers))
    for await(const chunk of response.body){
      if(res.destroyed)break
      res.write(chunk)
    }
    res.end()
  }catch(e){
    console.error(e.name)
    if(!res.headersSent)reply(400,{error:'invalid request'})
    else res.end()
  }finally{if(locked)busy=false}
}).listen(port,'127.0.0.1',()=>{
  if(!original){
    const settings=fs.existsSync(config)?JSON.parse(fs.readFileSync(config)):{
      gateway:{enabled:true,url:'http://127.0.0.1:'+port,apiKey,wireProtocol:'genai'}
    }
    const current=settings.models?.defaultModelId
    const defaultModelId=list.some(m=>m.modelId===current)?current:
      current==='gemini-4-neon'?'gemini-4-neon-high':'gemini-4-hydrogen-medium'
    settings.models={...settings.models,defaultModelId,list}
    fs.writeFileSync(config+'.tmp',JSON.stringify(settings),{mode:0o600})
    fs.renameSync(config+'.tmp',config)
  }
  if(terminal){
    const file=fs.openSync(base+'/app.log','a',0o600)
    const boundPort=server.address().port
    // Only the child receives this one-time gateway. Keep its normal profile.
    const env=original?{...process.env,
      AGY_LLM_GATEWAY_URL:'http://127.0.0.1:'+boundPort,
      AGY_LLM_GATEWAY_API_KEY:apiKey,
      AGY_LLM_GATEWAY_WIRE_PROTOCOL:'genai'
    }:{...process.env,HOME:base}
    const desktop=spawn('/Applications/Antigravity.app/Contents/MacOS/Antigravity',
      original?[]:['--user-data-dir='+base+'/data'],{env,stdio:['ignore',file,file]})
    fs.closeSync(file)
    desktop.once('error',()=>{console.error('请确认 Antigravity 已安装在应用程序目录。');process.exit(1)})
    desktop.once('spawn',()=>console.log('本机网关已启动，端口',boundPort))
    desktop.once('exit',code=>process.exit(code??1))
  }else if(packaged){
    // The desktop launcher owns this process. Never reuse a foreign port.
    process.stdin.resume()
    process.stdin.on('end',()=>process.exit(0))
    process.stdout.write('READY\n')
  }else console.log('Ready',port)
})

server.on('error',err=>{
  console.error(err.code==='EADDRINUSE'?'端口 14339 已被占用，请先退出旧网关。':err.message)
  process.exit(1)
})
