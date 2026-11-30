RSpec.describe DaVinciDTRTestKit::URLs do
  describe '.same_url?' do
    it 'takes a URL with the scheme\'s default port for the same URL without it' do
      expect(described_class.same_url?('https://inferno.healthit.gov:443/suites/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package',
                                       'https://inferno.healthit.gov/suites/custom/dtr_full_ehr_v220/fhir/Questionnaire/$questionnaire-package'))
        .to be(true)
      expect(described_class.same_url?('http://localhost:80/custom/x', 'http://localhost/custom/x')).to be(true)
      expect(described_class.same_url?('HTTPS://Inferno.HealthIT.gov/a', 'https://inferno.healthit.gov/a')).to be(true)
    end

    it 'tells apart another port, path, host or scheme' do
      expect(described_class.same_url?('https://inferno.healthit.gov:8443/a', 'https://inferno.healthit.gov/a')).to be(false)
      expect(described_class.same_url?('https://inferno.healthit.gov/b', 'https://inferno.healthit.gov/a')).to be(false)
      expect(described_class.same_url?('https://example.org/a', 'https://inferno.healthit.gov/a')).to be(false)
      expect(described_class.same_url?('http://inferno.healthit.gov/a', 'https://inferno.healthit.gov/a')).to be(false)
    end

    it 'compares what is not a URL as text' do
      expect(described_class.same_url?('not a url', 'not a url')).to be(true)
      expect(described_class.same_url?(nil, 'https://inferno.healthit.gov/a')).to be(false)
    end
  end
end
