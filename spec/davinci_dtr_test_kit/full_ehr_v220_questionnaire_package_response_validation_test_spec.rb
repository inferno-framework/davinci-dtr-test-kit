require 'davinci_dtr_test_kit/full_ehr/v2.2.0/response/dtr_questionnaire_package_response_validation_test'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220QuestionnairePackageResponseValidationTest do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:qp_url) { "#{Inferno::Application['base_url']}/custom/#{suite_id}/fhir/Questionnaire/$questionnaire-package" }

  # Results returned directly by `run` never carry their `messages` (a repository quirk:
  # Results::create strips :messages from the params before building the in-memory entity,
  # even though it persists them), so reload from the session to see per-message detail.
  def messages_for(run_result)
    Inferno::Repositories::Results.new
      .current_results_for_test_session(test_session.id)
      .find { |candidate| candidate.id == run_result.id }
      &.messages&.map(&:message) || []
  end

  def create_qp_request(response_body, url: qp_url, tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG])
    repo_create(
      :request,
      direction: 'incoming',
      url:,
      test_session_id: test_session.id,
      result:,
      request_body: '{}',
      response_body:,
      tags:,
      status: 200
    )
  end

  def output_params_json
    {
      resourceType: 'Parameters',
      parameter: [{ name: 'PackageBundle', resource: { resourceType: 'Bundle', type: 'collection', entry: [] } }]
    }.to_json
  end

  def stub_valid_resource
    allow_any_instance_of(described_class).to receive(:resource_is_valid?).and_return(true)
  end

  it 'skips when no Questionnaire Package requests have been made' do
    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('A Questionnaire Package request must be made')
  end

  describe 'the request URL, which is checked by the request validation test instead' do
    before { stub_valid_resource }

    it 'is not checked when the request was made to an unrelated URL' do
      create_qp_request(output_params_json, url: '/some/other/url')

      result = run(described_class)

      expect(result.result).to eq('pass'), result.result_message
      expect(messages_for(result)).to_not include(a_string_matching(/Request made to wrong URL/))
    end

    it 'is not checked when the request was made to the $questionnaire-package endpoint of a different suite' do
      create_qp_request(output_params_json, url: qp_url.sub("/custom/#{suite_id}/", '/custom/dtr_full_ehr/'))

      result = run(described_class)

      expect(result.result).to eq('pass'), result.result_message
      expect(messages_for(result)).to_not include(a_string_matching(/Request made to wrong URL/))
    end
  end

  it 'validates the response Parameters against the questionnaire package output parameters profile' do
    create_qp_request(output_params_json)
    validated_with = nil
    allow_any_instance_of(described_class).to receive(:resource_is_valid?) do |_instance, **kwargs|
      validated_with = kwargs
      true
    end

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(validated_with).to include(
      validator: :no_unknown_extensions,
      resource: an_instance_of(FHIR::Parameters),
      profile_url: 'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/dtr-qpackage-output-parameters|2.2.0'
    )
  end

  it 'fails and does not attempt validation when the response is not valid JSON' do
    create_qp_request('not json')

    expect_any_instance_of(described_class).to_not receive(:resource_is_valid?)

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(messages_for(result)).to include(a_string_matching(/does not contain a recognized FHIR resource/))
  end

  it 'fails and does not attempt validation when the response is a FHIR resource other than Parameters' do
    create_qp_request({ resourceType: 'OperationOutcome', issue: [] }.to_json)

    expect_any_instance_of(described_class).to_not receive(:resource_is_valid?)

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(messages_for(result)).to include(a_string_matching(/Response is not FHIR Parameters resource/))
  end

  it 'fails when the validator rejects the resource' do
    allow_any_instance_of(described_class).to receive(:resource_is_valid?) do |test_instance|
      test_instance.add_message('error', 'Resource is not conformant to the profile.')
      false
    end
    create_qp_request(output_params_json)

    result = run(described_class)

    expect(result.result).to eq('fail')
  end

  it 'aggregates errors across multiple responses and reports which request numbers had them' do
    stub_valid_resource
    create_qp_request(output_params_json)
    create_qp_request('not json')

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to match(/\ARequest 2: /)
  end

  describe 'short-circuiting via scratch[:short_circuit]' do
    it 'passes immediately with the default message when flagged to pass' do
      result = run(described_class, {}, { short_circuit: :pass })

      expect(result.result).to eq('pass')
      expect(result.result_message).to eq('No Questionnaires need to be completed.')
    end

    it 'fails immediately with the default message when flagged to fail' do
      result = run(described_class, {}, { short_circuit: :fail })

      expect(result.result).to eq('fail')
      expect(result.result_message).to eq('Failed to setup the Inferno DTR payer server simulation.')
    end
  end
end
