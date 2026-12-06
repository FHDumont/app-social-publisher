import { mkdirSync } from "node:fs"
import path from "node:path"

import Database from "better-sqlite3"
import { eq } from "drizzle-orm"
import { drizzle, type BetterSQLite3Database } from "drizzle-orm/better-sqlite3"

import { NETWORK_IDS, type NetworkId } from "@/domain/networks"
import { postContentSchema } from "@/domain/content"
import {
  CHANNEL_STATUSES,
  POST_STATES,
  type ChannelResult,
  type Post,
  type PostState,
} from "@/domain/post"
import type { Channel } from "@/domain/channels"
import type { InboxError } from "@/io/mc-inbox-wire"
import { channelResults, channels, inboxErrors, posts } from "@/io/schema"

export type SavePostOutcome =
  | { status: "accepted"; post: Post }
  | { status: "duplicate"; post: Post }

export interface PublisherRepository {
  listPosts(): Post[]
  getPost(deliveryId: string): Post | null
  /** Insert a post. A second save with the same `deliveryId` is a no-op. */
  savePost(post: Post): SavePostOutcome
  updatePost(post: Post): void
  listChannels(): Channel[]
  getChannel(slug: string): Channel | null
  saveChannel(channel: Channel): void
  listInboxErrors(): InboxError[]
  addInboxError(error: InboxError): void
  close(): void
}

const SCHEMA_SQL = `
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
CREATE TABLE IF NOT EXISTS posts (
  delivery_id TEXT PRIMARY KEY,
  content_json TEXT NOT NULL,
  state TEXT NOT NULL,
  received_at TEXT NOT NULL,
  rejected INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE IF NOT EXISTS channel_results (
  delivery_id TEXT NOT NULL REFERENCES posts(delivery_id),
  channel TEXT NOT NULL,
  status TEXT NOT NULL,
  published_url TEXT,
  error TEXT,
  PRIMARY KEY (delivery_id, channel)
);
CREATE TABLE IF NOT EXISTS channels (
  slug TEXT PRIMARY KEY,
  network_id TEXT NOT NULL,
  account_name TEXT NOT NULL,
  handle TEXT NOT NULL,
  connected INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS inbox_errors (
  id TEXT PRIMARY KEY,
  reason TEXT NOT NULL,
  at TEXT NOT NULL
);
`

type Schema = {
  posts: typeof posts
  channelResults: typeof channelResults
  channels: typeof channels
  inboxErrors: typeof inboxErrors
}

/**
 * Path of the SQLite file. `SQLITE_PATH` wins when set. Tests must not fall
 * back to the default file: pass an explicit path or repository instead.
 */
export function resolveSqlitePath(
  env: Record<string, string | undefined> = process.env
): string {
  const fromEnv = env.SQLITE_PATH?.trim()
  if (fromEnv) return fromEnv
  if (env.VITEST) {
    throw new Error(
      "SQLITE_PATH must be set in tests; pass an explicit repository instead"
    )
  }
  return path.join(process.cwd(), "data", "publisher.sqlite")
}

export function openPublisherRepository(dbPath: string): PublisherRepository {
  mkdirSync(path.dirname(path.resolve(dbPath)), { recursive: true })
  const sqlite = new Database(dbPath)
  sqlite.exec(SCHEMA_SQL)
  const db = drizzle(sqlite, {
    schema: { posts, channelResults, channels, inboxErrors },
  })
  return new SqlitePublisherRepository(sqlite, db)
}

class SqlitePublisherRepository implements PublisherRepository {
  constructor(
    private readonly sqlite: Database.Database,
    private readonly db: BetterSQLite3Database<Schema>
  ) {}

  listPosts(): Post[] {
    const rows = this.db.select().from(posts).orderBy(posts.receivedAt).all()
    return rows.map((row) => this.hydratePost(row))
  }

  getPost(deliveryId: string): Post | null {
    const row = this.db
      .select()
      .from(posts)
      .where(eq(posts.deliveryId, deliveryId))
      .get()
    return row ? this.hydratePost(row) : null
  }

