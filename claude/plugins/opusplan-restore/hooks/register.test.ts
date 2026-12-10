import { expect, mock, test } from 'claude-code/testing'

type Opts = { setting?: string; source?: 'auto' | 'command'; deny?: boolean; agentId?: string; early?: boolean; replan?: boolean; mode?: string }

async function run($: any, on: any, { setting = 'opusplan', source = 'auto', deny = false, agentId, early, replan, mode = 'plan' }: Opts) {
  const clock = mock.clock(on)
  const commands: string[] = []
  let model = ''
  on('config.list', () => ({ value: [{ key: 'model', value: setting }] }))
  on('turn.start', (_: any, e: any) => ({ turnId: e.turnId }))
  on('classic.PostModelSwitch', () => ({}))
  on('classic.UserPromptSubmit', () => ({}))
  on('command.run', (_: any, e: any) => (commands.push(`${e.command} ${e.args}`), { text: '' }))
  on('tool.call', () => (deny ? { deny: 'keep planning' } : { result: {} }))
  on('turn.step', async function* (_: any, e: any) {
    model = e.model
    return { turnId: e.turnId, index: e.index, answer: '', toolUses: [], stopReason: 'end_turn', usage: null }
  })

  await $.turn.start({ text: 'plan it', turnId: 't' })
  await $.classic.UserPromptSubmit({ prompt: 'go', permission_mode: mode })
  if (early) await $.tool.call({ tool: 'ExitPlanMode', plan: 'old' })
  await $.classic.PostModelSwitch({ source, from_model: 'claude-opus-5-5', to_model: 'claude-opus-4-8' })
  if (!early && mode === 'plan') await $.tool.call({ tool: 'ExitPlanMode', plan: 'p' })
  if (replan) await $.classic.UserPromptSubmit({ prompt: 'again', permission_mode: 'plan' })
  const step = $.turn.step({ turnId: 't', index: 1, model: 'claude-opus-4-8', messageCount: 1, agentId })
  for await (const _ of step);
  await clock.advance(1)
  return { model, commands }
}

test('flagged plan turn executes on sonnet and restores opusplan', async ($, on) => {
  expect(await run($, on, {})).toEqual({ model: 'sonnet', commands: ['model opusplan'] })
})
test('manual /model switch is left alone', async ($, on) => {
  expect(await run($, on, { source: 'command' })).toEqual({ model: 'claude-opus-4-8', commands: [] })
})
test('plain opus setting is left alone', async ($, on) => {
  expect(await run($, on, { setting: 'opus' })).toEqual({ model: 'claude-opus-4-8', commands: [] })
})
test('rejected plan stays on opus', async ($, on) => {
  expect((await run($, on, { deny: true })).model).toBe('claude-opus-4-8')
})
test('subagent steps are left alone', async ($, on) => {
  expect((await run($, on, { agentId: 'a1' })).model).toBe('claude-opus-4-8')
})
test('flag during execution goes to sonnet at once', async ($, on) => {
  expect((await run($, on, { mode: 'default' })).model).toBe('sonnet')
})
test('flag after an approved plan goes to sonnet', async ($, on) => {
  expect((await run($, on, { early: true })).model).toBe('sonnet')
})
test('a new plan prompt plans on opus again', async ($, on) => {
  expect((await run($, on, { replan: true })).model).toBe('claude-opus-4-8')
})
