module ApiValve
  # This class is wraps the original request. It's methods are called by
  # the Forwarder to make the actual request in the target endpoint.
  # So by changing the public methods in this call, we can control how the
  # request is forwarded

  class Forwarder::Request
    attr_reader :original_request, :options

    WHITELISTED_HEADERS = %w(
      Accept
      Content-Type
      User-Agent
      X-Real-IP
      X-Request-Id
    ).freeze
    NOT_PREFIXED_HEADERS = %w(
      Content-Length
      Content-Type
    ).freeze

    def initialize(original_request, options = {})
      @original_request = original_request
      @options = options.with_indifferent_access
    end

    # HTTP method to use when forwarding. Must return sym.
    # Returns original request method
    def method
      @method ||= original_request.request_method.downcase.to_sym
    end

    # URL path to use when forwarding.
    # Ensures target host can not be injected with special strings
    def path
      relative = (override_path(options) || original_request.path_info).sub(%r{\A/+}, '')
      raise Error::BadRequest, 'URL not supported' if relative.split('/').include?('..')
      return "./#{relative}" unless (endpoint = options['endpoint'])

      File.join(endpoint, relative)
    end

    # Returns a hash of headers to forward to the target endpoint
    # Override to control the HTTP headers that will be passed through
    def headers
      whitelisted_headers.to_h do |key|
        [key, header(key)]
      end.merge(forwarded_headers).compact
    end

    # Returns body to forward to the target endpoint
    # Override to control the payload that is passed through
    def body
      return unless %i(put post patch).include? method

      original_request.body.read
    end

    # Returns query params to forward to the target endpoint
    # Override to control the query parameters that can be passed through
    def url_params
      return unless original_request.query_string.present?

      @url_params ||= Rack::Utils.parse_nested_query(original_request.query_string)
    end

    protected

    def permission_handler
      original_request.env['permission_handler']
    end

    private

    def forwarded_headers
      {
        'X-Forwarded-For'    => x_forwarded_for,
        'X-Forwarded-Host'   => original_request.host,
        'X-Forwarded-Port'   => original_request.port.to_s,
        'X-Forwarded-Prefix' => original_request.env['SCRIPT_NAME'].presence,
        'X-Forwarded-Proto'  => original_request.scheme
      }.compact
    end

    def override_path(options)
      return unless (path = options['path'])
      return path unless options['match_data']

      path % options['match_data'].named_captures.symbolize_keys
    end

    def x_forwarded_for
      (
        header('X-Forwarded-For').to_s.split(', ') << original_request.env['REMOTE_ADDR']
      ).join(', ')
    end

    def header(name)
      name = "HTTP_#{name}" unless NOT_PREFIXED_HEADERS.include? name
      name = name.upcase.tr('-', '_')
      original_request.get_header(name)
    end

    def whitelisted_headers
      @options[:whitelisted_headers] || WHITELISTED_HEADERS
    end
  end
end
