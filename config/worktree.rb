# frozen_string_literal: true

require 'digest'

# Every linked git worktree gets its own development and test databases, so
# checkouts sharing the local Postgres never migrate, reload or clobber each
# other's data. config/database.yml appends the suffix below to each database
# name, and `bin/rails db:drop_worktree`, run in the worktree, drops them again
# (wt's pre-remove hook runs it). The main checkout keeps the plain names.
module Worktree
  HASH_LENGTH = 6
  # "-", up to 21 characters of the worktree's name, "-" and the hash: short
  # enough that the longest database name, with this and a parallel test
  # worker's "_NN" on top, stays within Postgres's 63-byte limit.
  MAX_SUFFIX = 29

  # "" for the main checkout, or anything that isn't a linked worktree. For a
  # linked worktree, the name git gave it, made readable (without the "<repo>."
  # that wt starts it with, lowercase, dashes, cut to fit), then a hash of git's
  # own name: git keeps that unique within the repo, so two worktrees whose
  # names differ only in what the readable part drops still get databases of
  # their own. The suffix keeps to [a-z0-9-], so an "_" in a database name only
  # ever comes from Rails: "_0", "_1"... for parallel test workers.
  def self.database_suffix(path)
    dotgit = File.join(path, '.git')
    return '' unless File.file?(dotgit)

    gitdir = File.read(dotgit)[/\Agitdir: (.+)$/, 1].to_s.chomp('/')
    repo, name = gitdir.match(%r{([^/]+)/\.git/worktrees/([^/]+)\z})&.captures
    return '' unless name

    readable = name.delete_prefix("#{repo}.").downcase.gsub(/[^a-z0-9]+/, '-')[0, MAX_SUFFIX - HASH_LENGTH - 2].delete_prefix('-').delete_suffix('-')
    hash = Digest::SHA256.hexdigest(name)[0, HASH_LENGTH]
    readable.empty? ? "-#{hash}" : "-#{readable}-#{hash}"
  end

  # The existing databases that names name, and Rails' parallel test copies of
  # them ("<name>_0", "<name>_1"...).
  def self.databases_named(names, existing)
    pattern = /\A(?:#{names.map { |name| Regexp.escape(name) }.join('|')})(?:_\d+)?\z/
    existing.grep(pattern)
  end
end
