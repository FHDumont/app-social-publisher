import { integer, primaryKey, sqliteTable, text } from "drizzle-orm/sqlite-core"

/**
 * SQLite schema for posts, per-channel results, channels and visible inbox
 * errors. The queue lives in a file so it survives a process restart (D-005,
 * D-006). `content` v1 is stored as JSON and revalidated with Zod on read.
 */
export const posts = sqliteTable("posts", {
  deliveryId: text("delivery_id").primaryKey(),
  contentJson: text("content_json").notNull(),
  state: text("state").notNull(),
  receivedAt: text("received_at").notNull(),
  rejected: integer("rejected", { mode: "boolean" }).notNull().default(false),
})

export const channelResults = sqliteTable(
  "channel_results",
  {
    deliveryId: text("delivery_id")
      .notNull()
      .references(() => posts.deliveryId),
    channel: text("channel").notNull(),
    status: text("status").notNull(),
    publishedUrl: text("published_url"),
    error: text("error"),
  },
  (table) => [primaryKey({ columns: [table.deliveryId, table.channel] })]
)

export const channels = sqliteTable("channels", {
  slug: text("slug").primaryKey(),
  networkId: text("network_id").notNull(),
  accountName: text("account_name").notNull(),
  handle: text("handle").notNull(),
  connected: integer("connected", { mode: "boolean" }).notNull(),
})

export const inboxErrors = sqliteTable("inbox_errors", {
  id: text("id").primaryKey(),
  reason: text("reason").notNull(),
  at: text("at").notNull(),
})
