require 'thread'

# we are inheriting from BasicObject so we don't get a bunch of methods from
# Kernel or Object
class Settings < BasicObject
  @@namespaces = {}
  @@mutex = ::Mutex.new

  cattr_accessor :namespaces

  cattr_reader :mutex

  class << self
    def ns(name, options = {})
      options.symbolize_keys!
      name = (name || 'main').to_s
      if options.key?(:type)
        options[:kind] = options.delete(:type)
      end
      @@mutex.synchronize do
        @@namespaces[name] ||= ::ThecoreSettings::Namespaced.new(name)
      end
    end

    def table_exists?
      ThecoreSettings::Setting.table_exists?
    rescue ActiveRecord::NoDatabaseError
      false
    end

    def unload!
      @@mutex.synchronize do
        @@namespaces.values.map(&:unload!)
        @@namespaces = {}
      end
    end

    def destroy_all!
      ThecoreSettings::Setting.destroy_all
      unload!
    end

    def root_file_path
      if defined?(Rails)
        Rails.root
      else
        Pathname.new(File.dirname(__FILE__)).join('../..')
      end
    end

    def apply_defaults!(file, verbose = false)
      ThecoreSettings.apply_defaults!(file, verbose)
    end

    def get(key, options = {})
      options.symbolize_keys!
      ns(options[:ns], options).get(key, options)
    end

    def set(key, value = nil, options = {})
      options.symbolize_keys!
      ns(options[:ns], options).set(key, value, options)
    end

    def method_missing(*args)
      ns(nil).__send__(*args)
    end
  end
end