  savePost(post: Post): SavePostOutcome {
    return this.sqlite.transaction(() => {
      const inserted = this.db
        .insert(posts)
        .values(this.postRow(post))
        .onConflictDoNothing()
        .returning({ deliveryId: posts.deliveryId })
        .all()
      if (inserted.length === 0) {
        const existing = this.getPost(post.content.deliveryId)
        if (!existing) {
          throw new Error(
            `duplicate deliveryId ${post.content.deliveryId} but the row is missing`
          )
        }
        return { status: "duplicate" as const, post: existing }
      }
      this.replaceResults(post)
      return {
        status: "accepted" as const,
        post: this.getPost(post.content.deliveryId)!,
      }
    })()
  }

  updatePost(post: Post): void {
    this.sqlite.transaction(() => {
      const updated = this.db
        .update(posts)
        .set(this.postRow(post))
        .where(eq(posts.deliveryId, post.content.deliveryId))
        .run()
      if (updated.changes === 0) {
        throw new Error(`no post with deliveryId ${post.content.deliveryId}`)
      }
      this.replaceResults(post)
    })()
  }

  listChannels(): Channel[] {
    return this.db
      .select()
      .from(channels)
      .orderBy(channels.slug)
      .all()
      .map(hydrateChannel)
  }

  getChannel(slug: string): Channel | null {
    const row = this.db
      .select()
      .from(channels)
      .where(eq(channels.slug, slug))
      .get()
    return row ? hydrateChannel(row) : null
  }

  saveChannel(channel: Channel): void {
    this.db
      .insert(channels)
      .values({
        slug: channel.slug,
        networkId: channel.networkId,
        accountName: channel.accountName,
        handle: channel.handle,
        connected: channel.connected,
      })
      .onConflictDoUpdate({
        target: channels.slug,
        set: {
          networkId: channel.networkId,
          accountName: channel.accountName,
          handle: channel.handle,
          connected: channel.connected,
        },
      })
      .run()
  }

  listInboxErrors(): InboxError[] {
    return this.db
      .select()
      .from(inboxErrors)
      .orderBy(inboxErrors.at, inboxErrors.id)
      .all()
  }

  addInboxError(error: InboxError): void {
    this.db
      .insert(inboxErrors)
      .values({ id: error.id, reason: error.reason, at: error.at })
      .run()
  }

  close(): void {
    this.sqlite.close()
  }

  private postRow(post: Post) {
    return {
      deliveryId: post.content.deliveryId,
      contentJson: JSON.stringify(post.content),
      state: post.state,
      receivedAt: post.receivedAt,
      rejected: post.rejected,
    }
  }

  private replaceResults(post: Post): void {
    this.db
      .delete(channelResults)
      .where(eq(channelResults.deliveryId, post.content.deliveryId))
      .run()
    if (post.channelResults.length === 0) return
    this.db
      .insert(channelResults)
      .values(
        post.channelResults.map((result) => ({
          deliveryId: post.content.deliveryId,
          channel: result.channel,
          status: result.status,
          publishedUrl: result.publishedUrl,
          error: result.error,
        }))
      )
      .run()
  }

  private hydratePost(row: typeof posts.$inferSelect): Post {
    const content = postContentSchema.parse(JSON.parse(row.contentJson))
    const resultRows = this.db
      .select()
      .from(channelResults)
      .where(eq(channelResults.deliveryId, row.deliveryId))
      .all()
    return {
      content,
      state: parsePostState(row.state),
      channelResults: resultRows.map(hydrateChannelResult),
      receivedAt: row.receivedAt,
      rejected: row.rejected,
    }
  }
}

function parsePostState(value: string): PostState {
  if ((POST_STATES as readonly string[]).includes(value)) {
    return value as PostState
  }
  throw new Error(`unknown post state in database: ${value}`)
}

function hydrateChannelResult(
  row: typeof channelResults.$inferSelect
): ChannelResult {
  if (!(CHANNEL_STATUSES as readonly string[]).includes(row.status)) {
    throw new Error(`unknown channel status in database: ${row.status}`)
  }
  const result: ChannelResult = {
    channel: row.channel,
    status: row.status as ChannelResult["status"],
  }
  if (row.publishedUrl) result.publishedUrl = row.publishedUrl
  if (row.error) result.error = row.error
  return result
}

function hydrateChannel(row: typeof channels.$inferSelect): Channel {
  if (!(NETWORK_IDS as readonly string[]).includes(row.networkId)) {
    throw new Error(`unknown network id in database: ${row.networkId}`)
  }
  return {
    slug: row.slug,
    networkId: row.networkId as NetworkId,
    accountName: row.accountName,
    handle: row.handle,
    connected: row.connected,
  }
}
