require 'davinci_dtr_test_kit/full_ehr/v2.2.0/workflows/dtr_full_ehr_workflow_adaptive_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/package_questionnaire_templates'
require 'davinci_dtr_test_kit/full_ehr/fixture_loader'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowAdaptive do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:options) { described_class.config.options }
  let(:package_fixture) { DaVinciDTRTestKit::FixtureLoader.instance[options[:qp_response_template_fixture]] }
  let(:package_bundle) { package_fixture.parameter.find { |param| param.name == 'packagebundle' }.resource }
  let(:package_resources) { package_bundle.entry.map(&:resource) }
  let(:package_questionnaire) { package_resources.find { |resource| resource.is_a?(FHIR::Questionnaire) } }
  let(:package_questionnaire_response) do
    package_resources.find { |resource| resource.is_a?(FHIR::QuestionnaireResponse) }
  end
  let(:contained_questionnaire) do
    package_questionnaire_response.contained.find { |resource| resource.is_a?(FHIR::Questionnaire) }
  end
  let(:canonical) { 'urn:inferno:dtr-test-kit:dinner-order-adaptive' }
  let(:adaptive_url) { DaVinciDTRTestKit::PackageQuestionnaireTemplates::QUESTIONNAIRE_ADAPTIVE_URL }

  describe 'the $questionnaire-package fixture' do
    it 'is a collection Bundle whose entries all have a fullUrl' do
      expect(package_fixture).to be_a(FHIR::Parameters)
      expect(package_bundle.type).to eq('collection')
      expect(package_bundle.entry.map(&:fullUrl)).to all(start_with('urn:uuid:'))
      expect(package_bundle.entry.map(&:fullUrl).uniq.length).to eq(package_bundle.entry.length)
    end

    it 'includes one in-progress QuestionnaireResponse for the adaptive Questionnaire' do
      expect(package_resources.grep(FHIR::QuestionnaireResponse).length).to eq(1)
      expect(package_questionnaire_response.status).to eq('in-progress')
      expect(package_questionnaire_response.questionnaire).to eq("##{contained_questionnaire.id}")
      expect(contained_questionnaire.derivedFrom).to eq([canonical])
      expect(package_questionnaire_response.subject).to be_present
      expect(package_questionnaire_response.extension.map(&:url))
        .to include('http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/qr-coverage',
                    'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/intendedUse')
    end

    it 'gives both adaptive Questionnaires the questionnaireAdaptive valueUrl that DTR needs' do
      expect(package_questionnaire.url).to eq(canonical)
      [package_questionnaire, contained_questionnaire].each do |questionnaire|
        adaptive = questionnaire.extension.find { |extension| extension.url == adaptive_url }

        expect(adaptive.valueUrl).to be_present
        expect(adaptive.valueBoolean).to be_nil
      end
    end

    it 'does not claim sdc-questionnaire-adapt, which only a contained Questionnaire can meet' do
      expect(package_questionnaire.meta.profile)
        .to_not include('http://hl7.org/fhir/uv/sdc/StructureDefinition/sdc-questionnaire-adapt')
    end
  end
end
