import test from 'node:test'
import assert from 'node:assert/strict'
import {list,profile} from './models.mjs'

test('desktop catalog contains all six native variants',()=>{
  assert.deepEqual(list.map(m=>m.modelId),['gemini-4-hydrogen-low','gemini-4-hydrogen-medium','gemini-4-hydrogen-high','gemini-4-neon-low','gemini-4-neon-medium','gemini-4-neon-high'])
})
for(const name of ['hydrogen','neon']){
  for(const level of ['low','medium','high']){
    test(name+' '+level,()=>{
      const request={generationConfig:{thinkingConfig:{includeThoughts:true,thinkingLevel:level.toUpperCase()}}}
      const expected=['--profile',name,level]
      assert.deepEqual(profile('gemini-4-'+name,request),expected)
      assert.deepEqual(profile('gemini-4-'+name+'-'+level,{}),expected)
      assert.deepEqual(profile('gemini-mac-'+name+'-'+level,{}),expected)
    })
  }
}
test('defaults and unsupported values',()=>{
  assert.deepEqual(profile('gemini-4-hydrogen',{}),['--profile','hydrogen','medium'])
  assert.equal(profile('gemini-4-carbon',{}),null)
  assert.equal(profile('gemini-4-neon',{generationConfig:{thinkingConfig:{thinkingLevel:'XHIGH'}}}),null)
})
