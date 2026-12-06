require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/expired_questionnaire_reported_test'
require_relative 'resume_expired_spec_helpers'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ExpiredQuestionnaireReportedTest do # rubocop:disable RSpec/SpecFilePathFormat
  include ResumeExpiredSpecHelpers

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'is optional and verifies spec-124' do
    expect(described_class).to be_optional
    expect(described_class.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-124'])
  end

  it 'passes when the client reported the expired version after the pause' do
    create_expiring_response
    create_log_request(after_pause, canonical('1'))

    expect(run(described_class).result).to eq('pass')
  end

  it 'passes when the report names the expired Questionnaire without a version' do
    create_expiring_response
    create_log_request(after_pause, expiring_url)

    expect(run(described_class).result).to eq('pass')
  end

  it 'fails when the client did not report the expired Questionnaire' do
    create_expiring_response

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message)
      .to start_with("The client did not report the expired Questionnaire (#{canonical('1')})")
  end

  it 'fails when the report names the replacement version instead' do
    create_expiring_response
    create_log_request(after_pause, canonical('2'))

    expect(run(described_class).result).to eq('fail')
  end

  it 'does not count a report made after the pause but before Inferno returned the Questionnaire as expired' do
    create_expiring_response
    create_log_request(after_pause, canonical('1'), created_at: resumed_at - 30)

    expect(run(described_class).result).to eq('fail')
  end

  it 'fails when the only report has an empty body' do
    create_expiring_response
    create_tagged_request('$log-questionnaire-errors',
                          [DaVinciDTRTestKit::CLIENT_LOG_QUESTIONNAIRE_ERRORS_TAG, after_pause],
                          request_body: nil, response_body: nil, created_at: resumed_at + 30, status: 204)

    expect(run(described_class).result).to eq('fail')
  end

  it 'fails when the only report is not valid JSON' do
    create_expiring_response
    repo_create(:request, direction: 'incoming',
                          url: '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$log-questionnaire-errors',
                          test_session_id: test_session.id, result: scenario_result,
                          request_body: 'not json', response_body: nil, status: 204, created_at: resumed_at + 30,
                          tags: [DaVinciDTRTestKit::CLIENT_LOG_QUESTIONNAIRE_ERRORS_TAG, after_pause])

    expect(run(described_class).result).to eq('fail')
  end

  it 'fails when the only report has a questionnaire parameter without a canonical' do
    create_expiring_response
    create_tagged_request(
      '$log-questionnaire-errors', [DaVinciDTRTestKit::CLIENT_LOG_QUESTIONNAIRE_ERRORS_TAG, after_pause],
      request_body: { resourceType: 'Parameters', parameter: [{ name: 'questionnaire', valueString: canonical('1') }] },
      response_body: nil, created_at: resumed_at + 30, status: 204
    )

    expect(run(described_class).result).to eq('fail')
  end

  it 'does not count a report made before the pause' do
    create_expiring_response
    create_log_request(before_pause, canonical('1'), created_at: retrieved_at + 30)

    expect(run(described_class).result).to eq('fail')
  end

  it 'omits when the client asked for the expired version explicitly' do
    create_expiring_response(requested: [canonical('1')])

    result = run(described_class)

    expect(result.result).to eq('omit')
    expect(result.result_message).to start_with('The client asked for the expired version of the Questionnaire ' \
                                                'explicitly')
  end

  it 'still expects a report when the client asked for the Questionnaire without a version' do
    create_expiring_response(requested: [expiring_url])

    expect(run(described_class).result).to eq('fail')
  end

  it 'skips when Inferno never returned an expired Questionnaire' do
    expect(run(described_class).result).to eq('skip')
  end
end
