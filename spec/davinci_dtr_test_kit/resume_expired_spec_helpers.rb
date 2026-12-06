# Builds the requests the Resume an Expired Questionnaire tests read: $questionnaire-package responses
# with versions of Inferno's Expiring Questionnaire (expired or not), $next-question requests for a
# version, and $log-questionnaire-errors requests.
module ResumeExpiredSpecHelpers
  EXPIRING_URL =
    'https://inferno.healthit.gov/test-kits/davinci-dtr/Questionnaire/inferno-resume-expired-adaptive-questionnaire'.freeze

  # When Inferno first returned the package, and when the client resumed.
  def retrieved_at = Time.utc(2026, 12, 4, 15, 0, 0)
  def resumed_at = Time.utc(2026, 12, 4, 15, 10, 0)
  def expiring_url = EXPIRING_URL

  def before_pause = DaVinciDTRTestKit::RESUME_BEFORE_PAUSE_TAG
  def after_pause = DaVinciDTRTestKit::RESUME_AFTER_PAUSE_TAG

  def canonical(version) = "#{EXPIRING_URL}|#{version}"

  def expiring_questionnaire(version, ended_at: nil)
    questionnaire = { resourceType: 'Questionnaire', url: EXPIRING_URL, version:, status: 'draft' }
    questionnaire[:effectivePeriod] = { end: ended_at.utc.iso8601 } if ended_at
    questionnaire
  end

  # One result for all of a scenario's requests, as the waits of a real run would have.
  def scenario_result
    @scenario_result ||= repo_create(:result, test_session_id: test_session.id)
  end

  def create_tagged_request(operation, tags, request_body:, response_body:, created_at:, status: 200)
    repo_create(
      :request,
      direction: 'incoming',
      url: "/custom/dtr_full_ehr_v220/fhir/Questionnaire/#{operation}",
      test_session_id: test_session.id,
      result: scenario_result,
      request_body: request_body&.to_json,
      response_body: response_body&.to_json,
      status:,
      created_at:,
      tags:
    )
  end

  # A $questionnaire-package response with one bundle per Questionnaire. `requested` adds `questionnaire`
  # parameters (canonicals) to the request.
  def create_qp_request(wait_tag, questionnaires, created_at: resumed_at, requested: [], changedsince: true)
    parameters = requested.map { |value| { name: 'questionnaire', valueCanonical: value } }
    parameters << { name: 'changedsince', valueInstant: retrieved_at.iso8601 } if changedsince
    response = {
      resourceType: 'Parameters',
      parameter: questionnaires.map do |questionnaire|
        { name: 'packagebundle',
          resource: { resourceType: 'Bundle', type: 'collection', entry: [{ resource: questionnaire }] } }
      end
    }
    create_tagged_request('$questionnaire-package', [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG, wait_tag],
                          request_body: { resourceType: 'Parameters', parameter: parameters },
                          response_body: response, created_at:)
  end

  # The expired version 1 and its replacement, version 2, as returned while resuming.
  def create_expiring_response(created_at: resumed_at, requested: [])
    create_qp_request(after_pause,
                      [expiring_questionnaire('1', ended_at: retrieved_at + 300), expiring_questionnaire('2')],
                      created_at:, requested:)
  end

  # `status` is the status of the QuestionnaireResponse the client sends.
  def create_nq_request(wait_tag, version, answers = {}, created_at: resumed_at + 60, completed: false,
                        status: 'in-progress')
    items = answers.map { |link_id, value| { linkId: link_id, answer: [{ valueString: value }] } }
    contained = [expiring_questionnaire(version).merge(id: 'contained')]
    questionnaire_response = { resourceType: 'QuestionnaireResponse', status:, contained:,
                               questionnaire: '#contained', item: items }
    create_tagged_request(
      '$next-question', [DaVinciDTRTestKit::CLIENT_NEXT_TAG, wait_tag],
      request_body: { resourceType: 'Parameters',
                      parameter: [{ name: 'questionnaire-response', resource: questionnaire_response }] },
      response_body: questionnaire_response.merge(status: completed ? 'completed' : 'in-progress'),
      created_at:
    )
  end

  def create_log_request(wait_tag, questionnaire_canonical, created_at: resumed_at + 30)
    create_tagged_request(
      '$log-questionnaire-errors', [DaVinciDTRTestKit::CLIENT_LOG_QUESTIONNAIRE_ERRORS_TAG, wait_tag],
      request_body: { resourceType: 'Parameters',
                      parameter: [{ name: 'questionnaire', valueCanonical: questionnaire_canonical },
                                  { name: 'operationOutcome',
                                    resource: { resourceType: 'OperationOutcome',
                                                issue: [{ severity: 'error', code: 'business-rule' }] } }] },
      response_body: nil, created_at:, status: 204
    )
  end
end
