require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/resume_expired_saved_part_way_test'
require_relative 'resume_expired_spec_helpers'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ResumeExpiredSavedPartWayTest do # rubocop:disable RSpec/SpecFilePathFormat
  include ResumeExpiredSpecHelpers

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'passes when question 1 was answered and question 2 was not before saving' do
    create_nq_request(before_pause, '1', {}, created_at: retrieved_at + 10)
    create_nq_request(before_pause, '1', { 'question-1' => 'first' }, created_at: retrieved_at + 20)

    expect(run(described_class).result).to eq('pass')
  end

  it 'skips when no $next-question requests were made before saving' do
    create_nq_request(after_pause, '2', { 'version-2-question-1' => 'new' })

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message)
      .to eq('No $next-question requests were made before the QuestionnaireResponse was saved.')
  end

  it 'fails when question 1 was not answered before saving' do
    create_nq_request(before_pause, '1', {}, created_at: retrieved_at + 10)

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('no $next-question request included an answer to question 1')
  end

  it 'fails when question 2 was answered before saving' do
    create_nq_request(before_pause, '1', { 'question-1' => 'first', 'question-2' => 'second' },
                      created_at: retrieved_at + 10)

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to start_with('Question 2 was answered before the QuestionnaireResponse was saved.')
  end
end
