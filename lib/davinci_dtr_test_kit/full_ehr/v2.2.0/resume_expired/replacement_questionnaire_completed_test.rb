require_relative '../../../tags'
require_relative 'expired_questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220ReplacementQuestionnaireCompletedTest < Inferno::Test
    include ExpiredQuestionnaireHelper

    id :dtr_full_ehr_v220_replacement_questionnaire_completed
    title 'Client completes the new version of the Questionnaire'
    description %(
      When Inferno returns the saved Questionnaire as expired, it also returns the new version that
      replaces it, which the tester completes instead.

      During this test, Inferno verifies that each Questionnaire returned alongside the expired one was
      completed, as shown by a $next-question request after the pause where Inferno updated the
      status of the QuestionnaireResponse to `completed`. This replaces the check that every adaptive
      Questionnaire returned was completed, since the expired Questionnaire is not expected to be.
      The test is skipped if Inferno never returned the Questionnaire as expired.
    )

    run do
      skip_if expiring_packages.blank?, no_expired_questionnaire_message

      requests = load_tagged_requests(*scenario_tags(CLIENT_NEXT_TAG, RESUME_AFTER_PAUSE_TAG))
      completed = requests.select { |request| completed?(request) }
        .map { |request| request_questionnaire_canonical(request) }
      not_completed = replacement_canonicals - completed

      assert not_completed.empty?,
             "The new version of the Questionnaire (#{not_completed.join(', ')}) was not completed: no " \
             '$next-question request after the pause resulted in a `completed` QuestionnaireResponse for it.'
    end
  end
end
