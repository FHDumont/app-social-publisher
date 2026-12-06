import { mkdtempSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import path from "node:path"

import { afterEach, describe, expect, it } from "vitest"

import type { Channel } from "@/domain/channels"
import type { PostContent } from "@/domain/content"
import type { Post } from "@/domain/post"
import {
  openPublisherRepository,
  resolveSqlitePath,
  type PublisherRepository,
} from "@/io/publisher-repository"

const DELIVERY_A = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1"
const DELIVERY_B = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2"

function tempDbPath(): string {
  const dir = mkdtempSync(path.join(tmpdir(), "publisher-repo-"))
  return path.join(dir, "publisher.sqlite")
}

function removeDbDir(dbPath: string): void {
  rmSync(path.dirname(dbPath), { recursive: true, force: true })
}

function content(overrides: Partial<PostContent> = {}): PostContent {
  return {
    schemaVersion: 1,
    deliveryId: DELIVERY_A,
    origin: "mc",
    createdAt: "2026-06-21T15:00:00.000Z",
    channels: ["linkedin-empresa"],
    base: { text: "ping", media: [] },
    perChannel: {},
    media: [],
    schedule: { mode: "now" },
    autoPublish: false,
    ...overrides,
  }
}

function post(overrides: Partial<Post> = {}): Post {
  const { content: contentOverride, channelResults, ...rest } = overrides
  const base = content(contentOverride)
  return {
    content: base,
    state: "aRevisar",
    channelResults:
      channelResults ??
      base.channels.map((channel) => ({
        channel,
        status: "pendente" as const,
      })),
    receivedAt: "2026-06-21T15:00:01.000Z",
    rejected: false,
    ...rest,
  }
}

describe("resolveSqlitePath", () => {
  it("uses SQLITE_PATH when it is set", () => {
    expect(resolveSqlitePath({ SQLITE_PATH: "/tmp/queue.sqlite" })).toBe(
      "/tmp/queue.sqlite"
    )
  })

  it("refuses the default path inside Vitest", () => {
    expect(() => resolveSqlitePath({ VITEST: "true" })).toThrow(/SQLITE_PATH/)
  })
})

describe("PublisherRepository", () => {
  const opened: PublisherRepository[] = []
  const paths: string[] = []

  function open(dbPath = tempDbPath()): PublisherRepository {
    paths.push(dbPath)
    const repo = openPublisherRepository(dbPath)
    opened.push(repo)
    return repo
  }

  afterEach(() => {
    for (const repo of opened) repo.close()
    opened.length = 0
    for (const dbPath of paths) removeDbDir(dbPath)
    paths.length = 0
  })

  it("lists no posts on an empty database", () => {
    const repo = open()
    expect(repo.listPosts()).toEqual([])
    expect(repo.getPost(DELIVERY_A)).toBeNull()
    expect(repo.listChannels()).toEqual([])
    expect(repo.listInboxErrors()).toEqual([])
  })

  it("saves a post and reads it back with its state and results", () => {
    const repo = open()
    const saved = post({
      state: "publicado",
      channelResults: [
        {
          channel: "linkedin-empresa",
          status: "publicado",
          publishedUrl: "https://exemplo.local/linkedin-empresa/post/aaaaaaaa",
        },
      ],
    })
    const outcome = repo.savePost(saved)
    expect(outcome.status).toBe("accepted")
    expect(outcome.post).toEqual(saved)
    expect(repo.listPosts()).toEqual([saved])
    expect(repo.getPost(DELIVERY_A)).toEqual(saved)
  })

  it("treats a second save with the same deliveryId as a duplicate and does not overwrite", () => {
    const repo = open()
    const first = post({
      content: content({ base: { text: "original", media: [] } }),
    })
    const second = post({
      content: content({ base: { text: "changed", media: [] } }),
      state: "publicado",
      receivedAt: "2026-06-21T16:00:00.000Z",
    })
    expect(repo.savePost(first).status).toBe("accepted")
    const outcome = repo.savePost(second)
    expect(outcome.status).toBe("duplicate")
    expect(outcome.post).toEqual(first)
    expect(repo.getPost(DELIVERY_A)).toEqual(first)
    expect(repo.listPosts()).toHaveLength(1)
  })

  it("keeps posts, channels, results and errors after close and reopen", () => {
    const dbPath = tempDbPath()
    const first = open(dbPath)
    const queued = post({
      content: content({
        deliveryId: DELIVERY_B,
        base: { text: "later", media: [] },
      }),
      receivedAt: "2026-06-21T15:00:02.000Z",
    })
    first.savePost(post())
    first.savePost(queued)
    const channel: Channel = {
      slug: "linkedin-empresa",
      networkId: "linkedin",
      accountName: "Acme Tecnologia",
      handle: "company/acme-tec",
      connected: true,
    }
    first.saveChannel(channel)
    first.addInboxError({
      id: "e1",
      reason: "corpo não é JSON válido",
      at: "2026-06-21T15:00:03.000Z",
    })
    first.close()
    opened.splice(opened.indexOf(first), 1)

    const second = open(dbPath)
    expect(second.listPosts().map((item) => item.content.deliveryId)).toEqual([
      DELIVERY_A,
      DELIVERY_B,
    ])
    expect(second.getPost(DELIVERY_A)).toEqual(post())
    expect(second.getChannel("linkedin-empresa")).toEqual(channel)
    expect(second.listInboxErrors()).toEqual([
      {
        id: "e1",
        reason: "corpo não é JSON válido",
        at: "2026-06-21T15:00:03.000Z",
      },
    ])
  })

  it("updates state and channel results of an existing post", () => {
    const repo = open()
    repo.savePost(post())
    const updated = post({
      state: "falhou",
      channelResults: [
        {
          channel: "linkedin-empresa",
          status: "falhou",
          error: "token expirado",
        },
      ],
      rejected: true,
    })
    repo.updatePost(updated)
    expect(repo.getPost(DELIVERY_A)).toEqual(updated)
  })
})
