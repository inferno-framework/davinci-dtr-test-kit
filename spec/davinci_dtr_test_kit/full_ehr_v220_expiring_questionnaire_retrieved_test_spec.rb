require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/expiring_questionnaire_retrieved_test'
require_relative 'resume_expired_requests_context'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ExpiringQuestionnaireRetrievedTest do # rubocop:disable RSpec/SpecFilePathFormat
  include_context 'with resume expired requests'

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'passes when Inferno returned the Questionnaire while starting it' do
    retrieved

    expect(run(described_class).result).to eq('pass')
  end

  it 'skips when no request was made while starting the Questionnaire' do
    resumed(package_response(expires: expiry))

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('No $questionnaire-package request was made while starting')
  end

  it 'fails when no response to the first requests returned a Questionnaire' do
    retrieved(unchanged_response)

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('did not return the Expiring Questionnaire')
  end

  it 'ignores the Resume a Questionnaire group\'s requests, which share the wait tags' do
    retrieved(workflow_tag: 'resume')
    retrieved(unchanged_response, workflow_tag: 'resume_expired')

    expect(run(test_in_group('dtr_full_ehr_v220_expiring_questionnaire_retrieved')).result).to eq('fail')
  end
end
