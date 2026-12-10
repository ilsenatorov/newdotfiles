import type { Register } from 'claude-code'

// A flagged Opus 5.5 plan request falls back to an older Opus and replaces the
// session's `opusplan`, so Opus would execute the plan too. A failed advisor call
// is left alone: the work goes on without advice.
export const register: Register = on => {
  let isOpusplan = false // the setting as it was before any fallback
  let fellBack = false
  let planMode = false

  on('turn.start', async ($, e, next) => {
    if (!fellBack && !e.agentId)
      isOpusplan = (await $.config.list()).some(r => r.key === 'model' && r.value === 'opusplan')
    return next(e)
  })

  on('classic.PostModelSwitch', async ($, e, next) => {
    if (e.source !== 'auto') {
      fellBack = false
    } else if (isOpusplan && /opus(?!-5-5)/.test(e.to_model)) {
      fellBack = true
      // queued until the session is idle, so it can't cover the current turn
      $.clock.after(0, () => void $.command.run({ command: 'model', args: 'opusplan' })
        .catch(() => $.ui.toast('opusplan was not restored: run /model opusplan')))
    }
    return next(e)
  })

  on('classic.UserPromptSubmit', async ($, e, next) => {
    if (e.permission_mode) planMode = e.permission_mode === 'plan'
    return next(e)
  })

  on('tool.call', { tool: 'EnterPlanMode' }, async ($, e, next) => {
    const result = await next(e)
    if (!e.agentId && !result.deny && !result.isError) planMode = true
    return result
  })

  on('tool.call', { tool: 'ExitPlanMode' }, async ($, e, next) => {
    const result = await next(e)
    if (!e.agentId && !result.deny && !result.isError) planMode = false
    return result
  })

  // covers execution that continues in the flagged turn itself
  on('turn.step', async function* ($, e, next) {
    return yield* next(fellBack && !planMode && !e.agentId ? { ...e, model: 'sonnet' } : e)
  })
}
