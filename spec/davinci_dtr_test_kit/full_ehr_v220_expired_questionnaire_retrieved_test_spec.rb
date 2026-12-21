require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/expired_questionnaire_retrieved_test'
require_relative 'resume_expired_requests_context'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ExpiredQuestionnaireRetrievedTest do # rubocop:disable RSpec/SpecFilePathFormat
  include_context 'with resume expired requests'

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'passes when Inferno returned the retrieved Questionnaire as expired while resuming' do
    retrieved
    resumed(package_response(expires: expiry))

    expect(run(described_class).result).to eq('pass')
  end

  it 'fails when the request while resuming got the nothing-changed response' do
    retrieved
    resumed(unchanged_response)

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('did not return the expired Questionnaire')
    expect(result.result_message).to include('`changedsince`')
  end

  it 'fails when the Questionnaire returned while resuming is a different one' do
    retrieved
    resumed(package_response(url: 'https://example.org/Questionnaire/other', expires: expiry))

    expect(run(described_class).result).to eq('fail')
  end

  it 'fails when the Questionnaire returned while resuming has not expired' do
    retrieved
    resumed(package_response)

    expect(run(described_class).result).to eq('fail')
  end

  it 'skips when no request was made while resuming' do
    retrieved

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('while resuming the saved QuestionnaireResponse')
  end

  it 'skips when Inferno did not return the Questionnaire while starting it' do
    resumed(package_response(expires: expiry))

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('nothing to resume')
  end

  it 'ignores the Resume a Questionnaire group\'s requests, which share the wait tags' do
    retrieved(workflow_tag: 'resume_expired')
    resumed(package_response(expires: expiry), workflow_tag: 'resume')
    resumed(unchanged_response, workflow_tag: 'resume_expired')

    expect(run(test_in_group('dtr_full_ehr_v220_expired_questionnaire_retrieved')).result).to eq('fail')
  end

  it 'passes in the group when the group\'s own requests got the Questionnaire expired' do
    retrieved(workflow_tag: 'resume_expired')
    resumed(package_response(expires: expiry), workflow_tag: 'resume_expired')

    expect(run(test_in_group('dtr_full_ehr_v220_expired_questionnaire_retrieved')).result).to eq('pass')
  end

  describe 'when requests were made during the save step' do
    def resumed_early(response_body = package_response)
      create_qp_request(response_body:, wait_tag: DaVinciDTRTestKit::RESUME_DURING_PAUSE_TAG)
    end

    it 'says so when the test skips because no request was made while resuming' do
      retrieved
      resumed_early

      result = run(described_class)

      expect(result.result).to eq('skip')
      expect(result.result_message)
        .to include('One request was made during the save step, before Inferno expired the Questionnaire')
    end

    it 'says so, with the count, when the test fails' do
      retrieved
      resumed_early
      resumed_early
      resumed(unchanged_response)

      result = run(described_class)

      expect(result.result).to eq('fail')
      expect(result.result_message).to include('2 requests were made during the save step')
    end

    it 'leaves the hint out when no request was made during the save step' do
      retrieved
      resumed(unchanged_response)

      expect(run(described_class).result_message).to_not include('save step')
    end
  end
end
