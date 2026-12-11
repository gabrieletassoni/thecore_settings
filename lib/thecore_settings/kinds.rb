module ThecoreSettings
  def self.kinds
    [
      'string',
      'text',
      'integer',
      'float',
      'boolean',
      'sanitized',
      'yaml',
      'email',
      'url',
      'domain',
      'color',
      'strip_tags',
      'sanitize',
      'sanitize_code',
      'simple_format',
      'json',
    ]
  end

  def self.types
    self.kinds
  end
end
