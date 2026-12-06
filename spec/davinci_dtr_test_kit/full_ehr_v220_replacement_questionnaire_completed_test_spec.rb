require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/replacement_questionnaire_completed_test'
require_relative 'resume_expired_spec_helpers'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ReplacementQuestionnaireCompletedTest do # rubocop:disable RSpec/SpecFilePathFormat
  include ResumeExpiredSpecHelpers

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'passes when the new version was completed after the pause' do
    create_expiring_response
    create_nq_request(after_pause, '2', { 'version-2-question-1' => 'new' })
    create_nq_request(after_pause, '2', { 'version-2-question-1' => 'new', 'version-2-question-2' => 'done' },
                      created_at: resumed_at + 120, completed: true)

    expect(run(described_class).result).to eq('pass')
  end

  it 'does not expect the expired version to be completed' do
    create_expiring_response
    create_nq_request(after_pause, '2', {}, completed: true)

    expect(run(described_class).result).to eq('pass')
  end

  it 'skips when Inferno never returned an expired Questionnaire' do
    result = run(described_class)

    expect(result.result).to eq('skip')
  end

  it 'fails when the new version was not completed' do
    create_expiring_response
    create_nq_request(after_pause, '2', { 'version-2-question-1' => 'new' })

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to start_with("The new version of the Questionnaire (#{canonical('2')}) was not " \
                                                'completed')
  end

  it 'fails when only the expired version was completed' do
    create_expiring_response
    create_nq_request(after_pause, '1', { 'question-1' => 'first', 'question-2' => 'second' }, completed: true)

    expect(run(described_class).result).to eq('fail')
  end
end
