require 'davinci_dtr_test_kit/full_ehr/v2.2.0/no_steady_state/dtr_next_question_steady_state_reached_test'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220NextQuestionSteadyStateReachedTest do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:nq_url) { '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question' }
  let(:steady_state) { { 'steady-state-final' => 3, 'steady-state-middle' => 2, 'steady-state-start' => 1 } }

  def create_nq_request(request_body, tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG])
    repo_create(
      :request,
      direction: 'incoming',
      url: nq_url,
      test_session_id: test_session.id,
      result:,
      request_body:,
      response_body: '{}',
      tags:,
      status: 200
    )
  end

  # A $next-question request: the client's QuestionnaireResponse with an integer answer for each
  # linkId given a value, and an unanswered item for each linkId given nil.
  def qr_json(answers = {})
    {
      resourceType: 'QuestionnaireResponse',
      status: 'in-progress',
      questionnaire: '#q',
      contained: [
        { resourceType: 'Questionnaire', id: 'q', status: 'draft',
          url: 'urn:inferno:dtr-test-kit:no-steady-state-adaptive' }
      ],
      item: answers.map do |link_id, value|
        value.nil? ? { linkId: link_id } : { linkId: link_id, answer: [{ valueInteger: value }] }
      end
    }.to_json
  end

  def parameters_json(questionnaire_response_json)
    {
      resourceType: 'Parameters',
      parameter: [{ name: 'questionnaire-response', resource: JSON.parse(questionnaire_response_json) }]
    }.to_json
  end

  it 'expects the values the first set of questions in the scenario fixture settles on' do
    expect(described_class::STEADY_STATE_ANSWERS.to_h { |expected| [expected[:link_id], expected[:value]] })
      .to eq(steady_state)
  end

  it 'skips when no $next-question requests have been made' do
    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('A $next-question request must be made')
  end

  it 'skips when no request answered the first set of questions' do
    create_nq_request(qr_json)
    create_nq_request(qr_json('steady-state-start' => nil))

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('Starting Value = 1, Middle Value = 2, Final Value = 3')
    expect(result.result_message).to include('continue the form')
  end

  it 'passes when a request carries the steady state, naming that request' do
    create_nq_request(qr_json)
    create_nq_request(qr_json(steady_state))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('$next-question request 2 included the steady state')
  end

  it 'passes when the steady state comes in a later request than an earlier partial one' do
    create_nq_request(qr_json('steady-state-start' => 1))
    create_nq_request(qr_json(steady_state.merge('no-steady-state-a' => 57, 'no-steady-state-b' => 58)))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('$next-question request 2')
  end

  it 'accepts the steady state wrapped in a Parameters resource and nested under another item' do
    nested = JSON.parse(qr_json).merge(
      'item' => [{ 'linkId' => 'group', 'item' => JSON.parse(qr_json(steady_state))['item'] }]
    )
    create_nq_request(parameters_json(nested.to_json))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'compares values as numbers, so a decimal answer with the same value counts' do
    decimal = JSON.parse(qr_json(steady_state))
    decimal['item'].first['answer'] = [{ 'valueDecimal' => 3.0 }]
    create_nq_request(decimal.to_json)

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'fails, reporting the latest answers, when the client did not iterate until the steady state' do
    create_nq_request(qr_json('steady-state-start' => 1))
    create_nq_request(qr_json('steady-state-middle' => 2, 'steady-state-start' => 1))

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('$next-question request 2')
    expect(result.result_message)
      .to include('has Starting Value = 1, Middle Value = 2, Final Value = no answer')
  end

  it 'fails when a value does not match the steady state' do
    create_nq_request(qr_json(steady_state.merge('steady-state-final' => 4)))

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('Final Value = 4')
  end

  it 'ignores requests with an empty or unparseable body, while numbering by all requests' do
    create_nq_request('')
    create_nq_request('not json')
    create_nq_request(qr_json(steady_state))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('$next-question request 3')
  end

  describe 'scoping requests to a configured dtr_workflow_tag' do
    let(:scoped_test_class) do
      Class.new(described_class) do
        id :scoped_nq_steady_state_reached_spec_test
        config options: { dtr_workflow_tag: 'no_steady_state' }
      end
    end

    before do
      tests_repo = Inferno::Repositories::Tests.new
      tests_repo.insert(scoped_test_class) unless tests_repo.exists?(scoped_test_class.id.to_s)
    end

    it 'ignores requests tagged for a different workflow' do
      create_nq_request(qr_json(steady_state), tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])

      result = run(scoped_test_class)

      expect(result.result).to eq('skip')
    end

    it 'only considers requests tagged for the configured workflow' do
      create_nq_request(qr_json('steady-state-start' => 1), tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])
      create_nq_request(qr_json(steady_state), tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'no_steady_state'])

      result = run(scoped_test_class)

      expect(result.result).to eq('pass'), result.result_message
      expect(result.result_message).to include('$next-question request 1')
    end
  end
end
