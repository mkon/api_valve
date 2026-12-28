module ApiValve
  class RouteSet
    METHODS = %i(get post put patch delete head).freeze

    Route = Struct.new(:regexp, :options, :block) do
      delegate :call, to: :block

      def match(path_info)
        return {} if regexp.nil? # return empty 'match data' on catch all

        regexp.match(path_info)
      end
    end

    def initialize
      reset_routes
    end

    def match(env)
      request = Rack::Request.new(env)

      # For security reasons do not allow URLs that could break out of the proxy namespace on the
      # server. Preferably an nxing/apache rewrite will kill these URLs before they hit us
      raise Error::BadRequest, 'URL not supported' if request.path_info.match?(%r{/\.\.(/|\z)})

      match_data = nil
      route = @routes && @routes[request.request_method.downcase].find do |r|
        match_data = r.match(request.path_info)
      end
      raise Error::NotRouted, 'Endpoint not found' unless route

      [route, match_data]
    end

    def delete(path = nil, options = {}, &)
      push(:delete, path, options, &)
    end

    def get(path = nil, options = {}, &)
      push(:get, path, options, &)
    end

    def head(path = nil, options = {}, &)
      push(:head, path, options, &)
    end

    def patch(path = nil, options = {}, &)
      push(:patch, path, options, &)
    end

    def post(path = nil, options = {}, &)
      push(:post, path, options, &)
    end

    def put(path = nil, options = {}, &)
      push(:put, path, options, &)
    end

    def any(path = nil, options = {}, &)
      append(METHODS, path, options, &)
    end

    def push(methods, regexp, options = {}, &)
      add_route(:push, methods, regexp, options, &)
    end

    alias append push

    def unshift(methods, regexp = nil, options = {}, &)
      add_route(:unshift, methods, regexp, options, &)
    end

    def reset_routes
      @routes = METHODS.to_h { |v| [v, []] }.with_indifferent_access.freeze
    end

    private

    def add_route(how, methods, regexp, options, &block)
      methods = METHODS if methods.to_s == 'any'
      Array.wrap(methods).each do |method|
        @routes[method].public_send how, Route.new(regexp, options, block)
      end
    end
  end
end
