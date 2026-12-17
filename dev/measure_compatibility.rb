# frozen_string_literal: true

# Print this host's block of lib/redmine_project_workflows/compatibility.yml.
#
#   cd .redmine/7.0-stable-postgresql
#   RAILS_ENV=test bundle exec rails runner \
#     plugins/redmine_project_workflows/dev/measure_compatibility.rb
#
# Paste the output under `minors:` in the manifest -- after reading the drift the
# suite reports, never before. See the manifest's own header: updating a digest
# ahead of reading what changed is the one thing that makes the gate useless.
#
# It measures whatever CoreMethodDigest discovers on this host, so a new patch
# module or a new declared dependency appears here without this script changing.
#
# A method the manifest already lists several known-good bodies for keeps its
# list. Where this host's body is not in it, the list is printed with this
# host's digest added and a `from` for you to fill in -- which Redmine, branch or
# revision this body is -- after reading the diff.

digests = RedmineProjectWorkflows::Services::CoreMethodDigest.digests
missing = RedmineProjectWorkflows::Services::CoreMethodDigest.missing_dependencies

warn("declared dependencies this host does not define: #{missing.join(', ')}") if missing.any?

puts "  '#{RedmineProjectWorkflows::Compatibility.host_minor}':"
puts "    ruby: '#{RUBY_VERSION.split('.').first(2).join('.')}'"
puts "    rails: '#{Rails::VERSION::STRING.split('.').first(2).join('.')}'"
manifest = RedmineProjectWorkflows::Compatibility
known = manifest.known_bodies_for(manifest.host_minor)
puts '    digests:'
digests.keys.sort.each do |name|
  digest = digests.fetch(name)
  bodies = known.fetch(name, [])
  unless bodies.size > 1 || bodies.any? { |body| body['from'] }
    puts "      '#{name}': '#{digest}'"
    next
  end

  bodies += [{ 'digest' => digest, 'from' => 'WHICH REDMINE HAS THIS BODY?' }] if bodies.none? do |body|
    body['digest'] == digest
  end
  puts "      '#{name}':"
  bodies.each do |body|
    puts "        - digest: '#{body['digest']}'"
    puts "          from: '#{body['from'] || manifest.host_minor}'"
  end
end
