import assert from 'node:assert/strict'
import test from 'node:test'
import {parseGenaiRequest} from './node_modules/gemini-mcp-bridge/lib/genai.mjs'
import {executeProtocolRequest} from './node_modules/gemini-mcp-bridge/lib/translator.mjs'
import {pack} from './prompt.mjs'

const declarations=['read_file','edit_file','write_file','run_command'].map(name=>({name}))
const input={role:'user',parts:[{text:'Inspect and test cart.mjs'}]}
const tools=[{functionDeclarations:declarations}]
const model='gemini-4-neon'
test('file edits preserve line breaks and quotes in GenAI calls',async()=>{
  const parsed=parseGenaiRequest({contents:[input],tools},model)
  const args={Path:'/tmp/cart.mjs',ReplacementContent:'const s = "a"\nreturn s'}
  const text='<client_tool_call id="fix" name="edit_file">'+JSON.stringify(args)+'</client_tool_call>'
  const response=await executeProtocolRequest(parsed,{runPrompt:async()=>({text})})
  const data=await response.json()
  const call=data.candidates[0].content.parts.find(p=>p.functionCall).functionCall
  assert.deepEqual(call.args,args)
  assert.equal(call.name,'edit_file')
})

test('two read results followed by a command keep their order and identifiers',()=>{
  const call=(id,name)=>({functionCall:{id,name,args:{}}})
  const result=(id,name,text)=>({functionResponse:{id,name,response:{text}}})
  const contents=[input,
    {role:'model',parts:[call('a','read_file'),call('b','read_file')]},
    {role:'user',parts:[result('a','read_file','source'),result('b','read_file','tests')]},
    {role:'model',parts:[call('c','run_command')]},
    {role:'user',parts:[result('c','run_command','receipt-abc')]}]
  const prompt=pack(parseGenaiRequest({contents,tools},model))
  assert.match(prompt,/client_tool_result id="a">.*source.*\n[\s\S]*client_tool_result id="b">.*tests[\s\S]*client_tool_result id="c">.*receipt-abc/)
})
