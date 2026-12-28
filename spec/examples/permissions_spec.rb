RSpec.describe 'Permissions example', type: :request do
  let(:app) { example_app 'permissions' }

  before do
    stub_request(:get, %r{^http://api.host/api})
      .to_return(status: 204, headers: {'Content-Type' => 'application/json'})
  end

  context 'when providing the api token' do
    it 'allows request' do
      get '/api', {}, 'HTTP_AUTHORIZATION' => 'Bearer my-api-token'
      expect(last_response.status).to eq(204)
    end
  end

  context 'when not providing the api token' do
    it 'denies request' do
      get '/api'
      expect(last_response.status).to eq(403)
      expect(JSON.parse(last_response.body, symbolize_names: true)).to eq(
        errors: [
          {
            code:   'forbidden',
            detail: 'Insufficient permissions',
            status: '403',
            title:  'Forbidden'
          }
        ]
      )
    end
  end
end
