# frozen_string_literal: true

require 'test_helper'
require Rails.root.join('config/worktree').to_s

class WorktreeTest < ActiveSupport::TestCase
  test 'the main checkout keeps the plain database names' do
    in_checkout('.git' => :directory) { |path| assert_equal '', Worktree.database_suffix(path) }
    in_checkout { |path| assert_equal '', Worktree.database_suffix(path) }
  end

  test "a linked worktree is named after git's name for it, without wt's repo prefix" do
    assert_match(/\A-chore-shared-local-po-\h{6}\z/, suffix_for('/code/in_the_loop/.git/worktrees/in_the_loop.chore-shared-local-postgres'))
    assert_match(/\A-feat-foo-bar-12-\h{6}\z/, suffix_for('../app/.git/worktrees/Feat_Foo..Bar 12'))
  end

  test 'worktrees whose names differ only in what the readable part drops get databases of their own' do
    [
      %w[drive_times drive-times],
      %w[app.fix-x fix-x],
      %w[availability-591-assign-visits-with-availability availability-591-assign-visits-with-time-off],
    ].each do |first, second|
      assert_not_equal suffix_for("/code/app/.git/worktrees/#{first}"), suffix_for("/code/app/.git/worktrees/#{second}")
    end
  end

  test 'names never hold the underscore Rails gives parallel test databases' do
    assert_no_match(/_/, suffix_for('/code/app/.git/worktrees/drive_times_600'))
  end

  test "every database name fits within Postgres's 63 bytes in any worktree" do
    suffix = suffix_for("/code/app/.git/worktrees/#{'x' * 100}")

    assert_equal Worktree::MAX_SUFFIX, suffix.length

    # Read database.yml afresh: a parallel test worker has renamed its own test databases.
    configurations = ActiveRecord::DatabaseConfigurations.new(Rails.application.config.database_configuration)
    own_suffix = Worktree.database_suffix(Rails.root)
    { 'development' => '', 'test' => '_99' }.each do |env, parallel|
      configurations.configs_for(env_name: env).each do |config|
        name = config.database.delete_suffix(own_suffix) + suffix + parallel

        assert_operator name.bytesize, :<=, 63, name
      end
    end
  end

  test "a worktree's databases are its own names and their parallel test copies, nothing else" do
    names = %w[app_development-foo-111111 app_test-foo-111111 app_test_queue-foo-111111]
    own = %w[app_development-foo-111111 app_test-foo-111111 app_test-foo-111111_0 app_test-foo-111111_12 app_test_queue-foo-111111_3]
    others = %w[
      app_development
      app_test
      app_test_0
      app_development-foo-222222
      app_test-foo-2222221_0
      app_test-foo-1111112
      app_test-foo-111111-x
      app_test-foo-111111_x
      other_development-foo-111111
      postgres
    ]

    assert_equal own.sort, Worktree.databases_named(names, (own + others).shuffle).sort
  end

  private

  def in_checkout(files = {})
    Dir.mktmpdir do |path|
      files.each do |name, content|
        content == :directory ? Dir.mkdir(File.join(path, name)) : File.write(File.join(path, name), content)
      end
      yield path
    end
  end

  def suffix_for(gitdir)
    in_checkout('.git' => "gitdir: #{gitdir}\n") { |path| Worktree.database_suffix(path) }
  end
end
