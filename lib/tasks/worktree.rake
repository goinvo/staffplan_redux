# frozen_string_literal: true

require_relative '../../config/worktree'

namespace :db do
  desc "Drop this git worktree's own databases, parallel test ones included (wt remove runs it)"
  task drop_worktree: :load_config do
    # The main checkout's databases are the plain names: never drop those.
    if Worktree.database_suffix(Rails.root).empty?
      puts "#{Rails.root} isn't a linked git worktree, so it has no databases of its own."
      next
    end

    configs = %w[development test].flat_map { |env| ActiveRecord::Base.configurations.configs_for(env_name: env) }
    ActiveRecord::Base.establish_connection(configs.first.configuration_hash.merge(database: 'postgres'))
    ActiveRecord::Base.with_connection do |connection|
      existing = connection.select_values('SELECT datname FROM pg_database')
      Worktree.databases_named(configs.map(&:database), existing).each do |name|
        # FORCE: a dev server or job worker left running in the worktree still holds connections.
        connection.execute("DROP DATABASE #{connection.quote_column_name(name)} WITH (FORCE)")
        puts "Dropped #{name}"
      end
    end
  end
end
