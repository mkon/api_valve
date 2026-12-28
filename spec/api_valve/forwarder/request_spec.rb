RSpec.describe ApiValve::Forwarder::Request do
  subject(:request) { described_class.new(original_request, options) }

  let(:options) do
    {endpoint: 'http://host/api'}
  end
  let(:original_request) { Rack::Request.new(env) }
  let(:env) do
    {
      'REMOTE_ADDR'            => '10.0.0.21',
      'REQUEST_METHOD'         => 'GET',
      'QUERY_STRING'           => 'foo=bar&array[]=1&array[]=2',
      'HTTP_X_FORWARDED_FOR'   => '212.122.121.211',
      'HTTP_X_FORWARDED_HOST'  => 'api.example.com',
      'HTTP_X_FORWARDED_PORT'  => '443',
      'HTTP_X_FORWARDED_PROTO' => 'https',
      'HTTP_X_REQUEST_ID'      => 'http-x-request-id-123',
      'HTTP_USER_AGENT'        => 'Faraday',
      'HTTP_OTHER_HEADER'      => 'Ignored',
      'SCRIPT_NAME'            => '/some-prefix'
    }
  end

  describe '#method' do
    subject { request.method }

    it { is_expected.to eq :get }
  end

  describe '#path' do
    subject(:path) { request.path }

    let(:options) { {} }
    let(:path_info) { '/users/1' }
    let(:capture_route) { %r{^/hello/(?<final_path>.*)} }

    before { env['PATH_INFO'] = path_info }

    it { is_expected.to eq './users/1' }

    {
      '/http://evil.test/x' => './http://evil.test/x',
      '/HTTP://evil.test/x' => './HTTP://evil.test/x',
      '///evil.test/x'      => './evil.test/x',
      '//admin'             => './admin',
      '/@evil.test/x'       => './@evil.test/x',
      '/users:search'       => './users:search',
      '/'                   => './'
    }.each do |given, expected|
      context "when path_info is #{given}" do
        let(:path_info) { given }

        it { is_expected.to eq expected }
      end
    end

    %w(/users/.. /users/../admin /..).each do |given|
      context "when path_info is #{given}" do
        let(:path_info) { given }

        it 'is rejected' do
          expect { path }.to raise_error(ApiValve::Error::BadRequest)
        end
      end
    end

    context 'with a path override using captures' do
      let(:path_info) { '/hello/http://evil.test/x' }
      let(:options) { {path: '%{final_path}', match_data: capture_route.match(path_info)} }

      it { is_expected.to eq './http://evil.test/x' }
    end

    context 'with a path override when the capture climbs up' do
      let(:path_info) { '/hello/..' }
      let(:options) { {path: '%{final_path}', match_data: capture_route.match(path_info)} }

      it 'is rejected' do
        expect { path }.to raise_error(ApiValve::Error::BadRequest)
      end
    end

    context 'with a route specific endpoint without trailing slash' do
      let(:path_info) { '/hello/@evil.test/x' }
      let(:options) do
        {endpoint: 'http://backend', path: '%{final_path}', match_data: capture_route.match(path_info)}
      end

      it { is_expected.to eq 'http://backend/@evil.test/x' }
    end

    context 'with a route specific endpoint with trailing slash' do
      let(:path_info) { '/hello/you' }
      let(:options) do
        {endpoint: 'http://outside/api/', path: '%{final_path}', match_data: capture_route.match(path_info)}
      end

      it { is_expected.to eq 'http://outside/api/you' }
    end
  end

  describe '#headers' do
    subject(:headers) { request.headers }

    it 'exposes the headers correctly' do # rubocop:disable RSpec/ExampleLength
      expect(headers).to eq(
        'User-Agent'         => 'Faraday',
        'X-Forwarded-For'    => '212.122.121.211, 10.0.0.21',
        'X-Forwarded-Host'   => 'api.example.com',
        'X-Forwarded-Port'   => '443',
        'X-Forwarded-Prefix' => '/some-prefix',
        'X-Forwarded-Proto'  => 'https',
        'X-Request-Id'       => 'http-x-request-id-123'
      )
    end
  end

  describe '#url_params' do
    subject(:url_params) { request.url_params }

    it 'exposes the url_params correctly' do
      expect(url_params).to eq(
        'array' => %w(1 2),
        'foo'   => 'bar'
      )
    end
  end
end
