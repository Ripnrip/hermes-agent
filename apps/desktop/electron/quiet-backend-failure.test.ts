import { describe, expect, it } from 'vitest'

import {
  isQuietBackendFailure,
  isQuietFailureSentinel,
  quietFailureSentinel,
  rememberQuietFailure,
  unwrapQuietFailure
} from './quiet-backend-failure'

describe('quiet backend failures', () => {
  it('treats an unresolved SSH host and a stalled ticket socket as quiet', () => {
    expect(isQuietBackendFailure(new Error('Could not reach book over SSH. Original error: nodename nor servname'))).toBe(true)
    expect(isQuietBackendFailure(new Error('Gateway ticket bootstrap failed'))).toBe(true)
    expect(isQuietBackendFailure(new Error('Timed out connecting to Hermes backend after 60000ms'))).toBe(true)
    expect(isQuietBackendFailure(new Error('profile not found'))).toBe(false)
  })

  it('round-trips a sentinel into the same renderer-visible error', () => {
    const sentinel = quietFailureSentinel(new Error('Gateway ticket bootstrap failed'))

    expect(isQuietFailureSentinel(sentinel)).toBe(true)
    expect(() => unwrapQuietFailure(sentinel)).toThrow('Gateway ticket bootstrap failed')
    expect(unwrapQuietFailure({ ok: true })).toEqual({ ok: true })
  })

  it('logs a repeated failure once per window', () => {
    const lines: string[] = []
    const log = (line: string) => lines.push(line)
    const error = new Error('Could not reach book over SSH')

    rememberQuietFailure(log, error, 1_000)
    rememberQuietFailure(log, error, 2_000)
    rememberQuietFailure(log, error, 70_000)

    expect(lines).toEqual(['Could not reach book over SSH', 'Could not reach book over SSH'])
  })
})