import test from 'node:test'
import assert from 'node:assert/strict'
import {context,plan,remember,liveText,segmented,splitPart} from './session.mjs'
import {parseGenaiRequest} from './node_modules/gemini-mcp-bridge/lib/genai.mjs'

const user=text=>({role:'user',text})
const prompt={turns:[user('one')],system:'system',tools:[],stream:true}
const before=remember(context(prompt,'a'),'ok','fingerprint')
const next={...prompt,turns:[...prompt.turns,{role:'assistant',text:'ok'},user('two')]}
const check=(req,scope='a')=>plan(before,context(req,scope),req)
test('send only the new user message',()=>{
  assert.deepEqual(check(next),{reason:'delta',resume:'fingerprint',prompt:'[User]\ntwo'})
  assert.equal(remember(context(next),'x',''),null)
})
test('replay when identity, history, permissions, or instructions change',()=>{
  for(const result of [check(next,'b'),check(prompt),check({...next,tools:[{name:'read_file'}]}),
    check({...next,system:'changed'}),check({...next,turns:[user('x'),...next.turns.slice(1)]}),
    check({...next,turns:[user('one'),{role:'assistant',text:'edited'},user('two')]})]){
    assert.ok(!result.resume)
    assert.match(result.prompt,/System Instructions/)
  }
})
test('anonymous tool ids can change without replaying previous calls',()=>{
  const contents=[{role:'user',parts:[{text:'read'}]},
    {role:'model',parts:[{functionCall:{name:'read_file',args:{path:'a'}}}]},
    {role:'user',parts:[{functionResponse:{name:'read_file',response:{text:'result'}}}]}]
  const parse=()=>parseGenaiRequest({contents},'gemini-4-hydrogen')
  const start=parse()
  const old=remember(context(start),'ok','key')
  contents.push({role:'model',parts:[{text:'ok'}]},{role:'user',parts:[{text:'again'}]})
  assert.equal(plan(old,context(parse()),parse()).reason,'delta')
  contents[1].parts[0].functionCall.args.path='b'
  assert.equal(plan(old,context(parse()),parse()).reason,'history-1')
})
test('only verified prefixes stream, stop before tool markup',()=>{
  const events=[]
  const stream=liveText(x=>events.push(x))
  stream.update('早');stream.update('早晨');stream.update('早晨<client_tool')
  stream.update('早晨<client_tool_call')
  assert.equal(events.join(''),'早晨')
  assert.throws(()=>stream.finish('晚安'))
  stream.finish('早晨好')
  assert.equal(events.join(''),'早晨好')
})
test('segment delivery requires user opt-in and never continues a tool call',()=>{
  const req={...prompt,turns:[user('<USER_REQUEST>分段流式：说明</USER_REQUEST>')]}
  assert.ok(segmented(req))
  assert.ok(!segmented({...req,stream:false}))
  assert.ok(!segmented({...req,turns:[{role:'tool',text:'分段流式：test'}]}))
  assert.equal(splitPart('一段\nMACCONTINUE'),'一段')
  assert.equal(splitPart('<client_tool_call>\nMACCONTINUE'),null)
})
