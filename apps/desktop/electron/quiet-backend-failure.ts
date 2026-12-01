// Electron prints a full stack for every rejected ipcMain.handle invoke and
// there is no opt-out. A missing SSH host or a stalled gateway control socket
// is a normal, repeating condition — the renderer already retries — so those
// failures must RESOLVE with this sentinel. Preload turns it back into the
// same Error. The renderer contract stays a rejection; the terminal stays quiet.

const HERMES_QUIET_FAILURE = '__hermesQuietFailure__'
const QUIET_LOG_WINDOW_MS = 60_000
const quietLoggedAt = new Map<string, number>()

function failureText(error: unknown): string {
  return error instanceof Error ? error.message : String(error ?? '')
}

function isQuietBackendFailure(error: unknown): boolean {
  const text = failureText(error)

  return (
    text.includes('Gateway ticket bootstrap failed') ||
    text.includes('Gateway ticket connection closed') ||
    text.includes('Gateway ticket deadline') ||
    text.includes('Gateway ticket control socket missing') ||
    text.includes('Timed out connecting to Hermes backend') ||
    text.includes('Could not reach ') ||
    text.includes('Could not resolve hostname') ||
    text.includes('nodename nor servname')
  )
}

function isQuietFailureSentinel(value: unknown): value is Record<string, string> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    return false
  }

  const keys = Object.keys(value as Record<string, unknown>)

  return (
    keys.length === 1 &&
    keys[0] === HERMES_QUIET_FAILURE &&
    typeof (value as any)[HERMES_QUIET_FAILURE] === 'string'
  )
}

function quietFailureSentinel(error: unknown): Record<string, string> {
  return { [HERMES_QUIET_FAILURE]: failureText(error) }
}

function unwrapQuietFailure(value: unknown): unknown {
  if (isQuietFailureSentinel(value)) {
    throw new Error(value[HERMES_QUIET_FAILURE])
  }

  return value
}

// One line per distinct message per minute. Repeat polls must not fill desktop.log.
function rememberQuietFailure(log: (line: string) => void, error: unknown, now = Date.now()): void {
  const message = failureText(error)
  const previous = quietLoggedAt.get(message)

  if (previous !== undefined && now - previous < QUIET_LOG_WINDOW_MS) {
    return
  }

  quietLoggedAt.set(message, now)
  log(message)
}

export {
  HERMES_QUIET_FAILURE,
  QUIET_LOG_WINDOW_MS,
  isQuietBackendFailure,
  isQuietFailureSentinel,
  quietFailureSentinel,
  rememberQuietFailure,
  unwrapQuietFailure
}
