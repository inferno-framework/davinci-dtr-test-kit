RSpec.describe 'The v2.2.0 workflows\' package fixtures' do # rubocop:disable RSpec/DescribeClass
  fixtures = {
    'adaptive' => File.join('dinner_adaptive', 'parameters_questionnaire_dinner_order_adaptive.json'),
    'standard' => File.join('dinner_static', 'parameters_questionnaire_dinner_order_static.json')
  }

  fixtures.each do |kind, path|
    it "gives the #{kind} package a collection Bundle with a fullUrl on every entry and one QuestionnaireResponse (#140, #150)" do
      json = JSON.parse(File.read(File.join(__dir__, '..', '..', 'lib', 'davinci_dtr_test_kit', 'full_ehr', 'fixtures', path)))
      bundle = json['parameter'].find { |param| param['name'] == 'packagebundle' }['resource']

      expect(bundle['type']).to eq('collection')
      expect(bundle['entry']).to all(include('fullUrl'))
      responses = bundle['entry'].map { |entry| entry['resource'] }.select { |r| r['resourceType'] == 'QuestionnaireResponse' }
      expect(responses.length).to eq(1)
      questionnaire = bundle['entry'].map { |entry| entry['resource'] }.find { |r| r['resourceType'] == 'Questionnaire' }
      expect(responses.first['questionnaire']).to eq("#{questionnaire['url']}|#{questionnaire['version']}")
      expect(responses.first['status']).to eq('in-progress')
      expect(questionnaire['meta']['profile']).not_to include('http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/dtr-questionnaire-r4')
    end

    it "makes every Questionnaire and Library reference in the #{kind} package version-specific (oper-16)" do
      json = JSON.parse(File.read(File.join(__dir__, '..', '..', 'lib', 'davinci_dtr_test_kit', 'full_ehr', 'fixtures', path)))
      bundle = json['parameter'].find { |param| param['name'] == 'packagebundle' }['resource']
      resources = bundle['entry'].map { |entry| entry['resource'] }
      questionnaire = resources.find { |r| r['resourceType'] == 'Questionnaire' }
      libraries = resources.select { |r| r['resourceType'] == 'Library' }.to_h { |library| [library['url'], library['version']] }

      expect(questionnaire['version']).to match(/\S/)
      cqf_libraries = questionnaire['extension'].select { |ext| ext['url'] == 'http://hl7.org/fhir/StructureDefinition/cqf-library' }
      expect(cqf_libraries).not_to be_empty
      cqf_libraries.each do |ext|
        url, version = ext['valueCanonical'].split('|', 2)
        expect(version).to eq(libraries[url]), "#{ext['valueCanonical']} names a Library version the package does not carry"
      end
    end
  end
end
