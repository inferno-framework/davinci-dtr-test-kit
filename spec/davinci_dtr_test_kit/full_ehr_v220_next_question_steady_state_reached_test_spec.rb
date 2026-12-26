require 'davinci_dtr_test_kit/full_ehr/v2.2.0/no_steady_state/dtr_next_question_steady_state_reached_test'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220NextQuestionSteadyStateReachedTest do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:nq_url) { '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question' }
  let(:steady_state) { { 'steady-state-start' => 1, 'steady-state-middle' => 2, 'steady-state-final' => 3 } }

  def create_nq_request(request_body, tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG], status: 200)
    repo_create(
      :request,
      direction: 'incoming',
      url: nq_url,
      test_session_id: test_session.id,
      result:,
      request_body:,
      response_body: '{}',
      tags:,
      status:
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
    expect(result.result_message).to include('A $next-question request with a successful response must be made')
  end

  it 'skips when no $next-question request got a successful response' do
    create_nq_request(qr_json, status: 400)
    create_nq_request(qr_json(steady_state), status: 400)

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('A $next-question request with a successful response must be made')
  end

  it 'skips when only the initial request got a successful response' do
    create_nq_request(qr_json)
    create_nq_request(qr_json(steady_state), status: 400)

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('Only the initial $next-question request got a successful response')
  end

  it 'counts only requests with a successful response, and says which request it used' do
    create_nq_request(qr_json)
    create_nq_request(qr_json('steady-state-start' => 0), status: 400)
    create_nq_request(qr_json(steady_state))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message)
      .to include('$next-question request 3 (the second with a successful response) included the steady state')
  end

  it 'skips when only the initial request was made' do
    create_nq_request(qr_json)

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('Only the initial $next-question request got a successful response')
    expect(result.result_message).to include('Starting Value = 1, Middle Value = 2, Final Value = 3')
  end

  it 'passes when the second request, after the initial one, carries the steady state' do
    create_nq_request(qr_json)
    create_nq_request(qr_json(steady_state))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('$next-question request 2 included the steady state')
  end

  it 'fails, reporting the values, when the second request has the values of a single pass' do
    create_nq_request(qr_json)
    create_nq_request(qr_json('steady-state-start' => 0, 'steady-state-middle' => 0, 'steady-state-final' => nil))

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('$next-question request 2 does not include the steady state')
    expect(result.result_message).to include('It has Starting Value = 0, Middle Value = 0, Final Value = no answer')
  end

  it 'fails when the steady state only comes in a later request' do
    create_nq_request(qr_json)
    create_nq_request(qr_json('steady-state-start' => 1, 'steady-state-middle' => 1, 'steady-state-final' => 2))
    create_nq_request(qr_json(steady_state))

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('It has Starting Value = 1, Middle Value = 1, Final Value = 2')
  end

  it 'accepts the steady state wrapped in a Parameters resource and nested under another item' do
    nested = JSON.parse(qr_json).merge(
      'item' => [{ 'linkId' => 'group', 'item' => JSON.parse(qr_json(steady_state))['item'] }]
    )
    create_nq_request(qr_json)
    create_nq_request(parameters_json(nested.to_json))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'compares values as numbers, so a decimal answer with the same value counts' do
    decimal = JSON.parse(qr_json(steady_state))
    decimal['item'].last['answer'] = [{ 'valueDecimal' => 3.0 }]
    create_nq_request(qr_json)
    create_nq_request(decimal.to_json)

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'fails when the second request has an empty body' do
    create_nq_request(qr_json)
    create_nq_request('')

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to eq('$next-question request 2 does not contain a QuestionnaireResponse.')
  end

  it 'fails when the second request body is not JSON' do
    create_nq_request(qr_json)
    create_nq_request('not json')

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to eq('$next-question request 2 does not contain a QuestionnaireResponse.')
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
      create_nq_request(qr_json, tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])
      create_nq_request(qr_json(steady_state), tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])

      result = run(scoped_test_class)

      expect(result.result).to eq('skip')
      expect(result.result_message).to include('A $next-question request with a successful response must be made')
    end

    it 'only considers requests tagged for the configured workflow' do
      create_nq_request(qr_json, tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])
      create_nq_request(qr_json, tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'no_steady_state'])
      create_nq_request(qr_json('steady-state-start' => 0), tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])
      create_nq_request(qr_json(steady_state), tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'no_steady_state'])

      result = run(scoped_test_class)

      expect(result.result).to eq('pass'), result.result_message
      expect(result.result_message).to include('$next-question request 2')
    end
  end
end
