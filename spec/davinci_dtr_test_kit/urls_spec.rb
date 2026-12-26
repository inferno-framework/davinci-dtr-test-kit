require 'davinci_dtr_test_kit/urls'

RSpec.describe DaVinciDTRTestKit::URLs do # rubocop:disable RSpec/SpecFilePathFormat
  subject(:urls) { Class.new { include DaVinciDTRTestKit::URLs }.new }

  let(:expected_url) { 'http://localhost:4567/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package' }

  describe '#url_path_matches?' do
    it 'matches an identical URL' do
      expect(urls.url_path_matches?(expected_url, expected_url)).to be(true)
    end

    it 'matches when only the host differs' do
      url = 'http://127.0.0.1:4567/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package'

      expect(urls.url_path_matches?(url, expected_url)).to be(true)
    end

    it 'matches when only the scheme and port differ' do
      url = 'https://localhost/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package'

      expect(urls.url_path_matches?(url, expected_url)).to be(true)
    end

    it 'matches when the request has a query string' do
      url = "#{expected_url}?session_path=abc123"

      expect(urls.url_path_matches?(url, expected_url)).to be(true)
    end

    it 'matches a path-only URL against a full URL with the same path' do
      url = '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package'

      expect(urls.url_path_matches?(url, expected_url)).to be(true)
    end

    it 'does not match the same endpoint in a different suite' do
      url = 'http://localhost:4567/custom/dtr_full_ehr/fhir/Questionnaire/$questionnaire-package'

      expect(urls.url_path_matches?(url, expected_url)).to be(false)
    end

    it 'does not match a different endpoint in the same suite' do
      url = 'http://localhost:4567/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question'

      expect(urls.url_path_matches?(url, expected_url)).to be(false)
    end

    it 'does not match when the path has an extra trailing slash' do
      expect(urls.url_path_matches?("#{expected_url}/", expected_url)).to be(false)
    end

    it 'does not match when the path is missing a base path prefix' do
      prefixed_url = 'http://localhost:4567/suites/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package'

      expect(urls.url_path_matches?(expected_url, prefixed_url)).to be(false)
    end

    it 'returns false rather than raising when the URL cannot be parsed' do
      expect(urls.url_path_matches?('http://local host/not a url', expected_url)).to be(false)
    end

    [nil, ''].each do |blank_url|
      it "returns false rather than raising when the URL is #{blank_url.inspect}" do
        expect(urls.url_path_matches?(blank_url, expected_url)).to be(false)
      end
    end
  end
end
