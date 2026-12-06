require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/multi_request_message_helper'
require_relative 'expired_questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220ExpiredQuestionnaireNotContinuedTest < Inferno::Test
    include ExpiredQuestionnaireHelper
    include MultiRequestMessageHelper

    id :dtr_full_ehr_v220_expired_questionnaire_not_continued
    title 'Client stops completing the expired Questionnaire'
    description %(
      The DTR IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-123)
      that when a retrieved Questionnaire has an `effectivePeriod` that has ended, the DTR client
      change the status of any work-in-progress QuestionnaireResponses for it to `stopped` and notify
      the user that the previously recorded content has expired.

      During this test, Inferno verifies that after it returned the saved Questionnaire as expired,
      the client made no $next-question request to continue a QuestionnaireResponse for that
      Questionnaire, either for the expired version or without a version. A request that sends the
      QuestionnaireResponse with the status `stopped` doesn't count. The test is skipped if Inferno never
      returned the Questionnaire as expired.
    )

    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-123'

    run do
      skip_if expiring_packages.blank?, no_expired_questionnaire_message

      requests = load_tagged_requests(*scenario_tags(CLIENT_NEXT_TAG, RESUME_AFTER_PAUSE_TAG))
      requests.each do |request|
        canonical = request_questionnaire_canonical(request)
        next unless expired_canonical?(canonical) && request_time(request) > first_expiry_time
        # Sending the QuestionnaireResponse as stopped is what spec-123 asks for, not continuing it.
        next if request_questionnaire_response(request)&.status == 'stopped'

        add_request_message('error', continued_message(canonical), requests_tab_index(request, requests))
      end

      assert_no_error_messages(
        "#{requests_with_errors_prefix}The client continued the expired Questionnaire. See Messages for details."
      )
    end

    private

    # The Requests tab lists every request this test loaded, the $questionnaire-package requests too, in
    # the order they were made, so a request's number in a message is its place in that list.
    def requests_tab_index(request, next_question_requests)
      listed = (after_pause_package_requests + next_question_requests).sort_by(&:index)
      listed.index { |candidate| candidate.id == request.id }
    end

    def continued_message(canonical)
      if canonical.include?('|')
        "After Inferno returned #{canonical} as expired, the client sent a $next-question request to continue " \
          'a QuestionnaireResponse for it.'
      else
        "After Inferno returned #{expired_canonicals.join(', ')} as expired, the client sent a $next-question " \
          "request for #{canonical} without a version. Inferno counts it as continuing the expired version, " \
          'since a request without a version can\'t be told apart from one for the new version.'
      end
    end
  end
end
