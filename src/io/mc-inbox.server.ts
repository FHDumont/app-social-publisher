import type { PostContent } from "@/domain/content"
import type { Post } from "@/domain/post"
import { decideOnReceive } from "@/domain/state-machine"
import type { InboxError, WirePost } from "@/io/mc-inbox-wire"
import { parseMcWrapper } from "@/io/mc-wrapper"
import {
  openPublisherRepository,
  resolveSqlitePath,
  type PublisherRepository,
} from "@/io/publisher-repository"

/**
 * Inbox of posts received from the MC (mc→app).
 *
 * The callback (`POST /mc/callback`) is server-side and does not share memory
 * with any browser tab. This module is the place where the route writes and
 * `GET /mc/inbox` reads — the server→client bridge (APP-ADR-002). The queue is
 * stored in SQLite (APP-ADR-004) so it survives a process restart (D-005).
 *
 * Publication is still not orchestrated here (`MockPublisher` is client-side):
 * `autoPublish` posts stay in the rest state (D-007).
 *
 * Server-only: import from route handlers. The default inbox is kept on
 * `globalThis` so `next dev` HMR re-evaluating the module reuses the same
 * connection.
 */

export type IngestOutcome =
  | { status: "accepted"; deliveryId: string; ignoredFiles: number }
  | { status: "duplicate"; deliveryId: string }
  | { status: "invalid"; reason: string }

export interface Inbox {
  ingest(rawText: string): IngestOutcome
  snapshot(): { posts: WirePost[]; errors: InboxError[] }
}

export interface CreateInboxOptions {
  repo: PublisherRepository
  now?: () => string
}

export function createInbox(options: CreateInboxOptions): Inbox {
  const now = options.now ?? (() => new Date().toISOString())
  const repo = options.repo
  return {
    ingest(rawText: string): IngestOutcome {
      const nowISO = now()

      let body: unknown
      try {
        body = JSON.parse(rawText)
      } catch {
        return recordInvalid(repo, "corpo não é JSON válido", nowISO)
      }

      const parsed = parseMcWrapper(body)
      if (parsed.ignoredFiles > 0) {
        console.info(
          `[mc/inbox] ${parsed.ignoredFiles} file part(s) ignorada(s) — mídia chega em F-mídia`
        )
      }

      if (!parsed.ok) {
        return recordInvalid(repo, parsed.reason, nowISO)
      }

      const content = parsed.content
      const outcome = repo.savePost(buildPost(content, nowISO))
      if (outcome.status === "duplicate") {
        console.info(
          `[mc/inbox] entrega duplicada ignorada (deliveryId=${content.deliveryId})`
        )
        return { status: "duplicate", deliveryId: content.deliveryId }
      }

      console.info(
        `[mc/inbox] post aceito (deliveryId=${content.deliveryId}, source=${parsed.source}, channels=${content.channels.join(",")})`
      )
      return {
        status: "accepted",
        deliveryId: content.deliveryId,
        ignoredFiles: parsed.ignoredFiles,
      }
    },
    snapshot() {
      return {
        posts: repo.listPosts(),
        errors: repo.listInboxErrors(),
      }
    },
  }
}

function recordInvalid(
  repo: PublisherRepository,
  reason: string,
  nowISO: string
): IngestOutcome {
  const error: InboxError = { id: nextErrorId(repo), reason, at: nowISO }
  repo.addInboxError(error)
  console.error(`[mc/inbox] entrega inválida: ${reason}`)
  return { status: "invalid", reason }
}

function nextErrorId(repo: PublisherRepository): string {
  let max = 0
  for (const error of repo.listInboxErrors()) {
    const match = /^e(\d+)$/.exec(error.id)
    if (match) max = Math.max(max, Number(match[1]))
  }
  return `e${max + 1}`
}

function buildPost(content: PostContent, nowISO: string): Post {
  // Reuse the F-001 state machine (do not change it). `publishNow` is not
  // orchestrated here (the publisher is client-side) — the post stays in the
  // rest state.
  const decision = decideOnReceive(content, nowISO)
  return {
    content,
    state: decision.state,
    channelResults: content.channels.map((channel) => ({
      channel,
      status: "pendente",
    })),
    receivedAt: nowISO,
    rejected: false,
  }
}

const GLOBAL_KEY = Symbol.for("app-social-publisher.mc-inbox")

interface InboxGlobal {
  inbox: Inbox
}

function defaultInbox(): Inbox {
  const g = globalThis as unknown as { [GLOBAL_KEY]?: InboxGlobal }
  if (!g[GLOBAL_KEY]) {
    g[GLOBAL_KEY] = {
      inbox: createInbox({
        repo: openPublisherRepository(resolveSqlitePath()),
      }),
    }
  }
  return g[GLOBAL_KEY].inbox
}

/**
 * Process a raw callback body: parse the wrapper defensively, dedupe by
 * `deliveryId` and inject the post through `decideOnReceive`. Errors stay
 * visible (log + consultable list).
 */
export function ingest(rawText: string): IngestOutcome {
  return defaultInbox().ingest(rawText)
}

/** Serializable snapshot for `GET /mc/inbox`. */
export function snapshot(): { posts: WirePost[]; errors: InboxError[] } {
  return defaultInbox().snapshot()
}
