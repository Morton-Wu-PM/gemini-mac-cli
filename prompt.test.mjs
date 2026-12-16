import test from 'node:test'
import assert from 'node:assert/strict'
import {pack,localTitle,compactSystem} from './prompt.mjs'
const basic={system:'<identity>Agent</identity>\n<terminal_sandbox>Keep</terminal_sandbox>\n<featured_plugins>\ncatalog\n</featured_plugins>\n<user_information>The user does not have any active workspace.</user_information>',
  turns:[{role:'user',text:'原始值 27'},{role:'assistant',text:'已记录'},{role:'user',text:'加 3'}],tools:[]}
test('removes only complete catalog sections outside projects',()=>{
  const prompt=pack(basic)
  assert.doesNotMatch(prompt,/catalog/)
  assert.match(prompt,/terminal_sandbox>Keep/)
  assert.ok(prompt.endsWith('[User]\n原始值 27\n\n[Assistant]\n已记录\n\n[User]\n加 3'))
  const workspace=basic.system.replace('does not have any','has an')
  assert.equal(compactSystem(workspace),workspace)
})
test('keeps tool arguments and tool results',()=>{
  const tools=[{name:'lookup',parameters:{type:'object',properties:{title:{type:'string'}},required:['title']}}]
  const prompt=pack({...basic,tools,turns:[{role:'tool',text:'sample result'}]})
  assert.match(prompt,/lookup/)
  assert.match(prompt,/"required":\["title"\]/)
  assert.match(prompt,/\[Tool Result\]\nsample result/)
})
test('only the title request uses a local response',()=>{
  const title={...basic,system:'You are a conversation title generator.'}
  assert.equal(localTitle(title),'原始值 27')
  assert.equal(localTitle(basic),null)
  assert.equal(localTitle({...title,tools:[{}]}),null)
})
test('large project prompts keep workspace, sandbox, current task and tool history',()=>{
  const project=basic.system.replace('does not have any','has an')
    .replace('catalog','x'.repeat(25000))+'\n<workspace>/tmp/cart-lab</workspace>'
  const turns=[
    {role:'user',text:'read cart.mjs'},
    {role:'assistant',text:'<client_tool_call name="read_file">{"Path":"/tmp/cart-lab/cart.mjs"}</client_tool_call>'},
    {role:'tool',text:'audit: xyz'},
    {role:'user',text:'fix subtotal'}
  ]
  const text=pack({...basic,system:project,turns,tools:[{name:'edit_file'},{name:'run_command'}]})
  for(const fragment of ['<terminal_sandbox>Keep','<workspace>/tmp/cart-lab','edit_file','run_command',...turns.map(t=>t.text)])assert.ok(text.includes(fragment))
  assert.ok(text.length<4000)
})

import {guardWrites} from './prompt.mjs'
test('repeated writes stop across call IDs but edits and new requests proceed',()=>{
  const call=(id,content='abc')=>`<client_tool_call id="${id}" name="write_file">{"path":"demo.mjs","content":"${content}"}</client_tool_call>`
  const turns=[1,2].flatMap(id=>[{role:'assistant',text:call(id)},{role:'tool',text:'ok'}])
  const parsed={tools:[{name:'write_file'}],turns}
  assert.match(guardWrites(parsed,call(3)),/已暂停/)
  assert.equal(guardWrites(parsed,call(4,'xyz')),call(4,'xyz'))
  turns.push({role:'user',text:'again'})
  assert.equal(guardWrites(parsed,call(5)),call(5))
})
