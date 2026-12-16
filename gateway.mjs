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
const packaged=process.argv.includes('--desktop')
const executable=packaged
  ? fileURLToPath(new URL('../Helpers/gemini-mac-cli',import.meta.url))
  : homedir()+'/.local/bin/gemini-mac-cli'
const port=14339
const apiKey=fs.existsSync(config)?JSON.parse(fs.readFileSync(config)).gateway.apiKey:randomBytes(32).toString('hex')
if(!apiKey)throw Error('Missing key')
const log=packaged?console.error:console.log
const driver=(args,parsed)=>({runPrompt(){
  const prompt=pack(parsed)
  log('stats',parsed.turns.length,parsed.system.length,parsed.tools.length)
  log('tool events',parsed.turns.filter(t=>t.role==='tool').length,parsed.tools.map(t=>t.name).filter(n=>/^(read_file|edit_file|run_command|execute_command|write_file|command_status|run_terminal_command)$/.test(n)).join(','))
  const started=Date.now()
  log('Gemini Mac input bytes',Buffer.byteLength(prompt))
  return new Promise((resolve,reject)=>{
    const child=spawn(executable,args,{timeout:165000})
    let result=''
    child.stdout.setEncoding('utf8').on('data',d=>result+=d)
    child.stderr.pipe(process.stderr,{end:false})
    child.stdin.on('error',()=>{})
    child.on('error',reject)
    child.on('close',code=>{
      log('Mac exit',code,'ms',Date.now()-started,'output bytes',Buffer.byteLength(result))
      if(code!==0)return reject(Error('Gemini Mac CLI failed'))
      log('calls',Array.from(result.matchAll(/<client_tool_call [^>]*name="([a-z_]+)"/g),m=>m[1]).join(',')||'-')
      resolve({text:guardWrites(parsed,result.trim()),transport:'mac'})
    })
    child.stdin.end(prompt)
  })
}})
let busy=false
http.createServer(async(req,res)=>{
  const url=new URL(req.url,'http://localhost')
  const reply=(status,obj)=>res.writeHead(status,{'Content-Type':'application/json'}).end(JSON.stringify(obj))
  if(req.headers['x-goog-api-key']!==apiKey && req.headers.authorization!=='Bearer '+apiKey && url.searchParams.get('key')!==apiKey)return reply(401,{error:'unauthorized'})
  if(req.method==='GET'&&url.pathname.endsWith('/models'))return reply(200,{models:list.map(({modelId,displayName})=>({name:'models/'+modelId,displayName}))})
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
    const source=title ? {runPrompt:()=>({text:title,transport:'local-title'})} : driver(args,parsed)
    const response=await executeProtocolRequest(parsed,source)
    res.writeHead(response.status,Object.fromEntries(response.headers))
    for await(const chunk of response.body)res.write(chunk)
    res.end()
  }catch(e){
    console.error(e.name)
    if(!res.headersSent)reply(400,{error:'invalid request'})
    else res.end()
  }finally{if(locked)busy=false}
}).listen(port,'127.0.0.1',()=>{
  const settings=fs.existsSync(config)?JSON.parse(fs.readFileSync(config)):{
    gateway:{enabled:true,url:'http://127.0.0.1:'+port,apiKey,wireProtocol:'genai'}
  }
  const current=settings.models?.defaultModelId
  const defaultModelId=list.some(m=>m.modelId===current)?current:
    current==='gemini-4-neon'?'gemini-4-neon-high':'gemini-4-hydrogen-medium'
  settings.models={...settings.models,defaultModelId,list}
  fs.writeFileSync(config+'.tmp',JSON.stringify(settings),{mode:0o600})
  fs.renameSync(config+'.tmp',config)
  if(packaged){
    // The desktop launcher owns this process. Never reuse a foreign port.
    process.stdin.resume()
    process.stdin.on('end',()=>process.exit(0))
    process.stdout.write('READY\n')
  }else console.log('Ready',port)
})
