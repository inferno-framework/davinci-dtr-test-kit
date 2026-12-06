require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/expired_questionnaire_not_continued_test'
require_relative 'resume_expired_spec_helpers'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ExpiredQuestionnaireNotContinuedTest do # rubocop:disable RSpec/SpecFilePathFormat
  include ResumeExpiredSpecHelpers

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'passes when only the new version was continued after Inferno returned version 1 as expired' do
    create_expiring_response
    create_nq_request(after_pause, '2', { 'version-2-question-1' => 'new' })

    expect(run(described_class).result).to eq('pass')
  end

  it 'skips when Inferno never returned an expired Questionnaire' do
    create_qp_request(after_pause, [expiring_questionnaire('1')], changedsince: false)
    create_nq_request(after_pause, '1', { 'question-1' => 'first' })

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to start_with('Inferno did not return an expired Questionnaire after the pause.')
  end

  it 'skips when a version returned before the pause has no effectivePeriod end' do
    create_qp_request(before_pause, [expiring_questionnaire('1')], created_at: retrieved_at, changedsince: false)

    expect(run(described_class).result).to eq('skip')
  end

  it 'fails when the client continued version 1 after Inferno returned it as expired' do
    create_expiring_response
    create_nq_request(after_pause, '1', { 'question-1' => 'first', 'question-2' => 'second' })

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to eq('Request 2: The client continued the expired Questionnaire. ' \
                                        'See Messages for details.')
  end

  it 'numbers the request as it appears in the Requests tab, after the expiring response' do
    create_expiring_response
    create_nq_request(after_pause, '2', { 'version-2-question-1' => 'new' })
    create_nq_request(after_pause, '1', { 'question-1' => 'first' }, created_at: resumed_at + 90)

    result = run(described_class)

    number = result.result_message[/\ARequests? (\d+)/, 1].to_i
    listed = Inferno::Repositories::Results::Model[result.id].requests.sort_by(&:index)
    continued = JSON.parse(listed[number - 1].request_body)['parameter'].first['resource']['contained'].first
    expect(listed[number - 1].url).to end_with('$next-question')
    expect(continued['version']).to eq('1')
  end

  it 'does not count a request for version 1 that sends the QuestionnaireResponse as stopped' do
    create_expiring_response
    create_nq_request(after_pause, '1', { 'question-1' => 'first' }, status: 'stopped')

    expect(run(described_class).result).to eq('pass')
  end

  it 'ignores a $next-question request whose QuestionnaireResponse has no contained Questionnaire' do
    create_expiring_response
    create_tagged_request(
      '$next-question', [DaVinciDTRTestKit::CLIENT_NEXT_TAG, after_pause],
      request_body: { resourceType: 'Parameters',
                      parameter: [{ name: 'questionnaire-response',
                                    resource: { resourceType: 'QuestionnaireResponse', status: 'in-progress' } }] },
      response_body: nil, created_at: resumed_at + 60
    )

    expect(run(described_class).result).to eq('pass')
  end

  it 'fails when the client continued version 1 within the same second as the expiring response' do
    create_expiring_response(created_at: resumed_at + 0.2)
    create_nq_request(after_pause, '1', { 'question-1' => 'first' }, created_at: resumed_at + 0.7)

    expect(run(described_class).result).to eq('fail')
  end

  it 'fails when the client continued the expired Questionnaire without a version, and says so' do
    create_expiring_response
    create_nq_request(after_pause, nil, { 'question-1' => 'first' })

    result = run(described_class)

    expect(result.result).to eq('fail')
    message = Inferno::Repositories::Results.new.current_results_for_test_session(test_session.id)
      .find { |candidate| candidate.id == result.id }.messages.map(&:message).first
    expect(message).to eq("(Request 2) After Inferno returned #{canonical('1')} as expired, the client sent a " \
                          "$next-question request for #{expiring_url} without a version. Inferno counts it as " \
                          'continuing the expired version, since a request without a version can\'t be told apart ' \
                          'from one for the new version.')
  end

  it 'skips when the effectivePeriod end Inferno returned cannot be read as a time' do
    unreadable = expiring_questionnaire('1').merge(effectivePeriod: { end: 'not a time' })
    create_qp_request(after_pause, [unreadable, expiring_questionnaire('2')])
    create_nq_request(after_pause, '1', { 'question-1' => 'first' })

    expect(run(described_class).result).to eq('skip')
  end

  it 'does not count a request for version 1 made before the client asked for changes and Inferno returned it as ' \
     'expired, which the changedsince test covers' do
    create_expiring_response
    create_nq_request(after_pause, '1', { 'question-1' => 'first' }, created_at: resumed_at - 30)

    expect(run(described_class).result).to eq('pass')
  end
end
