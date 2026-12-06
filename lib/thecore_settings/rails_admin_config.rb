module ThecoreSettings
  module RailsAdminConfig
    def self.included(base)
      if base.respond_to?(:rails_admin)
        base.rails_admin do
          navigation_label Proc.new {I18n.t("admin.settings.label")}
          # One pretty_value for list, show and export (export_value is pretty_value): a Secret
          # setting shows only whether it is set (host ADR 0046 point 10).
          configure :raw do
            pretty_value do
              object = bindings[:object]
              if object.secret?
                object.raw.present? ? "••••••••" : "-"
              else
                value
              end
            end
          end

          list do
            field :enabled
            field :kind
            field :ns
            field :name
            field :raw
            if ::Settings.table_exists?
              nss = ::ThecoreSettings::Setting.pluck(:ns).uniq.map { |c| "ns_#{c.gsub('-', '_')}".to_sym }
              scopes([nil] + nss)
            end
          end

          edit do
            field :enabled
            field :label do
              read_only true
              help false
            end
            field :kind do
              read_only true
              help false
            end
            field :raw do
              partial "setting_value"
            end
          end
        end
      else
        puts "[thecore_settings] Problem: model does not respond to rails_admin: this should not happen"
      end
    end
  end
end
