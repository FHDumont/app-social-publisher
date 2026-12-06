import { mkdtempSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import path from "node:path"

import { afterEach, describe, expect, it } from "vitest"

import { createInbox } from "@/io/mc-inbox.server"
import { openPublisherRepository } from "@/io/publisher-repository"

const DELIVERY_ID = "00000000-0000-4000-8000-000000000001"
const NOW = "2026-06-21T15:00:00.000Z"

const VALID_CONTENT = {
  schemaVersion: 1,
  deliveryId: DELIVERY_ID,
  origin: "mc",
  createdAt: NOW,
  channels: ["linkedin-empresa"],
  base: { text: "ping", media: [] },
  schedule: { mode: "now" },
  autoPublish: false,
}

function tempDbPath(): string {
  const dir = mkdtempSync(path.join(tmpdir(), "mc-inbox-"))
  return path.join(dir, "publisher.sqlite")
}

describe("MC inbox on SQLite", () => {
  const dirs: string[] = []

  afterEach(() => {
    for (const dir of dirs) rmSync(dir, { recursive: true, force: true })
    dirs.length = 0
  })

  it("accepts a post, keeps the queue after restart, and is idempotent by deliveryId", () => {
    const dbPath = tempDbPath()
    dirs.push(path.dirname(dbPath))
    const raw = JSON.stringify({ content: VALID_CONTENT })

    const firstRepo = openPublisherRepository(dbPath)
    const first = createInbox({ repo: firstRepo, now: () => NOW })
    expect(first.snapshot().posts).toEqual([])

    const accepted = first.ingest(raw)
    expect(accepted).toEqual({
      status: "accepted",
      deliveryId: DELIVERY_ID,
      ignoredFiles: 0,
    })
    expect(first.snapshot().posts).toHaveLength(1)
    expect(first.snapshot().posts[0]?.content.deliveryId).toBe(DELIVERY_ID)
    firstRepo.close()

    const secondRepo = openPublisherRepository(dbPath)
    const second = createInbox({
      repo: secondRepo,
      now: () => "2026-06-21T16:00:00.000Z",
    })
    const snapshot = second.snapshot()
    expect(snapshot.posts).toHaveLength(1)
    expect(snapshot.posts[0]?.content.base.text).toBe("ping")
    expect(snapshot.posts[0]?.state).toBe("aRevisar")
    expect(snapshot.posts[0]?.receivedAt).toBe(NOW)

    const duplicate = second.ingest(
      JSON.stringify({
        content: { ...VALID_CONTENT, base: { text: "changed", media: [] } },
      })
    )
    expect(duplicate).toEqual({
      status: "duplicate",
      deliveryId: DELIVERY_ID,
    })
    expect(second.snapshot().posts).toHaveLength(1)
    expect(second.snapshot().posts[0]?.content.base.text).toBe("ping")
    secondRepo.close()
  })

  it("records an invalid payload as a visible error that survives restart", () => {
    const dbPath = tempDbPath()
    dirs.push(path.dirname(dbPath))
    const firstRepo = openPublisherRepository(dbPath)
    const first = createInbox({ repo: firstRepo, now: () => NOW })
    expect(first.ingest("not-json")).toEqual({
      status: "invalid",
      reason: "corpo não é JSON válido",
    })
    firstRepo.close()

    const secondRepo = openPublisherRepository(dbPath)
    const errors = createInbox({ repo: secondRepo }).snapshot().errors
    expect(errors).toEqual([
      { id: "e1", reason: "corpo não é JSON válido", at: NOW },
    ])
    secondRepo.close()
  })
})
