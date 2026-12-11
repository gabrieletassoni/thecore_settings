module ThecoreSettings
  class Engine < ::Rails::Engine

    initializer 'ThecoreSettings.add_to_migrations' do |app|
      unless app.root.to_s.match root.to_s
        # APPEND TO MAIN APP MIGRATIONS FROM THIS GEM
        config.paths['db/migrate'].expanded.each do |expanded_path|
          app.config.paths['db/migrate'] << expanded_path
        end
      end
    end

    initializer 'ThecoreSettings.install_after_action' do |app|
      require File.dirname(__FILE__) + '/../../app/models/thecore_settings/setting.rb'

      # Every Rails request, HTML or API, starts with no memoized namespace (SET-057): unloaded first,
      # before any callback of the host (a request a before_action refuses never reaches its
      # after_action), and again when the action finishes.
      [:action_controller_base, :action_controller_api].each do |hook|
        ActiveSupport.on_load(hook) do
          prepend_before_action { Settings.unload! }
          after_action { Settings.unload! }
        end
      end
    end
  end
end
