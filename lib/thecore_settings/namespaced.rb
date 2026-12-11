module ThecoreSettings
  # we are inheriting from BasicObject so we don't get a bunch of methods from
  # Kernel or Object
  class Namespaced < BasicObject
    attr_accessor :settings
    attr_reader :loaded, :mutex, :name

    def initialize(name)
      self.settings = {}
      @mutex = ::Mutex.new
      @loaded = false
      @locked = false
      @name = name
    end

    def nil?
      false
    end
    def inspect
      "#<ThecoreSettings::Namespaced name: #{@name.inspect}, loaded: #{@loaded}>"
    end
    def pretty_inspect
      inspect
    end

    def load!
      mutex.synchronize do
        return if loaded
        @loaded = true
        @settings = {}
        ::ThecoreSettings::Setting.ns(@name).each do |setting|
          @settings[setting.key] = setting
        end
      end
    end

    def unload!
      mutex.synchronize do
        @loaded = false
        @settings = {}
      end
    end

    # returns setting object; for a missing key an unsaved one holding the default: a read writes
    # nothing (SET-013)
    def get(key, options = {})
      load!
      key = key.to_s
      mutex.synchronize do
        @settings[key] || ::ThecoreSettings::Setting.new(ns: @name, key: key, kind: options[:kind] || 'string',
                                                         raw: options[:default])
      end
    end

    def set(key, value = nil, options = {})
      load! unless @locked
      key = key.to_s
      options.symbolize_keys!

      # A non-String value of a yaml setting (given kind, or the stored row's) is stored as its YAML
      # (SET-023).
      kind = options[:kind] || @settings[key]&.kind
      value = value.to_yaml if kind.to_s == 'yaml' && !value.nil? && !value.is_a?(::String)

      options.merge!(value: value)
      if @locked
        write_to_database(key, options)
      else
        mutex.synchronize do
          write_to_database(key, options)
        end
      end
    end

    def enabled?(key, options = {})
      get(key, options).enabled?
    end

    def []=(key, value)
      set(key, value)
    end
    def [](key)
      get(key)
    end

    def destroy!(key)
      load!
      key = key.to_s
      mutex.synchronize do
        ::ThecoreSettings::Setting.where(ns: @name, key: key).destroy_all
        @settings.delete(key)
      end
    end

    def destroy_all!
      mutex.synchronize do
        ::ThecoreSettings::Setting.where(ns: @name).destroy_all
        @loaded = false
        @settings = {}
      end
    end

    # returns processed setting value
    def method_missing(key, *args)
      key = key.to_s
      if key.end_with?('_enabled?')
        key = key[0..-10]
        v = get(key)
        if v.nil?
          set(key, '').enabled
        else
          v.enabled
        end
      elsif key.end_with?('_enabled=')
        key = key[0..-10]
        v = get(key)
        v.enabled = args.first
        v.save!
        mutex.synchronize { @settings[key] = v }
        v.enabled
      elsif key.end_with?('=')
        key = key[0..-2]
        options = args[1] || {}
        value = args.first
        set(key, value, options).val
      else
        v = get(key, args.first || {})
        if v.nil?
          ''
        else
          v.val
        end
      end
    end

    def write_to_database(key, options)
      options[:raw] = options[:value]

      options.delete(:value)
      options.delete(:default)
      options[:ns] = @name

      # The row of this namespace and key as the database has it now, stored or new (SET-024): never
      # the memoized one, which may have been deleted since (another process, a rolled-back
      # transaction, Thecore::Seed.delete_setting), where update! would silently write nothing
      # (SET-061). update! raises RecordInvalid on an invalid value (SET-022) before anything is
      # memoized.
      v = ::ThecoreSettings::Setting.find_or_initialize_by(ns: @name, key: key)
      v.update!(options)
      @settings[key] = v
    end
  end
end
