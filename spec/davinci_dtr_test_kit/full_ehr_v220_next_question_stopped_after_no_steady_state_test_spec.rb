require 'davinci_dtr_test_kit/full_ehr/v2.2.0/no_steady_state/dtr_next_question_stopped_after_no_steady_state_test'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220NextQuestionStoppedAfterNoSteadyStateTest do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:nq_url) { '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question' }
  let(:first_set) { ['steady-state-start', 'steady-state-middle', 'steady-state-final'] }
  let(:loop_items) { ['no-steady-state-a', 'no-steady-state-b'] }

  def create_nq_request(response_body, status: 200, tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG])
    repo_create(
      :request,
      direction: 'incoming',
      url: nq_url,
      test_session_id: test_session.id,
      result:,
      request_body: '{}',
      response_body:,
      tags:,
      status:
    )
  end

  # A $next-question response: a QuestionnaireResponse whose contained Questionnaire holds the
  # items returned so far. The scenario returns the first set in the first response and adds
  # Value A and Value B once a request has Final Value 3.
  def nq_response_json(*link_ids)
    {
      resourceType: 'QuestionnaireResponse',
      status: 'in-progress',
      questionnaire: '#q',
      contained: [
        { resourceType: 'Questionnaire', id: 'q', status: 'draft',
          url: 'urn:inferno:dtr-test-kit:no-steady-state-adaptive',
          item: link_ids.map { |link_id| { linkId: link_id, type: 'integer' } } }
      ]
    }.to_json
  end

  it 'watches for the items in the scenario fixture that never reach a steady state' do
    expect(described_class::NO_STEADY_STATE_LINK_IDS).to eq(loop_items)
  end

  it 'skips when no $next-question requests have been made' do
    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('A $next-question request must be made')
  end

  it 'skips when no response returned Value A and Value B' do
    create_nq_request(nq_response_json(*first_set))
    create_nq_request(nq_response_json(*first_set))

    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to include('only adds once a $next-question request has Final Value 3')
    expect(result.result_message).to include('never exposed to the error')
  end

  it 'passes when the client stops after the response that added Value A and Value B' do
    create_nq_request(nq_response_json(*first_set))
    create_nq_request(nq_response_json(*first_set, *loop_items))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('Value A and Value B in $next-question response 2')
  end

  it 'fails, counting the extra requests, when the client keeps calling $next-question' do
    create_nq_request(nq_response_json(*first_set))
    create_nq_request(nq_response_json(*first_set, *loop_items))
    create_nq_request(nq_response_json(*first_set, *loop_items))

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to include('made 1 $next-question request(s) after')
    expect(result.result_message).to include('$next-question response 2')
  end

  it 'counts either loop item and items nested under a group' do
    grouped = JSON.parse(nq_response_json(*first_set))
    grouped['contained'].first['item'] << { 'linkId' => 'group', 'type' => 'group',
                                            'item' => [{ 'linkId' => 'no-steady-state-b', 'type' => 'integer' }] }
    create_nq_request(grouped.to_json)

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('$next-question response 1')
  end

  it 'ignores unsuccessful responses and responses with an empty or unparseable body' do
    create_nq_request({ resourceType: 'OperationOutcome', issue: [] }.to_json, status: 400)
    create_nq_request('')
    create_nq_request('not json')
    create_nq_request(nq_response_json(*first_set, *loop_items))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    expect(result.result_message).to include('$next-question response 4')
  end

  describe 'scoping requests to a configured dtr_workflow_tag' do
    let(:scoped_test_class) do
      Class.new(described_class) do
        id :scoped_nq_stopped_after_no_steady_state_spec_test
        config options: { dtr_workflow_tag: 'no_steady_state' }
      end
    end

    before do
      tests_repo = Inferno::Repositories::Tests.new
      tests_repo.insert(scoped_test_class) unless tests_repo.exists?(scoped_test_class.id.to_s)
    end

    it 'ignores requests tagged for a different workflow' do
      create_nq_request(nq_response_json(*first_set, *loop_items),
                        tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])

      result = run(scoped_test_class)

      expect(result.result).to eq('skip')
    end

    it 'only considers requests tagged for the configured workflow' do
      create_nq_request(nq_response_json(*first_set, *loop_items),
                        tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'no_steady_state'])
      create_nq_request(nq_response_json(*first_set, *loop_items),
                        tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'adaptive'])

      result = run(scoped_test_class)

      expect(result.result).to eq('pass'), result.result_message
    end
  end
end
