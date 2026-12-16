// Desktop groups built-in effort variants into a single model with a submenu.
// Requests normally carry the base ID plus a separate thinkingLevel.
const bases = ['gemini-4-hydrogen','gemini-4-neon']
const levels = ['low','medium','high']
export const list = bases.flatMap(base => levels.map(level => ({modelId:base+'-'+level})))

export function profile(modelId, body) {
  // Previous sessions can still refer to legacy IDs, which stay out of the picker.
  if(modelId === 'gemini-mac') return []
  const old = /^gemini-mac-(hydrogen|neon)-(low|medium|high)$/.exec(modelId)
  if(old) return ['--profile',old[1],old[2]]
  if(list.some(m=>m.modelId===modelId)) return ['--profile',...modelId.split('-').slice(2)]
  if(!bases.includes(modelId)) return null
  const config = body.generationConfig ?? body.generation_config
  const thinking = config?.thinkingConfig ?? config?.thinking_config
  const level = String(thinking?.thinkingLevel ?? thinking?.thinking_level ?? 'MEDIUM').toLowerCase()
  if(!levels.includes(level)) return null
  return ['--profile',modelId.slice('gemini-4-'.length),level]
}
