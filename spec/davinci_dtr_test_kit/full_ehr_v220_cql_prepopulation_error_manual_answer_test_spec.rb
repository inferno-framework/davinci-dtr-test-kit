require 'davinci_dtr_test_kit/full_ehr/v2.2.0/cql_prepopulation_error/cql_prepopulation_error_manual_answer_test'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220CQLPrepopulationErrorManualAnswerTest do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:result) { repo_create(:result, test_session_id: test_session.id) }
  let(:information_origin_url) { 'http://hl7.org/fhir/us/davinci-dtr/StructureDefinition/information-origin' }
  let(:link_id) { described_class::PREPOPULATION_ERROR_LINK_ID }

  let(:questionnaire) do
    template_path = File.join('lib', 'davinci_dtr_test_kit', 'full_ehr', 'fixtures', 'cql_prepopulation_error',
                              'cql_prepopulation_error_next_question_template.json')
    JSON.parse(File.read(template_path))
  end

  def messages_for(run_result)
    Inferno::Repositories::Results.new
      .current_results_for_test_session(test_session.id)
      .find { |candidate| candidate.id == run_result.id }
      &.messages || []
  end

  def answer(source)
    answer = { valueString: 'Smith' }
    return answer if source.nil?

    answer[:extension] = [{ url: information_origin_url, extension: [{ url: 'source', valueCode: source }] }]
    answer
  end

  def questionnaire_response(answer)
    items = answer.nil? ? [] : [{ linkId: link_id, answer: [answer] }]
    { resourceType: 'QuestionnaireResponse', status: 'in-progress', contained: [questionnaire], item: items }
  end

  def create_nq_request(request_questionnaire_response, response_status: 'completed',
                        tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG])
    repo_create(
      :request,
      direction: 'incoming',
      url: '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question',
      test_session_id: test_session.id,
      result:,
      request_body: request_questionnaire_response.to_json,
      response_body: request_questionnaire_response.merge(status: response_status).to_json,
      tags:,
      status: 200
    )
  end

  it 'passes when the completed QuestionnaireResponse has a manual answer to Patient Last Name' do
    create_nq_request(questionnaire_response(answer('manual')))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'passes with a warning when the answer has no information-origin source' do
    create_nq_request(questionnaire_response(answer(nil)))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
    warnings = messages_for(result).select { |message| message.type == 'warning' }.map(&:message)
    expect(warnings).to include(a_string_including('Its source should be `manual`'))
  end

  ['auto-client', 'auto-server', 'override'].each do |source|
    it "fails when the answer's information-origin source is #{source}" do
      create_nq_request(questionnaire_response(answer(source)))

      result = run(described_class)

      expect(result.result).to eq('fail')
      expect(result.result_message)
        .to include("has information-origin source `#{source}`, but it should be `manual`")
    end
  end

  it 'fails when Patient Last Name was not answered' do
    create_nq_request(questionnaire_response(nil))

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to eq(
      "The completed QuestionnaireResponse has no answer to `Patient Last Name` (linkId `#{link_id}`)."
    )
  end

  it 'fails when the Questionnaire was not completed' do
    create_nq_request(questionnaire_response(answer('manual')), response_status: 'in-progress')

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to start_with('The Questionnaire was not completed')
  end

  it 'fails when no $next-question request was made' do
    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message)
      .to eq('No $next-question requests were made, so the Questionnaire was never completed.')
  end

  it 'fails when the completing request body cannot be read' do
    repo_create(
      :request,
      direction: 'incoming',
      url: '/custom/dtr_full_ehr_v220/fhir/Questionnaire/$next-question',
      test_session_id: test_session.id,
      result:,
      request_body: 'not json',
      response_body: questionnaire_response(answer('manual')).merge(status: 'completed').to_json,
      tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG],
      status: 200
    )

    result = run(described_class)

    expect(result.result).to eq('fail')
    expect(result.result_message).to eq(
      'The $next-question request that completed the Questionnaire does not contain a readable ' \
      'QuestionnaireResponse.'
    )
  end

  it 'checks the answer from the last completed request, ignoring earlier in-progress requests' do
    create_nq_request(questionnaire_response(nil), response_status: 'in-progress')
    create_nq_request(questionnaire_response(answer('manual')))

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'finds the question even when the client nests it inside another item' do
    nested = questionnaire_response(nil)
    nested[:item] = [{ linkId: 'wrapper', item: [{ linkId: link_id, answer: [answer('manual')] }] }]
    create_nq_request(nested)

    result = run(described_class)

    expect(result.result).to eq('pass'), result.result_message
  end

  it 'only considers requests tagged for the configured workflow' do
    scoped_test_class = Class.new(described_class) do
      id :scoped_cql_prepopulation_error_manual_answer_spec_test
      config options: { dtr_workflow_tag: 'cql_prepopulation_error' }
    end
    tests_repo = Inferno::Repositories::Tests.new
    tests_repo.insert(scoped_test_class) unless tests_repo.exists?(scoped_test_class.id.to_s)
    create_nq_request(questionnaire_response(answer('manual')),
                      tags: [DaVinciDTRTestKit::CLIENT_NEXT_TAG, 'other_workflow'])

    result = run(scoped_test_class)

    expect(result.result).to eq('fail')
    expect(result.result_message)
      .to eq('No $next-question requests were made, so the Questionnaire was never completed.')
  end
end
